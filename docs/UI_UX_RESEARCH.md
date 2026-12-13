# 一秒先讀到決定，再追問反對的理由

2026-12-14（台灣）。這是以公開的一手操作說明、設計規範和產品更新做的桌面研究。未登入各家產品、未做使用者計時實驗。「一秒」是待測假設。下面右欄是 Parley 自己的取捨，沒有沿用外部程式、圖示或畫面。

## 要讓眼睛先去哪裡？

| 先解的問題 | 讀到的產品模式 | 放進 Parley 的方式與刻意不做的事 |
|---|---|---|
| 回到哪一間？ | [備忘錄](https://support.apple.com/en-asia/guide/iphone/ipha61270292/ios)以資料夾整理筆記；[搜尋說明](https://support.apple.com/en-ie/118442)把內容檢索融入清單。 | 專案是分組而非第三層頁面。房間名稱、決定摘要、異議數與最近時間同列，搜尋不改寫上下文。最近房間是捷徑，不在啟動時打開私密正文。 |
| 先處理什麼？ | [提醒事項的智慧型列表](https://support.apple.com/en-lamr/guide/iphone/iphe882772ed/27/ios/27)與[行事曆多種檢視](https://support.apple.com/guide/iphone/change-how-you-view-events-iphfd1054569/ios)都從同一資料顯示不同切面。 | 決策分頁讀同一事件表。衝突、現行、未解分組，不存第二套摘要；點一筆就回到原房間的該句。舊決定沒有「刪掉才能換新」的誤導。 |
| 誰在回哪一句？ | [訊息的指定回覆](https://support.apple.com/en-us/104974)、[Telegram 的局部引用與回跳](https://telegram.org/blog/reply-revolution)、[Slack 討論串](https://slack.com/help/articles/115000769927-Use-threads-to-organize-discussions)分別強調對象、原文位置和上下文。 | 直接顯示「反駁同伴 B」或「回應 OpenAI」和一行節錄；按下後清除篩選並捲至事件，短暫高亮。不再推入第四層討論串。原句不存在時不湊字、不猜立場。 |
| 去哪裡新增？ | [Linear 行動版](https://linear.app/changelog/2025-10-16-mobile-app-redesign)把核心工作放在底部；[介面更新](https://linear.app/now/behind-the-latest-design-refresh)主張弱化外框；[Things 手勢](https://culturedcode.com/things/support/articles/2803582/)讓新增動作留在當下脈絡。 | 導覽只保留三個分頁。新增房間從清單進，收錄一句從房內進。選取狀態不能只靠顏色；保留文字選單，不要求會特定手勢。 |
| 深色如何有層次？ | [Craft 更新](https://www.craft.do/blog/craft-update-3-6-5)重做深色背景和分頁；[Apple 材質](https://developer.apple.com/design/human-interface-guidelines/materials)區分導覽與內容層。 | 深色紙面和卡片用實色分層，決定專用色帶。材質只出現在浮動操作面，降低透明度時切成實底。不要每一則訊息都加厚陰影。 |
| 如何少放按鈕仍找得到動作？ | [Raycast Action Panel](https://manual.raycast.com/action-panel)把次要動作綁定選取物；[Notion 手機導覽](https://www.notion.com/help/workspaces-on-mobile)保留固定入口；[Superhuman Split Inbox](https://help.superhuman.com/hc/en-us/articles/46005619081101-Default-Split-Inbox)把待處理項目隔開。 | 每則最多兩個直接動作，其餘收進同名選單與長按。分享暫存獨立在收件匣，徽章只數尚待核對的件數。捨棄要有非手勢入口。 |
| 換模型等於授權分享？ | [ChatGPT iOS 訊息動作](https://help.openai.com/en/articles/6825453-chatgpt-release-notes)區分選字與快捷操作；[Claude 搜尋與引用](https://support.claude.com/en/articles/10684626-enable-and-use-web-search)和 [Perplexity 產品說明](https://www.perplexity.ai/hub)都強調回查來源。 | 模型名稱是目的地，不是信任標誌。只引用本機能回溯的事件，不代抓網頁。挑戰會先顯示題目、原句、反對者、網域、試算及效期。「只送這句」也先重算再確認。 |

## 一次完整驗收情境

1. 看房間列：「發版時程｜改成週一上線｜1 則異議」。不必先懂原本的資料結構。
2. 進房後最上面讀「改成週一上線」，再往下是「取代：週五上線」「同伴 B：週五太趕，驗收剩半天。」保留針對舊句的反對意見，不把它誤寫為反對週一。
3. 在同一視窗看見兩個具名觀點。OpenAI 提出小流量試跑，Anthropic 回應覆蓋率不足。點引文驗明兩者是否針對同一個主張；來源和立場是不同欄位。
4. 若兩筆決定同時有效，摘要先寫「尚待裁決」而非用時間挑贏家。只允許同一分享範圍的決定互相取代。
5. 換人挑戰前，先說出「哪個服務會收到什麼」。若使用者以為按下挑戰即送出，按鈕和面板就要重寫。

## 實作邊界

依 [Apple 字體](https://developer.apple.com/design/human-interface-guidelines/typography)、[按鈕](https://developer.apple.com/design/human-interface-guidelines/buttons)、[無障礙](https://developer.apple.com/design/human-interface-guidelines/accessibility)採系統字級、可縮放版面和足夠觸控區。輕量觸覺只輔助成功或定位，不作唯一回饋。iOS 17 是現有最低版本，不用較新系統專屬效果擋住舊裝置。以 [ImageRenderer](https://developer.apple.com/documentation/swiftui/imagerenderer) 驗收時，SwiftUI 的內容排版與鍵盤、原生選單、系統導覽必須分開記錄，不能把前者當成後者的測試證據。
