# Parley 設計規格 · Counterpoint

一份決定可以更新，反對的理由仍保留。用深鈷藍引導操作、薄荷綠標出現行拍板、暖陶紅指出反對理由，把目光留給原句。色彩旁必有文字或形狀；模型名稱和立場分開呈現。

## 語意色票（sRGB）

| Token | Light | Dark | SwiftUI / Material 3 用途 |
|---|---|---|---|
| canvas | F3F3F6 | 191A1C | 根背景 / background |
| paperTone | FEFDFB | 1C1C1E | 議室紙面 / surface |
| card | FFFFFF | 242529 | 內容 / surfaceContainer |
| ink | 20212B | F3F6FF | 原句 / onSurface |
| quiet | 565968 | C0C2CF | 作者與時間 / onSurfaceVariant |
| action | 204BC7 | AFC7FF | 跳轉與操作 / primary |
| onAction | FFFFFF | 102450 | 主要按鈕標籤 / onPrimary |
| verdict | 007354 | 7DE4BB | 現行拍板 / tertiary |
| concern | A2402C | FFB09B | 異議、尚待裁決 / error |
| partner | 6643A8 | D5B9FF | 同伴 / secondary |
| rival | 93401F | FFC1A3 | Anthropic；仍標明來源，不暗示反對 |
| wash | E9EFFF | 293452 | 引文與定位提示 / primaryContainer |

文字原則上置於 canvas / card。wash 僅配 ink、quiet 或 action，主要按鈕僅用 action + onAction。淺色和深色要分別量測，不能用半透明淡化必要文字。以 [WCAG 2.2 文字對比](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) 4.5:1 為最低設計值；實機透明、焦點、增加對比、反相與大字另驗。字體與色盤對應 [Compose Material 3](https://developer.android.com/codelabs/jetpack-compose-theming)，不可直接使用未測過的桌布色取代語意。

## 尺度與構圖

- 字階：頁面採原生 inline title；重點決議 title3 / titleLarge，正文 body / bodyLarge，作者 subheadline.semibold / titleSmall，時間 caption / labelMedium。iOS 使用系統字型與 Dynamic Type，Android 用 sp，不捆綁字體。
- 設定 → 閱讀 → 文字大小：預設跟隨系統；「加大」透過 [SwiftUI 字級範圍](https://developer.apple.com/documentation/swiftui/view/dynamictypesize%28_%3A%29-26aj0) 只將下限提高到 `xLarge`，不封頂、不疊加。涵蓋主畫面、議室、設定、範例與預覽；分享擴充及系統控制項沿用系統行為。只在 App 偏好保存布林值，不加入案件或匯出資料。
- 4 / 8 / 12 / 16 / 20 / 24 / 32 pt（Android dp）。左右 16、卡片內 14–16、段落間 16–20；主要卡片連續圓角 20、引文 12、膠囊限小狀態。圖形約 16–22pt，操作區 iOS 至少 44pt、Android 48dp。無障礙字級允許分行與上下重排，勿縮字塞進一排。
- 軟質夥伴以左上漫射亮面、右下環境回光、獨立接地影和黑豆眼呈現立體感。六款輪廓（卵石、水滴、軟枕、萌芽球、雙波豆、軟菱晶）× 六釉色 × 四眼神。依舊 mark 0…5 映射預設外觀；有 AvatarSpec 就以它為準。等待中才緩慢浮動，開啟減少動態效果就不建立動畫。頭像群組、席位選擇、@ 補全、回覆、核對與稽核共用同一套 Face；當時的回覆使用當時快照；若該照片已從議室移除，回退至快照的軟質造型。另列來源、席位名稱與角色視角，不以供應商商標代替人像，也不把模型觀點升格成決定。
- 內容採實底，視窗邊緣、工具列、表單與檢查器交由系統。深淺色共用字階和閱讀寬度；保留原生安全區給鍵盤，降低動態時不加捲動動畫。拍板與反對有文字、有原句可追，歷史則降低明度，標清「已取代」。

## 議室、席位與裁決

- [原生檢視](MORNING_REVIEW.md)：寬版 NavigationSplitView 讓側欄與工作區分工，主欄內容上限 760 pt。工具列只留席位群組與記憶入口；原生 inspector 可開合，緊湊寬度以系統面板顯示。決策總覽與收件匣是平行入口，設定不是第四個頁籤。
- 新議室是單欄 grouped Form，依序確認議室與主題、入席角色、討論節奏。角色可改名、選引擎和肖像；複用席位不搬全文。主持人只能提議。對話用「回應」標示本人明選的轉述原句，另用「帶入」標示共同記憶；不可暗示回答內容已經證實。
- 輸入框左下只留一顆模式選單。輸入開頭 @ 才出候選，選完收起。點席位過濾和點名派送是兩個不同動作。跳原句時清除過濾，透過事件 ID 定位；回覆旁「帶入」是實際核准過的上下文，不宣稱模型引用或支持。
- 演變按直接取代關係繪製：多個父項必須同層並列，與明確的先後鏈區分。從未解理由另立決定只建草稿，不擴大曝光、不自動結案。核對卡、引文與核准只揭示請求證據，不顯示模型私有思考。

## 顯示資料，非第二套裁決引擎

兩端共用 Rust view → timeline，依 project / room / topic 歸組。輸出 id、author、source、kind、body、at（毫秒）、visibility、status、refs、supersedes、parent、path。current / conflict / history / dissent / foreign 狀態由 core 給出；answer → parent 提問 → refs 指回被挑戰句。foreign 不升格為本機決定。沒有「已處理」欄位前，dissent 採保守保留，不臆測異議已解。引用被刪時只顯示缺失。帳號、顏色、系統控制項與安全區不送 Rust。

空議室可寫第一項決定，已有草稿就繼續原類別。三句範例是獨立記憶體內的本機試看，不寫入議室或代填草稿。未連接模型可改看本機原句，不顯示假回答。空收件匣說明分享或貼上；零搜尋結果可清除。載入、送出、逾時、缺原句、憑證失效、結果不明分開；逾時可以等或縮成一句，結果不明不得無提示重送。受限操作需指出原因，清庫明示範圍、可取消並二次確認。VoiceOver 朗讀內容、狀態、操作目的，不能只報圖形名稱。這是規格，不代表已做系統輔助技術驗證。
