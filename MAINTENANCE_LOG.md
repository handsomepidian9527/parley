## [2026-12-15] Auto-Relay｜有上限的離線接力與增量黑板

- 以 `ad4766e` 線性追加。開發者模式中的接力預設關閉，啟用仍須逐次開始，限制 2–5 跳；可立即中止、無有效點名可提前結束、到上限必停。自動接力只用離線模擬與假 CLI，禁止連真實模型、外送私有口袋或自動拍板。未上線公開隧道；現有人工核對、來源撤回與供應商邊界保留。
- [接力與隧道研究](docs/RELAY_AND_TUNNEL_STUDY.md)；[增量提示詞與快取實驗](docs/TOKEN_DEBATE_PROTOCOL.md)。固定繁中 10 輪估計輸入：全文 23,518 → 舊群組指標 8,572 → 增量 8,382（比既有少 2.22%，比全文少 64.36%）；同席相同前綴 UTF-8 比例 13.10% → 43.70%。極短 2 跳估計反增 5。這是離線固定測資，不是供應商用量、快取命中或帳單。
- 三審通過產品／介面／資安精確樹 `bc03ae0a4109d3fb9bd8c126e1c234470d3572aa`。分段確認 Rust 21/21、Python 5/5、授權 46/46、Swift 全回歸（含 3/5 跳、停止、舊結果丟棄、跨席隔離、Mac 本機 MCP、HTTP 與假 CLI）。建置驗證環境的沙盒曾拒絕 Mac 的 Mach IPC，未改程式；只對合成測試開放所需本機權限後通過。XcodeGen 因去識別環境缺使用者名稱中斷，從同一隔離專案接續成功，並非宣稱單支驗證腳本一次退出 0。
- Mac、重建 iOS 模擬器及原 iOS 工程副本均 BUILD SUCCEEDED（編譯警告／錯誤 0；CoreSimulator 系統服務另有診斷）。保存簽署設定與 iOS 裝置／模擬器兩份 arm64 切片；未簽署或啟動實機。隔離線數 UI 9,619／9,619、非 UI 6,780／6,780、Core 680／2,000、橋接 81／160、各 Adapter ≤400，無新增依賴。U2 預設畫面 62 張重繪位元相同，另有 56 張合成接力圖。
- 本機證據：`.build/parley-auto-relay-evidence-20261215/`（含舊失敗驗證與分段重跑、預覽、雙切片、來源 patch、SHA-256）。未外送正文、使用真實帳號／金鑰或付費 API，未推送遠端。

## [2026-12-14] U2｜先記決定，再把重點帶走

- 從 `bbe73f5` 線性追加。從 [10 秒首次體驗](docs/SIMPLE_CHECK.md) 開始，可不登入直接試「記下第一個決定」和「複製重點帶去別的 AI」。「討論」的「連接 AI」直達對應頁，關閉後再開設定仍回完整清單。僅為系統所寫的舊工具筆記在一般模式換白話作者；開發者模式、同名本人紀錄與原始收據不改。同步 [Android 移植規格](docs/ANDROID_HANDOFF.md)，不是 Android 交付。
- [靜態預覽](docs/previews/simple/) 新增 `u2-*` 86 張：Mac 1280×800 38 張、手機 393×852 28 張、320×694 20 張，含深淺色、加大文字、先前工具提案與兩種模式。由 SwiftUI 以合成資料產出，系統控制項以靜態等效示意，不是實機截圖；真實首次使用者耗時、鍵盤、旁白與系統剪貼簿、登入及帳單仍待本人測試。
- 產品樹 `5bf76531`。離線 `scripts/verify_m0.sh` 全數通過：Rust 18/18、Python 5/5、授權 46/46、Swift 流程含分享、同名來源、核對與撤銷、假 CLI、本機 stdio/IPC 及記憶體 HTTP。個人金鑰只用 `DeviceVault.fixture()`，不動真實鑰匙圈、對外帳號或付費 API。Mac 與兩份 iOS 模擬器工程（現有工程副本和重建驗證版）Debug 各 0 警告、0 錯誤；非 Debug 的 Mac 與 iOS 另做嚴格型別檢查。原專案設定與雙切片不變。UI 9,114/9,116、隔離樹非 UI 6,035/6,037（包含工作樹指標一行）；沿用 U1 上限，無放寬。
- 個人直連仍限開發版。讀不到帳單上限時每次都要確認，首次外送提示與隱私保護保留。Mac 的 ChatGPT 登入僅驗身分，不是發問或轉用金鑰的通道。

## [2026-12-14] U1｜先記重點，再找 AI 討論

- 從 `7e65c54` 線性追加。預設以話題、現在的決定、以前的決定及不同意見為主；可先看不入庫的範例，或直接記事、標為決定／不同意見，再把同一話題可分享的重點複製為五行文字。按複製只寫入剪貼簿，不呼叫模型。點「討論」才找夥伴，點頭像可私聊。
- 「設定 → 開發者模式」預設關閉。開啟時才顯示進階工具、連線與核准詳情。舊草稿、舊選擇和送出路徑會重查；Mac 分享中須先停止，關閉模式不刪配對或憑證。個人測試版可將自己的金鑰存於本機後明選加入話題，不自動送出；費用不明時仍須逐次確認。ChatGPT 測試登入不能用訂閱發問。操作見 [第一次用](docs/USER_SMOKE_TEST.md)。
- 產品樹 `79eb2eac`：`scripts/verify_m0.sh` 離線回歸通過，Rust 18/18、Python 5/5、依賴與授權 46/46、Swift 全套含五行交接、跨房／私有隔離、舊進階路徑、MCP、橋接及假 A/B/G。新增金鑰測試只用記憶體 `DeviceVault.fixture()`，不讀寫系統鑰匙圈。Mac、原 iOS 工程副本及重建 iOS 驗證工程 Debug 編譯皆 0 警告、0 錯誤；非 DEBUG 雙端型別檢查通過。原工程簽署設定及裝置／模擬器兩份切片逐檔一致。未測真帳號、付費 API、實機操作或真人 10 秒上手時間。U2 待修：舊版收錄的工具提案仍可能在一般模式顯示技術性系統署名。
- [雙模式預覽](docs/previews/simple/) 共 48 張，Mac 1280×800、手機 393×852 各 12 景、雙色。為 SwiftUI 合成範例，不是裝置截圖；原生開關等系統控制項在靜態預覽用等效示意，App 仍用原生元件。外殼實量 UI 9,116（+371，保留進階流程並隔開精簡入口、資料邊界與預覽），隔離樹非 UI 6,037（+82，均為回歸測試；含工作樹指標 1 行）。上限與超限測例同步按實量調整。Core 559/2,000、Claude／Kit／AGY 89／106／59（各 ≤400）、ABI 81/160，無新依賴。

## [2026-12-14] S3b｜主題決策地圖、來源收據與單室唯讀 HTTP 離線驗收

- 自 `d28a0e85` 線性追加。在 Mac／iPhone「記憶與裁決 → 主題決策地圖」查看決策取代關係、衝突與未解異議，點收據看作者類別、時間、未驗證來源及版本，再跳回原句。地圖只投影同室可見的共享內容；專線、私有筆記、已撤回來源及其依附內容不可見。切換或變更後重新核對來源，不另存正文。衝突僅供本機查看，不擴大 S3a 的對外範圍。
- 只在驗收程式加入 [Streamable HTTP 合約測例](docs/MCP_HTTP_FIXTURE.md)。重用 S3a 解析器與同一份共享投影，只列 `recall_decisions`。記憶體中以臨時 ES256 金鑰簽合成授權，驗過 44 個拒收情況與撤回前後讀取，另以 127.0.0.1 臨時埠完成一次 POST／JSON 往返。沒有轉交權杖、外連、真實登入、部署、私有口袋工具或遠端 CLI。未驗真 OAuth、TLS、外部客戶端及實機；S3c 未啟動。
- 整合產品樹 `3758904c`：`scripts/verify_m0.sh` 通過，Rust 18/18、Python 5/5、依賴與授權 46/46、Swift 全回歸（含合成議室的 stdio ↔ Mach IPC ↔ Desk）通過。原 Mac、原 iOS 專案副本與重建的 iOS 驗證專案皆 BUILD SUCCEEDED，0 警告、0 錯誤；原專案設定和 XCFramework 的裝置、模擬器兩份 arm64 切片逐檔一致。16 張深淺色圖來自 Mac 上 SwiftUI 靜態渲染，非實機截圖。操作見 [本人驗收](docs/USER_SMOKE_TEST.md)。
- 外殼有效行數按實量同步超限測例：UI 8,745（+98）；隔離樹非 UI 5,955（+350，含測試及工作樹指標 1 行）。Core 559/2,000、Claude／Kit／AGY 89／106／59（各 ≤400）、ABI 81/160。無新依賴。

## [2026-12-14] S3a｜Mac 本機 MCP、來源收據與只入匣的提案

- 從 `130a6a0` 線性追加。Mac「記憶與裁決 → 本機 MCP」預設關閉；只對當前議室授權 10 分鐘。獨立 `parley-mcp` 以 stdio 接收要求，經短效 AES-GCM 本機 Mach IPC 交給運作中的 Desk；本身不開 Vault、網路或外部 CLI。不信任客戶端自報身分。
- `recall_decisions` 只讀共享現行／歷史決定及未解異議的有限摘錄與收據。選配 `propose_memory` 在同一授權內冪等，只入待核對匣；人可拒絕或只保留本機筆記。沒有拍板、刪改、私有口袋、遠端或執行工具。詳見 [接線三例](docs/LOCAL_MCP.md) 與 [本人驗收](docs/USER_SMOKE_TEST.md)。
- 整合產品樹 `095affba`：`scripts/verify_m0.sh` 通過，Rust 18/18、Python 5/5、依賴與授權 46/46，Swift 原有與新增離線回歸全過。實際子程序從 stdio 經 Mac IPC 到真實 Desk/Rust，使用隨機合成授權和測試議室；驗過兩版協定、同名隔離、舊收據撤回、換房、到期、偽造來源、重送、只讀及錯誤日誌。八張合成 Mac 深淺色畫面未顯示授權碼。尚未驗真人輸入、安全提示窗操作、三家客戶端、原廠帳號或簽署發行環境。
- 重建的 iOS 驗證專案與原 iOS／Mac 專案副本皆 BUILD SUCCEEDED，編譯警告與錯誤均 0。沙盒初次編原 iOS 副本另見 CoreSimulator 服務診斷，使用本機服務重驗乾淨。雙原專案設定及 XCFramework 兩份 arm64 切片逐檔相符，不碰簽署、實機或遠端。
- 重用既有投影、儲存和輸入過濾。有效行數 UI 8,647（包含 App 內授權、加密 IPC 與資料投影，不只面板）；非 UI 隔離樹 5,605（含 helper 236、兩套新增離線測試及工作樹指標 1 行）。外殼上限依此實量同步超限測例。Core 559/2,000、Claude／Kit／AGY 89／106／59（各 ≤400）、ABI 81/160，無新依賴。

## [2026-12-14] S2｜裝置配對、個人直連與方案演練（部分驗證）

- 私人橋接預設關閉，僅 Mac 127.0.0.1，供本人以私人 Tailscale Serve HTTPS 轉接。單次配對碼 2 分鐘，裝置憑證最長 90 天，Mac 可撤銷。只接本輪文字與核准資料、每次先核對；A、B 回覆為模擬，不能遠端執行 CLI 或使用訂閱。睡眠／失聯不重送也不轉付費通道。
- 開發版可自行選擇用本機 API 金鑰直連 OpenAI 或 Anthropic，逐路確認、獨立計費。ChatGPT 僅提供單次登入驗證與示例，未證實工作區、方案額度及扣點限制。AGY 離線演練不啟動工具，未排除 Hooks 等風險；兩者實際方案發題仍關閉。
- 產品樹 `a1e95705`：完整驗證通過，Rust 18/18、Python 5/5、依賴方向與授權 46/46，Swift 含兩種直連合成串流、12 種異常、方案限制與既有安全回歸。合成鑰匙圈在記憶體及 Mac 真實 loopback 暫埠驗過雙裝置、重開恢復、防重播、傳輸中撤銷；不是外網、真模型、簽署鑰匙圈或手機實測。
- 重新產生的 iOS 驗證專案、原 iOS 和 Mac 專案副本皆編譯成功，編譯器 0 警告／0 錯誤；CoreSimulator 服務仍有環境診斷。原簽署設定及 XCFramework 雙切片未動。28 張合成畫面供審閱，未連真帳號、設置 Serve、呼叫付費 API 或安裝裝置。
- 共用鑰匙圈、核准和串流判讀後，僅調整外殼上限並保留超額測例：UI 7150→8370（實測 8369）、非 UI 4800→5160（5160）。Core 559/2000、Claude／Kit／AGY 89／106／59（各 ≤400）、ABI 81/160。上手與未驗事項見 docs/USER_SMOKE_TEST.md。

## [2026-12-14] S1｜流暢對話、逐席顯示與停止

- 從 `7988f41` 接續。先核對專案根目錄的 Xcode 快取，只移除已比對內容且未占用的兩個快取檔及空目錄；原行數檢查由 UnicodeDecodeError 恢復正常。舊工作樹與實驗未動。
- 預設流暢：本機模擬可直接聊。首次閘道外送仍核對，明示同意且整批完成才在本次開啟期間、同室同席同通道同引文與預留範圍內沿用；嚴格模式、轉述、私袋、Git、CLI 及達到提醒門檻仍逐次核對。單人和群組共用敏感格式檢查，並非萬用機密偵測。停止只丟棄未完成片段；不自動重送，不承諾退費。
- OpenAI Responses／Anthropic Messages 採明示 SSE，保留舊單次 JSON。Claude helper 可逐段顯示；AGY 正式派送仍關閉，僅以替身驗證純文字、`end_turn` 與綁定複核後回放。Swift 改用啟動前註冊退出通知及限時收尾，解決離線三席讀到 EOF 後卡住的案例。修正後初步合成探針連續 12 批各 3 席完整收件，不代表已驗真帳號。
- 整合程式樹 `710e9e1f`：`scripts/verify_m0.sh` 全過，Rust 18/18、Python 5/5、依賴方向與授權 46/46、Swift 橋接／單人敏感字串／三席合成串流／取消及原有流程通過。原 Mac、既有 iOS 模擬器目標和另產 iOS 專案均建置成功，編譯警告與錯誤 0；另見 CoreSimulator 服務診斷。兩原專案簽署設定、兩份 arm64 切片逐檔不變。24 張為合成 SwiftUI 快照，未操作實機、真人登入、供應商或付費服務。
- 共用核對、事件轉送、稽核與測試流程後，新增雙協議串流、停止與負例仍超過原外殼上限；只調整 UI 6800→7150、非 UI 4000→4800。隔離樹實測 UI 7149、非 UI 4800（含工作樹指標一行）；核心 559/2000、共用 Adapter 106/400、Claude 89/400、AGY 59/400、橋接 81/160。驗收、協議與移植說明分別追加至 `docs/USER_SMOKE_TEST.md`、`docs/GATEWAY_HANDOFF.md`、`docs/ANDROID_HANDOFF.md`。本機證據：`.build/parley-s1-evidence-710e9e1f/`。

## [2026-12-14] Mac 本人驗收｜ChatGPT 單次登入核對與 AGY 離線拒送

- 基準 `6e7a2ad`。清理前先分開備份兩棵 SIWCLab 及診斷；只移除 1 棵已封存工作樹與 101 組閒置建置快取。該階段 `.build` 由 44G 降至 29G（du 差約 14.49 GiB，未計後續建置，不代表實體可用空間），main、原有分支與標籤未動。
- Mac「連接模型」增加 ChatGPT 本人手動登入驗證，僅核對當次簽章、身分與授權，不驗工作區、不判斷剩餘額度或斷額，不派送也不回落 API。AGY 維持單帳號、預設拒送；離線按鈕只核對鎖定，替身通過不能證明真實 Hooks 或既有核准規則安全，沒有解鎖開關。本人登入、Claude A/B、AGY 驗收步驟接在 `docs/USER_SMOKE_TEST.md` 原文後。
- 聯合來源樹 `3deee80c`：`scripts/verify_m0.sh` 退出 0；Rust 14/14、Python 5/5、依賴方向與授權 46/46、Swift 橋接與流程、群組 17＋11＋16、原生 RS256 合成驗章與出貨 helper 離線回歸通過。另照驗收單重跑 1 項替身測試通過。補充混測：真 Rust FFI 與合成驗章正反例同程序，AGY、A＋AGY、A＋B＋AGY 都在派送前拒絕；8 張 SwiftUI 靜態圖，不是點擊實測。
- 非 UI 4000/4000（含工作樹指標）、UI 6800→6798/6800、核心 559/2000、Claude 25/400、AGY 51/400、共用 Adapter 106/400、橋接 81/160。原 Mac、原 iOS 模擬器目標與另產 iOS 專案均建置成功，編譯警告／錯誤 0；另有 CoreSimulator 服務診斷，未啟動實機或模擬器。原專案簽署設定、兩份 arm64 切片逐檔不變。不含真帳號登入、供應商請求、扣款或上架驗證。聯合證據保留在本機 `.build/parley-ab-evidence-3deee80c/`。

驗證結果只寫實際執行過的結果；程式已寫但未實測的項目一律標明未驗證

## [2026-12-14] Gemini App／網頁｜每間議室的手動本機回覆串

- 基於 `145b9fc`。僅由人自行輸入或選貼一句、核對本機議室與原文、再次確認後保存。資料在原有受保護檔案中的獨立可選欄位，按專案、議室、主題分隔，每筆只有隨機識別與文字。未加任何席位、引擎、API、剪貼簿讀取、權限或對外派送。既有 Dot 交接另按專線保存。共用呈現與正式測試情境以保留所有原先斷言及行數上限。
- 相對於 `.build/gemini-manual-worktree/`：`.build/logs/full-SvAR7c` 退出 0，Rust 14、Python 5、46/46 授權、Swift 完整離線測試與出貨 helper 通過。非 UI 4000/4000（含工作樹指標），UI 6794/6800、C ABI 81/160。原案副本 `.build/direct.RW2Pr8/build.log`、隔離 iOS `.build/logs/simulator-20261214T112655-97615.log`、Mac `.build/mac-target.YtOGPo/build.log` 成功，編譯器警告／錯誤 0/0；CoreSimulator／XPC 仍有服務診斷。原簽署、雙切片、單場景、隱私檔另核。
- 拒收錯誤格式、分享連結、取消、逾時、改稿、改席、換室與重播；重開、刪除及清除皆用合成資料。全員核對仍是原席位，逐路內容、交接和匯出預覽不帶回覆。`.build/logs/gemini-render.1ZteVY` 另驗保留原草稿、與 Dot 同室分隔、移除席位仍可查看及清除。[靜態預覽 20 張](docs/MORNING_REVIEW.md)，總索引 361 張；`.build/logs/legacy-render.L4uazX` 在隔離目錄重跑 138 張既有情境。未驗系統選單、實際貼上、實機、帳號或模型。

## [2026-12-14] 無障礙｜盲讀揭曉與本批收件

- 基於 `db1154e`。A、B 標題僅在揭曉後帶署名；正式 iOS 和 Mac 目標請求將 VoiceOver 焦點移到揭曉提示。收件比例沿用可見回條的驗證結果，另提供自然語句。僅調整顯示、合併等價字級分支和按鈕初始化；沒有變更盲讀條件、核准流程、儲存或派送。
- 以下相對於 `.build/blind-focus-worktree/`：`.build/logs/full-B3a2D6` 退出 0；Rust 14、Python 5、授權 46/46、Swift 離線與出貨 helper 通過。非 UI 4000/4000（含工作樹指標）、UI 6800/6800、C ABI 81/160。原案副本 `.build/direct.AXWrwH/build.log`、隔離 iOS `.build/logs/simulator-20261214T111130-93343.log`、Mac `.build/mac-target.a1e8L9/build.log` 成功；編譯器警告／錯誤 0/0，另有 CoreSimulator／XPC 服務診斷。原簽署、雙切片、單場景和隱私檔已比對。
- [大字靜態圖 32 張](docs/MORNING_REVIEW.md)，索引 341/341。`.build/logs/focus-render.rANqK6` 與 `.build/logs/legacy-render.kllYio` 分別量測放大和普通字級的控制項樣式，後者重跑 92 張歷史情境。無頭渲染器會漏畫掛有即時焦點的提示文字，因此靜態圖未掛該焦點；未實測 VoiceOver、鍵盤、實機或真實模型。

## [2026-12-14] 議室｜同批雙席盲讀

- 基於 `32b1ea9`。沿用本次開啟的收件核對，只有兩個獨立請求、兩張完整回條、同一原問、相同的可分享引文及相符的席位身分才給入口；只留本次校驗指紋，不存回答副本。保留舊助手配對；移除僅供 macOS 舊圖的 Composer 裡用不到的 iOS 重複分支，真實輸入、核對、派送與貼上權限不變。
- 相對於 `.build/pair-check-worktree/`：`.build/logs/full-3QqSFU` 退出 0，Rust 14、Python 5、授權 46/46、Swift 離線與出貨 helper 通過。非 UI 4000/4000（含工作樹指標）、UI 6800/6800、C ABI 81/160。原案副本 `.build/direct.ulWRpY/build.log`、隔離 iOS `.build/logs/simulator-20261214T110205-89787.log`、Mac `.build/mac-target.JnBqGn/build.log` 均建置成功，編譯器警告／錯誤 0/0，另有 CoreSimulator／XPC 診斷；簽署、雙切片、單場景和隱私檔已核對。
- [16 張靜態圖](docs/MORNING_REVIEW.md)，索引 309/309。`.build/logs/batch-render.EE5lu7` 實驗取消、核准、隨機順序、署名、異動失效、合成引文刪除和存檔不變；`.build/logs/compatible.WEYopk` 補驗無引文初次雙席及舊流程。僅遮署名，不保證匿名；無實機互動、登入、真模型或付費測試。

## [2026-12-14] 議室｜決定更新後對照回覆的兩條原句

- 基於 `0993587`。只讀當席回條中核對時唯一現行決定，對回同議室共用紀錄中已被直接取代的舊句與唯一現行的新句。不按文字相似度或時間比對，不修改回答、不判定失效。缺原文、待裁決、間接或合併取代、私人脈絡、Git 或轉述不加對照。沿用原句定位與篩選，合併重複的編輯錯誤顯示和按鈕包裝，沒有新增派送、儲存、權限或相依套件。
- 以下相對於 `.build/decision-check-worktree/`。整合 `.build/logs/full-MdSuJ7` 退出 0：Rust 14、Python 5、授權 46/46、Swift 離線流程及出貨 helper 通過。GroupFlow 沿用原核准批次，另驗現行與歷史不混、換房、受保護回覆、連結、轉述、私人衝突、刪除、草稿與檔案內容不變。非 UI 4000/4000（含工作樹指標）、UI 6800/6800、C ABI 81/160。原 iOS 工程副本 `.build/direct.93Yy4f/build.log`、隔離 iOS `.build/logs/simulator-20261214T105048-87001.log`、Mac `.build/mac-target.jpyLF3/build.log` 均建置成功，編譯器警告／錯誤 0/0，另有 CoreSimulator／XPC 服務診斷。原簽署、雙切片、單場景及隱私檔核對通過。
- `.build/logs/decision-render.kX6JRX` 實際更新同一條合成決定、檢查新舊識別、角色篩選、重開及缺證據不顯示。[雙平台淺深 16 張](docs/MORNING_REVIEW.md)，含歷史索引 293/293。SwiftUI 靜態圖與定位 ID 不等於實機捲動或 VoiceOver 互動；無真資料、帳號、網路或收費。

## [2026-12-14] 入門｜兩席試用與連接指引

- 基於 `0f9cc93`。初始空議室可點名既有兩席、先填一題可改的範例，不碰現有草稿或自訂配置。沿用原核對卡，確認才記錄一問兩則本機模擬。設定區分純離線、測試與正式 API 閘道、Mac 工具及 AGY 停送；不查登入或配額。共用清除引用控制、合併等價按鈕標籤與測試初始化，不調整治理、核准、派送或儲存規則。
- 以下相對於 `.build/first-try-worktree/`。整合 `.build/logs/full-XzYoc8` exit 0：Rust 14、Python 5、46/46 授權、Swift 離線流程（Desk 24）及出貨 helper 通過。非 UI 4000/4000（含工作樹指標）、UI 6800/6800、C ABI 81/160。原 iOS 工程副本 `.build/direct.iVkUzg/build.log`、隔離 iOS `.build/logs/simulator-20261214T104020-83146.log`、Mac `.build/mac-target.ThKSW5/build.log` 編譯成功，編譯器警告／錯誤 0/0，另有 CoreSimulator／XPC 服務診斷。原簽署與雙切片一致，單場景及隱私檔已核對。
- `.build/logs/try-render.wANQ8D` 已驗原草稿、專線、私密與自訂席位保護，取消或改稿後舊卡沒有新資料檔或回覆，重新核對確認後有兩份本機模擬回覆，重播和重開沒有增加。[雙平台淺深 20 張](docs/MORNING_REVIEW.md)，含歷史索引 277/277。靜態 SwiftUI 非實機；無真網路、帳號、付款、鍵盤或 VoiceOver 互動驗證。

## [2026-12-14] 議室｜送出前通道與本批回覆

- 基於 `66451d8`。輸入旁依點名／專線席位顯示通道，不查登入。原派送返回後才在記憶體以議室、提問、批次、版次、請求、席位核對回條，僅記識別與核准席數，不新增送出、儲存或重試。結果附在該批最後一份符合的回覆；缺少回條不推論帳務。專線、附私筆或 Git 的整批不列。重開、無證據或刪除關聯後不推算。
- 以下相對於 `.build/received-worktree/`。整合 `.build/logs/full-nKEIjE` exit 0：Rust 14、Python 5、46/46 授權、Swift 離線流程（含三席、私有脈絡排除）和出貨 helper 測試皆過；替舊案例共用等價檢查，非 UI 4000/4000（含工作樹指標）、UI 6794/6800、C ABI 81/160。原 iOS 工程副本 `.build/direct.KrJS1O/build.log`、隔離 iOS `.build/logs/simulator-20261214T093800-77100.log`、Mac `.build/mac-target.cUBciW/build.log` 均建置成功，編譯器警告／錯誤 0/0。CoreSimulator／XPC 仍有服務診斷。原簽署、雙切片、單場景及隱私檔核對通過。
- `.build/logs/received-render.YbAL3V`：實際三席本機模擬與合成 2/3，另驗重複、錯批／席／原句／請求、延遲、刪除、專線與重開，不多發請求、計數前後本機檔相同。[雙平台淺深 20 張](docs/MORNING_REVIEW.md)，含歷史索引 257/257。通道草稿未送出。靜態 SwiftUI 非實機；無真網路、帳號、付款或 VoiceOver 互動驗證。

## [2026-12-14] 本機閱讀｜舊助手同題盲讀與交接輸入

- 基於 `0584320`。既有同題另一答保留跳原句，另可開啟暫時的 A/B 面板；只記本次配對識別與隨機次序，揭曉時只顯示原作者，不投票、不建立決定。只支援已有的舊助手配對，不適用 @ 批次或專線。舊預覽器改用現行 Bubble，無需兩套訊息版面。Dot 交接改以短句為主、JSON 另列進階說明，增加本機筆數及刪除的可及性序號，未變更解析、派送或權限。
- 以下路徑相對於 `.build/blind-reading-worktree/`。`.build/logs/full-OJOleK` 退出 0。Rust 14、Python 5、授權 46/46、Swift 完整離線回歸與封裝 helper 測試通過；新增原配對、不同引文、揭曉不換位、刪除及私有回覆隔離檢查。沿用測試夾具並合併重複渲染；非 UI 4000/4000（含工作樹指標），UI 6767/6800，C ABI 81/160。
- 原 iOS 工程副本 `.build/direct.aqpLhg/build.log`、隔離 iOS `.build/logs/simulator-20261214T083908-72522.log`、Mac `.build/mac-target.O7tuAw/build.log` 均成功，編譯器警告／錯誤 0/0；服務層仍有 CoreSimulator 與 XPC 診斷。原工程、簽署、雙切片及三份隱私清單已核。`.build/logs/blind-render.HBX4TO` 另驗缺失原句、異題、專線與批次排除，渲染[盲讀 12 張及交接 16 張](docs/MORNING_REVIEW.md)，含歷史索引 237/237。合成資料與 SwiftUI 靜態圖，不代表實機、VoiceOver、帳號或模型驗收。

## [2026-12-14] 專線｜手動加入 Dot 交接

- 基於 `8257d5c`。只在現有 1:1 專線手動貼入，文字與 v1 JSON 都視為未驗證的資料。預覽鎖定當前議室／席位／版次與輸入原值，五分鐘內單次確認才寫入專線隔離欄位。只留 ID 與核對過的短文，不是可呼叫的席位或個人 Dot API。[16 張 SwiftUI 合成圖](docs/MORNING_REVIEW.md) 與歷史索引共 225/225；[本人短驗收](docs/USER_SMOKE_TEST.md) 是待辦而非驗證結果。
- 以下路徑相對於 `.build/dot-manual-worktree/`。`.build/logs/full-Pe00B4` 退出 0：Rust 14、Python 5、46/46 授權、Swift 回歸、R2 出貨 helper 與獨立假 CLI 均通過。DotHandoffFlow 實跑 13 種拒件、取消、過期、改字、換席／版次、確認重播、重開、跨案同名同席、保留兩則原草稿、請求與交接摘要隔離、取消刪除及確認刪除。共用測試環境與驗證命令，未減預算或省略套件；非 UI 4000/4000（含工作樹指標），UI 6777/6800，C ABI 81/160。
- 原 iOS 工程副本 `.build/direct.r8bf5w/build.log`、隔離 iOS `.build/logs/simulator-20261214T082618-69223.log`、Mac `.build/mac-target.NSFNl4/build.log` 皆建置成功，編譯器警告／錯誤 0/0；另有 CoreSimulator、XPC 等服務診斷。原工程與簽署、雙切片雜湊、單場景、三份隱私清單已核。渲染 `.build/logs/dot-render.FGD3FW` 是實際 SwiftUI 靜態內容；未驗 GUI、真機、帳號、剪貼簿互動或供應商。AGY 正式派送仍禁用。

## [2026-12-14] 口袋｜從私有筆記反查核對紀錄

- 由 `4051a5a` 續作。只有全批核准後才以本機口袋索引記錄當路未折疊的筆記 ID，和提問一起保存。索引只保留批次／請求／提問／筆記識別碼、時間、當時引擎與專線／模擬狀態，沒有正文副本。查閱時重新限定當前專線，從留存原句及逐路回條還原。未替舊資料補造歷史。[12 張合成案例圖](docs/MORNING_REVIEW.md) 與既有索引 209/209 已核對。
- 驗收路徑相對於 `.build/reflect-worktree/`。`.build/logs/full-g1G5Nx` 通過 Rust 14、Python 5、授權 46/46、完整 Swift 回歸與封裝 helper 離線測試。新增 ReflectFlow 測取消、未勾、重播、同名新席、改綁、跨案、重啟、刪除、清空；`.build/trace-scope.c4ac2G/result.log` 另驗雙席共享核對、超量不附、獨立回看、公開檢視／回條／交接無新增索引、刪除後重開。非 UI 4000/4000（含工作樹指標），UI 6597/6800，未改預算。
- 原 iOS 工程副本 `.build/direct.3sBy6k/build.log`、隔離 iOS `.build/logs/simulator-20261214T081555-66139.log` 和 Mac `.build/mac-target.3Ny09z/build.log` 均建置成功，編譯警告／錯誤 0/0，服務層另外有 CoreSimulator 等診斷。原工程、簽署設定、雙切片及三份隱私清單已核。圖取自 `.build/logs/reflect-render.0SnPFi` 對應的 SwiftUI 靜態渲染；未測真機、GUI、帳戶或模型。未做外部交接。

## [2026-12-14] 功能 R2｜Mac 分身、Git 摘錄和個人閘道

- 從 `794588b`（`parley-func-r1`）分開實作 Mac 與個人閘道，再於隔離工作樹 `.build/r2-mac-worktree/` 合併驗收。下列記錄路徑相對於該工作樹。新入口和 [22 張明暗圖](docs/MORNING_REVIEW.md) 由 `.build/logs/r2-render.74J0tZ` 產生，既有 175 張保留，索引 197/197。SwiftUI 靜態內容不代替原生視窗、VoiceOver、選檔、鍵盤、實機或帳戶實測。
- `bash scripts/check_mac.sh` 以合成 Git 專案與假 Claude A/B 走 Desk → 真 Rust 核准 → 封裝內 helper，驗證共用摘錄一致、各席私有標記互斥、路徑失聯／改指／巢狀拒絕、改檔、取消、過期核准與重放防護。核准摘要包含別名、HEAD、摘錄及指紋；只取符合條件的一部分，保守篩選也可能略過含 private 的源檔，不能宣稱完全偵測機密。本機啟動工具不等於本機推論，目標帳號及費用來源未驗。
- 首輪修正：重開僅有 B 或 A 的綁定都能復原正確程式，再加另一席會重新核對；路徑欄補朗讀標籤。AGY 在點名、核對層、實際打包 helper 及固定三路的舊 `parley review` 都停止派送，無默認替代；舊 `preview`、`resume` 保留。拒絕測試確認未啟動假 AGY；另以不進 App 的專用測試程式驗收三路假 A/B/AGY。未把變更 HOME 視作帳號、鑰匙圈或額度隔離，亦未操作任何正式工具或登入。
- [個人閘道 v2](docs/GATEWAY_HANDOFF.md) 分開檢查模式、供應商與費用來源；內建模擬不連線，測試閘道仍會收到本人核准的資料。Mac 同機限定回環位址，手機必須是 HTTPS。以合成輸入跑 Rust 與 GatewayFlow，未開網路、連帳戶、存取鑰匙圈、呼叫模型或驗證真實收費。
- `.build/logs/full-THupXm` 通過 Rust 14、Python 5、46/46 授權及完整 Swift 回歸，含 R1 私有專線和 R2 打包 helper 驗收。兩軌額度按此次授權調整，隔離工作樹含 .git 指標一行，非 UI 3944/4000、UI 6458/6800、核心 559/2000、橋接 81/160、Claude 25、Kit 106、AGY 53（各 400）。
- 未改簽署的原 iOS 工程副本 `.build/direct.N1AhYO/build.log`、隔離 iOS `.build/logs/simulator-20261214T080629-63605.log`、Mac `.build/mac-target.NtPI9b/build.log` 皆 BUILD SUCCEEDED，編譯警告／錯誤 0/0。CoreSimulator 與 SimDiskImage 服務另有 3/17、3/18、1/6 則警告／錯誤，不能當作啟動或真機驗證。核對原工程、兩份 XCFramework 切片雜湊、三份內含隱私清單、單場景設定皆符合預期。

## [2026-12-14] 功能 R1｜議室與人格專線

- 由本機 `5ea2a79`（`parley-native-n4`）續作。[18 張新增圖與操作路線](docs/MORNING_REVIEW.md) 涵蓋同一案例：唯讀共享決定／異議 → 兩席各自工作 → 私有短草稿 → 共同資料只列一次、各路列出私有材料 → 兩個署名觀點。新增席位以引擎＋對話名起名，舊稱呼不改；專線由專案、議室、主題和穩定席位 ID 分開。只複製本機篩過的共享摘要，不複製專線正文；非完整敏感資訊偵測。移除角色不是清除資料，舊私有原件不交給同名新席。
- [核對 v2](schemas/group-v2.schema.json)：公共層只投影符合範圍的分享資料；個人口袋按最近順序取保留筆記及最近兩則草稿，欄名與 JSON 跳脫一併計入 600 單位，不適合的項目只留本機折疊原句。每席在真 Rust preview／approve 邊界核准自己的完整問題、引文和獨立路由；重新勾選令舊卡失效。私有答覆以代號代替共享事件正文，禁止轉述，不進 Markdown。每則摘錄由本機取第一短句，最多 120 字，沒有第二次模型呼叫。模擬固定劇本不讀口袋，僅對先前公開模擬發言的未保留摘句保留示範接力。
- `.build/logs/full-i61BXw` 通過 Rust 12、Python 5、依賴與授權 46/46、Swift 橋接 4、網址 36、隱私 11、閘道 17、手機流程 10、Desk 23、議室 44、原生 20、N3 的 47 和 N4 的 576 組回歸。新增測試包含：同引擎異席、切線與晚貼、跨案、改名與移除重建、重啟、私人連結、600 上限與舊稿折疊、120 字與保留／移除、取消、失效、交接、刪除及全清。另跑 Desk → parley-group → 實際三路 Rust adapter＋假 Claude A／B 和假 AGY；每支假程式檢查標記互斥，刻意複述，再檢查共享 Rust state、Markdown、回條、交接和再轉述沒有帶出私有標記。證據範圍限此流程，不保證模型不會重述，也未驗真實帳號、網路或帳務。
- 原工程 `.build/direct.nfOpLV/build.log`、隔離專案 `.build/logs/simulator-20261214T074354-57020.log`、Mac `.build/mac-target.ONUvmC/build.log` 皆 BUILD SUCCEEDED，編譯警告／錯誤 0/0。CoreSimulator 服務另有 3/17、3/18、1/6 則警告／錯誤，不能當作真機操作。原專案、簽署與雙切片不變；三份內含隱私清單、單場景及圖檔索引 175/175 已核。紙白／石墨是共用 SwiftUI 內容靜態渲染，未驗 GUI、實體 iPhone、原生剪貼簿或輔助使用。
- 第一輪回磨：重開仍可區分自動命名與手改名稱，變更引擎會取消舊核對，有既存口袋時下次預設不帶，須本人再次勾選。管理席位可唯讀回看本室的移除席位，另行提示確認才能單獨清除。補回共享異議的同室公開 note／pin 一跳來源，關聯缺漏照樣停止，不把無關釘選或其他席位加入。核對卡警語前移、專線補選取語意。確認 1:1 和共用雙路對同一公開案例同樣正確、含私人關聯的負例中止。
- 第二輪三位審查人各自檢視最終 18 張靜態圖及對應證據，產品、原生體驗、安全三票 0 Critical／0 Major；僅本機封存 `parley-func-r1`。
- 新增存取隔離、核對 UI、五種畫面、合成測試及 v2 契約超過原雙軌上限；按此次授權同步調整審計與邊界測試。非 UI 3268/3350、UI 5944/6200；核心 559/2000、橋接 81/160、Claude 25、Kit 106、AGY 53（各 400）與授權白名單不變。

## [2026-12-14] Native N4｜紙面議室與會動的霧瓷夥伴

- 從 `d9b0939`（`parley-native-n3`）延續，本版標記 `parley-native-n4`。以 [議室](docs/previews/native/mac-memory-light.png) 和 [主持提案](docs/previews/native/phone-crosstalk-dark.png) 看差異：紙白／石墨底、單色主動作、髮絲細邊、亮面雙層柔影與系統材質。對話上限 740 pt、間距 20–21 pt、正文行距 5 pt；角色旁明列來源，按秒數及引文數可查核准。「核對並點名」只開核對卡；未變更 Rust、派送、個人閘道及本機 CLI。原始 [N3 對照方法、64 張新圖和 93 張既有圖](docs/MORNING_REVIEW.md) 已核對檔案，157/157。
- [工坊](docs/previews/native/mac-studio-dark.png) 以原創六輪廓、六種低飽和釉色、四神態與四配件組合。先以 SceneKit 粗糙度 0.72、雙光與陰影試作；SceneView 透過無頭 ImageRenderer 取圖，黑白材質在 23 和 166 pt 各自得到相同像素（`.build/porcelain.FrKXQZ/probe.log`）。改用原生 SwiftUI 多層散射、內側遮蔽、回光與接地影。是立體觀感，非即時 3D 引擎；不據此推論裝置上的 SceneKit 表現。
- 待機上下 ±2 pt、3–5 秒間隔眨眼 120 ms、偶爾歪頭，上限 3°；思考狀態掃視與光暈，回覆及點選工坊展台會以 0.34／0.66 彈簧點頭。展台有拖曳和 Mac 指標互動。減少動態或 App 失焦即改靜態；可見展台、最多三個工具列或等待頭像才用時鐘，歷史與選席清單不長跑。詳 [設計與對比數值](docs/DESIGN_SYSTEM.md) 及 [Android 移植規格](docs/ANDROID_HANDOFF.md)。38 組文字配對（含極端底色材質插值）計算均 ≥4.5:1，屬設計值。
- `.build/logs/full-Bz9VnG`：Rust 12/12、Python 5/5、依賴與授權 46/46。Swift 橋接 4、網址 36、隱私 11、閘道 17、手機流程 10、Desk 23、議室 44（17+11+16）、原生 20 與 N3 的 47 項均通過。含真 Rust Adapter 並行執行三個假的 A／B／G 程式、本機 JPEG 剝除 EXIF、PNG 回讀、反駁與主持接力。N4 新驗舊版無配件與圖片 UUID 回讀、非法配件拒收、576 種組合各自 JSON 往返及 48 pt 像素無重複、100 個時間函數週期、三種不同渲染姿態。像素不同不等於人人都能辨識。
- 原 iOS `.build/direct.XoramT/build.log`、隔離 iOS `.build/logs/simulator-20261214T043604-50197.log`、Mac `.build/mac-target.NN7o0r/build.log` 均 BUILD SUCCEEDED，0 編譯警告／0 編譯錯誤。CoreSimulator 服務另有 WARN／ERROR 依次 3／18、3／17、1／6，未啟動模擬器。未改原專案、簽章或團隊，保留 ios-arm64 與 ios-arm64-simulator；iOS 維持單場景，App、Share、Mac 內含隱私清單皆與對應原始檔一致。有效行數：非 UI 2981/3000、UI 5280/5800、核心 559/2000、C ABI 81/160、Claude 25／Kit 106／AGY 53（各上限 400）。原 5200 行 UI 額度不足以容納霧瓷繪製、互動、語意階層及降耗，按本輪授權調整至 5800 並同步邊界測試，其餘上限未動。
- 第一輪三人各看完 N3 的 52 張和 N4 的 64 張。視覺審退回 Mac 訊息流首卡遭截斷，第二輪改共用列內距，讓現行拍板、點名首列清楚可見。另調整工坊留底、建立表單對齊、淺色思考柔暈，材質覆蓋改 93%，移除選席頁重複時鐘，展台捲出畫面改為靜態。第二輪三位審查者各自覆核最終 64 張，視覺、HIG、回歸安全三票皆為 0 Critical／0 Major。
- 這些圖片來自本機合成情境和 Mac SwiftUI ImageRenderer。[待機](docs/previews/native/phone-idle-light.png)、[眨眼](docs/previews/native/phone-blink-light.png)、[思考](docs/previews/native/phone-thinking-light.png) 為同一套姿態函數的靜態關鍵幀。工具列、表單、選單等含靜態表示。沒有操作 GUI 或實體 iPhone，尚未驗證真機手感、持續動畫、幀率、效能、耗電及輔助技術。未建置 Android、登入、使用真實模型、付費、上架或推送。

## [2026-12-14] Native N3｜軟質夥伴工坊、反駁與主持接力

- 接續 `c711c93`，標記 `parley-native-n3`。共用介面保留原生分欄、工具列與檢查器。[工坊](docs/previews/native/mac-studio-dark.png) 位於開新議室或管理席位 → 展開一席。以 SwiftUI 原創曲線、多層漸層、反光、陰影與眼神營造立體觀感，非 3D 模型匯入。6 種形體 × 6 釉色 × 4 神態；沿用舊 mark，不重寫舊事件。等待時才建立呼吸動畫，減少動態效果開啟時走靜態分支。
- 明選本機 PNG／JPEG，單張 ≤8 MiB、任一邊 ≤8192、≤4000 萬像素。降採樣、重繪後僅留 144×144 PNG 像素必要區塊；照片獨立存一份於本機名冊，範本與請求不攜帶。移除最後一個使用中參照後，原回條退回當時的造型。合成 JPEG 的 EXIF 測試字串在重繪前存在、重繪後不存在，另驗 PNG 回讀、格式／大小拒絕、重開及清除。原檔和系統備份不在 App 刪除範圍內。
- [轉述核對](docs/previews/native/phone-relay-light.png) 保留本機原件，僅將本人選定的同室回覆、作者、原文、識別碼與模擬標記以 JSON 加入本輪問題，並由 Rust 一併計量與核准；不另帶原提問。本人確認一次後，才為這次明列的收件人派送。上輪發言預設關閉，切換即廢止舊核對、重算每路與總額。每路仍有獨立請求 ID、SHA-256 與期限。逾 3,232 估算單位／12,288 bytes 或前景工具輸入逾 4,096 bytes 就停止，不偷刪原句。主持提議只解析同版名單中的完整點名，沒有執行模型文字的路徑。
- [交叉對話](docs/previews/native/mac-crosstalk-light.png) 走真實 Desk／Rust 程式、固定模擬台詞：提問 → 主持建議 → 兩席各自接力 → 前端反駁代碼審查 → 主持收斂。每一步各自核准。回條只追加來源 ID，不複製被轉述原文，刪除後不重建。取消、私有連結、改稿、換席、跨議室、舊核准失效及刪除來源有離線檢查。
- `.build/logs/full-b4SJaQ`：Rust 工作區 12/12、Python 治理 5/5；Swift 橋接 4、privateLink 36、隱私 11、閘道結果 17、手機流程 10、Desk 23、既有議室 44（17+11+16）、原生版 20、N3 新增 47 個斷言均通過。其中 144 種頭像逐一以 SwiftUI 在 48pt 渲染，像素資料有 144 種不同結果，不等於人眼測試。現有三路實際 Rust Adapter 搭假的 A／B／G 程式。依賴及 46 項授權通過。非 UI 2942/3000、共用 UI 4912/5200、核心 559/2000、C ABI 81/160、Claude 25／Kit 106／AGY 53（各上限 400）；僅將共用 UI 上限 4500 改為 5200，同步修改邊界測試以容納工坊、圖像處理與轉述 UI。
- 原 iOS `.build/direct.PySwXr/build.log`、隔離 iOS `.build/logs/simulator-20261214T040827-43652.log`、Mac `.build/mac-target.kdW72b/build.log` 皆 BUILD SUCCEEDED，0 編譯警告／0 編譯錯誤。另有 CoreSimulator 服務 WARN／ERROR 依次 2／11、2／12、1／6；沒有啟動模擬器。原專案摘要與簽章、雙切片保留；三個包內隱私清單均與原始檔相符。
- [完整圖集及驗收路徑](docs/MORNING_REVIEW.md) 與檔案相符：52 張新版及 93 張歷史圖。三位審查者第一輪各實看 52 張。HIG 發現刪最新提問後可能誤選上一批；現依議室記下最新提問 ID，父提問失效或無答時停止附帶，並補刪除後重開測試。另修模式及核准文字、重複作者標籤。第二輪三人分別逐張看完 52/52 張，均為 0 Critical／0 Major；原創輪廓與質感、跨席動線與減少動態分支、核准與圖片隔離均通過內部審查。
- 圖均由合成資料重跑後用 Mac SwiftUI ImageRenderer 產生。原生選單、工具列、輸入框、表單等為靜態表示，不是 App 實機畫面。未操作 GUI、檔案選擇器、動畫、VoiceOver、原生分享、真實登入、付費 API、iPhone、發佈或遠端推送。沒有驗證實際服務的推論品質、帳號隔離和費用。Android 僅更新[交接說明](docs/ANDROID_HANDOFF.md)。

## [2026-12-14] Native N2｜第二輪簽核與離線驗證

- 以 `4f3f8aa` 的修正版畫面覆核。三位獨立審查者第二輪各實看 [40/40 張](docs/MORNING_REVIEW.md)；視覺與 HIG 兩位遮標原創性檢查都通過，隱私與法遵檢查通過，三票均為 0 Critical／0 Major。這是內部判讀與程式審查，不是陌生人測試、Apple 評選或法律背書。
- `.build/logs/full-SrsHmd`：Rust 工作區 12/12、Python 治理 5/5、Swift 橋接 4、privateLink 36、隱私 11、閘道結果 17、手機流程 10、Desk 23 全部通過。既有 44 項議室測試（契約 17、互動狀態 11、流程 16）及新增原生狀態 20 項全綠。含三席本機模擬和三路真 Rust Adapter 並行呼叫假的 A／B／G 程式；沒有驗證真實 CLI 登入、帳務或模型。依賴方向及 46 項授權通過。非 UI 2739/3000、共用 UI 4360/4500、核心 559/2000、C ABI 81/160、Claude 25／Kit 106／AGY 53（各上限 400）。
- 原 iOS `.build/direct.Nz5MxI/build.log`、隔離 iOS `.build/logs/simulator-20261214T034937-39871.log`、Mac `.build/mac-target.hltDfm/build.log` 皆 BUILD SUCCEEDED、0 編譯警告／0 編譯錯誤。另有 CoreSimulator 服務 WARN／ERROR 依次 3／16、2／13、1／6；不代表已啟動模擬器。保留原專案與 Team 設定、ios-arm64 及 ios-arm64-simulator 兩切片，原 iOS 包仍為單場景；App、Share、Mac 包內隱私清單通過檢查且與對應原始檔內容一致。設定內七頁法務說明仍在，未送審。
- [色票規格](docs/DESIGN_SYSTEM.md) 的 12 組 token 與程式一致。對明暗各 25 組不透明文字／底色用 sRGB 相對亮度計算，最低 5.296:1（淺色 verdict／canvas）。這不包含半透明材質、真實系統控制項或互動狀態。新版 40 張、歷史 93 張連結與檔案 133/133 對應。[Android](docs/ANDROID_HANDOFF.md) 是移植說明，未建置。
- 限制：圖為 Mac SwiftUI ImageRenderer 的模擬資料與共用內容，不是 iOS 或 Mac 執行畫面。原生系統列、分欄、表單、輸入與選單以靜態版面表示，不含展開後的原始核准 JSON。未進入真機、GUI、登入、Keychain、真實 API、推送或發布。寬版收件匣捨棄確認、鍵盤避讓、分欄收合、原生分享、快捷鍵、VoiceOver 與大字需人工另測。

## [2026-12-14] Native N1｜議室、席位與決策脈絡

- 從 G3 `f0bcfb9` 接續，封存 `4f3f8aa`／`parley-native-n1`。寬版用 NavigationSplitView、Mac 統一工具列、可收合的 inspector（⌥⌘I），手機緊湊寬度保留原生導航與適應式 Sheet。席位 Popover 收納篩選、主持權與管理；輸入框只留模式選單，@ 才顯示候選。開新議室採三區 grouped Form，沿用席位不帶對話。
- 深鈷藍用於操作、薄荷用於現行拍板、暖陶紅用於異議。夜梟、赤狐、芽芽、金蝶、月兔、潮鯨為 SwiftUI Canvas 自繪剪紙肖像，沿用 mark 和當時快照，不讀相簿。原句可定位、回覆標明「帶入」而非聲稱模型引用；引文與核准保留當輪摘要和路由紀錄。從反對理由另立決定只形成可取消草稿，不擴大曝光，必須本人明選才取代同範圍現行決定。
- 第一輪三人各實看 40/40，兩張遮標原創性檢查均過。HIG 指出一項重大問題：同時裁決 A、B 時若逐句畫箭頭會捏造先後關係。改用 {A,B} → C → D 同層並列，補離線測試。另修 Mac 首屏切字、選取肖像的外框與讀名、自由點名提示、已取代狀態色、反對目標跳轉和寬版收件匣確認視窗的掛載位置。兩輪皆在相同本機專案，未外連服務。

## [2026-12-14] G3｜群聊雙輪複核與終驗

- 三位獨立審查者兩輪都分別看完 [32 張原圖](docs/MORNING_REVIEW.md)，每輪每人 32/32。第一輪抓出手打 @ 無尾空白與整句貼上可能未正確點名、長自動群名無法編輯成員、衝突更新可能誤取代整組，以及 Mac 設定路徑不應隨回條長存。第二輪三位皆報 0 Critical／0 Major。畫面以共用 SwiftUI 與模擬報到流程產生，並非實機點擊測試。現版 32＋歷史版 61，文件連結與實檔 93/93 對應。
- 開頭連續點名以空白分隔、多名去重，有未知名就保留草稿並中止，不能改喚領隊；引述正文不視作點名指令。編輯群組不再校驗使用者無法改動的舊群名。對話中只能更新指定的現行／衝突項目；從共享記憶裁決會顯示同範圍項數，可展開查看全部。歷史不提供更新。舊助手不再令空畫面無回應。寬版核對卡採雙欄，兩端都有當時狀態和異議對象、報到與可操作的「查看過程」。
- 前景 helper 核對目的地、設定檔與對應請求鍵，再呼叫原有 Adapter；本機每路使用獨立且不可重用的工作子目錄。新 CLI 回條只留引擎及短指紋，不持久化程式／設定目錄或檔案識別碼。若舊 G2 回條曾存在，載入會先遮蔽，下一次正常保存才覆寫該欄，不保證移除舊備份。這不是防止外部程式直接執行或跨系統重啟的安全保證。
- `.build/logs/full-c42dTr`：Rust 工作區 12/12、Python 治理 5/5、Swift 橋接 4、檔名／網址 36、隱私 11、閘道結果 17、手機流程 10、Desk 23、群聊契約 17＋互動狀態 11＋流程 16 全部通過。群聊 44 項含三位本機模擬、三路真 Rust Adapter 加假 A／B／G 程式、隱私重開與重用拒絕。無真實模型或網路。依賴方向及 46 項授權通過。非 UI 2654/3000、共享 UI 4173/4500、核心 559/2000、C ABI 81/160、Claude 25／Kit 106／AGY 53（各上限 400）。
- 原 iOS 專案 `.build/direct.IN7ufm/build.log`、隔離 iOS `.build/logs/simulator-20261214T030712-33124.log`、Mac `.build/mac-target.rsfyvQ/build.log`：三次皆 BUILD SUCCEEDED，0 編譯警告／0 編譯錯誤。CoreSimulator 服務另記 WARN／ERROR 依次 2／12、3／16、1／6，未啟動 Simulator。雙切片、iOS 原專案設定、Share 顯示名稱、單場景、App／Share 和 Mac 包內隱私清單均保留。未動簽章、真機、真實帳號、Keychain、付費 API、推送或上架。鍵盤、VoiceOver、原生捲動與分享、登入隔離和真實費用仍未驗。同步 [Android 藍圖](docs/ANDROID_HANDOFF.md)，未建置 Android。

## [2026-12-14] G2｜共用工作台與前景派送

- 本機 `48f63a9`／`parley-group-g2`。iPhone 雙層導覽、寬螢幕收合側欄、角色卡庫與群組編輯、正序對話、點名、領隊提案、離線模擬、記憶欄與稽核。已有會話只複製裝置內的角色，不攜帶其他群私有討論。未設定或失效時不默換服務。Mac 新 target 用相同 SwiftUI，搭配前景文字轉接；Codex 保持停用。
- `.build/logs/full-wLYO0e` 含群聊 17＋13，Rust 12、治理 5、既有 Swift、授權均通過。非 UI 2576/3000、UI 4062/4500。原專案 `.build/direct.XWtk1N/build.log`、隔離 iOS `.build/logs/simulator-20261214T030039-31758.log` 與 Mac `.build/mac-target.vkY27o/build.log` 皆建置通過。群聊三路並行使用本機假程式，未驗真實帳戶。產出雙端明暗各八個畫面，供 G3 首輪看圖。

## [2026-12-14] G1｜資料契約、檔名判斷與治理

- 本機 `88d6d16`／`parley-group-g1`。[版本 1 契約](schemas/group-v1.schema.json) 定義成員、領隊、房間與單次核對信封；每路核准分離，重算實際可分享引文，保留決定的直接關聯與異議。修復檔名和註解誤判，同時保留帶路徑的主機、短網址及常見國碼，混入真連結仍不可送。三方完成階段複核。
- `.build/logs/full-EcqmFb`：網址 36、契約 17、Rust 12、治理 5、原 Swift 流程與 iOS 建置通過。將共享 UI 改為 4500、非 UI 3000，保留核心、C ABI、Adapter、依賴與授權關卡。

## [2026-12-14] 同題對照 N5｜兩款可編輯的建立範本，另一個回答就在旁邊

- 房間「＋助手」可自訂，或先選「時程風險範本」／「測試覆蓋範本」。先改名稱與任務，按「新增到本房」才建立。已儲存的角色可刪除，沒有覆寫舊角色或變更過去問答。每次都要本人指定模型與核對。
- [同題對照](docs/previews/main/helper-result-light.png) 只顯示另一個角色或供應商在同房間、同議題、相同問題全文和引用 ID 下的最近一則摘要。點摘要回原文，不彙整、不轉發、不宣稱同一批派工。沿用現有核准及寫入路徑。設定頁將圖示和政策路由放在一起，房間建立表單整合成一個草稿，來源跳轉由同一處先清搜尋再定位。三方完成程式、視覺及互動審查，無阻斷項。使用 `bash tools/render_previews/render.sh --pair` 重算本輪 14 張，含 6 張設定畫面位元不變；[圖檔索引](docs/MORNING_REVIEW.md) 61/61。320 pt 加大圖的 Anthropic 已完整同列，時間改換行。
- 隔離探針 `.build/comparison-smoke.E7dzBs/results.txt`：N4 原 79 項加 36 項，共 115/115。覆蓋跨專案／房間／議題、改字或換行、不同引文、刪除引用或父問句、同角色重試與最新符合條件的不同答案。`.build/characters.nnCxnr/results.txt`：四個畫面 320/393 pt 與排版分支的 96 項主機外框檢查通過。這是合成回覆、共用 SwiftUI 畫面與真 Rust，非 iPhone 或模型驗收。
- `.build/logs/full-CSaA3e`：Rust 12、Python 5、Swift 4/10/11/17/23、授權 46 項全過。非 UI 2300/2300，UI 2499/2500，C ABI 81/160。隔離 `.build/logs/simulator-20261213T233246-17980.log` 及原專案 `.build/direct.2MP0vU/build.log` 乾淨建置均成功，0 編譯警告／錯誤，模擬器服務另有 3 WARN／17 ERROR、3 WARN／18 ERROR。未執行原生選單、觸控、捲動、VoiceOver、實機、真實帳號、遠端、計費或送審。

## [2026-12-14] 本房助手 N4｜同題、同一筆引文，分別請兩位角色審查

- [操作劇本](README.md) 與 [59 張圖索引](docs/MORNING_REVIEW.md)。房間右上「＋助手」將名稱與任務存成該房的本機角色卡，重開可用、單筆可刪。每次只派給一個供應商，核對並確認後才送出，保留原題可換角色。助手最多帶一筆可獨立分享的原句，實際引文與指定 ID 不符、有缺漏或夾帶其他紀錄即停止。上一輪結果不自動帶入下一輪。刪角色不會追刪歷史問答或遠端副本。新增、選擇與逐次核准不是帳號串接、自動代理、同步或背景排程。
- 三方分別複核程式、互動和真實渲染，未報重大項。已封住原始私人連結變成一般文字、角色轉普通預覽、斷線改看整房三條路徑，區分本機保存和已送出後不再轉送。`.build/role-smoke.EF5Kc5/results.txt`：79 項隔離檢查（含非同步完成），合成兩個角色用同一筆來源，真 Rust 預覽／核准、變更拒絕、模擬答覆經正式寫入路徑、重啟讀取、匯出隔離、切換房間、單刪與可拋棄測試檔清庫。沒有任何實際網路傳輸。
- `bash tools/render_previews/render.sh --helpers`：20 張，含角色卡、指定引文核對、無閘道與模擬結果。另重畫 A/B/C 六張，A 兩張與主版相同。`.build/characters.lyYJ3e/results.txt`：四個畫面內容、導覽、底控 × 320/393 pt × 一般/AX3 分支 × 兩模式，共 96/96 外框未超寬。320 pt 加大情境供應商字尾可能換行，並非 iOS 字型實測。
- `.build/logs/full-ljo07h`：Rust 12、Python 5、Swift 4/10/11/17/23、授權 46 項全過；非 UI 2300/2300，UI 2500/2500，C ABI 81/160。`.build/logs/simulator-20261213T232622-16466.log` 與 `.build/direct.b4Mzia/build.log` 乾淨編譯成功，編譯警告與錯誤均 0；另有模擬器服務 3 WARN／17 ERROR、2 WARN／12 ERROR。未啟動 iOS UI、實機、Keychain、真實服務或登入，未上架、未推送。

## [2026-12-14] 閱讀與費用 N3｜字級偏好、設定分組、方案草案

- [清晨索引](docs/MORNING_REVIEW.md) 已收齊 49/49：3 圖示、40 主版、6 變體。`bash tools/render_previews/render.sh --settings` 更新 16 張設定、方案與加大對照。三位審查員各檢視 16 張主機渲染，未提阻斷項；[產品差距與定價假設](docs/PRD_GAP.md) 另複核。設定保留七頁說明、獨立清除區和兩次確認。NT$290 是一次買斷構想，尚無 Pro 功能、銷售或內購。
- 跟隨系統／加大用同一個本機偏好，調高 Dynamic Type 下限，不設上限。`.build/layout.giXiZj/results.txt` 以合成內容檢查：兩模式各 12 個 SwiftUI 環境字級，24/24 相符（含 accessibility5）；設定、方案、房間清單、對質單卡、輸入列、預覽 × 320／393 pt × 一般／accessibility3 分支 × 兩模式，48/48 外框未超寬。**這是 macOS 主機檢查**，視覺對照用固定字階增加 2 pt，不能證明 iPhone 內文無截斷或設定實際保存成功。
- `.build/logs/full-lY45KG`：Rust 12/12、Python 5/5、Swift 橋接 4、流程 10（含 14 組連結）、隱私 11、閘道狀態 17、Desk 23。非 UI 2300/2300、UI 2452/2500、C ABI 81/160；依賴方向及 46 項外部授權通過。12 題指標包證據全數命中，1,000 事件 × 30 批次入庫／對齊 p95 37.371／2.900 ms，非手機延遲或模型準確率。
- 隔離 XcodeGen `.build/logs/simulator-20261213T172737-90825.log`、現有 `ios/Parley.xcodeproj` 的 `.build/direct.iuXqBL/build.log` 均全新 arm64 Simulator 免簽章編譯成功，0 編譯警告／錯誤。兩層的 App 與 Share 隱私清單可解析；既有專案的多場景旗標 false，擴充顯示名稱 Parley。系統服務層另有 2 WARN／11 ERROR、3 WARN／18 ERROR。未執行 Simulator UI、真機、VoiceOver、Keychain、真實閘道、付費 API、登入、TestFlight、上架或遠端發布。請依 [README](README.md) 在可拋棄的測試環境手動驗收。

## [2026-12-14] 異議定位 N2｜在房間與核對頁分清「反對週五」和「現行週一」

只新增顯示註記。房間清單僅在同一專案、房間、議題有唯一明確、雙方可分享的短決定時加註。核對面板只查該次 payload.quotes 內實際存在的 links；不補查資料庫、猜測缺失目標或改核准內容。三位審查員各比對房間、送出前核對及本機記憶的六張原圖與六張新版，無阻斷項。`bash tools/render_previews/render.sh --targets` 重畫上述六張。

- `.build/target-probe.1ZWDBM/results.txt`：額外隔離案例 53 項（房間 17，local、openai 預覽、export 各 12），確認同名異房、跨議題、私密、缺項、多目標與重複 ID 的保守回退，以及核准物件序列化前後不變。沒有向任何服務送出。
- `.build/logs/full-RxqsGA`：Rust 12/12、Python 5/5、Swift 4／10（含 14 組連結）／11／17／23，授權 46/46，非 UI 2300/2300，UI 2371/2500。隔離與既有專案分別用新 DerivedData 編譯，均 0 compiler warnings/errors（`.build/logs/simulator-20261213T172303-89812.log`、`.build/direct.ePA1u5/build.log`）。服務層各有 3 WARN／16 ERROR、3 WARN／17 ERROR。僅主機靜態視圖，沿用上一輪未驗項，未實測 Simulator 或真機。

## [2026-12-14] 入門修補 N1｜範例不落盤、未設定模型時看本機原句

- 修補前以隔離資料重現：試用寫入三句並代填問題，按更新後該問題仍是決定草稿；無閘道預覽從 3 句改成 0 句後，「只送這句」仍重複出現。見 `.build/ux-probe.S8Wv4A/observed.txt`。
- 首次由「從這裡開始」進入空房。選「寫下第一個決定」只切換空白草稿類別，原有內容、工作模式與本機偏好保留；按收錄才寫入。空房沿用對位圖形，AppIcon 沒換。三句範例獨立使用記憶體與 local 事件，署名範例且可點回「週五上線」，不寫房間或總覽，不修改過去版本已存的資料。
- 未設定閘道或本機憑證過期時，提供改看本機原句與關閉；切換前仍驗草稿和範圍。移除引用後不再重複顯示只送這句。既有記錄可能含以前的模型回答，故明示這次不產生新回答。三位審查員各檢視 12 張入門圖及相關程式，無阻斷項；另修上述字句。[35 張圖索引](docs/MORNING_REVIEW.md) 包含首次開啟、空房、試看、定位、未連接及本機核對。主機渲染不套用 iOS 焦點修飾，未驗證實際捲動或焦點。
- `.build/logs/full-p9hBK3`：Rust 12/12、Python 5/5、Swift 橋接 4、流程 10（含 14 組連結）、隱私 11、閘道狀態 17、Desk 23 項。非 UI 2300/2300、UI 2333/2500、橋接 81/160、外部授權 46/46。1,000×30 入庫 p50/p95 34.813/38.741 ms、對齊 2.517/2.815 ms，指標包證據 12/12。
- 另以未進版控的開發檢查測 14 個隔離條件（`.build/novice-guards.Ye9ZW7/results.txt`，含合成到期時間、草稿切換、範例未建檔）；8 種共用視圖 × 320／375／393 pt × 兩種版面分支，48/48 外框未超寬（`.build/layout.tUCCiR/results.txt`，非實機字級驗證）。
- 直接與隔離兩份乾淨免簽章 Simulator 編譯各 0 warning、0 error：`.build/direct.OvRXVo/build.log`、`.build/logs/simulator-20261213T172032-88974.log`。另有系統服務層 2 WARN／13 ERROR、3 WARN／18 ERROR；未執行 Simulator 或真機、未測實體鍵盤、VoiceOver、系統分享、Keychain、App Group、實際供應商或 OAuth。僅本機保存。

## [2026-12-14] Parley iOS 介面改版｜離線回歸與兩個乾淨建置通過，尚未執行 iOS UI

**先看 [早晨決策頁](docs/MORNING_REVIEW.md)**。本機 Git 以 `parley-ui-m0` 到 `parley-ui-m4` 分站保留；不含生成專案、簽章、憑證、建置產物與個人記錄。不建立遠端，未 push、未公開、未送審。使用者原本開啟的本機 Xcode 專案已補目標檔案及資源，手選簽章設定保留。追蹤的重建來源為 `ios/project.yml`。

### 做了什麼

- M0：實測原型基準 **2,994／3,000**，與前一筆記錄的 2,993 相差一行；先鎖定基準，不回改歷史記錄。M1：[實例研究與來源](docs/UI_UX_RESEARCH.md)、[跨平台語意色與版面](docs/DESIGN_SYSTEM.md)、[三款自繪圖示](docs/BRAND_PROPOSALS.md)，A 對位已寫入 AppIcon。沒有導入外部 UI 程式或素材。
- M2：[20 項上架前檢核](docs/PRE_RELEASE.md)、七頁政策草稿、App 及 Share 的隱私清單與獨立行數預算。限制為單場景、App 共用資料狀態，避免清庫後舊視窗回寫。保護內嵌及無協定網址，閘道回覆未知一律請先對帳。
- M3：專案房間、跨房決策與異議、待核對收件匣；房內決策摘要、引文定位、角色分明的對質串、收錄／預覽、只送本句重核與分享回饋。Rust wire／core／ffi 本輪未改。兩輪由視覺、互動與安全三個角度逐一檢查每輪 18 張淺深圖。第一輪修正反對對象與範例來源、按鈕文字與熱區、定位與輔助焦點、待核對引文提示、延遲貼上和過期草稿、單刪誤清草稿。第二輪沒有阻斷項；另修手動選私人書籤改引用時保留本機意圖，增加三個狀態斷言。
- M4：A 為主版同一對質畫面，B 時間版次工作台、C 立場交鋒為靜態設計提案。三位審查員各檢視六張對照圖，未提出阻斷項。圖示 3 張（1024²）＋主版 18 張＋變體 6 張（每張 786×1704），決策頁索引與尺寸核對 27/27，A 兩檔與主版位元相同。另附 [Android 接手規格](docs/ANDROID_HANDOFF.md)，尚無 Android 產物。

### 可重查的結果

- `scripts/verify_m0.sh` 結束碼 0，`.build/logs/full-ErMlUB`。Rust workspace 12/12（core 5、wire 1、FFI 2、gateway 3、CLI 1），包含三個並行假 CLI 與程序內 Axum 合成案例。Python 治理 5/5；Swift 連真 Rust 橋接 4 項、流程 10 項（含 14 組連結及混合可見性）、另驗隱私文字 11 項、閘道狀態 17 項、合成 Desk 實際讀寫與狀態 19 項。清除及刪除只用隔離合成檔；未存取真實使用者資料。
- 12 題近輪／授權全文／指標包證據齊備 **0／12／12**，估算正文 tokens **840／1,812／1,428**；舊決策誤判 0、越權 0。1,000 事件 × 30：批次入庫 p50/p95 **35.415／38.247 ms**，對齊 **2.558／2.760 ms**，正文估 71 tokens。合成檢索與記憶體效能，非模型正確率或手機端到端延遲。
- `scripts/check_budget.sh`：非 UI **2,283／2,300**、iOS **2,155／2,500**、core 559／2,000、C ABI 81／160、kit 106、Claude 25、AGY 53（每項 ≤400）。Cargo 外部授權 46/46、依賴方向通過。
- 全新隔離 XcodeGen 專案 `.build/logs/simulator-20261213T170542-86342.log`，原有 `ios/Parley.xcodeproj` 用新目錄 `.build/direct.0HGVPT/build.log`，均 BUILD SUCCEEDED、**0 編譯 warning／0 編譯 error**。兩組 App 與 Extension 都用 file/vtool 確認 arm64 IOSSIMULATOR，兩份 PrivacyInfo 可解析、AppIcon 資源已打包、主程式多場景旗標 false、擴充 CFBundleDisplayName=Parley。
- 兩份原始日誌另有 CoreSimulatorService／simdiskimaged 系統訊息，隔離專案 2 WARN／11 ERROR，原專案 3 WARN／18 ERROR。Simulator UI 未啟動。`tools/render_previews/` 在 macOS 用 SwiftUI ImageRenderer 畫共用內容視圖，導覽、系統按鈕與輸入框為近似呈現；不是 iOS 截圖。主機另測 6 個共用元件 × 320／375／393 pt × 一般／無障礙排版分支，36/36 外框未超寬（`.build/layout.DBZQ33/results.txt`）。主機字級固定，不能推論真機字級或內文從不截斷。

### 尚未驗證

未接 iPhone，未實測簽章與安裝、系統分享或 App Group、Keychain、鍵盤與觸控、VoiceOver、動態字級、實際捲動高亮、真實模型、付費 API、正式 OAuth、TestFlight 或商店審核。正式信箱、政策網址、資料保存條件等仍待填入。先在可捨棄的容器依 [README](README.md) 做人工驗收，不用日常資料測清庫。

## [2026-12-14] 補齊 Share Extension CFBundleDisplayName（已修補，待實機重裝驗證）

### 摘要
實機安裝 `ParleyShare.appex` 時因缺少非空 `CFBundleDisplayName` 遭 iOS 系統阻擋；已於 `ios/Share.plist` 補入該鍵值（未重跑 `xcodegen generate`，保留使用者在 Xcode 中已選取之簽章設定）。

### 新增與變更
- `ios/Share.plist`：於 `CFBundleName` 後新增 `<key>CFBundleDisplayName</key><string>Parley</string>`（+1 行）。

### 可核對之驗證數據與證據
- `plutil -lint ios/Share.plist` 退出 0（`ios/Share.plist: OK`）。
- `PYTHONPATH=scripts python3 -B -c "import audit; audit.lines()"`：有效行數 **2,994/3,000**（`ios/Share.plist` 24→25），橋接 **81/160**。

### 已知限制與下一步
- 實機安裝與執行尚待使用者於 Xcode 直接按 `⌘R` 驗證。

## [2026-12-14] v0.1 四項修補與列表識別（離線回歸及全新編譯通過，模擬器服務仍不可用）

### 摘要
台灣時間 12/13 晚間動工，12/14 零時完成。一般英文冒號不再當網址；504 字繁中模擬回答可由第二家接手。正式閘道錯誤設定會在監聽前結束，不能先扣預算。更新與裁決按相同可見性選取，時間軸及預覽都用穩定事件 ID。

### 新增與變更
- `ios/App/Records.swift`、`Desk.swift`、`ParleyApp.swift`、`Panels.swift`、`tests/PhoneFlow.swift`：收件、儲存與提問共用 isLink，保留原句及起始空白。外部跳轉仍另驗無帳密的 HTTPS；同範圍決定才可取代。替換中鎖定類別與「只留本機」，避免先改類別再改權限。兩表以 eventID 識別。
- `crates/parley-wire/src/lib.rs`、`crates/parley-core/src/align.rs`、`command.rs`、`crates/parley-core/tests/scenarios.rs`：對齊、預覽數字與閘道共用估算。問題、原句與作者按 Unicode 純量估 1／2／2／4（依 UTF-8 長度 1／2／3／4），不把鍵名、雜湊或路徑當正文。上限仍 3,232，另檢查序列化內容 12,288 bytes。保留必備原句，近期問答以整對增減。不是供應商實際帳單。
- `crates/parley-gateway/src/main.rs`、`tests.rs`：完整請求限 16,384 bytes，核對原始核准摘要，傳給正式模型的引用僅保留原句、作者、狀態與本輪序號關係。新增四個必要參數、預留 1–500,000 微美元且不超總額的啟動前檢查。既有逐次核准、重送、逾時、限額、日誌檢查仍保留。
- `ios/project.yml`：兩個目標明列 Apple SDK 內的 AppIntents.framework，讓既有 metadata 步驟真正跑完；未新增捷徑、未關閉檢查。全新日誌兩次回報沒有相關符號。驗收腳本 `scripts/verify_m0.sh` 以時間與程序編號另存 Xcode 全文，保留前一版紀錄。`README.md` 同步說明估算、啟動與日誌位置。

### 可核對之驗證數據與證據
- `( source scripts/env.sh; export CARGO_BUILD_JOBS=2; scripts/verify_m0.sh )` 退出 0；`.build/logs/patch-final.log`：Rust 12/12（wire 1、core 5、FFI 2、gateway 3、CLI 1），治理 4/4，macOS Swift 連真 Rust 橋接 4 項及流程 10 項全過。新增 14 個連結／非連結輸入及真實 Vault 混合可見性斷言。SwiftUI 刪除時的視覺位置仍待手測。
- 同一場 Mock 對質：第一家回覆 504 字，第二次核准包正文估 2,062 tokens、序列化 4,222 bytes，完整請求 4,331 bytes，經真實 Axum 路由回 200。4,001 字 ASCII／繁中 pin 均拒絕；另驗證 3,233 估計 tokens、超大資料包與超大請求皆不派工。12 行結構化日誌均只有允許的五個欄位。
- 除純函式設定測試外，另用乾淨的合成環境啟動實際閘道程式：四個參數各缺漏、空白、控制字元及非 ASCII，加上零預留、預留過高、總額不足，共 19/19 啟動前拒絕，不回顯測試值；`.build/logs/patch-startup.log`。未開啟實際供應商連線。
- 12 題舊決策誤判 0、越權 0。近輪／全文／指標包三路證據齊備 0／12／12，12 題正文估計合計 840／1,812／1,428；與舊版序列化位元組不可直接比較。1,000 事件 × 30：批次入庫 p50/p95 34.080/36.502 ms，對齊 2.466/2.631 ms，正文估計 71。
- `scripts/check_budget.sh` 退出 0，`.build/logs/patch-budget.log`：**2,993/3,000**（原 2,979，淨增 14，尚餘 7），**橋接 81/160**。wire 105、core 559、gateway 342、kit 106、Claude 25、AGY 53、CLI 445、FFI 61、include 15、App 819、Share 37、Share.plist 24、entitlements 7、project.yml 47、schema 50、腳本 209、獨立測試 80、根清單 6、格式設定 3。外部套件 46/46、依賴方向通過；THIRD_PARTY_LICENSES.md 由治理腳本重新產生。
- XCFramework、XcodeGen、免簽章 Simulator 建置成功。指定腳本為增量建置：`.build/logs/simulator-20261213T160026-76241.log`；另以不存在的 `.build/PatchFinal-Fresh` 為 DerivedData 重編：`.build/logs/patch-fresh.log`。兩份原始 Xcode 日誌均為 **0 編譯 warning、0 編譯 error**。全新建置 7 個 Swift 編譯項目，App、分享擴充均經 file／vtool 確認為 arm64 IOSSIMULATOR，nm 確認兩個 C ABI 符號。未以篩過的畫面推算。

### 已知限制與下一步
- 編譯器零警告不代表環境日誌空白。CoreSimulatorService／simdiskimaged 服務訊息：XCFramework 階段所在的 patch-final.log 有 2 行 WARN、8 行 ERROR；增量及全新 Xcode 日誌各有 1 行 WARN、6 行 ERROR。另有檔案監看及快取目錄診斷。未重啟系統服務或改動個人設定，Simulator UI 未執行。
- 請在可用的測試容器以「B:反對」試收錄，混合兩種可見性後刪除、更新並核對列位置，再依 README 測分享、簽章、Keychain 及真實雙供應商。本輪沒有觸碰真機、帳號或真實金鑰；未驗證正式模型或 OAuth 隔離。

## [2026-12-13] M2 手機、雙路閘道與桌面互審（離線驗收通過；真機與真人條件待驗）

### 摘要
M0 建置、M1 離線記憶、M2 合成與 Mock 門檻已實跑。手機可從範例追溯「週五改成週一，B 當時為何反對」。在 Mac 上實際執行 Swift → Rust、Axum 程序內路由，以及 parley 指令 → 三個同時存在的假 CLI。沒有呼叫真實模型、未使用個人帳號、沒有部署或啟動對外服務。請按 README 的 A／B／C 手動驗收。

### 新增與變更
- 手機：本機收錄、房間與收件匣、分享暫存、私人網址、回指／更新／異議、逐次預覽與送出重驗、逾時選項、Markdown 匯入匯出、鑰匙圈、頭像、隱私與清除。支援頁沒有付款入口。
- 閘道：固定 OpenAI／Anthropic 兩條 POST，限時 Bearer、目的地與內容摘要、原子預留、冪等、速率限制、逾時待對帳及不含正文的日誌。Axum 路由使用 Hyper/Tokio，避開不在白名單內的傳遞鏈。只接受單人受信的測試客戶端。
- 桌面：圈選 Git 工作區，送出前展示基準、別名、統計、片段和路由。獨立 Claude A/B 及單一 AGY 以隔離目錄並行；三路確認後才啟動，另行確認才寫入。Codex 停用。主程式與測試替身為不同執行檔。

### 可核對之驗證數據與證據
- 最後執行 `scripts/verify_m0.sh` 退出 0；`.build/logs/m2-full.log`、`.build/logs/m2-simulator.log`。Rust workspace 11/11（wire 1、core 5、FFI 2、gateway 2、CLI 1），Python 治理 4/4，macOS Swift 連真實 Rust 的橋接 4 項及流程 8 項全過。兩個純 C 符號。這些數字不含模擬器 UI 或 XCTest 的執行。
- 最終同機 1,000 筆 × 30 回：批次入庫 p50/p95 **33.722/35.756 ms**，對齊 **2.430/2.513 ms**，交接內容 UTF-8 上估 874。12 題中舊決策誤判 0、越權 0。證據齊備盲評仍為近輪 0、授權全文 12、指標包 12；三路證據列合計 20,136／44,284／22,791 位元組。不是模型答題率。
- 程序內 Axum：未核准／憑證無效／超預算各新增 **0** 次 Mock 呼叫；正常兩次授權為 2 次呼叫，重送不重扣。逾時後重送共 1 次呼叫；8 路競爭時預算只保留 2 份。9 行結構化測試日誌逐項核對只有 request_id、route、status、ms、bytes_estimate，正文及憑證命中 0 次。
- 合成 Git：拒絕時不啟動，三程序需同時報到才能成功。三份回覆對應同一摘要，刻意加入的 .env／私鑰名／二進位／build／敏感片段／越界連結未送出。重啟保留草稿；缺失、改指後拒絕工作，Vault 未被取代。僅證明測試替身、路徑及流程，不代表原廠帳號獨立。
- XCFramework、XcodeGen、arm64 Simulator App 與內嵌 Extension 建置成功；file、vtool、nm 已核對。本輪增量 Xcode 編譯錯誤 0／警告 0、Rust 警告 0。較早重編有 AppIntents 提示，CoreSimulatorService 仍有診斷，未啟動 UI。主要墨字對白／紙色／杏橘計算對比 14.17／13.61／8.32，未逐元件或 VoiceOver 實測。
- **2,979/3,000**，剩 21。橋接 **81/160**（已含 Rust FFI 測試、Swift Bridge 及 include）。根清單 6、格式設定 3、wire 112、core 564、kit 106、Claude 25、AGY 53、CLI 445、FFI 61、gateway 335、include 15、App 817、Share 37、Share.plist 24、entitlements 7、project.yml 44、schema 50、腳本 208、獨立測試 67。各 crate 內含自己的測試與清單。比原配額多的 UI／CLI／閘道由其餘模組調度，未排除自寫程式。
- 46/46 外部套件通過完整 cargo metadata 授權稽核，單向依賴通過。ryu 明選 Apache-2.0、wasi 明選 MIT，兩者均保留原 SPDX 及選用授權並核對原附 LICENSE。無 GPL／LGPL／AGPL／MPL 授權套件。曾下載而被排除的傳遞鏈沒有列入最終鎖檔或連結。

### 已知限制與下一步
- 人工驗收：README A 補裝置 target、Team、兩個 App Group 及 iPhone 分享流程；B 先驗受限 HTTPS + Mock，再由本人經費核准後獨立驗兩家正式 API；C 先檢查官方 CLI 版本、登入及隔離帳號，再以非敏感工作區核對三路。這次未執行其中任何涉及真人、帳密或付費的步驟。
- 只支援單一前景測試程序。冪等與預算表不跨重啟，固定預留並非實際帳單，摘要也不是第三方簽章。未驗證正式 API 格式與價格、真實 OAuth／Keychain 分離、網路 TLS 部署、動態字體與 UI 操作。CLI 不等於 OS 沙箱，內容過濾不能保證辨識所有機密。
- 記憶資料以快照保存並在邏輯層重建事件檔和反鏈。墓碑作用於持有它的本機，未做跨裝置即時刪除。外部事件視為資料，衝突包整批拒收而非覆蓋。詳見 README 的資料邊界。

## [2026-12-13] M1 離線記憶與交接（合成回歸與效能門檻通過）

### 摘要
核心僅依賴 wire，不碰檔案與網路。已測試更正／分歧／同名／錯引各 3 例；能指出 B17 提過的反對原因，沿原路徑找到 D12，並將 D28 視為新決定。兩個候選同時有效則列為衝突。

### 新增與變更
公開 JSON Schema 2020-12 與 Rust 驗證、Markdown 邏輯檔及反鏈、因果排序、不可改寫事件、無正文墓碑、外來件唯讀隔離、單層引用與限額、待核准摘要、分身世代。以 4,000 配額保留 768，取材用 UTF-8 位元組作保守上估，非供應商實際計量。另有重建、時限與匯入的請求入口。實際讀寫屬 M2。

### 可核對之驗證數據與證據
- `.build/logs/m1-tests.log`：cargo test --offline --locked --workspace 共 7/7，含 12 題迴圈、30 次量測；剩 7 項空殼依賴警告。錯用舊決策 0、越權 0。拒絕竄改、循環與跨案取代，刪除後重播不復活、A→B→A 不收舊回覆。未授權的外來決策不得自行對外分享。
- 固定答案盲評（每題輪換順序，計三句證據是否齊全，不是模型答對率）：近三輪 0/12、授權全文 12/12、指標包 12/12。各自 12 題證據列序列化合計上估 20,136／44,284／22,791；此案例刻意把爭論放在近輪以前，結果不外推。另斷言現行、歷史、反方作者與回指位置正確。
- 同機 debug 1,000 事件 × 30：批次驗收入庫 p50/p95 38.090/57.923 ms；對齊 2.704/5.207 ms，低於 3,000 ms；單次傳遞內容上估 858。測量記憶體，不含磁碟與 UI。
- `.build/logs/m1-budget.log`：1,200/3,000，橋接 83/160。治理 4/4；14 外部依賴通過，已避開含 Unicode-3.0 的傳遞鏈。ryu 1.0.23 的 OR 雙授權依隨附 LICENSE-APACHE 選 Apache-2.0，原 SPDX 與選擇並列；其餘未知／黑名單仍拒絕。

### 已知限制與下一步
Schema 是契約文件，執行時使用 Rust 邏輯驗證，未使用另一套 JSON Schema 引擎做全差異比對。只在授權範圍內做字面／關鍵詞建議，非語意搜尋。尚無真人判讀或 API 成本測試。餘 1,800 行；M2 需跨過 300 行，因為限額閘道、iOS 收件與逐次預覽、隔離 CLI 及各入口回歸不可互相取代。逐段核對行數，不為節省行數放寬授權。

## [2026-12-13] M0 工具補齊與實際連結（建置門檻通過，未啟動模擬器）

### 摘要
已覆核 `.build/logs/m0-full.log`、`.build/logs/simulator.log`、連結符號與 App／Extension 的 arm64 執行檔。先前缺少工具的問題已排除。這是編譯與核心連結驗收，不等於操作 UI。

### 新增與變更
僅使用專案內 Rust/Cargo 1.100.1、aarch64-apple-darwin 和 aarch64-apple-ios-sim，以及 XcodeGen 2.49.1。已建置 ParleyCore.xcframework 並由 XcodeGen 產生兩目標專案。未變更系統工具或簽章。

### 可核對之驗證數據與證據
- 治理 4/4、Rust 2/2、在 macOS 連結真實 Rust 的 Swift 煙測 4/4。Apple arm64 Simulator 建置 BUILD SUCCEEDED，編譯錯誤 0、AppIntents 提示 2（未整合該框架）。CoreSimulatorService／simdiskimaged 無法連線屬服務診斷，不能推論模擬器可啟動。nm 確認 App 的 Parley.debug.dylib 含兩個 parley 符號。
- Cargo 全流程共 10 次 unused dependency 提示（9 條不重複的預留依賴；未隱藏警告），將在 M1/M2 使用。真實 metadata 的 8 個自有套件方向正確，外部套件 0。
- 有效行 496/3,000，含橋接 86/160。根清單 6、wire 5、core 7、kit 7、Claude 8、AGY 8、CLI 22、FFI 66、gateway 11、include 15、App 38、Share 7、Share.plist 24、entitlements 7、project.yml 44、腳本 193、測試 28。

### 已知限制與下一步
M1 可用 2,504 行中的約 900 行。跨越 300 行是因為事件完整性、雙頭與刪除防重播、範圍比對、分身世代與可重現測試需分別驗證；拆成契約、儲存、預覽及回歸小步，不以省行數為由繞過安全要求。M2 未開始，尚無真實供應商流量、帳號或實機驗收。

## [2026-12-13] M0 離線骨架與建置前檢查（部分通過，等待工具下載與安裝核准）

### 摘要

指定的 `Desktop/parly` 已存在且原本為空。Mac 為 arm64，Xcode 27.2（27B52）、iOS Simulator SDK 27.2、Swift 6.4.2、Python 3.15.2。標準路徑、工具鏈與相關快取檢查找不到 rustc、cargo、rustup、rustfmt、XcodeGen。未下載、安裝或變更全域工具。M0 完整門檻尚未通過，M1／M2 未開始。

### 新增與變更

- 建立八個 Cargo 套件及單向路徑依賴。Rust FFI 提供兩個 C ABI 函式，僅處理固定格式的 ping、version 與錯誤回應，Rust 部分尚未編譯。
- 建立 SwiftUI 首頁、主程式和分享擴充設定、共用 App Group entitlement、空白 Development Team、Simulator 免簽章及 XcodeGen 規格。分享擴充暫時只取消操作。
- 建立治理入口、部分離線檢查、完整 M0 入口與 XCFramework 腳本。測試替身僅用於獨立的 macOS 執行檔。

### 可核對之驗證數據與證據

- `scripts/offline_m0.sh` 退出 0。最新一次紀錄 `.build/logs/m0-offline.log` 有 0 項編譯 warning、0 項編譯 error。較早的工具探測曾出現 Xcode 無法啟用檔案監看及取得快取目錄的診斷。完整 Xcode 建置警告數未知。
- Python 治理測試 4/4 通過，含 8 份 Cargo.toml 路徑、4 組禁止依賴、4 組允許與 10 組拒絕授權樣本，以及 160／161、3,000／3,001 行邊界。授權測例使用合成 metadata，未執行 Cargo 真實解析。
- 主程式及擴充各編出 1 個 arm64 Simulator 物件檔。`vtool` 識別兩者為 IOSSIMULATOR，`nm` 確認主程式待連結 `_parley_invoke` 與 `_parley_free_string`。兩份 plist／entitlement 格式、YAML 兩個目標、Swift 與 C 格式檢查通過。macOS Swift 包裝器配 C 替身 4/4 通過，涵蓋 ping、版本、未知操作與無效輸入。以 sRGB 公式計算墨字與米白底對比 13.61:1、白字與墨底 14.17:1。尚未做螢幕或輔助使用實測。
- 目前有效行數 476/3,000，橋接 70/160。根清單 6、wire 5、core 7、kit 7、Claude 8、AGY 8、CLI 22、FFI 50、gateway 11、include 15、App 38、Share 7、Share.plist 24、entitlements 7、project.yml 44、腳本 189、獨立測試 28。包含八套件清單、兩個 Apple 目標、治理與驗收程式，合計超過單一 300 行變更規模，尚餘 2,524 行。Rust 未經 rustfmt，數字暫列。
- `scripts/check_budget.sh` 退出 1，`scripts/build_xcframework.sh` 與 `scripts/verify_m0.sh` 均退出 127，原因為找不到 Cargo。各自輸出在 `.build/logs/` 下同名的 .log 檔。`xcodegen generate --spec ios/project.yml`、`rustup target list --installed` 與 `cargo test --offline --workspace` 也找不到指令。

### 已知限制與下一步

未驗證 Rust 測試、真實 C ABI 連結、Cargo 授權稽核、XCFramework、XcodeGen、Xcode Simulator App 建置或執行。待核准僅在專案內取得官方 Rust 工具鏈、Simulator target、XcodeGen 與必要 Cargo 依賴後，依 README 執行完整 M0。未接觸真機、付費服務或憑證，未啟動網路服務。
