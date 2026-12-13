# Parley v0.1

這是閉源、以離線資料為主的原型。資料夾名是 `parly`。最值得先看的是「一項決定改過以後，反方當時在反對什麼？」手機管記憶，桌面互審是選配。兩端沒有背景同步。

## 先試一次，不用任何帳號

在裝好測試版的 iPhone 或可用的 Simulator 上：

1. 開啟「我的筆記 / 想法」，按「用三句範例試試看」。上線日應從週五改成週一。點 B 的異議，下方「回到」應指向週五原句，而非週一。
2. 點「更新這項決定」，輸入「改成週二下午」並確認收錄。輸入「B 為什麼反對？」後點「查看本機記憶」。核對現行決定、異議與原句，無須網路。
3. 從系統分享一段文字與一個網址。回到 App，從收件匣選擇房間，核對再收錄。網址只當書籤。外部連結按鈕應先寫出 HTTPS 網域；其他協定沒有跳轉按鈕。
4. 從原句按「引用這句提問」，開啟模型預覽，檢查內容、費用來源和接收方，按取消。要對質就等第一個回答出現，再按「挑戰這一點」，逐句檢查第二次預覽。沒設定閘道時不能送出。
5. 預覽匯出 Markdown 後，在另一個測試容器匯入。匯入內容只當外部紀錄，不能自動定案或外送。刪掉其中一筆再匯入舊檔，該筆不應復活。整庫清除請只用測試容器驗證。

上面是**待人工操作**的劇本。此版已實跑的是下方自動驗收，沒有啟動 Simulator UI 或接觸實機。

## 在這台 Mac 重跑

開啟終端機，僅在此專案下執行。建置用的 Rust、XcodeGen 與套件快取已放在本專案；Shell 環境會改用專案內的 HOME，所以範例把它限制在子 shell。

```sh
cd "$HOME/Desktop/parly"
( source scripts/env.sh; export CARGO_BUILD_JOBS=2; scripts/verify_m0.sh )
```

歷史檔名 `verify_m0.sh` 已包含完整工作區、治理、Swift 連結與流程、XCFramework、XcodeGen 和 arm64 Simulator 建置。新增的桌面測試只在 `.build/review-*` 產生合成 Git 專案及假身分，不操作你的專案或帳號。子程序有三方到齊才回應的同步點，因此不是逐一模擬並行。測試產物保留於本機，沒有發佈。

- `.build/logs/m2-full.log`：交付時的整輪輸出，含效能及證據盲評。重跑時可另存終端輸出。
- `.build/logs/m2-simulator.log`：原本 M2 免簽章建置全文。修補後每輪另存 `simulator-時間-程序編號.log`，終端的 `Xcode log:` 會列出檔名。App 位於 `.build/DerivedData/Build/Products/Debug-iphonesimulator/Parley.app`。
- `scripts/check_budget.sh`：執行格式、行數、依賴方向與完整 Cargo metadata 授權檢查；通過才更新 `THIRD_PARTY_LICENSES.md`。
- `MAINTENANCE_LOG.md`：每個階段當時的實測數字。效能是記憶體批次測試，不等於端到端延遲。

## 人工驗收 A：iPhone 與分享面板

1. 先以同一份程式碼跑免簽章版本。Xcode 需有合適的 Simulator runtime，設定頁可測試頭像、顏色、試算說明與清除確認。使用 VoiceOver 及放大字體實際檢查按鈕、返回原句、文字對比。
2. 以下步驟由本人核准後自行進行。這次只安裝 Simulator 目標；第一次加裝裝置目標需從官方 Rust 下載：

```sh
cd "$HOME/Desktop/parly"
( source scripts/env.sh; rustup target add aarch64-apple-ios &&
  PARLEY_DEVICE=1 scripts/build_xcframework.sh && (cd ios && xcodegen generate) )
```

3. 用 Xcode 開啟 `ios/Parley.xcodeproj`。在 Parley 和 ParleyShare 的 Signing & Capabilities 選相同的 Development Team，設定自己可使用的兩個 Bundle ID，並為兩個 target 啟用同一 App Group。若 `group.dev.parley.app` 不可用，同步變更 `ios/Shared.entitlements`、`ios/App/Desk.swift` 與 `ios/Share/ShareController.swift` 的群組字串。若重新產生專案，手動選取的 Team 可能需要重設；版本庫內 Team 預設留白。
4. 在本人 iPhone 選取該 scheme，Run。依上方劇本測試文字／網址收件、殺掉 App 後重開、飛航模式收錄及檔案交換。這次沒有驗證 App Group 權限、Keychain、簽章、實機或 TestFlight。重新跑預設建置會把 XCFramework 重新做成僅 Simulator 的版本。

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

手機的設定只填自己的 HTTPS 閘道根網址、相同限時憑證。閘道憑證 30 分鐘到期；手機鑰匙圈最長保留其本機有效設定 1 小時，以先失效者為準。先取消，再走 A 回答、另一家挑戰。回覆開頭應標示「模擬」。按 Ctrl-C 停止服務。若要撤銷已外流的憑證，停掉程序並以新憑證重啟，僅刪手機端不會撤銷伺服端憑證。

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
