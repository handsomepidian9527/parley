# Antigravity 訂閱席位｜ACP 離線驗證

**狀態：只跑測試替身。正式的 AGY 入口仍關閉；不是 Gemini App 帳號 B 的對話或額度，也不使用 Gemini Developer API。**

## 什麼能做

- 若未來開放，Parley 是第三方前景介面。由本人在 Google 原裝 Antigravity 管理登入，官方、未改動的 `agy acp` 持有代理及工具，處理使用者逐次核准的工作。只討論本人的 AGY 方案，不經營轉售、共用帳號或裸模型轉發。不代登入、不複製 OAuth 憑證、不改任何官方檔案。
- 帳號 A 的 Antigravity App／CLI／IDE 共用登入，Mac 可能使用 Keychain。隔離工作目錄、改 HOME、每個 session 開新程序，都**不能證明**換了身份；B 在 Gemini App 的登入不能直接沿用。商用發行與 App Store 上架尚未驗證，不能把官方允許第三方 ACP 介面解讀成取得所有授權。
- 僅在可確定為本人方案、API／Enterprise／代付未啟用、超額使用 AI credits 設為 Never，再考慮開放。官方 `agy usage --json` 能查模型額度（會連線），**不是**身份或扣款證明；本輪沒執行。未知、額度耗盡、要求登入或狀態改變就停，不改走其他帳號、金鑰或通道。

## 本輪驗收

執行 `cargo test --offline --locked -p parley-cli --test review -- --nocapture`。僅使用 Cargo 編譯的 fixture 入口與同目錄測試替身，資料是臨時合成 Git 變更，交給代理的是預覽片段，工作目錄為新建空目錄。

1. 正式 CLI 的三路審查入口必須拒絕 AGY；取消預覽不能啟動第一席。
2. 測試入口經明確核對後，A/B 與假 AGY 並行答覆。假 AGY 檢查命令、沒有金鑰與其他席位環境、空的客戶端能力與 MCP 清單、對應的 session 和單一文字輸入。三份答覆對上同一題。
3. 後續三次試送先回一段合法文字，再分別要求工具權限、夾帶宣稱是圖片的文字、或把文字欄位填成數字。實際 Rust 介面對第一種回 `unapproved_action`（硬停，不是 ACP 的 `cancelled` 回握），另兩種回 `unsupported_update`。只接受當前回合與同一 session 的 `agent_message_chunk`，要求 `content.type == "text"` 且 `content.text` 為字串。
4. 三種拒絕皆未在標準輸出顯示任何半答；每次結束後，檢查 `parley-review-v1.json` 的 UTF-8 內容與上一輪成功存檔逐位元組一致。這不代表零磁碟寫入：綁定核對仍會重存狀態，合成工作目錄及測試旗標也會建立。測試另驗證合成金鑰哨兵沒有進到假 AGY。
5. 缺失／重新指向的配置依舊拒絕。只收緊介面內容解析，不變更正式入口、登入狀態、付款或授權策略。

## 正式啟用仍有前提

- ACP 只會送出尚需確認的操作。原廠既有放行規則與全域、工作區、外掛 Hooks 可能在核准卡前執行，包含 SessionStart。CLI 有 strict 設定，但未驗證能於 ACP 單次強制生效且涵蓋 Hooks；只用空目錄、拒絕卡或終端沙盒都不夠。
- 目前只接受單純文字事件。正式開啟前須確認真實版本的 ACP 握手、一般進度、取消回握、身分與扣款來源；若無法確保只做已核准行為，保持封鎖。假程序測試不能證明真 AGY 無其他行為或不收費。

## 原廠依據

[Antigravity 條款第 6 條](https://antigravity.google/terms/) · [ACP 介面與權限](https://antigravity.google/docs/ide/extensions/acp/) · [統一登入](https://antigravity.google/docs/install/) · [方案與超額](https://antigravity.google/docs/plans/) · [用量](https://antigravity.google/docs/cli/commands/usage/) · [CLI 設定](https://antigravity.google/docs/cli/reference/) · [Hooks](https://antigravity.google/docs/hooks/?tab=cli) · [ACP 權限問答](https://agentclientprotocol.com/protocol/v1/tool-calls)。
