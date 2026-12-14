import SwiftUI

enum Policy: String, CaseIterable, Identifiable {
  case privacy = "隱私權政策"
  case terms = "服務條款"
  case minors = "未成年使用者與法定代理人"
  case estimate = "模型與費用試算"
  case refund = "退款政策"
  case removal = "資料刪除與憑證撤銷"
  case publisher = "開發者與聯絡方式"
  var id: String { rawValue }
  var paragraphs: [String] {
    switch self {
    case .privacy:
      return [
        "議室、原句與異議儲存在裝置內。自選肖像只保留去除中繼資料的本機縮圖，不隨提問或匯出送出。你可以手動輸入或選檔匯入。只有你按下貼上或透過系統分享時才接收剪貼簿或分享內容；分享的副本先留在 App Group 收件匣。網址只存為私人書籤，不抓取網頁。開啟連結後，對方網站會收到一般瀏覽連線資訊。",
        "手動貼入的 Gemini 回覆與 Dot 交接各自只存本機，不進入模型請求、共享記憶或匯出，來源無法驗證。人格專線與私有筆記分席保留在本機，不進共享匯出。回覆可在機內摘成待確認草稿。每席可在核准後取得自己的筆記與最近兩則草稿，可能複述原文；核對時可關閉。移除席位不等於清除本機內容。按下複製交接短文只寫入共享摘要，請留意其他 App 的剪貼簿權限。",
        "本機整理不需連網。你確認送出後，個人閘道會收到題目、所列引文、作者、狀態、關聯及驗證用識別資料，只有正式模式才會再把必要內容交給選定的 OpenAI 或 Anthropic。原句可能包含他人資訊，請先確認有權分享。若不同意，可取消並繼續使用本機功能。",
        "本機模擬不會連網。在 Mac 核對工具後，程式位置與目錄識別資訊只存在本機，清除綁定不會登出。自行選擇 Git 根目錄並確認後，本輪只附所列基準、別名、統計、指紋與摘錄；請檢查原文中的敏感資訊。若在 Mac 選用本機 CLI，指定程式會收到核准文字與引用資料並傳給供應商，可能另計費；請確認程式、設定檔與實際帳號。議室回覆預設不轉送。指定跨席回應或帶入上一輪後，所有列出的席位都會在你確認後取得所列發言、作者與識別碼。不另附原提問，原話中的引述會保留。",
        "本版不含廣告、追蹤或分析 SDK。本專案的參考閘道可記錄摘要識別碼、目的地、狀態、時間與大小，不記錄正文。你選用的閘道、代理及供應商另有保存、跨境處理與刪除規則。正式營運者、地區、期限及申訴方式：[待填入]。",
        "本機資料保留到你刪除，系統備份可能另有副本。匯出的檔案由你管理。可在設定清除內容，或依『開發者與聯絡方式』詢問查閱、更正、刪除與撤回同意。",
      ]
    case .terms:
      return [
        "這是供個人整理及核對討論的測試版。你保有原有權利，僅可加入及傳送有權處理的資料。請勿上傳秘密、侵害他人或違法使用。模型服務須另備相容閘道、授權與額度，遵守各服務條款。",
        "可隨時停止使用及移除憑證。測試服務可能變更或中止，重要內容請另行妥善備份。本說明不排除依法享有的權利。適用地區、生效日與變更通知方式：[待填入]。",
      ]
    case .minors:
      return [
        "未達所在地法定成年年齡時，請先與法定代理人閱讀隱私與費用說明，取得同意後再使用。若所在地或服務商另有最低年齡限制，未符合前不得使用該項服務。",
        "不要在問題裡加入同學的聯絡方式、照片或敏感紀錄。代理人可協助停用閘道、清除本機內容並向相關服務提出資料請求。",
      ]
    case .estimate:
      return [
        "模型可能誤解、杜撰或遺漏資訊，請回看原文並自行判斷。輸出不替代法律、醫療或財務等專業意見。",
        "每次預覽按文字估算輸入 tokens。個人閘道每路最多預留 US$0.50；合併送出依實際路數累計。CLI 費用另計，這不是價格承諾或實際扣款上限。供應商可能另計輸出費，請以帳單為準。逾時或結果不明時先核對帳務，別直接重送。",
      ]
    case .refund:
      return [
        "本版不出售訂閱、點數或付費功能。外部模型或閘道可能另行計費，請向收款方提出帳務與退款申請，是否核准依交易條件和適用法律而定。",
        "若是 Apple 收取的其他交易，可到 reportaproblem.apple.com 檢查資格。清除資料或移除憑證不代表取消付款或取得退款。",
      ]
    case .removal:
      return [
        "設定 → 永久清除本機內容 → 確認清除。這會移除本機議室、正文、待收件與裝置端閘道憑證。系統只保留防止舊檔復活的刪除識別碼及非內容偏好。已匯出檔案、系統備份、已送往服務的資料須分別處理。",
        "只想停止從裝置使用閘道，可在設定移除憑證。若懷疑外洩，請另停用個人閘道並換發新憑證，再向收件服務要求移除資料。裝置無法替你撤銷伺服器憑證。",
      ]
    case .publisher:
      return [
        "開發者／營運者：[待填入]\n客服與隱私信箱：[待填入]\n正式網站：[待填入]\n公開隱私政策網址：[待填入]",
        "這是上架前草稿，尚未公布正式聯絡管道。請勿把憑證、帳號或原始討論附在回報中。",
      ]
    }
  }
}

struct PolicyBody: View {
  let page: Policy
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Text("測試版 · 上架前草稿").font(.caption.bold())
      ForEach(page.paragraphs, id: \.self) { paragraph in
        if page == .privacy {
          let headings = ["本機資料", "何時分享給模型", "工具與跨席轉述", "追蹤與保存", "管理與刪除"]
          if let index = page.paragraphs.firstIndex(of: paragraph), headings.indices.contains(index) {
            Text(headings[index]).font(TypeScale.body.bold()).accessibilityAddTraits(.isHeader)
          }
        }
        Text(verbatim: paragraph).font(TypeScale.body).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
      }
    }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
  }
}
