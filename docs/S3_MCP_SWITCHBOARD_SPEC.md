# Parley S3｜MCP 共享大腦與私人 Switchboard 規格
> 2026-12-14｜供審閱，未開始實作。基準 `130a6a0`（`parley-smooth-s2`）。本案只讀公開文件與授權，不複製程式碼或素材、不新增依賴；不使用真實帳號、金鑰或付費 API。

## 1. 研究結論：先做有出處的本機記憶
- **Cairn** 的來源收據保留新增或更正時提供的文字，不證明來源身分或內容為真；網頁主題地圖把記憶依議題聚在一起，官方 README 將該網頁 UI 列在 Cloud。實際授權是 [Apache-2.0](https://github.com/Cairn-ink/cairn-memory/blob/main/LICENSE)。[README](https://github.com/Cairn-ink/cairn-memory#use-it) · [主題地圖](https://cairn.ink/) · [本機 MCP](https://github.com/Cairn-ink/cairn-memory/blob/main/docs/standalone-mcp.md)
- **OpenAB** 將外部請求送到主動連上的電腦，依呼叫者、電腦和工具控權。只借「用戶端和 Mac 分別接入總機、連線世代各自隔離」；不借任意遠控、工具轉發或稽核收正文。其南向 WSS 內是中繼可讀的 JSON-RPC，[信任章節](https://github.com/openabdev/openab-sb#trust) 明列尚未端到端加密；稽核開啟時依文件可能記錄參數。實際根目錄授權：[Switchboard MIT](https://github.com/openabdev/openab-sb/blob/main/LICENSE) · [OpenAB MIT](https://github.com/openabdev/openab/blob/main/LICENSE) · [OpenAB Computer MIT](https://github.com/openabdev/openab-computer/blob/main/LICENSE)。[架構與稽核](https://github.com/openabdev/openab-sb#audit-redaction) · [南向協定](https://github.com/openabdev/openab-sb/blob/main/docs/SOUTHBOUND-CONTRACT.md)
- **Parley** 保留現行決定、被推翻的原決定和仍未解的反方原句；1:1 私有口袋不隨議室共享，原生視圖和動態夥伴繼續當操作介面。MCP 只是使用者授權之後的入口，不讀其他 App 的對話歷史，不變成 CLI 呼叫殼，也不包裝或代用任何廠商的訂閱。上述 MIT 不授權容器內個別 CLI、品牌、帳號或付費額度；不帶進映像檔、不轉接原廠權杖。[OpenAB Computer 文件](https://github.com/openabdev/openab-computer) · [Anthropic 第三方工具說明](https://support.claude.com/en/articles/13189465-log-in-to-your-claude-account) · [AGY 條款](https://antigravity.google/terms/)

## 2. 本機 MCP 工具與資料契約
| 工具 | 能做什麼 | 不可做什麼 |
| --- | --- | --- |
| `recall_decisions` | 在已授權的一個議室，以主題／游標查詢 `current`、`superseded`、`unresolved_dissent`，回傳版本、短摘錄與可跳轉原句的來源收據。 | 不列舉其他房間、不跨專案搜尋、不讀私有口袋或完整逐字稿。 |
| `propose_memory` | 提交短文字及已授權範圍的來源指標，入匣標待核對，回提案 ID；相同客戶端與重送鍵只產生一次。 | 不提供核准、改寫或刪除工具；先前決定只由本人在 App 沿用原取代流程更新。 |
| `recall_persona_pocket` | 第二批才評估。預設不出現在工具清單；限定本機、指定客戶端 × 一席 × 短期限，逐次由本人選擇已保留筆記。 | 不枚舉席位、不讀待確認草稿、無跨席或遠端權限。若不能接受外部客戶端可能把工具結果送上雲端，就不要啟用。 |

- 收據至少有 `event_id`、`revision`、`author_kind`、`source_kind` 和是否可跳轉；可選摘要雜湊只證明是所指版本。手動貼入標「手動提供，來源未驗證」。指標不能繞過權限：刪除／撤回後不回原文、不從快取重吐；有權的內部 UI 可顯示「來源已撤回」。主題圖索引現有事件，不複製一份逐字稿。異議不因取代決定而消失；人工標記已處理後仍可查歷史。
- `parley-mcp` 採本機 stdio，透過受限本機 IPC 向開啟中的 Parley 取資料，不能直接掃整份 Vault。本人在 App 授權議室與工具；綁定由受信任的啟動設定及主程式產生，模型自報的 `clientInfo`、房名和席名不算憑證。未授權、App 關閉、保護資料、超量與未知協定一律拒絕。建議驗收：每頁最多 20 項、提案全文 ≤ 4 KiB、嚴格 schema 及草稿配額，不抓 URL、不叫工具、不執行命令；UI 以純文字顯示外部提案。不把正文放 stdout 以外的診斷、也不記錄憑證。
- 客戶端順序：先驗 [Codex CLI](https://learn.chatgpt.com/docs/extend/mcp?surface=cli)、[Claude Code](https://code.claude.com/docs/en/mcp)、[AGY CLI](https://antigravity.google/docs/mcp/?tab=cli) 的本機 stdio，這些客戶端另有遠端 HTTP 路徑。[Claude Desktop](https://support.claude.com/en/articles/10949351-getting-started-with-local-mcp-servers-on-claude-desktop) 有本機擴充；[Claude 手機／網頁](https://support.claude.com/en/articles/11175166-get-started-with-custom-connectors-using-remote-mcp) 的遠端 connector 從供應商雲端連，不會自動取得尾網或 Mac 私網。個人 [Dot](https://learn.chatgpt.com/docs/dots/computers-and-apps) 看環境與外掛權限，[ChatGPT 支援自訂 MCP／隧道](https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt) 不足以證明這個 Dot 能直接接任意 stdio 或私人端點；OpenAB [Dot 實驗](https://github.com/openabdev/openab-sb/blob/main/docs/dots-refarch.md) 不算官方個人 Dot 派工 API。[Muse Code](https://dev.meta.ai/docs/muse-code/extending) 有本機及 HTTP；[一般 Muse](https://www.meta.com/help/superintelligence/1687253048996149/) 的自訂 connector 不能當本機 stdio 支援。[Cairn 自家的接線指南](https://cairn.ink/guide) 列了 Dot 外掛與 Muse 遠端 Streamable HTTP／OAuth 的可試路徑，另見 [Muse 開發者指引](https://platform.muse.ai/docs)；作為下一輪驗證清單，不當成 Boss 帳號已開通。上述均為文件能力，尚未驗 Parley 互通。

## 3. S2 之上的兩種遠端入口
1. **Parley 對 Parley：不讀內文的中繼。** Mac 主動向固定總機建立 WSS；手機連固定 HTTPS/WSS，兩端不開路由器入站埠、不必強制裝 Tailscale。延用 S2 的裝置配對、世代、撤銷、停止及失聯不重送；不把 S2 橋接金鑰當公用 MCP Token。兩端各持短效 relay 券，綁總機受眾、匿名路由、裝置與方向；端到端另用獨立配對金鑰保護封包，包含方向、版本、世代、請求 ID、序號及時效。總機只轉有界密文，不留正文／密文離線佇列；最小化保留的狀態與計數，不記 token、請求本文或 URL 參數。連線與封包大小等中繼資料仍可見。撤銷後 Mac 端立即停止流與拒送，以授權世代複核遲到封包；斷線用短租約關閉，不能抹除對方已收到的資料或保證上游不扣款。總機要部署及維運，不承諾 NT$0。
2. **通用外部 MCP：分開的受信任 HTTPS 端點。** 依 [MCP 2026-07-28 Streamable HTTP](https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/streamable-http) 與[授權](https://modelcontextprotocol.io/specification/2026-07-28/basic/authorization) 做單端點、逐請求驗版本／來源及方法與工具標頭是否符合 JSON-RPC，明確拒絕未支援協定。以 OAuth＋PKCE、Protected Resource Metadata、固定 resource/audience、短效 Bearer、單議室與逐工具範圍授權，未認證與範圍不足分別拒絕。每次驗憑證，拒絕用身分標頭、其他服務或供應商 token 冒充，也不把客戶端 token 轉交給 Mac、總機或模型；終止端如需通知 Mac，改用內部專用、短效、不可擴權的授權憑據。[MCP 禁止 token passthrough](https://modelcontextprotocol.io/docs/2025-11-25/tutorials/security/security_best_practices#token-passthrough)。**若 HTTPS 終止端能解析 MCP 正文，它就是可見明文的信任邊界**，不能宣稱「盲轉」；要讓總機看不到正文，TLS 必須穿隧到受信任端點，或僅讓原生客戶端使用端到端加密信封。遠端初版只開「選定議室的共享決定」，不開私有口袋、遠端審批或 CLI。

## 4. 切分、預算與離線驗收
S2 基準：核心 559/2,000、UI 8,369/8,370、非 UI 5,160/5,160、橋接 81/160，46/46 授權白名單。下列為增量估算，**不算已核准調上限**；先重用房間授權、既有決策查詢及共用元件，再以 `scripts/check_budget.sh` 實量。核心不帶 HTTP／OAuth／中繼，保留每 Adapter ≤400、橋接 ≤160 與原白名單。
| 階段 | 優先交付 | 增量估計 |
| --- | --- | --- |
| S3a | 本機兩工具＋提案收件匣，先驗原句來源、議室隔離及本人核准。 | Core +0–80（計入非 UI）；非 UI +250–400 含測試；UI +80–160。 |
| S3b | 既有「記憶與裁決」加主題圖與收據；以測試客戶端驗單一、唯讀遠端 MCP。評估是否需要開本機私袋。 | Core +0–30；非 UI +200–350；UI +60–100。 |
| S3c | 盲轉原型，獨立成本、隱私及互通審查；通過才討論部署。 | Core 0；非 UI +250–450；UI +40–100。不計商用維運。 |

**離線必驗：** 同名兩房、跨席／越權舊版本與被撤回來源拒讀；來源原句可跳轉，已取代版本與未解異議都保存；重複／取消提案沒有重複寫入，引用偽 ID 絕不能拍板；假 token 錯 audience／scope／issuer／過期／Origin／協定的拒絕；交換裝置、重放、錯序、改 nonce 與目的地拒收；撤銷中斷雙向流，失聯不補送；惡意／越權內容不被當指令、日誌與總機不含正文或憑證。以合成資料，先跑本機 stdin/stdout，再跑記憶體／回環測試。兩個真客戶端的手動互通、簽署、TLS 端點、真機與真服務另驗。
