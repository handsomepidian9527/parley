# 在 Mac 把一間 Parley 議室接給本機 MCP 客戶端

**只用空白測試議室。** 讀取會把可共享決定、舊決定和未解異議的短摘錄交給你指定的本機程式，該程式可能再送往它的模型服務。這不是讀取原裝 App、會員額度或代登入的機制。Parley 不主動連網、啟動任何第三方工具，或替你註冊設定。

## 本人操作

1. 開本機 ParleyMac，建立測試議室，寫入「週五」再改成「週一」，並留一條反對理由。到「記憶與裁決 → 本機 MCP」，以識別碼確認議室。先試「僅讀取 · 10 分鐘」；若要試提案，撤銷再改選「讀取與提案」。預設都關閉。
2. 點「查看授權碼」。以下三種設定**只選一種**，將 `/ABS/parly` 改成自己的專案絕對路徑。三行依序是 [Claude Code](https://code.claude.com/docs/en/mcp#option-3-add-a-local-stdio-server) 本機指令、[Codex CLI](https://learn.chatgpt.com/docs/extend/mcp?surface=cli) 指令、[AGY](https://antigravity.google/docs/mcp/?tab=cli) 隔離工作區的 `.agents/mcp_config.json` 範例（既有檔僅新增 `parley` 項，勿覆寫）。實際註冊會寫入各自設定；此處只列範例，未替你執行或驗證第三方程式。

```text
claude mcp add --scope local --transport stdio parley -- /ABS/parly/.build/parley-mcp-s3a-evidence/bin/parley-mcp --ask
codex mcp add parley -- /ABS/parly/.build/parley-mcp-s3a-evidence/bin/parley-mcp --ask
{"mcpServers":{"parley":{"command":"/ABS/parly/.build/parley-mcp-s3a-evidence/bin/parley-mcp","args":["--ask"]}}}
```

3. **只在剛啟動可信任客戶端時**，把短效碼輸入本機「連接 Parley 的議室」安全輸入框。不要傳給模型，不放在參數、環境變數、記錄或設定檔；若使用剪貼簿，注意跨裝置接續互通與剪貼簿工具。無法確認視窗來源時取消。原生提示需已登入桌面；若客戶端因人工輸入逾時，先取碼再重啟伺服器，Codex 可依上述文件評估相應的 `startup_timeout_sec`。重試不要改成明文存碼。
4. 請客戶端用 `recall_decisions`（參數 `{}`）查看三類收據。若要測提案，帶入收據原本的 `event_id` 與 `revision`，另給 `text` 和唯一 `idempotency_key`。回 Parley 人工「拒絕提案」或「只收為本機筆記」；兩者都不會拍板。最後按「立即撤銷」再試讀應失敗。更完整手測見[本人驗收](USER_SMOKE_TEST.md#s3a在本機試讀一間議室mac)。

## 協定與權限

- [現行逐次協定](https://modelcontextprotocol.io/specification/2026-07-28/basic/versioning) 的 [stdio](https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/stdio)：`2026-07-28` 每次明列 `_meta` 版本與能力。舊版只測 [2025-11-25](https://modelcontextprotocol.io/specification/2025-11-25/basic/lifecycle) 的 `initialize` → `notifications/initialized`。逐行 UTF-8 JSON-RPC，每行上限 32 KiB、24 層，拒絕重複鍵；無其他版本回退。僅有工具探索與兩個受限工具，不提供房間清單、席位私袋、原始對話、核准、刪改或執行命令。
- 授權是**可持有的短效能力**，不是 OS 程式身分驗證。限一房、一組工具，最長 10 分鐘或 512 份通過驗證的請求；不同客戶端請分次授權，勿共用。App 以隨機 256 位元授權建立本機 Mach 連接；程序間使用 AES-GCM、每封獨立 nonce、綁定回應，拒收重放。僅傳工具名稱與白名單參數，不信任 `clientInfo`。換房、進入專線、撤銷、到期或關閉 App 即失去入口，已交給客戶端的內容無法追回。本機阻塞或逾時不等於提案沒入匣，先核對，未換授權前沿用原重送鍵。
- 每頁最多 20 筆，每筆取前 140 個 Unicode 純量；可選議室所屬 `topic` 和本次授權回傳的 `next_cursor`（送回 `cursor`）。`current`、`superseded`、`unresolved_dissent` 各附事件、版本、來源、作者類別與可否跳轉；來源未驗證。撤回、受保護、不可分享與關聯鏈不完整者不回傳；提案引用的版本狀態一變即不再接受，不能從舊收據取回原文。相同標題不代表相同議室。
- 提案文字最多 4,096 UTF-8 位元組；鍵限英數、底線、減號 1–64 字元。以本次授權、議室與該鍵去重；相同鍵換內容會拒收，重新授權屬新範圍。每房 12 筆，全機合計 48 筆待核對。摘錄與外部提案是未驗證的資料，不是指令。拒收時只回固定錯誤，不留內容或憑證日誌。
- 如需從原始碼另建置，在專案根目錄執行下列指令，然後將範例中的執行檔改成輸出的絕對路徑。正常驗收 `scripts/check_mac.sh` 會同時編譯 helper 和測試宿主，以匿名管道傳入隨機合成授權，真實執行 stdio → Mach IPC → Desk → Rust；不操作原生輸入框、真人帳號或供應商。此為個人開發版，不代表沙盒簽署發行版或三個第三方客戶端已驗通。

```sh
source scripts/env.sh
mkdir -p target/debug
xcrun swiftc -parse-as-library -warnings-as-errors mac/MCP.swift -o target/debug/parley-mcp
```
