import SwiftUI

struct Review: View {
  @ObservedObject var d: Desk
  let p: Preview
  @Environment(\.dismiss) var dismiss
  var body: some View {
    let off = p.destination == "local"
    let file = p.destination == "export"
    let missing = (p.payload["missing"] as? [String] ?? []).count > 0
    NavigationStack {
      List {
        Section("目的地") {
          Text(file ? "Markdown · 自選檔案位置" : off ? "本機檢視，不外送" : p.destination)
          Text(verbatim: p.query.str("question"))
          if !off && !file {
            Text(p.query.str("endpoint").isEmpty ? "尚未設定閘道" : p.query.str("endpoint"))
            Text("輸入上估 \(p.estimate) tokens · 單人閘道預留最多 US$0.50，非實際扣款。")
          }
        }
        Section("引用原句 · \(p.payload.list("quotes").count)") {
          ForEach(p.payload.list("quotes"), id: \.eventID) { row in
            VStack(alignment: .leading, spacing: 7) {
              Text("\(row.str("author")) · \(labels[row.str("status")] ?? "")").font(.headline)
              Text(verbatim: row.str("body"))
              Text("選入原因：\(labels[row.str("why")] ?? "明確引用")").font(.caption)
              Text(verbatim: row.str("path")).font(.caption2.monospaced())
            }
          }
        }
        if missing { Text("部分引用缺失或不允許分享。請先補齊，或另開只含這句的預覽。") }
        if !off {
          Button(file ? "確認後選擇檔案位置" : "確認送給 \(p.destination)") { Task { await d.confirm(p) } }
            .buttonStyle(.borderedProminent).disabled(
              missing || d.sending || (!file && p.query.str("endpoint").isEmpty))
          if !file && (missing || !p.payload.list("quotes").isEmpty) {
            Button("只預覽這句，不帶其他記憶") { d.prepare(p.destination, question: p.query.str("question"), only: true) }
          }
          Text("五分鐘內有效。取消後不會傳送，資料變動需重新預覽。").font(.caption)
        }
      }.navigationTitle("送出前核對").toolbar { Button("取消") { dismiss() } }
    }.tint(ink)
  }
}
final class SettingsState: ObservableObject {
  @Published var base = ""
  @Published var token = ""
  @Published var clear = false
}
struct Settings: View {
  @ObservedObject var d: Desk
  @Environment(\.dismiss) var dismiss
  @AppStorage("letter") var letter = "P"
  @AppStorage("round") var round = true
  @AppStorage("warm") var warm = true
  @StateObject var ui = SettingsState()
  var body: some View {
    NavigationStack {
      Form {
        Section("我的頭像") {
          Badge()
          TextField("顯示文字 · 最多兩字", text: $letter)
          Toggle("圓形", isOn: $round)
          Toggle("杏橘色", isOn: $warm)
        }
        Section("單人測試閘道") {
          if let access = Access.load() {
            Text(access.base)
            Text("到期：\(access.until.formatted())")
            Button("移除手機端憑證") {
              d.attempt {
                try Access.clear()
                dismiss()
              }
            }
          }
          TextField("https://…", text: $ui.base).textInputAutocapitalization(.never).autocorrectionDisabled()
          SecureField("限時憑證，不是原廠 API Key", text: $ui.token)
          Button("存入鑰匙圈 · 最長 1 小時") {
            d.attempt {
              try Access(base: ui.base, token: ui.token, until: Date().addingTimeInterval(3600)).save()
              ui.token = ""
              dismiss()
            }
          }
        }
        Section("隱私與使用條款") {
          ForEach(Policy.allCases) { page in
            NavigationLink(page.rawValue) { ScrollView { PolicyBody(page: page) } }
          }
        }
        Section {
          Button("永久清除本機內容", role: .destructive) { ui.clear = true }.disabled(d.sending)
        }
        Section("支持 Parley") { Text("謝謝你試用。這個版本不收款，也沒有訂閱。") }
      }.navigationTitle("設定").toolbar { Button("完成") { dismiss() } }
        .alert("清除本機內容與測試憑證？", isPresented: $ui.clear) {
          Button("取消", role: .cancel) {}
          Button("確認清除", role: .destructive) {
            ui.token = ""
            ui.base = ""
            letter = "P"
            d.remove(nil, confirmedWipe: true)
            if d.message == nil { dismiss() }
          }
        } message: {
          Text("清除房間、正文、收件與手機端憑證，保留防復活識別碼及非內容偏好。匯出、備份和遠端副本不會清除。")
        }
        .alert("設定未完成", isPresented: Binding(get: { d.message != nil }, set: { if !$0 { d.message = nil } })) {
          Button("好") {}
        } message: {
          Text(d.message ?? "")
        }
    }.tint(ink)
  }
}
