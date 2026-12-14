# S3b｜唯讀 Streamable HTTP 合約驗證

**這不是可部署服務。** 實作只在 `tests/MCPHTTP.swift`，Mac 驗收程式才會編入。iPhone 與 Mac App 只新增決策地圖和收據；既有 `parley-mcp` 仍是本機 stdio。沒有對外埠、公開 URL、轉送總機、遠端私袋、遠端 CLI 或遠端寫入。

## 如何在 Mac 重驗

從專案根目錄依序執行。第一行驗收程式會跑記憶體 HTTP 測例、真實本機 stdio／Mach IPC 及既有離線流程。最後一行另用一次臨時的 127.0.0.1 TCP 回環，送出一份合成 POST、讀一份 JSON 後關閉。測試只用合成議室、記憶體簽名金鑰和假授權，請勿填入任何真人資料或金鑰。

```sh
bash scripts/check_mac.sh
source scripts/env.sh
.build/mac-review-check --mcp-only --mcp-http-loopback
```

## 驗了什麼

| 情境 | 可觀察結果 |
| --- | --- |
| `POST /mcp`、固定 Host、已核對來源、有效授權 | `server/discover` 僅列 2026-07-28；`tools/list` 只有 `recall_decisions`。工具呼叫取自同一間議室的共享投影與來源收據，不含本機異議、其他房間或私有筆記。 |
| 原句撤回、本人撤銷或換發授權 | 撤回後重讀不回原文，關閉後舊授權即不能再讀，重新開放也不復活；不撤回外部已複製的結果。 |
| 來源、權限不符或要求寫入 | 非白名單 Origin／Host、錯誤範圍、提案、私袋、核准或 CLI 被拒絕（403）。缺少授權、驗章失敗、簽發者、受眾、接收者、授權世代或時間錯誤為 401。 |
| 版本及路由 | 核對版本、方法、工具名及大小寫，工具名可解碼 Base64 標記。必要標頭不符為 400／−32020，不支援的有效版本為 400／−32022，未知方法為 404／−32601。拒絕 GET、查詢字串、重複授權、分塊傳輸和額外工具引數。 |
| 防轉交 | 使用者端 Bearer 僅在驗證器解碼。應用端只收到內部授權別名、原房間、固定工具、白名單主題或游標；沒有轉交 Authorization、端點、權杖或整包要求的路徑。負測核對不呼叫資料層、不新增提案、不輸出憑證及私密標記。 |

## 範圍與未驗事項

- 依 [MCP 2026-07-28 Streamable HTTP](https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/streamable-http) 的單一 JSON 回應分支。測試客戶端宣告接受 JSON 和 SSE；服務端只回一份 JSON，不提供訂閱、進度串流或舊握手。範例只收單一完整 HTTP/1.1 訊框、8 KiB 以內標頭與 32 KiB 以內 JSON，並刻意要求指定 Origin。不是通用 HTTP 伺服器。
- 對照 [MCP 授權](https://modelcontextprotocol.io/specification/2026-07-28/basic/authorization) 及 [Bearer 錯誤處理](https://www.rfc-editor.org/rfc/rfc6750.html#section-3.1)。以 CryptoKit 臨時 ES256 金鑰和固定驗證時間測簽章、單一受眾與單一範圍；拒用其他簽發者及既有供應商身分憑證。測試時間不是正式時鐘；金鑰不存檔，回環不查 DNS。
- 假設 HTTPS 已在受信任端點終止；測試不提供 TLS、真實 OAuth 登入或 PKCE、授權探索、受保護資源中繼資料服務、發行簽署、外部客戶端或真實跨裝置通訊。受信任端點能看見正文，不是盲轉。未開工 S3c。
