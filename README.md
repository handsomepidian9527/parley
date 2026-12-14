# Parley v0.1

**[R1 專線 18 張新圖與歷史 157 張](docs/MORNING_REVIEW.md)**　[產品差距與定價假設](docs/PRD_GAP.md) · [設計規格](docs/DESIGN_SYSTEM.md) · [研究來源](docs/UI_UX_RESEARCH.md) · [上架前檢核](docs/PRE_RELEASE.md) · [Android 交接](docs/ANDROID_HANDOFF.md) · [驗證紀錄](MAINTENANCE_LOG.md)

這是原生 iPhone、iPad 與 macOS 共用 SwiftUI 的離線優先議室工作台。角色可以回覆，只有你能決定哪些人看到哪些原句。已實作的主持人只提議，不執行後續派工。這不是第三方帳號匯入、個人 Dot 連接或雲端同步。

## R1｜同一顆大腦，各有一本筆記

議室清單 → 點一條 **1:1 專線** → 只問這一席 → 核對後再派送。從上方「口袋」保留或捨棄機內摘出的短草稿，或手動記一條。回共用議室點名兩席，在核對頁比較各自的筆記、引文及用量；本輪也能取消帶入口袋。私有內容只送對應席位的已核准目的地，不是禁止該服務商接收。真實服務可能複述筆記，這些回覆只供本人閱讀，不能再指定跨席轉述。交接短文只選共享拍板、異議摘要，不含專線或筆記，貼到別處前仍請自行檢查。

## 第一次試用：不用任何帳號

1. 這台 Mac 可直接開 `ios/Parley.xcodeproj`（Parley）或 `mac/ParleyMac.xcodeproj`（ParleyMac）。單獨重建 Mac 端可從專案根目錄執行 `bash scripts/check_mac.sh`，先離線產出 Rust 橋接與前景 helper，再組合未簽署的本機開發版。請勿重生已有簽章設定的 iOS 專案。
2. 「想法」或「開新議室」→ 挑選入席角色，保持「模擬」→ 輸入 @ 或從左下選單點名全員→ ↑ → 檢查卡片後確認。可直接輸入 `@模擬.代碼審查員 @模擬.前端設計師 看一下`，名稱放在開頭且以空白分隔。模擬以固定台詞示範報到、分工與反駁，不代表 AI 推論。每輪可選 1–10 席，核對卡只能用一次，每路有獨立請求 ID；取消不會派送。
3. 原句「⋯」→ 更新決定或標記異議。右上「記憶與裁決」（⌥⌘I）可跳回現行、歷史、衝突與反對原句，也能預覽 Markdown 匯出或匯入。未解異議能另立一個待你撰寫的新決定，預設不取代任何舊決定。按回覆下的「0.4s · 3 條引文 ↗」一類灰字可看當輪引文與用量紀錄，不展示模型私有思考。詳見 [現版驗收劇本與圖集](docs/MORNING_REVIEW.md)。
4. 從工具列的席位頭像 →「增減席位」改肖像、名稱、任務或引擎。「立體夥伴工坊」可組合 6 形體 × 6 釉色 × 4 神態 × 4 配件，在展台上點按、拖動，或以 Mac 指標帶動視線，亦可明選單張本機 PNG／JPEG；App 只保留重繪後的 144×144 PNG，不含原檔路徑、EXIF 或 GPS。「沿用席位範本」只重用裝置內的角色，不匯入外部會話或原議室文字。舊助手採本地角色對應，不改舊紀錄雜湊。已選主持人時，沒有點名的訊息預設先核對主持人，除非選「僅記錄背景」。按主持人提案可直接核對明確點名的對象；若想換人，改從該發言的「請其他席位回應」選一席或其餘全員。每輪都須本人核對，沒有自動轉發。
5. 手機需另備受控個人 HTTPS 閘道、短效憑證與供應商授權；Mac 另可選同機 `127.0.0.1:7921`（見人工驗收 B）。Mac 亦可於設定指定本人信任的 Claude Code A／B 或 AGY 之絕對程式與獨立設定目錄。核對過的路徑與檔案識別資訊只保留在本機，重開後要再次核對；稽核只存引擎與短指紋。設定目錄分開不等於登入狀態或帳務隔離。Codex 保留停用，不會自動改用其他引擎。未驗證真實帳號、真實用量或上架。實際使用前先自行核對工具權限、供應商、帳號與收費。下文「人工驗收 C」是既有獨立 CLI 的審查流程，與 Mac 議室明選 Git 工作區、逐行核對後附加摘錄的流程不同。

**資料界線。** 議室只送當次個別核准的角色指令、問題、本席選定的私有材料和列出的共用原句及識別資料，不夾帶整段交談紀錄。問答原件維持本機。本人可明選跨席回應、依主持建議接力、勾選上一輪原話或複製成新草稿，核對轉述內容後才送出。不另附原提問，原話中的引述會保留。頭像不進請求或 Markdown。「只存本機」不代表先前已核准的內容從未送出。閘道預留每路至多 US$0.50，不是實際帳單；本機 CLI 可能另計。若部分未收到，先核對帳務，不要整批重送。參考閘道的防重紀錄僅在同一程序中有效。

## 在這台 Mac 重跑

這台 Mac 已備有專案內工具與套件快取；這些不進 Git。Shell 環境會改用專案內 HOME，僅限子 shell：

```sh
cd "$HOME/Desktop/parly"
( source scripts/env.sh; export CARGO_BUILD_JOBS=2; scripts/verify_m0.sh )
```

- `scripts/verify_m0.sh` 包含 Rust、治理、Swift 橋接／流程／Desk、議室契約、20 項原生狀態、N3 圖片和跨席接力、N4 霧瓷與動態取樣、三路模擬與三路假 CLI、XCFramework、XcodeGen、arm64 Simulator 與 Mac 原生建置。合成工作區及待收件測試均在 `.build/` 內，不讀個人帳號或手機資料。
- `Verification project:` 指向 `.build/simulator.XXXXXX/`。App 在該目錄的 `DerivedData/Build/Products/Debug-iphonesimulator/Parley.app`。`Xcode log:` 指向 `.build/logs/simulator-時間-程序編號.log`。不覆蓋原本的裝置架構或 Xcode 專案簽章選項。`scripts/check_budget.sh` 檢查格式、雙軌行數、依賴方向及完整 Cargo metadata 授權，通過才更新 `THIRD_PARTY_LICENSES.md`。
- `bash tools/render_previews/render.sh --native` 更新現版 64 張靜態圖（時間、核准等資料每次不同，請在副本執行以保留既有圖）。歷史圖供對照，不用舊旗標重畫。SwiftUI ImageRenderer 在 Mac 共用畫面內容；表單、輸入、選單、分欄與系統工具列等以靜態版面輔助顯示，不代替 App 操作驗收。

## 人工驗收 A：iPhone 與分享面板

1. 先開現有 `ios/Parley.xcodeproj`，選 Parley scheme。在有可用 runtime 的 Simulator 操作上方劇本，驗證鍵盤避讓、點按區、返回、搜尋、取消、VoiceOver、大字、對比及減少動態效果。
2. 這台 Mac 的現有 XCFramework 同時列有 ios-arm64 與 ios-arm64-simulator。若已有可用裝置架構，**無須重建或重新產生原專案**。在新副本初次建置時，才由本人確認工具與目標已備妥後，依 `scripts/build_xcframework.sh` 的 PARLEY_DEVICE=1 模式打包，再於副本的 ios 目錄以 XcodeGen 產生專案；重新產生可能覆蓋手選 Team。Git 不含簽章身份、已生成專案及 XCFramework。
3. 本人核對 Parley 與 ParleyShare 使用同一 Development Team、兩個可用 Bundle ID、相同 App Group。若 `group.dev.parley.app` 不適用，將 `ios/Shared.entitlements`、`ios/App/Desk.swift` 與 `ios/Share/ShareController.swift` 的群組字串一併調整。
4. 選本人測試裝置後再 Run。手動試文字／網址收件、重啟、飛航模式收錄與檔案交換。沒有驗證真機安裝、App Group 權限、Keychain、簽章或 TestFlight。

**新設定驗收（不需閘道、不需嘗試付款）**

- [ ] 房內留一段未收錄的假草稿，開啟「只留本機」。設定 → 閱讀 → 文字大小 → 加大；回原房核對內容、分類、引用及本機選擇都還在。查看設定、房內、範例與本機預覽；正常系統字級下正文應變大。原生分享擴充維持系統字級。
- [ ] 先處理合成草稿，再重開 App，確認加大仍保留。系統改為更大的輔助使用字級，兩個模式都不應縮小文字；試窄螢幕、鍵盤及橫向，確認選單、朗讀、核對與取消能完整操作。最後還原系統和 App 原設定。
- [ ] 設定 → 方案與費用 → 標準版與 Pro 構想。確認免費權利、尚未提供的功能、試探價與模型另計清楚，沒有購買或恢復購買入口。再檢查費用、退款與隱私／條款／未成年／刪除／開發者七頁；捲到底能找到資料管理。不要對真資料操作清除。

## 人工驗收 B：單人測試閘道

**先用 mock，勿把供應商金鑰放進手機。** 閘道只聽 127.0.0.1:7921。手機必須透過自己管理、已設 TLS、限制來源且關閉正文與身分標頭記錄的 HTTPS 反向代理連入；不要直接把本機埠暴露到公網。本次測的是 Axum 程序內路由，未架站或監聽。以下指令供擁有者日後自行執行：

```sh
cd "$HOME/Desktop/parly"
( source scripts/env.sh; cargo build --locked --offline -p parley-gateway )
```

在新的 Bash 終端中設定一個至少 24 字元的隨機短效憑證。請在自己的密碼管理器產生、暫存，不要貼到聊天、腳本、Git 或操作紀錄。用隱藏輸入：

```bash
cd "$HOME/Desktop/parly"
read -rsp 'Gateway test token: ' PARLEY_TOKEN; echo
export PARLEY_TOKEN PARLEY_EXPIRES=$(( $(date +%s) + 1800 ))
export PARLEY_GATEWAY_UPSTREAM_MODE=mock PARLEY_LIMIT_MICROS=5000000 PARLEY_RESERVE_MICROS=500000
target/debug/parley-gateway
```

手機的設定只填自己的 HTTPS 閘道根網址、相同限時憑證。閘道憑證 30 分鐘到期；手機最多使用 1 小時，以先失效者為準。到期會停用；要從鑰匙圈移除請在設定手動清除。先取消，再走 A 回答、另一家挑戰。回覆開頭應標示「模擬」。按 Ctrl-C 停止服務。若要撤銷已外流的憑證，停掉程序並以新憑證重啟，僅刪手機端不會撤銷伺服端憑證。

**真實雙供應商是另一輪，會計費。** 必須先確認當前官方模型 ID、帳戶權限、資料處理政策及最壞單次成本。若保守上界超過 US$0.50，或無法在供應商端設定可接受的實際消費上限，就先不要啟用。以專用的非敏感合成問題測試。先設定上方的閘道變數和新短效憑證，再於僅供這次使用的 Bash 子 shell 手動輸入：

```bash
(
  read -rsp 'OpenAI API key: ' OPENAI_API_KEY; echo
  read -rsp 'Anthropic API key: ' ANTHROPIC_API_KEY; echo
  read -rp 'Current OpenAI model ID: ' PARLEY_OPENAI_MODEL
  read -rp 'Current Anthropic model ID: ' PARLEY_ANTHROPIC_MODEL
  export OPENAI_API_KEY ANTHROPIC_API_KEY PARLEY_OPENAI_MODEL PARLEY_ANTHROPIC_MODEL
  export PARLEY_GATEWAY_UPSTREAM_MODE=live
  target/debug/parley-gateway
)
unset PARLEY_TOKEN PARLEY_EXPIRES
```

僅有 POST /v1/chat/openai 和 POST /v1/chat/anthropic。前者映射 Responses，後者映射 Messages，各一次文字呼叫，最多 512 輸出 token。沒有 Gemini、一般代理、串流或自動換 Key。文件所寫的正式映射尚未和廠商實測。記錄只包含雜湊識別碼、路由、結果、耗時與位元組估值。

閘道在開始監聽前檢查預算和四個正式服務設定值。每次預留須介於 1 與 500,000 微美元，總額至少能負擔一次。live 模式的兩個模型 ID、兩把金鑰不可留白、含空白、非 ASCII、雙引號或反斜線。

注意：固定預留 500,000 微美元是內部保守預算，不等於實際帳單。預設 5,000,000 微美元共十次預留。程序內鎖與冪等表不跨重啟，測試中勿重啟或開多個實例。遇到 `reconcile`、網路中斷或程式終止，先在供應商端對帳，不重送，不以新 key 繞過。預覽摘要用來檢查變動，不是抗惡意客戶端的獨立簽章；限單人受信客戶端，不適合公開服務。

## 人工驗收 C：Mac 三路文字互審

先準備一個丟棄式、不含任何真實機密的 Git 專案，有 HEAD 及小幅已追蹤純文字變更。另準備一個只供這次使用的私有儲存資料夾、兩個獨立 Claude 設定目錄及一個隔離 AGY 測試 HOME。各目錄均用絕對路徑、互不包含。由本人使用各官方登入流程完成登入，核對實際帳號及費用來源。請先確認安裝版本支援此處的 CLI 旗標與 ACP 訊息，尚未用正式帳號驗證。

```sh
cd "$HOME/Desktop/parly"
( source scripts/env.sh; cargo build --locked --offline -p parley-cli --bin parley )
```

自行在工作區以外建立專用設定檔，不含任何 Token、Key 或密碼。下列是欄位範例，不是這台機器已驗證的路徑：

```json
{
  "workspace": "/absolute/synthetic-repo",
  "store": "/absolute/private-parley-review",
  "A": "/absolute/claude-a",
  "B": "/absolute/claude-b",
  "G": "/absolute/isolated-agy-home",
  "claude": "/absolute/path/to/claude",
  "agy": "/absolute/path/to/agy",
  "draft": "只檢查這一版的輸入對齊"
}
```

```sh
target/debug/parley preview /absolute/config.json
target/debug/parley review /absolute/config.json
target/debug/parley resume /absolute/config.json
```

第一步只產生基準、檔案別名、變更統計和摘錄。請親眼檢查所有摘錄；排除名單與純文字白名單不是萬能的機密掃描器。第二步逐一檢視並輸入 `SEND A`、`SEND B`、`SEND G`，任何一項不願意就按 Return 取消。三方回覆後輸入 `KEEP` 才加入本機 Vault。第三步只恢復房間路標、草稿和綁定，不重發工作。目錄缺失、身分變更或改指時，此儲存區凍結而不回落原生預設。重新核對後使用新的專用儲存區重新綁定，原資料保留。

Claude 使用每路獨立的 CLAUDE_CONFIG_DIR，AGY 僅以單一身分走 `agy acp`。子程序接收的是本機預覽過的同一份文字，不會自動看其他模型輸出。每路用不同空目錄、清空繼承環境、保留受限 PATH 和指定 HOME。這是資料與工作目錄隔離，並非 OS 權限沙箱，不能證明原廠 OAuth、Keychain 或帳單確實分離。此版只接受文字 ACP 回覆，額外工具或權限要求直接中止。Codex 接口停用。

## 邊界與資料格式

- 每個房間對應一個議題；需要分開裁決就另開房間。專案與房間識別碼是路標，不是可讀任意檔案的路徑。Vault 由 JSON 快照保存，可重建邏輯 Markdown 檔及反向連結。匯出為帶雜湊的 Markdown 事件包，不是自動雙向同步或備份服務。
- 本機整庫清除保留無正文的防復活 ID，不會擦除你已經分享出去的副本。未簽署的匯入件一律無外送權；同 ID 不同內容時拒收整批，來源檔維持原樣。授權以房間、類別與目的地篩選，沒有通用語意搜尋、OCR 或背景擷取。
- 交接上限是 3,232 估計 tokens。只估問題、說話者和每句正文：ASCII 算一、二或三位元組字元算二、四位元組字元算四。另限序列化內容 12,288 bytes、完整閘道請求 16,384 bytes。雜湊、穩定識別碼與本機路徑不當正文；對正式模型的引用改用當次序號。
- 近輪／全文／指標三路比較採合成資料與固定答案，不代表真人體驗、模型準確率或真實 token 帳單。預覽在背景核對；超過三秒會提供等待、只預覽本句或取消（匯出不支援只送一句），過期結果不會送出。已編譯，尚未在真機驗證逾時互動與大量資料的捲動流暢度。
- 驗證工具針對原始碼、Cargo metadata、Apple 設定與編譯輸出；不是法律意見或正式發佈授權包。沒有公開發佈、上傳原始碼或改動其他專案。
