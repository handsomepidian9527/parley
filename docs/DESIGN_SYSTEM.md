# Parley 設計規格 · Counterpoint

一份決定可以更新，反對的理由仍保留。把藍綠分給「決定」，褐紅分給「待處理」，把目光留給原句。色彩旁必有文字或形狀；模型名稱和立場分開呈現。

## 語意色票（sRGB）

| Token | Light | Dark | SwiftUI / Material 3 用途 |
|---|---|---|---|
| canvas | F4F6FA | 10151E | 根背景 / background |
| card | FFFFFF | 1B2330 | 內容 / surfaceContainer |
| ink | 162237 | F3F6FF | 原句 / onSurface |
| quiet | 515F73 | B7C4DA | 作者與時間 / onSurfaceVariant |
| action | 184DB8 | A7C5FF | 操作與 OpenAI / primary |
| onAction | FFFFFF | 102450 | 主要按鈕標籤 / onPrimary |
| verdict | 006755 | 77ECD0 | 現行決定 / tertiary |
| concern | A33614 | FFB797 | 有異議、尚待裁決 / error |
| partner | 6643A8 | D5B9FF | 同伴 / secondary |
| rival | 93401F | FFC1A3 | Anthropic；仍標明來源，不暗示反對 |
| wash | E3EEFF | 233656 | 本人氣泡、定位光暈 / primaryContainer |

文字原則上置於 canvas / card。wash 僅配 ink、quiet 或 action，主要按鈕僅用 action + onAction。淺色和深色要分別量測，不能用半透明淡化必要文字。以 [WCAG 2.2 文字對比](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) 4.5:1 為最低設計值；實機透明、焦點、增加對比、反相與大字另驗。字體與色盤對應 [Compose Material 3](https://developer.android.com/codelabs/jetpack-compose-theming)，不可直接使用未測過的桌布色取代語意。

## 尺度與構圖

- 字階：頁面採原生 inline title；重點決議 title3 / titleLarge，正文 body / bodyLarge，作者 subheadline.semibold / titleSmall，時間 caption / labelMedium。iOS 使用系統字型與 Dynamic Type，Android 用 sp，不捆綁字體。
- 設定 → 閱讀 → 文字大小：預設跟隨系統；「加大」透過 [SwiftUI 字級範圍](https://developer.apple.com/documentation/swiftui/view/dynamictypesize%28_%3A%29-26aj0) 只將下限提高到 `xLarge`，不封頂、不疊加。涵蓋主畫面、房內、設定、範例與預覽；分享擴充及系統控制項沿用系統行為。只在 App 偏好保存布林值，不加入案件或匯出資料。
- 4 / 8 / 12 / 16 / 20 / 24 / 32 pt（Android dp）。左右 16、卡片內 14–16、段落間 16–20；主要卡片連續圓角 20、引文 12、膠囊限小狀態。圖形約 16–22pt，操作區 iOS 至少 44pt、Android 48dp。無障礙字級允許分行與上下重排，勿縮字塞進一排。
- 角色：本人靠右，拍板升為全寬決議；OpenAI 藍、Anthropic 陶紅、同伴紫、外來紀錄中性，搭配不同符號與全名。不是拿供應商商標當頭像。歷史用明文「已取代」；異議必帶對象，立場不可由顏色推斷。
- 內容用實底，輸入層用 regularMaterial，降低透明度時實底；留原生安全區給鍵盤與分頁，降低動態時不強制捲動動畫。只有明確操作才觸發回饋。

## 1＋3 動線

1 個房間畫布，3 個平行入口。房間頁（專案分組→房內），決策與異議（待裁決→現行→異議→點選回房定位），收件匣（未核對→選房→確認）。設定與檔案是工具列，預覽是可取消面板，不是第 4、5 個分頁。記住最近房間，不能讓未送出的草稿跟去另一間。原生 NavigationStack / NavHost 綁定 (project,room)，事件以 id 為鍵，搜尋不可用陣列順序定位。

    摘要｜現行決定／尚待裁決       展開
         決議原句
         ↳ 取代哪句、哪位對哪句有異議
    ──────────────────────────
    作者＋來源          狀態       次選單
    ▏反駁／回應 具名對象  ↗
    ▏原句節錄
    本文
    更新、提異議   或   換模型挑戰（先預覽）
    ──────────────────────────
    [引用 / 更新對象 ×]  有目標時才顯示
    ＋  貼上    多行輸入        收錄  預覽

## 顯示資料，非第二套裁決引擎

兩端共用 Rust view → timeline，依 project / room / topic 歸組。輸出 id、author、source、kind、body、at（毫秒）、visibility、status、refs、supersedes、parent、path。current / conflict / history / dissent / foreign 狀態由 core 給出；answer → parent 提問 → refs 指回被挑戰句。foreign 不升格為本機決定。沒有「已處理」欄位前，dissent 採保守保留，不臆測異議已解。引用被刪時只顯示缺失。帳號、顏色、系統控制項與安全區不送 Rust。

空房間可寫第一項決定，已有草稿就繼續原類別。三句範例是獨立記憶體內的本機試看，不寫入房間或代填草稿。未連接模型可改看本機原句，不顯示假回答。空收件匣說明分享或貼上；零搜尋結果可清除。載入、送出、逾時、缺原句、憑證失效、結果不明分開；逾時可以等或縮成一句，結果不明不得無提示重送。受限操作需指出原因，清庫明示範圍、可取消並二次確認。VoiceOver 朗讀內容、狀態、操作目的，不能只報圖形名稱。這是規格，不代表已做系統輔助技術驗證。
