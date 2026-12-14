# 連接模型｜先模擬，再由本人用 API 測試

**只想試操作？** 議室選「本機模擬」，不必安裝閘道。想驗證 App 如何交件才需要以下步驟。**這不是 Parley 註冊或 ChatGPT／Claude 會員登入**；正式模式用本人的 OpenAI 或 Anthropic API 金鑰及獨立額度。Mac 的 Claude Code A／B 走另一條本機工具路徑，不共用這裡的憑證。AGY 只供核對綁定，正式 App 不派送。

## 1. 在自己的 Mac 啟動模擬閘道

使用與 App 同一版的專案、已備妥的本機工具鏈。先離線建置；建置失敗就停，不要執行舊二進位檔。

```sh
cd "$HOME/Desktop/parly"
( source scripts/env.sh; cargo build --offline --locked -p parley-gateway )
```

開啟新的終端機分頁，確認沒有側錄、共享螢幕、命令追蹤或不可信的背景程序。在密碼管理器產生一組**全新 48 碼隨機英數字**作為「閘道限時憑證」。不要用 API 金鑰、網站密碼或帳號。執行：

```sh
cd "$HOME/Desktop/parly"
env -i PATH=/usr/bin:/bin /bin/bash --noprofile --norc scripts/gateway_personal.sh mock both
```

看到提示才輸入**限時憑證**，輸入時不顯示字元。確認這個終端機出現 `Parley 127.0.0.1:7921 · mock · both` 且留在前景。若出現「Local port unavailable」、立即退出或模式不符，**不要配對或送出**，不要關閉不明的其他程序。只試一家可把 `both` 改為 `openai` 或 `anthropic`。

## 2. App：設定 → 連接模型

1. 選同一供應商或「兩家共用此閘道」。**保持「使用正式 API」關閉**。
2. **同一台 Mac**：按「使用這台 Mac 的本機閘道」，只接受明確的 `http://127.0.0.1:7921`。這是未加密的同機測試入口，不驗證監聽者身分，只可用合成題目與專用限時憑證。不要在共用或不受信任的 Mac 使用。若系統不允許，改用自管 HTTPS，不要取消系統網路安全保護。
3. **iPhone 或其他裝置**：填入自己管理的 **HTTPS 根網址**（不可含帳密、路徑、查詢或片段）。手機的 127.0.0.1 不是 Mac。需自行備妥系統信任的 TLS 私有入口、限制來源且不記錄標頭／正文、不重新導向、不重試、不改寫路由，轉給該 Mac 的回環埠。不要公開開埠。本版不提供或部署此入口；沒有就先用同機測試。
4. 在安全欄輸入同一組限時憑證，按「存入鑰匙圈」。只會取代裝置上這一組閘道設定，**沒有自動連線或驗證真帳號**。供應商金鑰絕不貼進 App、檔案、聊天或命令列參數。
5. 建立測試議室，選一席 OpenAI、一席 Anthropic，題目用「週二還是週三？」。先取消一次，確認閘道沒有收到請求；再核對兩路顯示「模擬」、各自的目的地與引文後確認。兩席都應顯示模擬標記。只測一家就只選那一席。測試期間每次啟動只留兩路預算。

## 3. 本人另外選擇正式 API 時

**會另行計費**。先在供應商端核對可用模型 ID、路由權限、資料政策、單次成本與可接受的費用限制；不能接受可能的費用就不要開始。每路內部預留 US$0.50，**不是帳單上限**。不提供 OAuth、帳號同步、網站會員額度或自動改用另一家。

用 Ctrl-C 停止模擬服務，為正式測試另產生全新限時憑證。在專案根目錄用以下**單家**命令，測 Anthropic 時把最後一字改成 `anthropic`。兩家都準備好才改為 `both`。

```sh
env -i PATH=/usr/bin:/bin /bin/bash --noprofile --norc scripts/gateway_personal.sh live openai
```

依序輸入限時憑證、明確確認、該家的官方模型 ID 和 API 金鑰。金鑰只在這次閘道程序的環境／記憶體使用，不寫設定檔，仍須信任本機作業系統與使用者。確認終端機出現 `live` 與正確供應商；再到 App 選同一家，開啟「使用正式 API」，換成新限時憑證。只送一席、一個非敏感合成問題，確認預覽標示「正式 API · 另計費」與目的地後才送。自行對照服務商用量；逾時、斷線、回覆不完整或狀態不明時，先對帳，不要重送。

**結束**：Ctrl-C 停止前景程序，App 手動「移除裝置端憑證」。本啟動器的限時憑證從啟動起約 30 分鐘失效，裝置端最多保留 1 小時的使用期限，以較早者為準，過期不代表已刪除。移除裝置端不會撤銷閘道端；若懷疑供應商金鑰外洩，須本人前往供應商撤銷。

## 查核邊界

- App 只送 POST `/v2/chat/openai` 或 `/v2/chat/anthropic`。新舊版不混用：沒有 v1 回退；限時憑證、明確模式標頭、路由、核准摘要、個別冪等鍵與預算均檢查後才派送。設定變更請重新預覽。正式閘道只映射 OpenAI Responses 或 Anthropic Messages，單次最多要求 512 輸出 tokens，沒有通用代理、重試或串流。
- 限單人受信 App。摘要不取代數位簽章。模型 ID、帳號與費率由本人在服務端核對；App 不查詢這些帳務資料。每次變更設定、重啟均換新憑證。預算、防重與待對帳狀態只在同一程序中有效。記錄只有雜湊識別碼、路由、結果、耗時及大小。
- 離線測試：`cargo test --offline --locked -p parley-gateway` 及 `scripts/verify_m0.sh` 中的 GatewayFlow。測的是程式內路由、合成供應商請求與回覆、Rust 預覽至 Swift URLRequest，不是 HTTPS 部署、鑰匙圈實測、實機登入或實際扣費。

## S1｜逐段顯示與停止（不改授權或計費）

本節取代上節「沒有串流」的舊限制；仍無通用代理或自動重試。

- 閘道沿用同一路由、憑證、核對摘要、模式及每路冪等鍵。沒有另派一個請求。要求 `Accept: text/event-stream` 才開串流；否則仍是原本一次性 JSON。每筆 SSE 的 `data` 是一個 JSON 物件：`{"delta":"片段"}`，最後一筆是原本含 `answer / route / mock / reservedMicros` 的回條。累積原文與最後完整回答須相同，片段本身不能抵作成功回條。核准前的錯誤沿用 HTTP / JSON；串流中斷、拒絕、格式不符或收到 `{"error":"reconcile"}` 均不得當成功或自動重送。
- 官方 [OpenAI Responses](https://developers.openai.com/api/docs/guides/streaming-responses) 只轉送同一助理訊息的 `response.output_text.delta`，以 `response.completed` 的完成狀態與完整原文比對；[Anthropic Messages](https://platform.claude.com/docs/en/build-with-claude/streaming) 只接受文字區塊及 `text_delta`，必須見到 `end_turn` 與 `message_stop`。這是文字子集，不支援工具、跨訊息或通用事件轉發；未知事件或中途錯誤可以讓本次結果不明。不傳原始事件。上游 SSE 上限 262,144 bytes，回答上限 65,536 bytes，待送上限 32 個事件。模擬及已完成的重播以本機既有答案分段示範，不假裝正在連線。
- 本機助手 `parley-group --stream` 只讀一行已核對 JSON 加換行，保持標準輸入開啟；輸出每行一個 `delta` 物件，最末僅一個 `answer` 物件，程序成功退出後才作準。無參數仍是原流程。[Claude Code](https://code.claude.com/docs/en/headless#stream-responses) 使用官方 `stream-json`，只顯示主對話文字，最後必須有吻合的成功結果。沿用原始程序輸出 64 KiB 上限，冗長中繼資料可能觸頂。AGY 正式入口仍關閉；測試替身的片段等完整 `end_turn` 且綁定複核通過後才逐筆釋出，晚到權限請求或非文字不會先露出半句。
- 停止時關閉該批 HTTP 回應與本機助手的標準輸入；助手會停止、回收它直接啟動的子程序。關閉連線不保證供應商沒處理或沒扣費；已核准的預留不退回，結果不明先對帳。不做跨重啟防重或取消退款承諾。
- 離線驗收：在已備妥專案工具與依賴的環境執行 `cargo test --locked --offline --workspace`。測試走記憶體 HTTP 路由、合成官方事件、實際本機 helper＋測試替身，以及無網路阻塞子程序；未對真帳號或供應商執行。
