import SwiftUI

extension Preview {
  var local: Bool { destination == "local" }
  var file: Bool { destination == "export" }
  var network: Bool { !local && !file }
  var rows: [Object] { payload.list("quotes") }
  var question: String { query.str("question") }
  var host: String {
    Access.root(query["gatewayBase"] as? String ?? query.str("endpoint"))?.host(percentEncoded: true) ?? ""
  }
  var expires: Date { Date(timeIntervalSince1970: (proof["expires"] as? NSNumber)?.doubleValue ?? 0) }
  func disconnected(at now: Date) -> Bool {
    network && (host.isEmpty || gatewayUntil.map { $0 <= now } == true)
  }
  // Resolve only the quoted packet. Missing or ambiguous links must not reveal a vault record.
  func dissentCue(for id: String) -> String? {
    guard !id.isEmpty, (payload["missing"] as? [String])?.isEmpty == true,
      payload.roomKey == query.roomKey, payload.str("destination") == destination
    else { return nil }
    let sources = rows.filter { $0.eventID == id }
    guard sources.count == 1, let row = sources.first, row.status == "dissent", row.str("kind") == "dissent",
      let links = row["links"] as? [String], links.count == 1, let key = links.first, !key.isEmpty
    else { return nil }
    let targets = rows.filter { $0.eventID == key }
    return targets.count == 1 ? targets.first?.decisionCue : nil
  }
  var canRemoveContext: Bool {
    network && query["helper"] == nil && (!rows.isEmpty || !(payload["missing"] as? [String] ?? []).isEmpty)
  }
  var issue: String? {
    if !(payload["missing"] as? [String] ?? []).isEmpty { return "有原句遺失或不能分享，請先補齊或改成只送這句。" }
    if network && (privateLink(question) || rows.contains(where: { privateLink($0.text) })) { return "包含私人連結，不能送出。" }
    if network && host.isEmpty { return "尚未設定個人閘道，無法送出。" }
    return nil
  }
}
struct ReviewContent: View {
  @Environment(\.tones) var t
  let p: Preview
  var now = Date()
  func rank(_ row: Object) -> Int { row.str("why") == "explicit" ? 0 : row.status == "dissent" ? 1 : 2 }
  var body: some View {
    if p.disconnected(at: now) {
      VStack(alignment: .leading, spacing: 18) {
        Label("尚未送出", systemImage: "lock.fill").font(TypeScale.small.bold()).foregroundStyle(t.ink)
        Text("目前無法連接 \(speaker(p.destination))").font(TypeScale.title).accessibilityAddTraits(.isHeader)
        Text("還沒有可用的個人閘道，或憑證已過期。這次內容仍在裝置，沒有交給模型。")
          .fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: 8) {
          Text("你的問題").font(TypeScale.caption.bold()).foregroundStyle(t.quiet)
          Text(verbatim: p.question).fixedSize(horizontal: false, vertical: true)
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
        if p.query["helper"] != nil {
          Text(verbatim: p.rows.first.map { "指定原句：「\($0.text)」" } ?? "不附原句。助手沒有連線，不會產生回答。")
        } else {
          Label("不用連線也能查看議室裡的原句，不會產生新回答。", systemImage: "text.quote").font(TypeScale.small)
        }
        Text("需要模型時，到「設定」→「連接模型」，設定好再重新預覽。")
          .font(TypeScale.caption).foregroundStyle(t.quiet)
      }.padding(20)
    } else {
      detail
    }
  }
  var detail: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 10) {
        Label(p.local ? "只在本機查看" : p.file ? "儲存到自選位置" : "即將分享給", systemImage: p.network ? "lock.shield" : "lock")
          .font(TypeScale.caption.bold()).foregroundStyle(t.action)
        Text(speaker(p.destination)).font(TypeScale.title)
        if p.local {
          Text("這些是議室裡的既有紀錄，沒有請模型產生新回答。")
            .font(TypeScale.small).foregroundStyle(t.quiet)
        }
        if p.network {
          Text(
            verbatim: p.host.isEmpty
              ? "未連接閘道" : p.query.str("gatewayMode") + " · " + (p.query["gatewayBase"] as? String ?? p.host)
          )
          .font(TypeScale.small).foregroundStyle(t.quiet)
          Divider()
          HStack {
            Text("估計 \(p.estimate) tokens")
            Spacer()
            Text("預留最多 US$0.50")
          }.font(TypeScale.caption.bold())
          Text(
            p.query.str("gatewayMode").hasPrefix("模擬")
              ? "確認後只傳到個人測試閘道，不呼叫供應商。" : "試算不等於帳單。確認後，個人閘道會把問題與所列引文交給 \(speaker(p.destination))，包含作者及關聯。"
          )
          .font(TypeScale.caption).foregroundStyle(t.quiet).fixedSize(horizontal: false, vertical: true)
        }
      }.padding(16).rowHit().paper(t.wash)
      if !p.file {
        VStack(alignment: .leading, spacing: 7) {
          SectionLabel(name: "你的問題")
          Text(verbatim: p.question).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        }
      }
      SectionLabel(name: p.rows.isEmpty ? "不附帶其他記憶" : "引用的原句 · \(p.rows.count) 項，向下查看完整內容")
      ForEach(p.rows.sorted { rank($0) < rank($1) }, id: \.eventID) { row in
        VStack(alignment: .leading, spacing: 7) {
          HStack {
            Text(row.author).font(TypeScale.small.bold()).foregroundStyle(t.speaker(row).1)
            let label = labels[row.status] ?? "紀錄"
            let cue = row.status == "dissent" ? p.dissentCue(for: row.eventID) : nil
            Text(verbatim: label + (cue.map { " · " + $0 } ?? "")).font(TypeScale.caption.bold())
              .foregroundStyle(row.status == "dissent" ? t.ink : t.quiet)
            Spacer()
            if row.status != row.str("why") {
              Text(labels[row.str("why")] ?? "原句").font(TypeScale.caption).foregroundStyle(t.quiet)
            }
          }
          Text(verbatim: row.text).fixedSize(horizontal: false, vertical: true)
          #if os(iOS) || PARLEY_MAC
            DisclosureGroup("來源識別與關聯") {
              Text(verbatim: row.str("path"))
              ForEach(row["links"] as? [String] ?? [], id: \.self) { k in Text(verbatim: k) }
            }.font(TypeScale.caption).foregroundStyle(t.quiet)
          #endif
        }.padding(12).rowHit().paper(t.card)
      }
      #if os(iOS) || PARLEY_MAC
        if p.file { DisclosureGroup("檢視完整匯出資料") { Text(verbatim: p.payload.str("packet")).font(TypeScale.caption) } }
      #endif
    }.padding(16)
  }
}

struct ReviewControls: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  let p: Preview
  let now: Date
  var body: some View {
    let expired = p.expires <= now
    let blocked = expired || p.issue != nil || d.sending
    VStack(spacing: 6) {
      if p.disconnected(at: now) {
        if p.query["helper"] == nil { MainAction("改看本機原句") { d.lookBack(p) } }
        Button(action: { d.preview = nil }) {
          Text("關閉").iconHit("關閉").foregroundStyle(t.action)
        }.buttonStyle(.plain)
      } else if p.local {
        if let issue = p.issue { Text(issue).font(TypeScale.caption.bold()).foregroundStyle(t.ink) }
        MainAction("完成") { d.preview = nil }
      } else {
        if let issue = p.issue { Text(issue).font(TypeScale.caption.bold()).foregroundStyle(t.ink) }
        Text(expired ? "預覽已過期。請取消後重新核對。" : "5 分鐘內有效 · \(p.expires.formatted(.dateTime.hour().minute().second())) 到期")
          .font(TypeScale.caption).foregroundStyle(t.quiet)
        MainAction(p.file ? "確認後選擇檔案位置" : "確認送出", disabled: blocked) { Task { await d.confirm(p) } }
        if p.canRemoveContext {
          Button {
            d.prepare(p.destination, question: p.question, only: true)
          } label: {
            Text("只送這句 · 重新預覽").font(TypeScale.small.bold()).foregroundStyle(t.action).frame(minHeight: 44)
          }.buttonStyle(.plain).accessibilityHint("不附其他記憶，再次確認才會送出")
        }
      }
    }.padding(.horizontal, 16).padding(.vertical, 8).background(t.card)
  }
}
struct PolicyRow: View {
  @Environment(\.tones) var t
  let title: String, symbol: String
  var body: some View {
    HStack(spacing: 13) {
      Image(systemName: symbol).foregroundStyle(t.action).font(TypeScale.body).frame(width: 22).accessibilityHidden(
        true)
      Text(title).font(TypeScale.body)
      Spacer()
      Image(systemName: "chevron.right").font(TypeScale.caption).foregroundStyle(t.quiet).accessibilityHidden(true)
    }.rowHit().padding(.vertical, 5).padding(.horizontal, 15)
  }
}
struct PlanNotes: View {
  @Environment(\.tones) var t
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Label("方案草案 · 目前沒有販售", systemImage: "info.circle").font(TypeScale.small.bold()).foregroundStyle(t.action)
      VStack(alignment: .leading, spacing: 10) {
        Text("標準版 · 免費").font(TypeScale.key).accessibilityAddTraits(.isHeader)
        Text("本機收錄、自訂席位、搜尋、回看原句與異議、匯出和刪除。")
        Text("閱讀字級、隱私保護與送出前核對，兩種方案都保留。").font(TypeScale.small).foregroundStyle(t.quiet)
      }.padding(16).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
      VStack(alignment: .leading, spacing: 10) {
        Text("Pro · 規劃中").font(TypeScale.key).accessibilityAddTraits(.isHeader)
        Text("考慮一次買斷 NT$290，尚未定價。").font(TypeScale.small.bold()).foregroundStyle(t.action)
        Text("構想是把多間議室的決定整理成簡報，對照不同輪次的意見，並重用多輪審查流程。這些功能尚未提供。")
      }.padding(16).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
      Text("模型費用另計").font(TypeScale.body.bold()).accessibilityAddTraits(.isHeader)
      Text("兩種方案都不含模型用量。連接個人閘道後，服務商可能另行收費。預覽的估算與預留額不是帳單上限。")
        .font(TypeScale.small).foregroundStyle(t.quiet)
    }.lineSpacing(3).padding(16)
  }
}

struct SettingsIndex: View {
  @Environment(\.tones) var t
  let clear: () -> Void
  let sending: Bool
  var desk: Desk? = nil
  var desktopPreview = true
  #if os(iOS) || PARLEY_MAC
    @AppStorage(ReadingSize.key) private var larger = false
  #else
    var larger: Bool { TypeScale.previewLarge }
  #endif
  var reading: some View {
    HStack(spacing: 12) {
      Image(systemName: "textformat.size").foregroundStyle(t.action).accessibilityHidden(true)
      Text("文字大小")
      Spacer()
      Text(larger ? "加大" : "跟隨系統").foregroundStyle(t.action)
      Image(systemName: "chevron.up.chevron.down").font(TypeScale.caption).foregroundStyle(t.action)
    }.rowHit().padding(.vertical, 5).padding(.horizontal, 15).paper(t.card)
  }
  @ViewBuilder func policies(_ pages: [(Policy, String)]) -> some View {
    ForEach(pages, id: \.0) { page, icon in
      if page != pages.first?.0 { Divider().padding(.leading, 48) }
      route(page.rawValue, icon) {
        ScrollView { PolicyBody(page: page) }.background(t.card).navigationTitle(page.rawValue)
      }
    }
  }
  @ViewBuilder func route<V: View>(_ title: String, _ icon: String, @ViewBuilder next: () -> V) -> some View {
    #if os(iOS) || PARLEY_MAC
      NavigationLink(destination: next().inlineBar()) {
        PolicyRow(title: title, symbol: icon)
      }.buttonStyle(.plain).accessibilityLabel(title)
    #else
      PolicyRow(title: title, symbol: icon)
    #endif
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      VStack(alignment: .leading, spacing: 8) {
        SectionLabel(name: "閱讀")
        #if os(iOS) || PARLEY_MAC
          Menu {
            Picker("文字大小", selection: $larger) {
              Text("跟隨系統").tag(false)
              Text("加大").tag(true)
            }
          } label: {
            reading
          }
          .accessibilityLabel("文字大小").accessibilityValue(larger ? "加大" : "跟隨系統")
        #else
          reading
        #endif
        Text("加大只提高最小字級，保留系統的更大文字。").font(TypeScale.caption).foregroundStyle(t.quiet)
      }
      VStack(alignment: .leading, spacing: 8) {
        SectionLabel(name: "連接模型")
        Text("開新議室時只選「模擬」席位，就能離線試用，不必登入或付費。").font(TypeScale.small)
        route("OpenAI 或 Anthropic · API 閘道", "network") { Credentials() }.paper(t.card)
        Text("預設為模擬，核准後只送到你的閘道。正式 API 另計費。iPhone 需自備 HTTPS 入口。").font(TypeScale.caption).foregroundStyle(t.quiet)
        #if os(macOS)
          if let desk, desktopPreview {
            route("本機工具與雙分身", "terminal") { ProfileEditor(d: desk) }.paper(t.card)
            Text("請先自行登入 Claude Code。綁定只核對路徑，不驗證帳號或額度。AGY 正式派送已停用。").font(TypeScale.caption).foregroundStyle(t.quiet)
          }
        #endif
      }
      VStack(alignment: .leading, spacing: 8) {
        SectionLabel(name: "方案與費用")
        VStack(spacing: 0) {
          route("標準版與 Pro 構想", "square.stack.3d.up") {
            ScrollView { PlanNotes() }.background(t.canvas).navigationTitle("方案比較")
          }
          Divider().padding(.leading, 48)
          policies([(.estimate, "function"), (.refund, "creditcard")])
        }.paper(t.card)
      }
      VStack(alignment: .leading, spacing: 8) {
        SectionLabel(name: "隱私、條款與聯絡")
        VStack(spacing: 0) {
          policies([
            (.privacy, "hand.raised"), (.terms, "doc.text"), (.minors, "figure.2.and.child.holdinghands"),
            (.removal, "key"), (.publisher, "envelope"),
          ])
        }.paper(t.card)
      }
      VStack(alignment: .leading, spacing: 7) {
        SectionLabel(name: "資料管理")
        Button(role: .destructive, action: clear) {
          Label("永久清除本機內容", systemImage: "trash").foregroundStyle(t.ink).rowHit().padding(.horizontal, 16).padding(
            .vertical, 4
          ).paper(t.card)
        }.buttonStyle(.plain).disabled(sending).accessibilityHint("會先顯示清除範圍，確認後才清除")
        Text("保留防復活識別碼與非內容偏好。匯出、備份及遠端副本需另行處理。").font(TypeScale.caption).foregroundStyle(t.quiet)
      }
    }.padding(16)
  }
}

#if os(iOS) || PARLEY_MAC
  struct Review: View {
    @Environment(\.tones) var t
    @ObservedObject var d: Desk
    let p: Preview
    var body: some View {
      NavigationStack {
        TimelineView(.periodic(from: .now, by: 1)) { context in
          ScrollView { ReviewContent(p: p, now: context.date) }.background(t.canvas)
            .safeAreaInset(edge: .bottom) { ReviewControls(d: d, p: p, now: context.date) }
        }
        .navigationTitle(p.local ? "本機記憶" : p.file ? "匯出前核對" : "送出前核對").inlineBar()
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { d.preview = nil } } }
      }
    }
  }
  final class SettingsState: ObservableObject {
    @Published var live = false
    @Published var scope = "openai"
    @Published var base = ""
    @Published var token = ""
    @Published var clear = false
    @Published var error: String?
    @Published var access: Access?
  }
  struct Credentials: View {
    @Environment(\.tones) var t
    @Environment(\.dismiss) var dismiss
    @StateObject private var ui = SettingsState()
    var body: some View {
      Form {
        if let access = ui.access {
          Section("目前設定 · 未連線驗證") {
            Text(access.valid ? access.modeLabel + " · " + (access.scope ?? "") : "憑證已過期或設定不完整，請重新設定。")
            Text(verbatim: access.base)
            Text("到期：\(access.until.formatted())")
            Button("移除裝置端憑證", role: .destructive) { ui.clear = true }
          }
        }
        Section("1 · 先選一家，從模擬開始") {
          Picker("供應商", selection: $ui.scope) {
            Text("OpenAI").tag("openai")
            Text("Anthropic").tag("anthropic")
            Text("兩家共用此閘道").tag("both")
          }
          Toggle("使用正式 API", isOn: $ui.live)
          Text(ui.live ? "API 用量獨立計費，不使用 ChatGPT 或 Claude 會員額度。" : "核准後只傳到你的測試閘道，不呼叫模型。想完全離線，請改用「模擬」席位。")
        }
        Section("2 · 配對自己的閘道") {
          #if os(macOS)
            Button("使用這台 Mac 的本機閘道") { ui.base = Access.local }
            Text("先在這台 Mac 啟動閘道，確認模式一致後再配對。只在受信任的本機測試。")
          #else
            Text("請自備受信任的 HTTPS 閘道，Parley 不代架。手機的本機位址不是 Mac。")
          #endif
          TextField("閘道根網址", text: $ui.base)
            .autocorrectionDisabled()
          SecureField("閘道限時憑證（至少 24 碼）", text: $ui.token)
          Text("供應商金鑰只填在閘道，這裡只填限時憑證。存入會取代舊設定，不會送出問題。鑰匙圈憑證最多使用 1 小時，過期請移除。")
          Button {
            do {
              try Access(
                base: ui.base, token: ui.token, until: Date().addingTimeInterval(3600), live: ui.live, scope: ui.scope
              ).save()
              ui.token = ""
              dismiss()
            } catch { ui.error = error.localizedDescription }
          } label: {
            Text("存入鑰匙圈").miniPrimary(t)
          }.buttonStyle(.plain)
        }
      }.scrollContentBackground(.hidden).background(t.canvas).navigationTitle("連接模型").onAppear {
        ui.access = Access.stored()
      }.onDisappear {
        ui.token = ""
        ui.access = nil
      }
      .alert("移除裝置端憑證？", isPresented: $ui.clear) {
        Button("取消", role: .cancel) {}
        Button("移除", role: .destructive) {
          do {
            try Access.clear()
            ui.access = nil
            dismiss()
          } catch { ui.error = error.localizedDescription }
        }
      }.alert("設定未完成", isPresented: present($ui.error), presenting: ui.error) { _ in
        Button("好") {}
      } message: { error in
        Text(error)
      }
    }
  }
  struct Settings: View {
    @Environment(\.tones) var t
    @Environment(\.dismiss) var dismiss
    @ObservedObject var d: Desk
    @StateObject private var ui = SettingsState()
    var body: some View {
      NavigationStack {
        ScrollView { SettingsIndex(clear: { ui.clear = true }, sending: d.sending, desk: d) }.background(t.canvas)
          .navigationTitle("設定").inlineBar()
          .toolbar { Button("完成") { dismiss() } }
          .alert("永久清除本機內容？", isPresented: $ui.clear) {
            Button("取消", role: .cancel) {}
            Button("確認清除", role: .destructive) {
              d.remove(nil, confirmedWipe: true)
              if d.message == nil { dismiss() }
            }
          } message: {
            Text("清除議室、正文、收件與裝置端憑證，保留防復活識別碼及非內容偏好。匯出、備份和遠端副本不會清除。")
          }
          .alert("清除未完成", isPresented: present($d.message), presenting: d.message) { _ in
            Button("好") {}
          } message: { msg in
            Text(msg)
          }
      }
    }
  }
#else
  typealias Credentials = EmptyView
#endif
