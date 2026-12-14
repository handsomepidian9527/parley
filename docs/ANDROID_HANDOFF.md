# Parley → Android｜先走完離線議室

**移植藍圖，沒有建置 Android。** R2 的 Apple 端共用 SwiftUI，Android 重用 JSON 契約和 Rust 邊界，不移植 Swift View、Keychain 或 Mac 程式路徑。手機、Mac 各有獨立本機資料庫；「共享」指同一議室本輪核准的原句，並非跨裝置同步。

## R2　不應移植的 Mac 權限

本機 Claude A/B、AGY 路徑、CLI helper、Git 根目錄及摘錄只屬於 Mac。正式 Mac App 只核對 AGY 路徑，不派送；整批若含停用席則拒絕，不能自行刪席。不要以 Android 檔案系統、遠端 shell 或一般分享入口取代，也不匯入目錄身分。新欄位 `reviewHash` 只供本機歷史核對，不代表持有原文；含 `localOnly=true` 的私有筆記，即使保留也不可帶到下一輪。缺少這兩個新欄位仍應讀得出舊資料。受保護的個別回覆不可跨席轉述或放進交接、共享匯出。

Android 如果另行開發連線版，沿用[閘道 v2](GATEWAY_HANDOFF.md)但只准自管 HTTPS 根網址，不允許 Mac 專屬的 HTTP 回環位址。每次重新配對重置 generation；預設模擬，正式模式另行確認。合併核准仍需指明每席的地址、模式、供應商、筆記及預留額，交件使用該路獨有的 Idempotency-Key、核准 digest 和 X-Parley-Mode。逾時與狀態不明不自動重送。沒有 v1 降級、會員登入、帳務保證或自動備援。

## 0　議室契約優先

- [群組與核對卡 v2](../schemas/group-v2.schema.json) 是本機的暫存核對信封，**整張卡不外送、不持久化**。另見 [Swift 參照](../ios/App/Group.swift)、[命令與平行結果](../ios/App/Dispatch.swift)、[議室驗證案例](../tests/GroupFlow.swift)。RoomKey = project/room/topic；每個議室獨立保留 revision、members、可選 leader。member = 穩定 ID、name、duty、engine、mark。0–10 人、名稱不重複、不含 @ 或保留名「所有人」，派送至少一位。開新議室不可空名單。舊資料未遷移與移除後空名單不同。不可把紀錄中的文字當調度命令。
- [專線與議室示意圖](MORNING_REVIEW.md)只作資訊架構參考。Compact：議室／決策總覽／收件匣 → 正序對話，頂部工具列的頭像群組可篩選與管理席位，「記憶與裁決」用 ModalBottomSheet。Expanded：清單與議室雙窗格，記憶按需展開為可收合的輔助窗格。以當前視窗尺寸驅動，勿以裝置型號猜版面。兩種大小都不要常駐頭像列或點名列。
- 「開新議室」分三區：議室與主題、入席角色、討論節奏。可沿用其他議室的**席位範本，不能搬入原文**。主持人僅提案，不自動派工。支援模擬或另經授權的 OpenAI 和 Anthropic HTTPS 閘道；Claude A/B、AGY、Codex 在 Android 不可用，不得默換服務。
- 輸入列一個選單切換記錄、點名或拍板；僅輸入可用的開頭 @ 才浮出候選，選完回到原輸入焦點。不要把信箱、已選本機的內容或正文任意位置的 @ 變成派送。跳回原句前同時清文字和發言者 ID 篩選。
- 記憶按 supersedes 呈現決策演變。遇到 C 同時取代 A、B，再由 D 取代 C，畫並列的 {A,B} → C → D，不能捏造 A → B。未解異議的「跳回原句」指實際反對目標；「以此理由另立新決定」只建可取消草稿，保留理由 refs，不覆蓋半成品、不擴大可見度。預設不取代；若本人選擇取代，收錄前再檢查同議室、同可見度、仍為現行。衝突另走明確裁決流程，不得自動消除原異議。
- 以明確點選或開頭、空白分隔的 @ 名稱轉成穩定 ID，去重後按名單排序。未知名稱、重複 ID、跨議室、已移除、未配置、過期一律停止。無指定且未明選「僅記錄背景」時才可由主持人提案。主持提案只顯示名單供本人核對，不允許模型直接叫用席位。草稿、切換、清空、延遲貼上與核對失效同步處理。
- 一個專案有共用議室與多條 1:1 專線。以 (project,room,topic,member ID) 分區，不用名字、引擎、列序；換名保留，另建同名須新 UUID。新席預設「引擎.對話名稱」，去空格、保留引擎、截短尾段、同名加序號。舊席名和 ID 不動。自動命名意圖只在本機保存，手改清除；換引擎廢止舊卡，舊口袋預設不帶，直至本人明選並完成新核對。已移除席位只在該議室管理頁封存，可獨立確認清除，不可重新路由。專線有自己的輸入草稿，切換時取消舊核准與貼上票；專線內 @ 僅是文字，絕不擴充收件人。
- 三層取材：① mode=work，Rust align 只看同範圍、可分享且非外來的決定、取代、異議及必要連結。對現行／待決／異議或明選項的一跳關係，僅放入明確指向的同室 ID（含公開 note 或 pin），不能放寬整類。另指定的原句最多一則；不重播歷史，缺件整批停止。② 專屬口袋只候選已保留及最新兩則待確認，倒序逐條整筆試放；含標頭、換行與 JSON 跳脫在內，ASCII 每碼位 1、BMP 其餘 2、增補平面 4，合計 ≤600。超限、私人網址與多餘草稿只在本機折疊展開，指標 ID 不外送。③ 本輪問題及明選一則反駁；舊版上一輪轉述仍需明選，預設關。整路及 CLI 的 3,232／12,288／4,096 上限不放寬。
- v2：direct 非空時只能送該 ID，不可引用其他席；omitNotes 切換作廢整張卡。共同引文列一次，每路 proof 單獨封入其私有 appendix 與 pocketTokens（不要把所有人的私有段互相比對或串接）。只向各路送該路資料，整張卡只供本人核對。收到回覆時本機取第一短句 ≤120 字為待確認草稿，跳過網址；保留、捨棄及摘除來源都不得改共享。專線本體／筆記、可能複述它的回覆不進共享事件、稽核正文、搜尋、交接、匯出、上一輪和主持接力；共用議室只放受保護回覆代號，本人本機才能看原文。唯一例外是固定劇本忽略的本機模擬公開自動草稿。交接按明示動作才寫入本機剪貼簿，限共享拍板及異議摘要；不假定過濾器能找出所有敏感資料。
- 同引擎仍每路新 UUID。暫存 envelope 以排序鍵、無空白、不跳脫斜線的 UTF-8 JSON 作 SHA-256；每路 endpoint 綁 target/engine/member/scope/notes/batch/key/revision/max 的摘要，Rust 再以 JSON 字串雜湊。請在 Kotlin 加入對照向量驗證序列化，不要把 Swift 日期或浮點時間帶進 JSON。單路的有效性仍以 Rust preview/approve 為準；展示每路目的地、任務、全文與用量，總預留上限為閘道路數 × US$0.50，不是實際帳單。
- 核對卡限一次、至多五分鐘，取消 0 路。重新核對議室、全部席位版次、原稿、原句、憑證、目的地與每個 proof，全部通過才能並行。只向該路傳 proof 及對應 Idempotency-Key、X-Parley-Approved；不要將其他路、未選席位、憑證或設定目錄混入內容。部分失敗不自動重送，參考閘道的去重只在同一程序有效。不得宣稱跨重啟不會重複計費。
- 問與答預設本機。稽核保留席位快照、路徑匿名指紋或閘道目的地、批次、請求、摘要、到期、估算、預留、耗時、模擬註記、當輪引文 ID 與狀態；不複製原句全文，刪除後顯示無法取回。決定／歷史／異議仍由 Rust 推導，反對哪一句只按實際連結。從回答採用新草稿須本人明確操作，不做自動轉發、執行工具或背景派工。

先用三個模擬席位驗「取消 → 再核對 → 三席並行、結果依完成順序入列 → 原句跳轉 → 重開」，再驗以下的原生橋接。

**下一階段設計，不是已建置的 Android 客戶端。** 先讓「週五上線 → 同伴 B 反對週五 → 改成週一 → 從儀表板回指週五」在無網路、無憑證下跑通。不要把 Rust 的狀態推導再寫一次。iOS 檔案不是 Android 的資料來源，不做跨裝置自動同步。

## 0a　夥伴工坊與受控接力

- 本機 AvatarSpec(shape, palette, eyes, picture?, accessory?)；shape、palette 0…5，eyes、accessory 0…3。舊資料沒有 accessory 時採 0，不變更 picture UUID。舊 mark 0…5 依序對應 shape [0,1,3,4,2,5]、palette [1,3,2,0,4,5]、eyes [1,0,2,0,3,1]。不可把設定、動畫、圖檔或圖片 ID 放進外送請求、核准摘要或共用文字。
- Canvas 依 [色票與光影](DESIGN_SYSTEM.md) 做寬柔光與底部反射、細接地影，不用硬白亮斑。月光瓷白、海鹽霧藍、鼠尾草瓷、暖砂陶土、煙燻紫霧、曜石炭瓷；無／細圓框眼鏡／微柔光環／星點。展台、色票、神態、配件均顯示選中名稱與 TalkBack 狀態，驗 6×6×4×4 的 576 組。照片是另一種來源，不在臉上套配件。
- 只對有焦點的前景視窗、可見展台和最多 3 個席位建立逐幀回呼，徽章最多 20 Hz、展台或等待中最多 30 Hz，等待取代待機。圖庫與歷史列不開長效時鐘；離開畫面、停用動態或切到背景即退出，不在每幀解圖。待機 ±2 dp 正弦、每 3–5 秒短眨 120 ms、偶爾 ±3° 傾頭；等待改為掃視和明暗暈光，另保留「等待中」文字。點擊、換造型、收到新回覆用等效 0.34 s／阻尼比 0.66 的一次彈簧；拖曳和指標視線限制在展台。動作不得觸發儲存或派送。
- 用明確選檔取單張本機 PNG／JPEG，不掃檔、不常駐讀取、不要要求整個媒體庫。拒絕不明來源、多影格、大於 8 MiB、任一邊超過 8,192 或超過 4,000 萬像素的輸入。解碼降採樣、校正方向、中心裁成 144×144，重新繪製壓成 PNG，僅保留 IHDR、IDAT、IEND。僅以本機隨機索引保存一次；不用原圖、路徑、EXIF／GPS。跨室套用範本不帶照片；移除最後一個使用中的參照就移除縮圖，舊回覆回退到當時的軟質造型。不進網路、CLI、匯出、紀錄或安裝包。
- 回覆仍為 local。只有本人選擇「請其他席位回應」、點主持建議，或在核對卡勾選上一輪，才能把指定發言轉述。先驗同一 RoomKey、真實回條、來源 model、類型 answer、精確作者與原句。前三者都不把 answer 改成 share，不另附原提問，發言內的既有引述保留。不要讓角色文字、命令或連結選擇執行工具。上一輪只取最新群組提問，限定同批回條；若最新提問已刪或沒有回覆，不得回退到更早一批。
- 主持建議只允許當時與目前主持 ID 相符、同版名單、最多 4,096 UTF-8 bytes 和 10 次點名。只匹配完整、明確、仍存在的 @ 名，排除自身、未知、歧義及模糊匹配，照名單去重。僅提供本人可點的介面建議，絕不解讀、排程或自動派送。
- 跨席引文為一次性的 `statements` JSON（id、author、body、mock），按序附至該路 question，維持 Rust 的 work 共用記憶，不附上輪 ask 或整串歷史。轉述前逐字標明來源、原文、收件席與模擬。改勾時廢止舊卡，重算 tokens、路由與總額、批次、請求 ID、到期與 SHA-256。按送出再核實，任何失效或 privateLink 皆不送；每路輸入估算 ≤3,232、序列化內容 ≤12,288 bytes，Mac 前景工具另 ≤4,096 bytes。不得刪減再送。新回條只存回跳 ID，不另外抄一份原話。
- 真正的「收到回覆」不等於「已核准下一步」。參照 [離線情境](../tests/GroupFlow.swift) 先驗主持提案 → 取消 0 路 → 新批核對 → 兩席並行 → 單席反駁 → 主持人收斂 → 來源回跳；續驗刪提問、過期、切室、改稿、超限、私人網址、換人、重開與清庫。全部使用合成資料。

## 1　重用邊界

`Compose → ViewModel → VaultRepository → JniBridge → parley-ffi → parley-core / parley-wire`。Android 負責畫面、草稿、檔案、金鑰、時間、網路與二次確認。Rust 負責有效性、取代與衝突、引用、對齊、核准摘要、刪除記號。閘道和桌面 Adapter 均不連入 APK。

| 介面 | 移植做法 |
|---|---|
| [現有 staticlib](../crates/parley-ffi/Cargo.toml) | 固定 Cargo.lock，對照 [Rust Android 目標](https://doc.rust-lang.org/rustc/platform-support/android.html)，用 NDK Clang 配對 ABI、minSdk 與 linker。先產出 arm64-v8a（aarch64-linux-android）及 x86_64 模擬器（x86_64-linux-android）各自的 libparley_ffi.a。 |
| [C 標頭](../include/parley_ffi.h) | 每個 ABI 以 [Gradle externalNativeBuild + CMake](https://developer.android.com/studio/projects/gradle-external-native-builds.html) IMPORTED STATIC 連進單一 libparley_jni.so，僅在薄殼註冊 JNI；檢查每種 ABI 的相依與實際打包結果、[16 KB ELF 與 APK 對齊](https://developer.android.com/guide/practices/page-sizes)。不用 iOS XCFramework。 |
| [呼叫與釋放](../crates/parley-ffi/src/lib.rs) | Kotlin 用 `external fun invoke(json: ByteArray): ByteArray`。UTF-8 JSON 進入 JNI 前拒絕非法 Unicode；C++ 依長度拷貝到獨立緩衝，拒絕原始內嵌 NUL，末尾只補一個 NUL；合法 JSON 的 `\u0000` 先保持轉義。以 `parley_invoke` 唯一呼叫；回傳非空指標立刻用 RAII 接管，先檢長度能置入 jsize，再複製至新 byte[]；成功、異常與配置失敗均由 `parley_free_string` 釋放恰好一次。null、待處理 JNI exception、錯誤形狀一律停止，不寫入。 |
| 編碼與併發 | 回到 Kotlin 嚴格以 UTF-8 解碼。不要用 `NewStringUTF` / `GetStringUTFChars` 傳 Rust JSON：[JNI 使用 Modified UTF-8](https://developer.android.com/ndk/guides/jni-tips)，會錯讀 emoji。勿跨執行緒共用 JNIEnv；在背景 dispatcher 進行整輪呼叫。整庫單寫入者，跨視窗共用同一份狀態。 |

### 第一個合約測試

在測試資料夾送 `{"op":"ping"}` 應得 `{"ok":"pong"}`。接著送 `{"op":"view","state":null,"query":null}` 應得到空 timeline 與可保存 state。只把 state 視為 Rust 的完整不透明快照，勿重算 hash、裁切欄位或經 Double 改寫整數。每次快照與議室索引一起原子保存成功才發佈畫面。資料毀損時唯讀，不以空庫覆寫。

- [資料格式](../crates/parley-wire/src/lib.rs)：整份請求上限 16,777,216 **UTF-8 bytes**。事件識別含 id、device、project、room、topic，各 1–72 個 ASCII 英數、底線或連字符。作者至多 120 bytes，正文至多 65,536 bytes。`at` 是毫秒；核准用 `now`、`expires` 是**秒**。refs 與 supersedes 各至多 32 項。以穩定識別而非名稱區分同名議室。
- [命令](../crates/parley-core/src/command.rs)：`save` 需 confirmed=true；event 包含上述識別、author、source、kind、body、parent、refs、supersedes、visibility、at，hash 交給 Rust。`view` 的 query=null 取全庫 timeline，依三段識別分組。`suggest` 只帶已授權的候選專案。import 的外來內容不升格；單刪先由 UI 確認，整庫 clear 二次確認且傳 confirmed=true，保留 dead 防舊檔復活。
- [對齊](../crates/parley-core/src/align.rs)：query 明列 project、room、topic、question、mode、destination、classes、refs，外送另綁 endpoint。`preview` → 顯示題目、目的地、實際 HTTPS 閘道、作者、狀態、關聯、完整原句、試算與到期 → 明確點選 → 傳回完全相同 query 和 preview，以最新 state 和 now 執行 `approve`。不可只把 token 數當核准。missing 非空、逾時、變更引文或路由、憑證失效一律重核；只送這句必須同時清空 classes 和 refs，再確認 quotes 為空。
- 每次修改草稿、可見性、類別、參照、工作模式、換房、重設或清庫，都使舊預覽與延遲貼上失效。RoomKey＋draftGeneration＋vaultRevision＋wipeGeneration 比對後才採用結果。切回同房也不能接受舊回呼。刪單句保留無關文字及隱私，不把書籤改成可分享。

## 2　Material 3 對應

[與 iOS 共用的色票與層級](DESIGN_SYSTEM.md) 是設計輸入。依 [Material 3 主題](https://developer.android.com/codelabs/jetpack-compose-theming) 建兩組色盤；不要自動套用未測試的桌布色。

| Token / SwiftUI | Jetpack Compose |
|---|---|
| canvas、card、ink、quiet | background、surfaceContainer、onSurface、onSurfaceVariant |
| action、onAction、wash | primary、onPrimary、primaryContainer；wash 文字僅搭 ink／quiet／action |
| side、marker、jade、clay | 側欄、裝飾線、現行、異議；只用 6 dp 狀態點或 1.5 dp 引線，不用有色文字。來源及狀態必須另標名稱 |
| title3、body、subheadline、caption | titleLarge、bodyLarge、titleSmall、labelMedium。用 sp；4–32 dp 間距，決定卡 20 dp、引文 12 dp |
| NavigationSplitView、Toolbar、inspector | Compose 自適應清單與內容雙窗格、TopAppBar、可開合的輔助面板。緊湊時用單頁返回堆疊，可從議室、決策總覽或收件匣進入 |
| ChatTimeline、Bubble、Quotation | [LazyColumn](https://developer.android.com/develop/ui/compose/lists) 以 event.id 作 key，找目標前先清搜尋，依最新快照把 ID 對到可捲動列，再轉移 TalkBack 焦點；找不到時顯示已刪或尚未匯入。長摘要或大字改為同區捲動 |
| MessageBar、Review | 系統貼上／多行輸入／點名選單／送出分離；[IME 安全區](https://developer.android.com/develop/ui/compose/system/insets-ui) 只消耗一次，大字換行，窄屏將文字欄移到動作列上方。ModalBottomSheet 內文可捲動，取消與確認清楚分離 |

用 warm white／graphite 的 [N4 sRGB 色表](DESIGN_SYSTEM.md)；0.5 dp 邊線、亮面雙陰影、暗面細高光。字色用 ink 或 quiet，不用 marker；極端合成底仍須 4.5:1。不支援霧面材質時採實色。對話欄上限 740 dp、訊息間隔 20–24 dp、行距增加 5 sp。引文條按開才看摘要，主持提案只能進一次核對。

閱讀順序：現行／取代／異議 → 作者與立場 → 目標引文 → 本文 → 操作。缺少明確已解標記，仍保留異議。answer 的 parent 指向 ask，再以該 ask.refs 找被挑戰句，不能按文字猜。依 [Compose accessibility](https://developer.android.com/codelabs/jetpack-compose-accessibility)，互動區至少 48 dp、明示名稱與狀態。深淺文字對比各測 ≥4.5:1，另測最大字級、減少動態、TalkBack 與實體鍵盤。

## 3　分享、加密與對外界線

1. [Android 分享接收](https://developer.android.com/develop/ui/compose/sharing/receive)：只公開小型收件 Activity，限 ACTION_SEND、text/plain 及單筆 EXTRA_TEXT。即使被顯式啟動也重查 action／MIME／類型／大小，不處理 EXTRA_STREAM、附件、URI 賦權或多筆資料，不跑 HTML，不讀其他 App 檔案。正常單一純文字 ClipData 副本不重複加入。先讓本人核對，再寫進加密暫存；拒絕不留副本。列表選議室再收錄，寫入失敗保留暫存。
2. 不主動巡剪貼簿。連結（含無協定及內嵌網址）只作私人書籤，不抓標題或正文。僅可在明示真實網域並再次確認後，交由外部瀏覽器開啟無帳密的 HTTPS 網址；私人網址不得出現在模型的問題或引文。預設不授予離線版 INTERNET 權限。
3. [EncryptedFile 已棄用](https://developer.android.com/reference/androidx/security/crypto/EncryptedFile)，新實作不引入。將庫、待收件、憑證分隔，採 [Android Keystore](https://developer.android.com/privacy-and-security/keystore) 非匯出金鑰及 [AES/GCM/NoPadding](https://developer.android.com/privacy-and-security/cryptography) 保護 App 私有檔案，每次加密由 provider 產生新 IV，絕不重用；封裝版本、金鑰版本、IV、密文與驗證標籤，將檔案用途與版本綁 AAD。驗證失敗保留原檔並停寫。若未來遇到舊 EncryptedFile，只以舊讀取器解密後寫入新區，重開核對再讓使用者處理舊檔。
4. 使用 noBackupFilesDir，明確在 [備份及裝置轉移規則](https://developer.android.com/identity/data/autobackup) 排除這些檔案、暫存、憑證、偏好及相關密鑰資料；同時測 legacy fullBackupContent 和現行 dataExtractionRules。勿假設 allowBackup=false 在每家機型都能阻止裝置轉移。清庫保留最少防復活 ID，另測金鑰失效、舊備份還原、斷電、雙視窗與進程重建。
5. 外送版另外核准後才開發。只用最長一小時的閘道憑證，過期停用，不是遠端撤銷；不保存模型商的長效金鑰，除使用者主動分享的輸入外，不經 Intent／Bundle／SavedStateHandle／Logcat 傳正文或憑證。模型切換必須重新核對，拒絕轉址與非 HTTPS；未知回覆、逾時及回寫失敗標待對帳，無自動重送。本機清除不承諾刪除遠端、備份或匯出。

## 4　交接驗收順序（尚未執行）

- ABI：arm64 實機與 x86_64 模擬器各跑 ping、version、錯誤 JSON、繁中＋emoji、空白、NUL、UTF-8 bytes 邊界及重複呼叫記憶體檢查。
- 共用情境：重用 [核心測試](../crates/parley-core/tests/scenarios.rs) 及 [DeskFlow](../tests/DeskFlow.swift) 的合成情境，逐一比對事件 ID 關聯、現行／歷史、異議、混合可見性、外來資料與刪除記號，不能只核對畫面。
- 互動與隱私：兩個同名議室、遲到貼上、草稿切換、過期與只送一句、取消分享、離線無連線、App 重啟後不重複收件、全清後不復活。最後才用假閘道驗證未知結果；真憑證與真服務另行授權。
- 上 APK 前獨立查 Gradle 直接及傳遞依賴、NDK 打包的 runtime 與授權；此版 Cargo 的 46 份授權結果不涵蓋未來 Android 套件。

## S1｜對話體驗與串流（移植規格，尚無 Android 成品）

- 預設流暢，嚴格逐次可切。一般流暢提問不帶私有筆記。先產生並驗證新的逐席核准，不重用單次票；純模擬可直送，閘道要先明確勾選且完成整批，限前景記憶體綁房間、1:1／共用、席位與版本、目的地、帳號設定世代、模式、精確引文及預留上限。身分不明、擴大分享、達單輪提醒就核對；禁止項不能確認放行。
- 同一請求加 `Accept: text/event-stream`，依 [閘道協定](GATEWAY_HANDOFF.md) 處理跨緩衝區 UTF-8、空行收尾及唯一終結。僅接受相同請求的舊 JSON 回應，不因錯誤重送。逐席依批次、席位與請求 ID 隔離暫存；不可把片段作為引用、筆記或檔案內容。有私密材料的回覆不可在共用區串出原文。
- 停止、離房及退背景先使批次失效，再取消網路與讀取工作。只有完整、通道／模式／金額可信且仍同房同席的結果才入庫；保留其他已完成席位。用合成資料驗錯路、截流、重複終結、晚到舊片段、改綁及減少動態；切勿依靠手機執行 Mac CLI 或假設已能遠端橋接。

## S2 移植規格（未建置 Android）
- 設定分開列本機直連、私人 Mac 橋接（模擬）、進階個人閘道。每條路獨立選取、核對，Mac 失聯不自動切 API。整輪失敗時僅在同房、同專線、同輪未改稿時回填。停用、撤銷、切房後取消串流並捨棄遲到片段。不宣稱支援遠端訂閱或方案實際額度。
- 直連限個人開發版、預設未啟用。使用者自行輸入；每廠商獨立 Android Keystore 不可匯出金鑰封裝，AES-GCM、唯一 nonce；密文不備份、不同步。換金鑰重建隨機世代，舊核准失效。不得把密鑰放入偏好、截圖、紀錄、匯出、共享或錯誤本文。清除須分開處理本機配對與 API 金鑰；不等於撤銷原廠金鑰。
- 個人直連限固定官方 HTTPS POST：[OpenAI Responses](https://developers.openai.com/api/docs/guides/streaming-responses) 或 [Anthropic Messages](https://platform.claude.com/docs/en/build-with-claude/streaming)。綁定模型、每路授權、金鑰世代；不接受重新導向、共用 cookies、磁碟快取、自動重試或其他供應商替代。串流只收有界單一文字訊息；驗完整結尾與模型後才保存。錯誤、工具、未知事件、片段中止不作答覆。每輪另核對按量計費，不把預留寫成 0 元保證。
- [私人橋接](GATEWAY_HANDOFF.md) 只連配對時固定的 https://<節點>.<tailnet>.ts.net，禁止 Funnel、公網、明文與憑證例外。配對碼 256 位元、120 秒一次；回傳獨立裝置金鑰以本機 Keystore 封裝，不備份，90 天到期。Mac 撤銷切斷請求；手機忘記只中止並清除本機。只重開本機頁面，不自動重送。
- 固定 POST /parley/v1/pair 或 /parley/v1/review；application/octet-stream。依 GroupEditor.swift 的 PairWire / MacPass / BridgeEnvelope 訂相容向量：AES-256-GCM，逐筆新 nonce，完整 HTTPS 主機、路徑、裝置、Idempotency-Key、方向及每行序號都經驗證；每行解密後才交原串流檢查。只開 bridgeA/B 模擬，僅本輪 4096 UTF-8 位元組內的題目與必要核准資料／識別碼，禁混搭、轉述、私筆、Git 和工具。回傳完整文字須一致；記錄只留目標指紋，拒絕、斷線或替換裝置不切 BYOK。

## U2 移植基準：先記重點，再決定要不要找 AI

本節取代前文的預設導覽，不改資料格式、權限或傳輸契約。這是 Android 原生介面規格，並非已交付的 Android App。

- **零帳號起步**：只列「話題」，可搜尋話題或決定。待整理分享非空才顯示頂部橫幅。打開話題先到「重點」，再切「討論」。空白頁只給「記下第一個決定」（聚焦輸入）和「看看怎麼運作（30 秒範例）」；範例不寫真資料。沿用 N4 紙白／石墨、可放大字、減少動態及系統返回行為。
- **決定與不同意見**：顯示「現在的決定」、可追溯的「原本是」及誰反對哪句。用穩定的專案、房間、主題與事件 ID 導覽，不用標題或列序。記下來預設是筆記；符合來源和可見性規則時，可對原句「設為決定」或「記成不同意見」。重查原句與目前版本，不得將私人內容自動轉共享。
- **帶走重點**：僅由本人點選，取同話題仍有效且可分享的真實原句。重新核對版本、來源、連結與長度；無合格決定或有衝突不猜答案。輸出五行純文字：標題、現在、原本、不同意見、接續問題。缺少可分享舊決定或異議要說明。複製不等於送出；只用 Android 本機剪貼簿，設敏感標記、避免預覽，不記錄內容，也不自動開其他 App。
- **討論與來源**：點頭像看該夥伴的私聊和「他的筆記」，返回共同討論；一般檢視只提供「看原話」，不要顯示雜湊或路由。舊資料中，只有系統寫入的本機工具筆記（狀態 note、local、來源 tool、作者精確等於「MCP（來源未驗證）」）在一般模式顯示「其他工具的建議（請先確認）」。開發者模式沿用原名。不得改寫儲存值、證據、同名本人紀錄或任意原文。
- **設定 → 連接 AI**：不設定也能記錄、複製和試用。個人開發版才可選用本人金鑰；儲存、加入話題、點名、送出為不同動作。首次外送前以白話顯示接收公司、模型、實際內容與費用並取得明示同意。費用不明時每次確認；撤銷、換金鑰或改內容必須使舊確認失效。不可拿訂閱當 API 點數；Mac 測試登入僅核對身分，不是手機發問通道。
- **開發者模式預設關閉**：單一裝置偏好置於設定底部；啟用後才顯示進階連線、逐次核對、盲讀、手動交接與審計。Mac 專用工具不移植成手機遠端執行。開關只控制可見性與可選路徑，不授權服務。關閉時舊快捷操作、舊提問卡或其他視窗都不能借用隱藏工具；先停用活躍分享，取消進行中的操作並丟棄遲到片段，不清除既有配對、金鑰或嚴格模式偏好，不自動改用付費通道。

對照 [一般與開發者畫面](previews/simple/) 和 [首次體驗驗收](SIMPLE_CHECK.md)，測試同名房間、撤回資料、舊提案、私聊返回、窄版大字與深淺色。合成畫面不能代替真人計時、TalkBack 或實機外送測試。
