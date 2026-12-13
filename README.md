# Parley v0.1

**[先看一頁式決策與 61 張 PNG](docs/MORNING_REVIEW.md)**　[產品差距與定價假設](docs/PRD_GAP.md) · [設計規格](docs/DESIGN_SYSTEM.md) · [研究來源](docs/UI_UX_RESEARCH.md) · [上架前檢核](docs/PRE_RELEASE.md) · [Android 交接](docs/ANDROID_HANDOFF.md) · [驗證紀錄](MAINTENANCE_LOG.md)

這是閉源、離線優先的原型，資料夾名是 `parly`。從一項決定找回當時的異議，再決定是否把某幾句交給模型。手機和選用的桌面互審之間沒有背景同步。

## 先試一次，不用任何帳號

在隔離的測試版 iPhone 或可用的 Simulator 容器上，請用合成資料：

1. 房間 → 我的筆記／想法 →「試看三句範例」。點「找出 B 反對的原句」，應標示「週五上線」，不是週一。按「完成」回到原本的空房；沒有自動填字，房間與總覽都沒有示範紀錄。先前版本已儲存的紀錄不會被清走。
2. 點「寫下第一個決定」，自行輸入「週一上線」並按「收錄」，回到決策與異議核對並點回房間。若原本已有草稿，按「繼續輸入」不應改變內容與類別。「更新決定」改成週二後，再用預覽的本機記憶查看兩句。
3. 從系統分別分享文字與網址。回 App 開收件匣，核對建議、選房再收錄；可用無敏感內容的主動貼上測試。網址只當私人書籤，開啟前需顯示 HTTPS 網域，拒絕其他協定及含帳密的網址。
4. 從可分享的原句選「引用這句提問」，先輸入問題，再選 OpenAI 或 Anthropic 預覽。未設定或手機憑證過期時，點「改看本機原句」；不得送出，所得是本機紀錄，不是新模型回答。若已連接測試閘道，核對內容、預留金額及接收方後按取消。等日後另行配置測試閘道，才從模型回覆點「請另一家挑戰」核對第二次預覽。
5. 預覽匯出 Markdown 後，在另一個測試容器匯入。外來原句不能自動定案或外送。刪掉一筆再匯入舊檔，該筆不應復活。整庫清除只在可拋棄測試容器驗證，先測取消，再測二次確認。備份、匯出與遠端副本不會一併刪除。

這些是**待人工操作**的步驟。測試程式已離線跑過，沒有啟動 Simulator UI 或接觸實機。

## 同一個提案，分別問兩位助手

1. 在同一房間，先收錄一則可分享筆記「週一下班前開放所有裝置」。點右上「＋助手」，先後選「時程風險範本」和「測試覆蓋範本」。確認名稱和任務，需要時先修改，再逐一按「新增到本房」。也可用「自訂助手」從空白開始。角色卡保存在本房，非帳號、背景程序或 OpenAI Dot。請勿把機密、網址或憑證填進角色欄。
2. 從該筆記的「⋯」選「引用這句提問」，輸入「有什麼盲點？」。點小點卡的「預覽給 OpenAI」，核對角色名、任務、問題和原句。取消後，點小林卡的「預覽給 Anthropic」。同一份輸入可重用；每次至多一筆可獨立分享的引用，沒有其他房間記憶。只留本機的草稿、書籤、工作模式或有其他關聯而無法獨立取出的原句，不會派送。
3. 沒有個人閘道也能新增、重開與離線核對，不會產生回答。[預覽與模擬結果](docs/MORNING_REVIEW.md) 用的是合成資料。只有在另行授權的環境，才依下方驗收 B 以 mock 閘道逐次確認，驗證兩則回覆各能點回原來的角色任務和同一句引文，第二次預覽沒有第一次回覆。
4. [同題對照畫面](docs/previews/main/helper-result-light.png) 在原回覆下方附**最近一則符合條件的另一答**，點摘要可回完整原文。只比對同一房間與議題、問題全文相同、指定引文 ID 相同（或都沒引文）又由另一角色或另一供應商回覆的助手問答。問題、回覆或指定原句已刪除就不配對。這是本機比對，不代表同一時間或同一批派工，不計票、不代擬結論，也不另外送出。
5. 預設的助手角色和問答不進一般匯出或後續外送。提問和任務一經手動確認就會送交該次選定的接收者，「紀錄不再轉送」不代表從未傳過。卡片的「⋯ → 刪除原文」只刪該筆；刪角色不會追刪舊問答、備份或遠端副本。

## 在這台 Mac 重跑

這台 Mac 已備有專案內工具與套件快取；這些不進 Git。Shell 環境會改用專案內 HOME，僅限子 shell：

```sh
cd "$HOME/Desktop/parly"
( source scripts/env.sh; export CARGO_BUILD_JOBS=2; scripts/verify_m0.sh )
```

- `scripts/verify_m0.sh` 包含 Rust、治理、Swift 橋接／流程／合成 Desk 操作、XCFramework、XcodeGen 與 arm64 Simulator 乾淨編譯。合成工作區及待收件測試均在 `.build/` 內，不讀個人帳號或手機資料。
- `Verification project:` 指向 `.build/simulator.XXXXXX/`。App 在該目錄的 `DerivedData/Build/Products/Debug-iphonesimulator/Parley.app`。`Xcode log:` 指向 `.build/logs/simulator-時間-程序編號.log`。不覆蓋原本的裝置架構或 Xcode 專案簽章選項。`scripts/check_budget.sh` 檢查格式、雙軌行數、依賴方向及完整 Cargo metadata 授權，通過才更新 `THIRD_PARTY_LICENSES.md`。
- `bash tools/render_previews/render.sh` 重算 52 張主版圖。`--pair` 更新 14 張同題對照、角色與設定圖，`--helpers` 更新助手與相關畫面 22 張，`--novice` 只更新 12 張入門圖，`--settings` 更新設定、方案及加大字級共 20 張，`--targets` 更新 6 張異議對象指引；`bash tools/render_previews/render.sh --variants` 接著複製兩張 A 並畫四張 B／C。兩者會更新對應的版本庫圖片，時間與到期資訊會隨執行改變。需要保留原圖請在另份工作副本執行。圖檔來自 macOS SwiftUI ImageRenderer，共用主版內容；原生導航、系統貼上、輸入與部分折疊細節不等同 iOS 執行結果。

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
