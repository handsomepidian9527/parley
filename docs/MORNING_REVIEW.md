# Parley｜把自選的 Gemini 回覆留在這間議室

1. 在共用議室打開輸入區左下的模式選單（通常顯示「記錄觀點」），選「Gemini App／網頁（手動）」。先用範例「如果三人卡在同一步，暫停下一批。」試一次。不要建立分享連結。
2. 看清楚專案、議室與完整原文。按「返回修改」或關閉，不會加入。按「確認加入本機」才儲存。限單行 1–120 字、512 UTF-8 位元組；前後不加空白，不接受網址、點名、指令格式或 Dot 交接 JSON。
3. 再從同一選單查看或逐筆刪除。本機回覆串與席位、Dot 專線分開；不會成為共享紀錄、席位筆記、提問、交接摘要或匯出。系統備份仍可能另有副本。來源未驗證，無法從 Parley 登入、詢問 Gemini、讀額度或切換帳號；AGY 正式派送仍停用。

| 合成內容 | Mac | iPhone |
|---|---|---|
| 僅一段自選文字 | [淺](previews/native/mac-gemini-input-light.png)／[深](previews/native/mac-gemini-input-dark.png) | [淺](previews/native/phone-gemini-input-light.png)／[深](previews/native/phone-gemini-input-dark.png) |
| 核對本機目的與原文 | [淺](previews/native/mac-gemini-confirm-light.png)／[深](previews/native/mac-gemini-confirm-dark.png) | [淺](previews/native/phone-gemini-confirm-light.png)／[深](previews/native/phone-gemini-confirm-dark.png) |
| 重開後的兩筆回覆 | [淺](previews/native/mac-gemini-history-light.png)／[深](previews/native/mac-gemini-history-dark.png) | [淺](previews/native/phone-gemini-history-light.png)／[深](previews/native/phone-gemini-history-dark.png) |
| 擋下分享連結 | [淺](previews/native/mac-gemini-rejected-light.png)／[深](previews/native/mac-gemini-rejected-dark.png) | [淺](previews/native/phone-gemini-rejected-light.png)／[深](previews/native/phone-gemini-rejected-dark.png) |
| 對照：同室的 Dot 專線仍獨立 | [淺](previews/native/mac-gemini-dot-light.png)／[深](previews/native/mac-gemini-dot-dark.png) | [淺](previews/native/phone-gemini-dot-light.png)／[深](previews/native/phone-gemini-dot-dark.png) |

執行 `bash tools/render_previews/render.sh --gemini`。以上為共用 SwiftUI 視圖的靜態圖，輸入框以同一文字靜態呈現，非模擬器或實機截圖。沒有操作系統選單、鍵盤、剪貼簿、Google 帳號或線上模型。[本人短驗收](USER_SMOKE_TEST.md)

## 盲讀時用標題找回同一個回答

1. 離線點名兩席模擬，核對、確認，再從最後一答開「隱去署名盲讀」。先用 VoiceOver 的標題導覽找「回答 A」「回答 B」。只有回答標題隱去作者，原文仍可能自述身分。
2. 按「揭曉兩位作者」。App 會請求把 VoiceOver 焦點移到「署名已揭曉」；再跳到 A、B 標題，應能連著聽到席名和通道。核對回答順序未變。來源已被刪除則應提示無法對讀。
3. 回議室，最後一答下方的比例有完整朗讀標籤。例：「本批共 3 份回覆，已收到 2 份，其餘結果不明」。2/3 是合成缺回條情境，不是請求失敗或計費結論。

| 大字範例 | Mac | iPhone |
|---|---|---|
| 雙席全數回覆 | [淺](previews/native/mac-blind-batch-larger-light.png)／[深](previews/native/mac-blind-batch-larger-dark.png) | [淺](previews/native/phone-blind-batch-larger-light.png)／[深](previews/native/phone-blind-batch-larger-dark.png) |
| 揭曉前：僅 A、B | [淺](previews/native/mac-blind-duo-larger-light.png)／[深](previews/native/mac-blind-duo-larger-dark.png) | [淺](previews/native/phone-blind-duo-larger-light.png)／[深](previews/native/phone-blind-duo-larger-dark.png) |
| 揭曉後：標題含席名和通道 | [淺](previews/native/mac-blind-authors-larger-light.png)／[深](previews/native/mac-blind-authors-larger-dark.png) | [淺](previews/native/phone-blind-authors-larger-light.png)／[深](previews/native/phone-blind-authors-larger-dark.png) |
| 來源失效，不揭曉 | [淺](previews/native/mac-blind-missing-larger-light.png)／[深](previews/native/mac-blind-missing-larger-dark.png) | [淺](previews/native/phone-blind-missing-larger-light.png)／[深](previews/native/phone-blind-missing-larger-dark.png) |
| 舊助手：核實同題 | [淺](previews/native/mac-blind-read-larger-light.png)／[深](previews/native/mac-blind-read-larger-dark.png) | [淺](previews/native/phone-blind-read-larger-light.png)／[深](previews/native/phone-blind-read-larger-dark.png) |
| 舊助手：長標題換行 | [淺](previews/native/mac-blind-reveal-larger-light.png)／[深](previews/native/mac-blind-reveal-larger-dark.png) | [淺](previews/native/phone-blind-reveal-larger-light.png)／[深](previews/native/phone-blind-reveal-larger-dark.png) |
| 三席都有回條 | [淺](previews/native/mac-received-larger-light.png)／[深](previews/native/mac-received-larger-dark.png) | [淺](previews/native/phone-received-larger-light.png)／[深](previews/native/phone-received-larger-dark.png) |
| 合成缺一份回條 | [淺](previews/native/mac-partial-larger-light.png)／[深](previews/native/mac-partial-larger-dark.png) | [淺](previews/native/phone-partial-larger-light.png)／[深](previews/native/phone-partial-larger-dark.png) |

**證據範圍**：用 `bash tools/render_previews/render.sh --batch-pair --reading`，接著 `.build/parley-render --blind --reading` 與 `.build/parley-render --received --reading` 產生 32 張共用 SwiftUI 靜態圖。正文以 19pt 近似較大字，不是實機 Dynamic Type。普通與放大兩種尺寸均量測 320／393／580pt 寬度下的入口標籤高 44、關閉標籤 44×44、揭曉按鈕高 48pt。長時間軸從末端展示，較早的訊息可能只露出部分。無頭繪圖不掛 VoiceOver 焦點，正式 iOS、Mac 目標才掛上。焦點、朗讀、操作範圍、鍵盤與最大字級待本人實機測試。

## 前一版｜先讀兩個觀點，再看是誰說的

1. 想離線試試，可從初始空議室按「用兩席模擬試一次」，或在新議室點名兩席模擬。先核對，確認後等兩席都回覆。第二則回答下方按「隱去署名盲讀」。
2. 本次開啟時隨機排列 A、B，按「揭曉兩位作者」原位顯示席名和通道。**僅遮署名**：原議室本來就顯示作者，回答文字也可能自述身分。不評分、不拍板、不新增請求或寫入。
3. 只看本次 App 開啟期間，確實同題同批、恰好兩席、同為模擬或同為非模擬、帶入相同且仍可讀的共享引文（也可以都沒有）的兩份回條。專線、私筆、轉述、Git、篩選中、席位改綁、少一答或原句變更都不提供新入口。重開不重建；舊助手的配對規則獨立保留。

| 情境 | Mac | iPhone |
|---|---|---|
| 同批兩席都回覆 | [淺](previews/native/mac-blind-batch-light.png)／[深](previews/native/mac-blind-batch-dark.png) | [淺](previews/native/phone-blind-batch-light.png)／[深](previews/native/phone-blind-batch-dark.png) |
| 隱去席名 | [淺](previews/native/mac-blind-duo-light.png)／[深](previews/native/mac-blind-duo-dark.png) | [淺](previews/native/phone-blind-duo-light.png)／[深](previews/native/phone-blind-duo-dark.png) |
| 同序揭曉作者 | [淺](previews/native/mac-blind-authors-light.png)／[深](previews/native/mac-blind-authors-dark.png) | [淺](previews/native/phone-blind-authors-light.png)／[深](previews/native/phone-blind-authors-dark.png) |
| 原句移除後停止對讀 | [淺](previews/native/mac-blind-missing-light.png)／[深](previews/native/mac-blind-missing-dark.png) | [淺](previews/native/phone-blind-missing-light.png)／[深](previews/native/phone-blind-missing-dark.png) |

`bash tools/render_previews/render.sh --batch-pair` 以隔離的本機模擬流程產生 SwiftUI 靜態圖，最後一組透過合成測試移除原句。模擬只回覆固定角色說明；未操作實機、系統彈窗、VoiceOver 或真實模型。

## 決定改了，哪些回覆值得重看？

「週五一次開放」後來改成「改週一分批上線」。回去看先前那則回覆，按「當時帶入 · 已取代」查看週五原句，或按「現行拍板」查看週一新句。從席位名單只看一位的發言，也能找到這兩個入口。

1. 在新的共用議室放一席本機模擬，先記一條可分享的決定。點名該席，核對時確認有帶入這句，確認後看回覆下方的「帶入時 · 現行決定」。
2. 從原決定的更多動作選「更新決定」，寫新內容並收錄。回覆本身不變；上下兩行分別指向當時帶入的舊決定、直接取代它的現行拍板。「記憶與裁決」可核對同一關係。
3. 這表示核對時附上了舊句，**不代表模型採信它或回答已失效**。不自動追問或轉送。只核對同一議室可分享的本人決定；沒有當時回條、提問或原句，或遇到待裁決、多項合併、間接取代，均不推測。專線、帶私有筆記、Git 摘錄和跨席轉述不做新舊對照。

| 情境 | Mac | iPhone |
|---|---|---|
| 週五仍是現行拍板 | [淺](previews/native/mac-decision-before-light.png)／[深](previews/native/mac-decision-before-dark.png) | [淺](previews/native/phone-decision-before-light.png)／[深](previews/native/phone-decision-before-dark.png) |
| 同一則回覆，拍板已改成週一 | [淺](previews/native/mac-decision-after-light.png)／[深](previews/native/mac-decision-after-dark.png) | [淺](previews/native/phone-decision-after-light.png)／[深](previews/native/phone-decision-after-dark.png) |
| 只看該席發言 | [淺](previews/native/mac-decision-seat-light.png)／[深](previews/native/mac-decision-seat-dark.png) | [淺](previews/native/phone-decision-seat-light.png)／[深](previews/native/phone-decision-seat-dark.png) |
| 檢查同一組決策演變 | [淺](previews/native/mac-decision-memory-light.png)／[深](previews/native/mac-decision-memory-dark.png) | [淺](previews/native/phone-decision-memory-light.png)／[深](previews/native/phone-decision-memory-dark.png) |

`bash tools/render_previews/render.sh --decision-check` 以隔離假資料執行本機模擬與 SwiftUI 靜態渲染。實際測過兩句的定位識別碼、改動前後存檔與重開；沒有操作系統捲動、鍵盤、VoiceOver 或真實服務。

## 先試兩席，不用連接帳號

1. 在「我的筆記 → 想法」的初始空議室，按「用兩席模擬試一次」。標頭列出全部三席，這次只點名代碼審查員和前端設計師。這一步只填入可改的範例題，不建新房。
2. 可以加上「週一」，按 ↑ 核對兩席。先按「取消」看看：草稿還在，沒有回覆。再按 ↑，確認兩席都是本機模擬、金額為零，才按「確認派送給 2 席」。
3. 看到兩則附有「模擬」標示的固定角色說明及 2/2 即完成。這不是對問題作推理的真 AI。確認後，提問與回覆會留在這間議室。想完全不留紀錄，另選「試看三句範例」。
4. 這項捷徑只出現在未配置的預設空議室，已有問題、點名、私有筆記或設定過席位等情況不套用。其他房間仍可自行點名模擬席。決定要連真模型時，再到「設定 → 連接模型」區分 API 閘道與 Mac 本機工具。**測試閘道仍會傳送內容到閘道**，跟本機模擬不同。

| 情境 | Mac | iPhone |
|---|---|---|
| 預設空白議室 | [淺](previews/native/mac-try-start-light.png)／[深](previews/native/mac-try-start-dark.png) | [淺](previews/native/phone-try-start-light.png)／[深](previews/native/phone-try-start-dark.png) |
| 可編輯範例 | [淺](previews/native/mac-try-draft-light.png)／[深](previews/native/mac-try-draft-dark.png) | [淺](previews/native/phone-try-draft-light.png)／[深](previews/native/phone-try-draft-dark.png) |
| 加上「週一」，再核對 | [淺](previews/native/mac-try-review-light.png)／[深](previews/native/mac-try-review-dark.png) | [淺](previews/native/phone-try-review-light.png)／[深](previews/native/phone-try-review-dark.png) |
| 兩份本機模擬回覆 | [淺](previews/native/mac-try-result-light.png)／[深](previews/native/mac-try-result-dark.png) | [淺](previews/native/phone-try-result-light.png)／[深](previews/native/phone-try-result-dark.png) |
| 設定中辨識連接方式 | [淺](previews/native/mac-model-options-light.png)／[深](previews/native/mac-model-options-dark.png) | [淺](previews/native/phone-model-options-light.png)／[深](previews/native/phone-model-options-dark.png) |

以 `bash tools/render_previews/render.sh --first-try` 執行本機假資料流程及 SwiftUI 渲染。這些是共用畫面靜態預覽，不是裝置或模擬器操作截圖；設定圖顯示入口，不代表已配對或登入。未驗證真鍵盤、VoiceOver、真實模型與付費行為。

## 看清送往哪裡、收回幾份

輸入旁先標出預計使用的通道。純模擬只在本機；API 閘道或 CLI 可能外送、計費。這一行依所選席位判斷，不查帳號，也不代表已連接。實際對象、服務模式與內容仍須在送出前逐路核對。停用工具不會改送其他通道。

| 情境 | Mac | iPhone |
|---|---|---|
| 三席皆有回覆 | [淺](previews/native/mac-received-light.png)／[深](previews/native/mac-received-dark.png) | [淺](previews/native/phone-received-light.png)／[深](previews/native/phone-received-dark.png) |
| 同一批只留兩份回條（合成情境） | [淺](previews/native/mac-partial-light.png)／[深](previews/native/mac-partial-dark.png) | [淺](previews/native/phone-partial-light.png)／[深](previews/native/phone-partial-dark.png) |
| 兩席本機模擬 | [淺](previews/native/mac-channel-local-light.png)／[深](previews/native/mac-channel-local-dark.png) | [淺](previews/native/phone-channel-local-light.png)／[深](previews/native/phone-channel-local-dark.png) |
| API 閘道＋模擬 | [淺](previews/native/mac-channel-mixed-light.png)／[深](previews/native/mac-channel-mixed-dark.png) | [淺](previews/native/phone-channel-mixed-light.png)／[深](previews/native/phone-channel-mixed-dark.png) |
| 1:1 專線的閘道提示 | [淺](previews/native/mac-channel-direct-light.png)／[深](previews/native/mac-channel-direct-dark.png) | [淺](previews/native/phone-channel-direct-light.png)／[深](previews/native/phone-channel-direct-dark.png) |

同一批公開脈絡的多席提問結束後，看最後一份回覆下方。**「已收到 2/3」代表核准三席，本機存到兩份可核對的回覆**。其餘結果不明，不能當成失敗或未計費，請先查帳務，別直接重送。
- 只用當次核准的席位和請求識別核對，不用席名、現有總席數或歷史文字猜測。重複、晚到和其他批次不增加數字。同一回合有私有筆記、專線或 Git 摘錄就不列。沒有任何可核對回條、刪除相關紀錄或重開 App 後也不顯示。
- `bash tools/render_previews/render.sh --received`：共用 SwiftUI 靜態內容與合成情境。三席是原有本機模擬；2/3 由同一組資料在記憶體中去掉一份回覆和回條示範，不是實際斷線。三張通道情境只填入草稿，未送出。未操作裝置、登入或呼叫模型。

## 同題盲讀

在舊版助手問答的「同題最近另一答」旁按 **隱去署名盲讀**，只看同一題的兩則原文。每次開啟隨機排成 A、B；按「揭曉兩位作者」才顯示署名，順序不變。盲讀只隱藏這個面板的作者標記，不改寫原文；答案本身或先前議室畫面仍可能透露作者。

| 操作 | Mac | iPhone |
|---|---|---|
| 同題最近另一答 | [淺](previews/native/mac-compare-light.png)／[深](previews/native/mac-compare-dark.png) | [淺](previews/native/phone-compare-light.png)／[深](previews/native/phone-compare-dark.png) |
| 只看 A、B 原文 | [淺](previews/native/mac-blind-read-light.png)／[深](previews/native/mac-blind-read-dark.png) | [淺](previews/native/phone-blind-read-light.png)／[深](previews/native/phone-blind-read-dark.png) |
| 揭曉署名 | [淺](previews/native/mac-blind-reveal-light.png)／[深](previews/native/mac-blind-reveal-dark.png) | [淺](previews/native/phone-blind-reveal-light.png)／[深](previews/native/phone-blind-reveal-dark.png) |

- 這組歷史範例是舊助手配對：同議室、相同問題、相同引文且原句仍在，角色或供應者不同。若沒有這類舊資料，就不會出現「同題最近另一答」；新版點名兩席請看本頁開頭。
- 只在本機重新查核這兩個回答；缺少任一回答、問題、引文或配對變動就停止，不替換成其他人。關閉後不留順序、偏好或投票；不派送、不寫入拍板，也不加入複製或匯出。
- `bash tools/render_previews/render.sh --blind` 用兩則合成的舊格式回答，示範相同的 A/B 排列從盲讀到揭曉。圖中供應者是測試標籤，未連線。

## 手動加入 Dot 交接

**議室 → 1:1 專線 → Dot 交接**。直接貼入一句話即可。「進階：JSON 範例」可展開查看下面的 v1 格式。先按「預覽交接」，核對議室、席位和將保存的完整正文，再按「確認加入本機」。返回修改、關閉、換席或過五分鐘都要重新預覽。[本人短驗收](USER_SMOKE_TEST.md)

```json
{"v":1,"kind":"handoff","note":"試走時，分開記錄轉彎次數與多走的距離。"}
```

- 這是**未驗證的手動來源**。沒有連接個人 Dot，也不會替你執行指令、讀取對話或自動派送。用系統操作貼上，不主動讀剪貼簿。別貼入密碼、個資或敏感資料。
- 輸入上限 2,048 UTF-8 bytes；去頭尾空白後的正文限單行 1–120 字、512 bytes。JSON 只接受範例中的三個欄位，不接受目標席位等額外欄位。點名、網址及部分控制或指令格式會被拒絕；格式檢查不等於完整內容審查。
- 確認只保存**本席獨立本機交接**，不進兩則草稿、私有筆記核對紀錄、模型請求、共享記憶、複製摘要或匯出。同一專線仍存在的相同正文不再新增。回到同一入口查看；按「刪除交接」後需再次確認。移出席位時隨舊專線封存，不交給同名新席；清除封存專線會連同其中的交接一起清除。

| 操作 | Mac | iPhone |
|---|---|---|
| 1:1 入口 | [淺](previews/native/mac-dot-line-light.png)／[深](previews/native/mac-dot-line-dark.png) | [淺](previews/native/phone-dot-line-light.png)／[深](previews/native/phone-dot-line-dark.png) |
| 手動貼入 | [淺](previews/native/mac-dot-input-light.png)／[深](previews/native/mac-dot-input-dark.png) | [淺](previews/native/phone-dot-input-light.png)／[深](previews/native/phone-dot-input-dark.png) |
| 核對目的地與短文 | [淺](previews/native/mac-dot-preview-light.png)／[深](previews/native/mac-dot-preview-dark.png) | [淺](previews/native/phone-dot-preview-light.png)／[深](previews/native/phone-dot-preview-dark.png) |
| 本機查看／刪除 | [淺](previews/native/mac-dot-saved-light.png)／[深](previews/native/mac-dot-saved-dark.png) | [淺](previews/native/phone-dot-saved-light.png)／[深](previews/native/phone-dot-saved-dark.png) |

`bash tools/render_previews/render.sh --dot-handoff` 使用本機合成議室與共用 SwiftUI 畫面。此為靜態渲染，輸入框與系統外框為示意；不代表已在真機操作、測試鍵盤、VoiceOver 或連接 Dot。

## 從一則筆記回看當次核對

開啟 **1:1 專線 → 口袋**，找到「曾附於 N 次核對」。展開後，從新到舊列出核對時間、專線或共用議室、當時引擎及批次短碼。按其中一筆，只讀當時的提問與本席回覆；不會重送。次數指本人確認附上，不代表模型已收件或採納。

| 操作 | Mac | iPhone |
|---|---|---|
| 專線筆記 | [淺](previews/native/mac-backlinks-light.png)／[深](previews/native/mac-backlinks-dark.png) | [淺](previews/native/phone-backlinks-light.png)／[深](previews/native/phone-backlinks-dark.png) |
| 展開兩次核對 | [淺](previews/native/mac-history-light.png)／[深](previews/native/mac-history-dark.png) | [淺](previews/native/phone-history-light.png)／[深](previews/native/phone-history-dark.png) |
| 回看其中一批 | [淺](previews/native/mac-readback-light.png)／[深](previews/native/mac-readback-dark.png) | [淺](previews/native/phone-readback-light.png)／[深](previews/native/phone-readback-dark.png) |

`bash tools/render_previews/render.sh --reflect` 使用兩次本機模擬核准及共用 SwiftUI 內容，展開箭頭、表單與系統外框是靜態對照。只計有逐筆證據且提問仍在的核對，不回推舊資料。取消、只看預覽、折疊、取消勾選或重放都不新增。刪筆記或提問會移除對應連結；只有回覆已刪除時仍可看提問。

## R2 兩個分身，核對同一份變更

**無帳號試跑**：專案根目錄 `bash scripts/check_mac.sh` 建置未簽署 Mac App，從封裝內取出 helper 走 App 的 Desk → Rust 核准 → 假 Claude A/B，並驗證同一個 helper 拒絕 AGY；另以不打包的測試 helper 驗證 A/B 與假 AGY 三路並行。它只使用一次性的合成 Git 專案，不開 App 視窗。輸出 R2 PASS 表示各路同時在等彼此、都有同一摘錄和拍板、每路只拿到本席筆記。**不是實際登入、額度、上傳或真人使用介面測試。**

| 步驟 | Mac 1280×800 | iPhone 393×852 |
|---|---|---|
| 設定中的連線入口 | [淺](previews/native/mac-connections-light.png) / [深](previews/native/mac-connections-dark.png) | [淺](previews/native/phone-connections-light.png) / [深](previews/native/phone-connections-dark.png) |
| 選席前的 AGY 限制 | [淺](previews/native/mac-tools-mention-light.png) / [深](previews/native/mac-tools-mention-dark.png) | 不提供這條 Mac 路徑 |
| 路徑核對與停用提示 | [淺](previews/native/mac-tools-light.png) / [深](previews/native/mac-tools-dark.png) | 不提供這條 Mac 路徑 |
| 分身共用目錄被拒 | [淺](previews/native/mac-blocked-light.png) / [深](previews/native/mac-blocked-dark.png) | 不提供這條 Mac 路徑 |
| 僅一個已追蹤原始檔的安全摘錄 | [淺](previews/native/mac-changes-light.png) / [深](previews/native/mac-changes-dark.png) | 不提供這條 Mac 路徑 |
| 附加本輪，可撤下 | [淺](previews/native/mac-attached-light.png) / [深](previews/native/mac-attached-dark.png) | 不提供這條 Mac 路徑 |
| 共用摘錄、逐席私有材料與另計提示 | [淺](previews/native/mac-code-review-light.png) / [深](previews/native/mac-code-review-dark.png) | 不提供這條 Mac 路徑 |
| 雙路假程式實際回傳 | [淺](previews/native/mac-code-results-light.png) / [深](previews/native/mac-code-results-dark.png) | 不提供這條 Mac 路徑 |
| 雙路模擬閘道核對 | [淺](previews/native/mac-gateway-light.png) / [深](previews/native/mac-gateway-dark.png) | [淺](previews/native/phone-gateway-light.png) / [深](previews/native/phone-gateway-dark.png) |

這 22 張是 `bash tools/render_previews/render.sh --tools` 產出的 SwiftUI ImageRenderer 靜態內容；標題列、表單輸入和原生控制項以版面對照呈現。圖中的名稱、位置、摘錄及回答均為本機合成資料，閘道用保留的 .invalid 網域，不會送出。設定圖取自產品的 SettingsIndex，呈現入口而非憑證表單；閘道圖是送前核對，不是設定頁。未驗鍵盤、捲動、選檔權限、VoiceOver、鑰匙圈、真機或遠端連線。

1. **選工具**：Mac 設定 →「連接模型 · 本機工具與雙分身」。手動填入信任的實體執行檔、各自的 CLAUDE_CONFIG_DIR 或 AGY HOME；不用 Parley 帳號。相同、巢狀、改指、失聯與符號連結路徑拒絕。核對後路徑與檔案身分存在本機，重開再核對；升級後應先確認新來源，再清除舊綁定。清除不刪工具或登出。**unverified 指帳號與費用來源未驗**，不保證不同鑰匙圈或額度；有疑慮勿用。Claude A/B 採固定純文字參數、空作業目錄，沒有自動放行權限，但不是 OS 沙箱。AGY 路徑可核對，實際 App 停用 AGY 派送，因預設規則及全域 hooks 的行為無法保證；只測假 ACP。點名包含 AGY 會整批停止，請取消點名 AGY 後重新核對。正式獨立命令 `parley review` 也因固定三路而暫停，既有 `preview` 與 `resume` 保留。
2. **找 Git**：開新議室或管理席位時為兩席選不同引擎。共用議室輸入列 Git → 選無機密、本機 Git 根目錄 →「預覽本機安全變更」。只比較 HEAD 已追蹤、仍在工作樹的小型文字原始檔；未追蹤、刪除、過大、非允許副檔名、建置產物與重新導向不納入；特殊 Git 設定可能整案拒絕。篩選保守，像 `private` 也可能使整個 Swift 檔略過。別名和篩選不保證程式內文無洩密。檢查顯示的 HEAD、每檔增減、最多 620 字及指紋，再按附加。只傳明列的摘錄包，檔案內容、路徑與附件不另外上傳。
3. **核對**：點名兩席，輸入問題，開啟核對。左欄分開列出兩份筆記，右欄查看共用原句和 Git 摘錄，可展開完整請求。GUI 尚待實際操作。核准後本機 CLI 可以把核准內容傳給供應商，收費另計；不要把訂閱當 API 餘額。變更路徑、檔案、撤下或換房須重做。回覆可能含程式原文，不准再跨席轉述；摘出的筆記只留本機，不在後續自動送出。
4. **個人閘道為獨立入口**：以[模擬驗收](GATEWAY_HANDOFF.md)起步。App 內建模擬不連線；測試閘道會收到核准內容，但不向模型交件。正式模式另計，預留不是帳單。Mac 回環只限合成測試；手機必須另備自管 HTTPS。Git 摘錄不能直接送給閘道席位。

## R1｜一個議室，多條人格專線

**五分鐘試用，選「模擬」即可。** 從「議室」清單進入任一專線，讀最上面的共享拍板與異議。按「口袋」手記一句，再只問此席一題。核對後會新增私有回覆及待確認短草稿；可保留或捨棄，這些動作不改共享決定。換另一席重做，確認看不到第一席內容。按「複製交接短文」只複製短版共享摘要，不含兩條專線。新席位用「引擎.對話名稱」作可編輯預設名；手改後固定，重名需要區分。重新開啟仍會隨引擎更新自動名稱，舊有自訂名不改；換引擎後已有的口袋預設不帶入。移除席位後，在本議室「管理席位」的「封存的專線」唯讀回看，或另行確認清除該封存。重用名稱不會取得舊資料。

回到共用議室，點名兩席。「合併送出前核對」先看各席筆記與估計值，手機向下捲看共同引文，Mac 寬窗雙欄。取消帶入口袋後核對資料會重算；按取消不會發送。再開一次、確認後兩席可跨職責發言。帶了私有脈絡的真實服務可能複述筆記，故顯示「不轉述」，不能把這段再送至另一席；想互評請先關掉帶入口袋，取得未混入私有內容的新答覆。

| 操作 | iPhone 393×852 | Mac 1280×800 |
|---|---|---|
| 兩席專線入口 | [淺](previews/native/phone-lines-light.png) / [深](previews/native/phone-lines-dark.png) | 見專線圖左欄 |
| 只問這一席 | [淺](previews/native/phone-direct-light.png) / [深](previews/native/phone-direct-dark.png) | [淺](previews/native/mac-direct-light.png) / [深](previews/native/mac-direct-dark.png) |
| 保留或捨棄短草稿 | [淺](previews/native/phone-pocket-light.png) / [深](previews/native/phone-pocket-dark.png) | [淺](previews/native/mac-pocket-light.png) / [深](previews/native/mac-pocket-dark.png) |
| 本輪兩席分開核對 | [淺](previews/native/phone-paired-light.png) / [深](previews/native/phone-paired-dark.png) | [淺](previews/native/mac-paired-light.png) / [深](previews/native/mac-paired-dark.png) |
| 回答分席標示 | [淺](previews/native/phone-opinions-light.png) / [深](previews/native/phone-opinions-dark.png) | [淺](previews/native/mac-opinions-light.png) / [深](previews/native/mac-opinions-dark.png) |

以上為 `bash tools/render_previews/render.sh --lines` 的隔離模擬資料。真實 SwiftUI 內容由 ImageRenderer 靜態輸出；導覽、側欄、輸入框等原生外框為版面示意，證據展開與捲動畫面未全部展示。不是裝置截圖，未連網、未驗真實帳號、剪貼簿、觸控、鍵盤或輔助使用。以下 N4 與更早圖片保留供比較，並非 R1 的最新核對頁。

## N4｜霧瓷工坊與議室

**這一版不需要帳號。** 在這台 Mac 開 `mac/ParleyMac.xcodeproj` 或 `ios/Parley.xcodeproj`。兩個 App 各有本機資料，沒有跨裝置同步。先用「想法」的三個模擬席位，或在「開新議室」依序挑主題、入席角色和討論節奏。下列劇本可用來試操作，[建置與限制](../README.md) 和 [實測紀錄](../MAINTENANCE_LOG.md) 分開列出。

## N4｜先看兩個地方

1. **比較同一段對話。** [手機淺色](previews/native/phone-crosstalk-light.png) 和 [Mac 深色](previews/native/mac-crosstalk-dark.png)：人名旁辨認「模擬」，淡灰引線標明正在回應誰。下方的秒數與引文數是「引文與核准」入口；主持人提出分工時，按黑／白「核對並點名」只打開核對卡，不是直接派送。對照 N3 可在專案內用 `(set -C; git show parley-native-n3:docs/previews/native/mac-crosstalk-dark.png > .build/n3-compare.png)`，前提是輸出檔尚不存在；其他 51 張同名舊圖也保存在該標記，不必切換工作樹。
2. **試一個有表情的夥伴。** 進[工坊](previews/native/phone-studio-light.png)，先挑卵石、海鹽霧藍、專注平視、細圓框，點頭像、換配件、輕拖，Mac 另試移入及移出。回到前頁確認儲存，再去工具列找它。等三席模擬回覆，核對等待中、剛回覆及待機狀態。打開系統「減少動態效果」重試，此時不應有浮動、眨眼、眼神跟隨或彈跳。
3. **這些證據能證明什麼。** 工坊 576 組逐一做過本機像素檢查。下方待機、眨眼、思考取自同一套 SwiftUI 姿態函式的固定時刻，是三張靜態圖，不是影片、真 3D 引擎或實機動畫驗證。分頁、旋轉、背景靜止、動態耗電及實際手感仍請在裝置上看。

## 手動劇本｜再走一輪接力

**不用登入，三席全部選「模擬」。** 建議從一間新的測試議室開始，選代碼審查員、前端設計師、總控工程師。模擬使用固定台詞，能驗收名單、轉述、核准和回查，不是 AI 推論。

1. **捏一個夥伴。** 「開新議室」→「入席角色」→ 展開一席 →「立體夥伴工坊」。或從工具列「3 席」→「增減席位」進入。選形體、釉色、神態與配件，可任意組合或「隨機捏一個」。若選「本機圖片」，用一張可公開的測試 PNG 或 JPEG；只留去除中繼資料的縮圖，不動原檔。不確定就取消，沒儲存不會改變議室。
2. **由主持人提案。** 「討論節奏」指定總控工程師主持。寫「週一上線，如何分工？」→ ↑。先確認只送主持人一席，再核對模擬標記與 US$0.00。主持人應提出兩個明確的名字；此時還沒送給其他人。
3. **試取消。** 點「核對並點名」查看[接力核對卡](previews/native/phone-relay-light.png)。看清楚這次交給兩席的主持原文與共同引文。先取消，應該沒有新紀錄。再點一次，重新核對後才並行派送。若看不到按鈕，先檢查當時與現在的主持人、席位版本和明確的 @ 名稱。
4. **讓另一席反駁。** 代碼審查員回覆下方 →「請其他席位回應」（一般未轉述的回覆在「⋯」內）→ 前端設計師 → 核對，應只列一席。確認後點回覆上方的「回應 代碼審查員」，應跳到該則發言。用同樣方式再請總控收斂，核對後可在[交叉對話](previews/native/mac-crosstalk-light.png)和「引文與核准」看到兩次轉述各自的來源。
5. **上一輪是選配。** 另外輸入 `@代碼審查員 請列出還沒解決的風險`。在核對卡先看預設不附上輪；再勾「帶入上一輪席位原話」，檢查完整人名、原話、估算及每路目的地。取消勾選後應回到不附原話的**新一批**核對。若選取內容含私人網址、已失效或過大，會中止核對，不裁掉部分發言再送。
6. **手動驗收。** 另驗檔案挑選、移除縮圖、重新開啟、啟用減少動態效果時等待中的頭像是否完全靜止、超大字級和 VoiceOver。僅以假資料進行，請勿接上真實帳號。

## 其他原生流程

1. **先認人。** 「3 席」→「增減席位」→ 點角色，打開「立體夥伴工坊」自訂肖像。每個席位有自己的身份、任務與引擎，換肖像不會改寫舊回覆。可在「沿用席位範本」只複製其他議室的角色，不搬它的記錄。點「3 席」清單中的名字只看這席，點「顯示全部」復原。
2. **點名，先取消一次。** 輸入 `@` 或點輸入框左下選單 → 全員 → ↑。應只出一張核對卡，三個席位標「模擬」時總預留 US$0.00。取消後沒有新訊息，再次送出前重新核對。再次核對並確認後查看各席的「引文與核准」，看當時實際帶入的原文、摘要、估算與請求 ID。「帶入」只代表這次提供的上下文，不代表模型採納或引用該證據；模擬是本機固定示範，不是真實 AI 推論。
3. **試一位主持人。** 「3 席」→「⋯」→「設為主持人」。沒有點名、未另選背景模式時，預設先核對主持人。輸入 `@前端設計師 看一下` 應只點名那一席。主持人能提議分工，不會自動派送，必須本人再核對。未配置的服務不應切到其他路徑。
4. **跟著異議找決定。** 用「拍板為決定」存「週五一次開放」，從該句標記異議「週五驗收只剩半天」，再更新原決定為「改週一分批上線」。右上方側欄圖示（Mac 及外接鍵盤 ⌥⌘I）開「記憶與裁決」；緊湊寬度為系統 Sheet。週一沿用週五的脈絡，反對的是週五；點「跳回原句」確認。多項同時被裁決時是並列關係，不是一條先後取代鏈。
5. **以理由另立決定。** 點「以此理由另立新決定」，先檢閱依據，再自行寫新主張。預設不取代舊決定；只可明選相同可見範圍的現行決定。只有明確按 ↑ 收錄才寫入，不自動採納、解決異議或送給模型。只留本機的反對理由不可當作可外送草稿。
6. **裝置驗收留給本人。** 實際檢查視窗收合、快捷鍵、iPad 旋轉、軟鍵盤、選單、VoiceOver、超大字級、主動貼上、原生分享與 Markdown 往返。用可拋棄的測試資料試取消和清除，不涉及真實帳號或付款。

## 原生版 64 張｜先看淺色，再切深色

| 畫面 | iPhone 393×852 | Mac 1280×800 |
|---|---|---|
| 立體夥伴工坊 | [淺](previews/native/phone-studio-light.png)／[深](previews/native/phone-studio-dark.png) | [淺](previews/native/mac-studio-light.png)／[深](previews/native/mac-studio-dark.png) |
| 待機定格 | [淺](previews/native/phone-idle-light.png)／[深](previews/native/phone-idle-dark.png) | [淺](previews/native/mac-idle-light.png)／[深](previews/native/mac-idle-dark.png) |
| 眨眼定格 | [淺](previews/native/phone-blink-light.png)／[深](previews/native/phone-blink-dark.png) | [淺](previews/native/mac-blink-light.png)／[深](previews/native/mac-blink-dark.png) |
| 思考定格 | [淺](previews/native/phone-thinking-light.png)／[深](previews/native/phone-thinking-dark.png) | [淺](previews/native/mac-thinking-light.png)／[深](previews/native/mac-thinking-dark.png) |
| 跨席反駁與主持接力 | [淺](previews/native/phone-crosstalk-light.png)／[深](previews/native/phone-crosstalk-dark.png) | [淺](previews/native/mac-crosstalk-light.png)／[深](previews/native/mac-crosstalk-dark.png) |
| 單次轉述核對 | [淺](previews/native/phone-relay-light.png)／[深](previews/native/phone-relay-dark.png) | [淺](previews/native/mac-relay-light.png)／[深](previews/native/mac-relay-dark.png) |
| 主議室 | [淺](previews/native/phone-room-light.png)／[深](previews/native/phone-room-dark.png) | [淺](previews/native/mac-room-light.png)／[深](previews/native/mac-room-dark.png) |
| 席位與篩選 | [淺](previews/native/phone-seats-light.png)／[深](previews/native/phone-seats-dark.png) | [淺](previews/native/mac-seats-light.png)／[深](previews/native/mac-seats-dark.png) |
| @ 自動補全 | [淺](previews/native/phone-mention-light.png)／[深](previews/native/phone-mention-dark.png) | [淺](previews/native/mac-mention-light.png)／[深](previews/native/mac-mention-dark.png) |
| 開新議室 | [淺](previews/native/phone-create-light.png)／[深](previews/native/phone-create-dark.png) | [淺](previews/native/mac-create-light.png)／[深](previews/native/mac-create-dark.png) |
| 更換肖像 | [淺](previews/native/phone-avatars-light.png)／[深](previews/native/phone-avatars-dark.png) | [淺](previews/native/mac-avatars-light.png)／[深](previews/native/mac-avatars-dark.png) |
| 記憶與裁決 | [淺](previews/native/phone-memory-light.png)／[深](previews/native/phone-memory-dark.png) | [淺](previews/native/mac-memory-light.png)／[深](previews/native/mac-memory-dark.png) |
| 合併核對 | [淺](previews/native/phone-review-light.png)／[深](previews/native/phone-review-dark.png) | [淺](previews/native/mac-review-light.png)／[深](previews/native/mac-review-dark.png) |
| 引文與核准 | [淺](previews/native/phone-audit-light.png)／[深](previews/native/phone-audit-dark.png) | [淺](previews/native/mac-audit-light.png)／[深](previews/native/mac-audit-dark.png) |
| 設定 | [淺](previews/native/phone-settings-light.png)／[深](previews/native/phone-settings-dark.png) | [淺](previews/native/mac-settings-light.png)／[深](previews/native/mac-settings-dark.png) |
| 隱私權政策 | [淺](previews/native/phone-privacy-light.png)／[深](previews/native/phone-privacy-dark.png) | [淺](previews/native/mac-privacy-light.png)／[深](previews/native/mac-privacy-dark.png) |

「單次轉述核對」展示第一輪主持提案；「跨席反駁與主持接力」展示後段反駁與主持收斂，兩張的主持原句不同，並非前後相鄰的截圖。

圖由 Mac 上的 SwiftUI ImageRenderer 在隔離資料夾重跑模擬報到、接力與跨席回應，再渲染共用畫面。這是**靜態近似，不是執行中 App 的截圖**。系統分欄、工具列、Popover、檢查器、選單、表單外框和文字輸入等原生控制無法直接由 ImageRenderer 取像，圖中使用靜態佈局呈現對應內容，捲動位置固定。合併卡可展開查看的逐路原始核准內容也不在靜態首屏。模型名稱不代表已實際連線。法務原圖選隱私頁，完整七頁仍在設定內。

---

## 歷史對照 G3｜以下舊名稱與操作不再適用現版

### G3 的 32 張歷史原圖

| 場景 | iPhone 393×852 | Mac 1280×800 |
|---|---|---|
| 群聊與成員 | [淺](previews/groupchat/phone-room-light.png)／[深](previews/groupchat/phone-room-dark.png) | [淺](previews/groupchat/mac-room-light.png)／[深](previews/groupchat/mac-room-dark.png) |
| @ 所有人 | [淺](previews/groupchat/phone-mention-light.png)／[深](previews/groupchat/phone-mention-dark.png) | [淺](previews/groupchat/mac-mention-light.png)／[深](previews/groupchat/mac-mention-dark.png) |
| 合併核對 | [淺](previews/groupchat/phone-review-light.png)／[深](previews/groupchat/phone-review-dark.png) | [淺](previews/groupchat/mac-review-light.png)／[深](previews/groupchat/mac-review-dark.png) |
| 查看過程 | [淺](previews/groupchat/phone-audit-light.png)／[深](previews/groupchat/phone-audit-dark.png) | [淺](previews/groupchat/mac-audit-light.png)／[深](previews/groupchat/mac-audit-dark.png) |
| 共享記憶 | [淺](previews/groupchat/phone-memory-light.png)／[深](previews/groupchat/phone-memory-dark.png) | [淺](previews/groupchat/mac-memory-light.png)／[深](previews/groupchat/mac-memory-dark.png) |
| 新建群聊 | [淺](previews/groupchat/phone-create-light.png)／[深](previews/groupchat/phone-create-dark.png) | [淺](previews/groupchat/mac-create-light.png)／[深](previews/groupchat/mac-create-dark.png) |
| 設定 | [淺](previews/groupchat/phone-settings-light.png)／[深](previews/groupchat/phone-settings-dark.png) | [淺](previews/groupchat/mac-settings-light.png)／[深](previews/groupchat/mac-settings-dark.png) |
| 隱私政策 | [淺](previews/groupchat/phone-privacy-light.png)／[深](previews/groupchat/phone-privacy-dark.png) | [淺](previews/groupchat/mac-privacy-light.png)／[深](previews/groupchat/mac-privacy-dark.png) |

以 Mac SwiftUI ImageRenderer、共用內容與隔離的真實離線報到流程生成。是尺寸對應的靜態渲染，不是螢幕截圖。捲動區採固定視口；輸入控制、原生選單、系統列、摺疊細節及轉場不等同裝置實際行為。僅列隱私頁作為法務畫面範例，設定中原有七頁仍在。未接供應商、登入、真機或計費。

---

## 歷史對照｜M1–N5 的圖示、版型與 61 張原圖

以下是群聊改版前的設計紀錄，保留供回顧。舊的卡片式房間與「＋助手」操作不再是現版入口。請以本頁頂部的議室劇本和 64 張圖為準。

**建議：A 對位圖示＋A 日常版。** 先看 [對質畫面](previews/main/debate-light.png)，不往下捲，試著說出哪一天上線、B 反對哪一天、兩個模型各擔心什麼。若你更想立刻比較兩家的取捨，才把 C 帶進下一輪。這是試看題，不是已做過的使用者測試。

| 版型 | 淺色／深色 | 最適合的時候 | 代價 |
|---|---|---|---|
| A 原生均衡 · 已實作 | [淺](previews/variants/A-light.png)／[深](previews/variants/A-dark.png) | 從挑戰直接讀到原句 | 提問與回答各占一張卡 |
| B 精密工作台 · 提案 | [淺](previews/variants/B-light.png)／[深](previews/variants/B-dark.png) | 依版次、時間追改動 | 多一組編號要理解 |
| C 攻防辯論室 · 提案 | [淺](previews/variants/C-light.png)／[深](previews/variants/C-dark.png) | 同時看到「先試 10%」與「按版本分組」 | 左右分欄易讓人誤以為只能二選一 |

**圖示**　[A 對位](previews/icons/A-Counterpoint.png) 已放進 App，縮小仍有輪廓；[B 留白](previews/icons/B-Margins.png) 溫暖，但像錄音鍵；[C 匯流](previews/icons/C-Confluence.png) 有人味，較像社群服務。

**主版索引**　26 組淺／深色圖，含設定下半頁與加大字級對照。第一次可離線試看：「試看三句範例」只用記憶體，不代填問題、不存入房間。

初次開啟 [淺](previews/main/first-light.png)／[深](previews/main/first-dark.png) · 找到週五 [淺](previews/main/found-light.png)／[深](previews/main/found-dark.png) · 未連接模型 [淺](previews/main/disconnected-light.png)／[深](previews/main/disconnected-dark.png) · 改看本機 [淺](previews/main/local-light.png)／[深](previews/main/local-dark.png)

| 瀏覽 | 房間內 | 核對與設定 |
|---|---|---|
| 房間 [淺](previews/main/rooms-light.png)／[深](previews/main/rooms-dark.png) | 空房 [淺](previews/main/empty-light.png)／[深](previews/main/empty-dark.png) | 預覽 [淺](previews/main/review-light.png)／[深](previews/main/review-dark.png) |
| 決策與異議 [淺](previews/main/decisions-light.png)／[深](previews/main/decisions-dark.png) | 三句範例 [淺](previews/main/sample-light.png)／[深](previews/main/sample-dark.png) | 設定 [淺](previews/main/settings-light.png)／[深](previews/main/settings-dark.png) |
| 收件匣 [淺](previews/main/inbox-light.png)／[深](previews/main/inbox-dark.png) | 模型對質 [淺](previews/main/debate-light.png)／[深](previews/main/debate-dark.png) | 隱私 [淺](previews/main/privacy-light.png)／[深](previews/main/privacy-dark.png) |

**本房助手**　[角色卡](previews/main/helpers-light.png)／[深色](previews/main/helpers-dark.png) · [加大](previews/main/helpers-larger-light.png)／[深色](previews/main/helpers-larger-dark.png) · [單句核對](previews/main/helper-review-light.png)／[深色](previews/main/helper-review-dark.png) · [未連接](previews/main/helper-offline-light.png)／[深色](previews/main/helper-offline-dark.png) · [同題模擬回覆](previews/main/helper-result-light.png)／[深色](previews/main/helper-result-dark.png) · [同題加大](previews/main/helper-result-larger-light.png)／[深色](previews/main/helper-result-larger-dark.png)。房內按「＋助手」，選自訂或兩款可修改的範本，各自核准。回覆附最近另一則同題同來源的摘要，可跳回原文。不會接管個人 Dot。

**閱讀與費用**　設定下半頁 [淺](previews/main/settings-end-light.png)／[深](previews/main/settings-end-dark.png) · 方案 [淺](previews/main/plan-light.png)／[深](previews/main/plan-dark.png)。標準版保留本機與資料保護功能；[為何先試 NT$290 買斷](PRD_GAP.md)？尚未定價、未販售，模型用量另計。

**加大對照**　設定 [淺](previews/main/settings-larger-light.png)／[深](previews/main/settings-larger-dark.png) · 方案 [淺](previews/main/plan-larger-light.png)／[深](previews/main/plan-larger-dark.png) · 房間 [淺](previews/main/rooms-larger-light.png)／[深](previews/main/rooms-larger-dark.png) · 對質 [淺](previews/main/debate-larger-light.png)／[深](previews/main/debate-larger-dark.png) · 預覽 [淺](previews/main/review-larger-light.png)／[深](previews/main/review-larger-dark.png)

版面為 393×852 pt @2x，以合成範例在 Mac 的 SwiftUI ImageRenderer 渲染，**不是 iOS 截圖**。加大圖以主機固定字階各增 2 pt 近似呈現；App 用原生 Dynamic Type 下限，不限制更大的輔助字級。A 與主版對質圖相同；原生導覽、貼上與輸入控制為近似呈現，部分摺疊細節僅在 iOS 提供。B、C 只有排版試作，App 內無切換開關。模型文字與時間均為示意。

**文案二選一**（[更多選項](BRAND_PROPOSALS.md)）

- 建議：「留下決定，也留下不同意見」｜把原話、拍板和反對理由放在同一間房。｜空房：「第一句，想留下什麼？」
- 備選：「從決定，回看討論脈絡」｜點一下，回看這項決定取代了哪一句。｜空房：「有兩種做法？先記下來，不急著選。」

**五分鐘只做決策，不要求完成上架或驗機**

- [ ] 0–2 分鐘：圈圖示、版型、文案。範例答案：週一取代週五；B 當時反對週五，因驗收剩半天。OpenAI 建議小量試，Anthropic 擔心漏掉舊裝置。
- [ ] 2–3 分鐘：準備真實營運者、客服／隱私信箱及公開政策 HTTPS 網址，補 [政策草稿](../ios/App/Policy.swift) 的 `[待填入]`。沒有正式資料就保留草稿，先不送審。見 [上架前 20 項](PRE_RELEASE.md)。
- [ ] 3–4 分鐘：決定是否備份到私人 GitHub。仍只在本機。**先確認帳號、可見範圍、歷史檔案、名稱可用且沒有 origin**；確認後才由本人在專案根目錄用 zsh 執行下列 [GitHub CLI](https://cli.github.com/manual/gh_repo_create)／[Git](https://git-scm.com/docs/git-push) 指令。若已有遠端，停下核對，不要覆蓋。
- [ ] 4–5 分鐘：選一個可拋棄的測試容器、安排 [iPhone 驗收](../README.md)。直接開 `ios/Parley.xcodeproj`，先試三句範例與跳回週五，再試放大字、鍵盤、系統貼上、分享與取消；不要在真資料上試清庫。簽章、實機及真實模型尚未驗證。

```zsh
gh repo create parley --private --source=. --remote=origin --push && git push origin refs/tags/parley-ui-m{0..4} refs/tags/parley-ui-n{1..5}
```
