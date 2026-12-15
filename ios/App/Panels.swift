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
          Button(action: { d.prepare(p.destination, question: p.question, only: true) }) {
            Text("只送這句 · 重新預覽").font(TypeScale.small.bold()).foregroundStyle(t.action).frame(minHeight: 44)
          }.buttonStyle(.plain).accessibilityHint("不附其他記憶，再次確認才會送出")
        }
      }
    }.padding(.horizontal, 16).padding(.vertical, 8).background(t.card)
  }
}
@MainActor @ViewBuilder private func settingPage<V: View>(_ title: String, _ icon: String, @ViewBuilder next: () -> V)
  -> some View
{
  #if os(iOS) || PARLEY_MAC
    NavigationLink(destination: next().inlineBar()) {
      PolicyRow(title: title, symbol: icon)
    }.buttonStyle(.plain).accessibilityLabel(title)
  #else
    PolicyRow(title: title, symbol: icon)
  #endif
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
        Text("本機記錄、自訂夥伴、搜尋、回看原話與不同意見、匯出和刪除。")
        Text("閱讀字級、隱私保護與送出前核對，兩種方案都保留。").font(TypeScale.small).foregroundStyle(t.quiet)
      }.padding(16).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
      VStack(alignment: .leading, spacing: 10) {
        Text("Pro · 規劃中").font(TypeScale.key).accessibilityAddTraits(.isHeader)
        Text("考慮一次買斷 NT$290，尚未定價。").font(TypeScale.small.bold()).foregroundStyle(t.action)
        Text("構想是把多個話題的決定整理成簡報，對照不同輪次的意見，並重用多輪審查流程。這些功能尚未提供。")
      }.padding(16).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
      Text("模型費用另計").font(TypeScale.body.bold()).accessibilityAddTraits(.isHeader)
      Text("兩種方案都不含模型用量。連接其他 AI 可能另行收費。預估費用不代表帳單上限。")
        .font(TypeScale.small).foregroundStyle(t.quiet)
    }.lineSpacing(3).padding(16)
  }
}

struct ChatPreferences: View {
  @ObservedObject var d: Desk
  @Environment(\.tones) var t
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionLabel(name: "對話體驗")
      VStack(spacing: 0) {
        Menu {
          Picker("模式", selection: $d.strict) {
            Text("流暢對話模式").tag(false)
            Text("嚴格逐次核對模式").tag(true)
          }
        } label: {
          PolicyRow(title: d.strict ? "嚴格逐次核對模式" : "流暢對話模式", symbol: "bubble.left.and.text.bubble.right")
        }
        Divider()
        Menu {
          Picker("單輪提醒", selection: $d.reminder) {
            Text("關閉").tag(0)
            ForEach([500_000, 1_000_000, 2_000_000], id: \.self) { Text(reserveLabel($0)).tag($0) }
          }
        } label: {
          PolicyRow(title: "單輪提醒 · " + (d.reminder > 0 ? reserveLabel(d.reminder) : "關閉"), symbol: "bell")
        }
      }.buttonStyle(.plain).paper(t.card).disabled(d.sending)
        .onChange(of: d.strict) { _, new in
          UserDefaults.standard.set(new, forKey: "chat.strict")
          if new {
            UserDefaults.standard.set(false, forKey: "chat.autoRelay")
            d.activeRelay?.endTrial(d)
          }
        }
        .onChange(of: d.reminder) { _, new in UserDefaults.standard.set(new, forKey: "chat.threshold") }
      Text(d.strict ? "每輪先核對提問、引文、各席口袋與費用。" : "模擬可直接聊。外送先核對，勾選後同一議室、席位和材料可直送。一般直送不帶口袋；需要筆記時改用嚴格模式。")
        .font(TypeScale.caption).foregroundStyle(t.quiet)
      Text("提醒按閘道預留額，不是帳單上限。直連、橋接與 CLI 仍逐輪核對。").font(TypeScale.caption).foregroundStyle(t.quiet)
      RelayPreferences(d: d)
    }
  }
}
extension Desk {
  func addPersonal(_ api: PersonalAPI) throws {
    let engine: Engine = api == .openai ? .directOpenAI : .directAnthropic
    guard !sending, !loading, job == nil, batch == nil, preview == nil, line == nil,
      team.members.count < 10, !team.members.contains(where: { $0.engine == engine })
    else { throw Trouble(code: "members") }
    _ = try personalWire.target(api)
    var list = team
    var mate = Member(name: "", duty: "整理這個話題，保留不同意見。", engine: engine, mark: api == .openai ? 1 : 2)
    mate.name = mate.defaultName(book.room.name, in: list.members)
    list.members.append(mate)
    try replaceTeam(list)
  }
}
struct PersonalKeys: View {
  @ObservedObject var d: Desk
  var desktopPreview = true
  @AppStorage("developerMode") var developerMode = false
  @Environment(\.tones) var t
  @Environment(\.scenePhase) var phase
  final class Entry: ObservableObject {
    @Published var key = ""
    @Published var selected: PersonalAPI?
    @Published var ready = Set<PersonalAPI>()
    @Published var note = ""
    func reset() { (key, selected) = ("", nil) }
  }
  @StateObject private var entry = Entry()
  private func saved(_ api: PersonalAPI) -> Bool {
    #if os(macOS) && !PARLEY_MAC
      d.personalWire.vault.contains(api.slot)
    #else
      entry.ready.contains(api)
    #endif
  }
  private func change(_ api: PersonalAPI, clear: Bool) {
    guard !d.sending && !d.loading && d.job == nil else { return }
    defer { entry.reset() }
    do {
      if clear {
        try d.personalWire.clear(api)
        entry.ready.remove(api)
      } else {
        try d.personalWire.install(api, entry.key)
        entry.ready.insert(api)
      }
      d.permissions.removeAll()
      d.batch?.cancel()
      d.batch = nil
      entry.note = clear ? "已從這部裝置移除，原金鑰仍有效。" : "已存到這部裝置，尚未連線。"
    } catch { entry.note = error.localizedDescription }
  }
  var body: some View {
    Viewport {
      VStack(alignment: .leading, spacing: 16) {
        Text("不連 AI 也能用！").font(TypeScale.key).accessibilityAddTraits(.isHeader)
        Text("先記重點，隨時複製帶去任何 AI。").font(TypeScale.body)
        if PersonalAPI.available {
          Text("想在這裡聊？用自己的金鑰連接，費用另計，不抵訂閱。每次送出前都會先讓你確認。")
          ForEach(PersonalAPI.allCases) { api in
            VStack(alignment: .leading, spacing: 6) {
              HStack {
                Text(api.name).font(TypeScale.body.bold())
                Spacer()
                Text(saved(api) ? "已儲存" : "尚未設定").foregroundStyle(t.quiet)
              }
              if developerMode {
                Text(verbatim: api.model)
                Text(verbatim: api.address).font(TypeScale.caption).foregroundStyle(t.quiet)
              }
              if entry.selected == api {
                SecureField("貼上自己的專案金鑰", text: $entry.key).privacySensitive().autocorrectionDisabled()
                  #if os(iOS)
                    .textInputAutocapitalization(.never)
                  #endif
                  .frame(minHeight: 44).accessibilityLabel(api.name + " 專案金鑰")
                HStack {
                  Button("取消", action: entry.reset)
                  Spacer()
                  Button(action: { change(api, clear: false) }) { Text("儲存").miniPrimary(t) }
                    .disabled(entry.key.isEmpty)
                }
              } else if saved(api) {
                if d.team.members.contains(where: { $0.engine.personal == api }) {
                  Text("已加入「\(d.book.room.name)」，在討論選它就能聊。")
                } else if d.line == nil && d.team.members.count < 10 {
                  Text(verbatim: "目前話題：" + d.book.room.name)
                  Button {
                    do {
                      try d.addPersonal(api)
                      entry.note = "到討論選擇這位夥伴就能聊。"
                    } catch { entry.note = error.localizedDescription }
                  } label: {
                    Text("加入這個話題").miniPrimary(t)
                  }
                } else {
                  Text("請先回到共同討論，並確認還有空位。")
                }
                Button(role: .destructive, action: { change(api, clear: true) }) {
                  Label("從此裝置移除金鑰", systemImage: "trash").rowHit()
                }
              } else {
                Button(action: { (entry.key, entry.note, entry.selected) = ("", "", api) }) {
                  Label("加入金鑰", systemImage: "key").rowHit()
                }
              }
            }.padding(14).paper(t.card).buttonStyle(.plain).disabled(d.sending || d.loading || d.job != nil)
          }
          if !entry.note.isEmpty { Text(entry.note).font(TypeScale.small.bold()) }
          Text("金鑰只存於這台裝置的鑰匙圈，不會同步或再次顯示。移除後，原金鑰仍有效，也不會取消已送出的提問。")
          Text("只在自己的裝置測試。OpenAI 不建議在手機存金鑰。請勿貼密碼或登入資料。").foregroundStyle(t.quiet)
        }
        #if os(macOS)
          if desktopPreview && !developerMode {
            settingPage("用 ChatGPT 帳號登入（測試）", "person.badge.key") { PlanLogin() }.paper(t.card)
            Text("只確認身分，還不能用這個帳號發問。").foregroundStyle(t.quiet)
          }
        #endif
      }.font(TypeScale.small).foregroundStyle(t.ink).padding(18)
    }.background(t.canvas).navigationTitle("連接 AI")
      .onAppear {
        if PersonalAPI.available {
          entry.ready = Set(PersonalAPI.allCases.filter { d.personalWire.vault.contains($0.slot) })
        }
      }
      .onDisappear(perform: entry.reset)
      .onChange(of: phase) { _, v in if v == .background { entry.reset() } }
  }
}

struct SettingsIndex: View {
  @AppStorage("developerMode") var developerMode = false
  #if os(macOS)
    @ObservedObject var host = BridgeHost.shared
    var sharing: Bool { desk?.mcpGrant != nil || !host.address.isEmpty }
  #else
    var sharing: Bool { false }
  #endif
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
      if let desk {
        settingPage("連接 AI", "key") { PersonalKeys(d: desk, desktopPreview: desktopPreview) }.paper(t.card)
        if developerMode {
          ChatPreferences(d: desk)
          VStack(alignment: .leading, spacing: 8) {
            SectionLabel(name: "進階連線")
            settingPage("Mac 私人橋接 · 模擬", "desktopcomputer") { BridgeSettings(desk: desk) }.paper(t.card)
            settingPage("進階 · 個人 API 閘道", "network") { Credentials() }.paper(t.card)
            Text("個人閘道預設以模擬測試，正式 API 另計費。Mac 休眠不會自動切換通道。").font(TypeScale.caption).foregroundStyle(t.quiet)
            #if os(macOS)
              if desktopPreview {
                settingPage("用 ChatGPT 帳號登入（測試）", "person.badge.key") { PlanLogin() }.paper(t.card)
                settingPage("本機工具與雙分身", "terminal") { ProfileEditor(d: desk) }.paper(t.card)
                Text("AGY 只做離線測試；Claude Code 請本人登入。只檢查路徑，不驗帳號或額度。").font(TypeScale.caption).foregroundStyle(t.quiet)
              }
            #endif
          }
        }
      }
      settingPage("隱私與條款", "hand.raised") {
        ScrollView {
          VStack(spacing: 0) {
            settingPage("標準版與 Pro 構想", "square.stack.3d.up") {
              ScrollView { PlanNotes() }.background(t.canvas).navigationTitle("方案比較")
            }
            let pages: [(Policy, String)] = [
              (.privacy, "hand.raised"), (.terms, "doc.text"), (.minors, "figure.2.and.child.holdinghands"),
              (.estimate, "function"), (.refund, "creditcard"), (.removal, "key"), (.publisher, "envelope"),
            ]
            ForEach(pages, id: \.0) { page, icon in
              Divider().padding(.leading, 48)
              settingPage(page.rawValue, icon) {
                ScrollView { PolicyBody(page: page) }.background(t.card).navigationTitle(page.rawValue)
              }
            }
          }.paper(t.card).padding(16)
        }.background(t.canvas).navigationTitle("隱私與條款")
      }.paper(t.card)
      Button(role: .destructive, action: clear) {
        Label("永久清除本機內容", systemImage: "trash").foregroundStyle(t.ink).rowHit().padding(.horizontal, 16)
          .padding(.vertical, 4).paper(t.card)
      }.buttonStyle(.plain).disabled(sending).accessibilityHint("會先顯示清除範圍，確認後才清除")
      VStack(alignment: .leading, spacing: 7) {
        #if os(iOS) || PARLEY_MAC
          Toggle(isOn: $developerMode) { Text("開發者模式").frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(.switch).rowHit().disabled(sending || sharing)
            .onChange(of: developerMode) { _, enabled in
              desk?.permissions.removeAll()
              if !enabled {
                UserDefaults.standard.set(false, forKey: "chat.autoRelay")
                if let desk { desk.activeRelay?.endTrial(desk) }
              }
            }
        #else
          HStack {
            Text("開發者模式")
            Spacer()
            Capsule().fill(developerMode ? t.ink : t.quiet.opacity(0.3)).frame(width: 42, height: 26)
              .overlay(alignment: developerMode ? .trailing : .leading) { Circle().fill(t.card).padding(3) }
          }.rowHit()
        #endif
        Text(sharing ? "請先停止這台 Mac 的分享，再關閉開發者模式。" : "顯示進階工具與連線設定，不會自動連線。")
          .font(TypeScale.caption).foregroundStyle(t.quiet)
      }.padding(14).paper(t.card)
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
      }.scrollContentBackground(.hidden).background(t.canvas).navigationTitle("連接模型")
        .onAppear { ui.access = Access.stored() }
        .onDisappear { (ui.token, ui.access) = ("", nil) }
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
    var connect = false
    @StateObject private var ui = SettingsState()
    var body: some View {
      NavigationStack {
        Group {
          if connect {
            PersonalKeys(d: d)
          } else {
            ScrollView { SettingsIndex(clear: { ui.clear = true }, sending: d.sending, desk: d) }
              .background(t.canvas).navigationTitle("設定")
          }
        }.inlineBar()
          .toolbar { Button("完成") { dismiss() } }
          .alert("永久清除本機內容？", isPresented: $ui.clear) {
            Button("取消", role: .cancel) {}
            Button("確認清除", role: .destructive) {
              d.remove(nil, confirmedWipe: true)
              if d.message == nil {
                #if os(macOS)
                  PlanRun.forget()
                #endif
                dismiss()
              }
            }
          } message: {
            Text("清除這部裝置的話題、內容、分享及金鑰，保留刪除紀錄和偏好。已匯出、備份或傳出的副本不會清除。")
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

// MARK: - Sign in with ChatGPT · Mac-only identity check, never a dispatch route
#if os(macOS)
  import CryptoKit
  import Network
  import Security

  enum PlanProof {
    static let origin = "https://auth.openai.com"
    static let scopes = "openid profile email offline_access resource.invoke chatgpt.tokens.use.direct"
    static func url64(_ data: Data) -> String {
      data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
    }
    static func decode(_ s: String) -> Data? {
      let t = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
      guard let d = Data(base64Encoded: t + String(repeating: "=", count: (4 - t.utf8.count % 4) % 4)), url64(d) == s
      else { return nil }
      return d
    }
    static func verify(
      _ jwt: String, keys: [Object], issuer: String, client: String, nonce: String, grant: String, now: TimeInterval
    ) -> String? {
      struct Claims: Decodable {
        let iss, sub, aud, nonce: String
        let exp, iat: Double
        let nbf: Double?
        let azp: String?
      }
      guard jwt.utf8.count <= 16384, !nonce.isEmpty, !client.isEmpty,
        Set(scopes.split(separator: " ")) == Set(grant.split(separator: " "))
      else { return nil }
      let p = jwt.components(separatedBy: ".")
      guard p.count == 3, let header = decode(p[0]), let h = try? JSONSerialization.jsonObject(with: header) as? Object,
        h.str("alg") == "RS256", !h.str("kid").isEmpty, h["crit"] == nil, h["b64"] == nil,
        let sig = decode(p[2]), let body = decode(p[1])
      else { return nil }
      let matching = keys.filter { $0.str("kid") == h.str("kid") }
      let attrs: [CFString: Any] = [kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPublic]
      guard matching.count == 1, let key = matching.first, key.str("kty") == "RSA", key.str("e") == "AQAB",
        key["use"] == nil || key.str("use") == "sig", key["alg"] == nil || key.str("alg") == "RS256",
        key["d"] == nil, key["key_ops"] == nil || key["key_ops"] as? [String] == ["verify"],
        let n = decode(key.str("n")), [256, 384, 512].contains(n.count), n[0] >= 128, sig.count == n.count
      else { return nil }
      func length(_ n: Int) -> [UInt8] { [0x82, UInt8(n >> 8), UInt8(n & 255)] }
      let der = Data([0x30] + length(n.count + 10) + [0x02] + length(n.count + 1) + [0]) + n + Data([2, 3, 1, 0, 1])
      guard let rsa = SecKeyCreateWithData(der as CFData, attrs as CFDictionary, nil),
        SecKeyVerifySignature(
          rsa, .rsaSignatureMessagePKCS1v15SHA256, Data((p[0] + "." + p[1]).utf8) as CFData, sig as CFData, nil),
        let c = try? JSONDecoder().decode(Claims.self, from: body), c.iss == issuer, c.aud == client, c.nonce == nonce,
        (c.azp ?? client) == client, c.iat <= now, (c.nbf ?? c.iat) <= now, now < c.exp, !c.sub.isEmpty
      else { return nil }
      return c.sub
    }
  }
  struct PlanAttempt {
    let host: String, previous: String?, port: UInt16
    let state = UUID().uuidString, nonce = UUID().uuidString
    let verifier = UUID().uuidString + UUID().uuidString
    static let first = "dynamic_agent_client"
    var redirect: String { "http://127.0.0.1:\(port)/auth/callback" }
    var common: [String: String] { ["redirect_uri": redirect, "resource": "https://api.openai.com/v1"] }
    func encode(_ fields: [String: String]) -> String {
      var parts = URLComponents()
      parts.queryItems = fields.map { URLQueryItem(name: $0.key, value: $0.value) }
      return parts.percentEncodedQuery!.replacingOccurrences(of: "+", with: "%2B")
    }
    var request: URL {
      var params = [
        "client_id": previous ?? Self.first, "ext_agent_host_id": host, "response_type": "code",
        "scope": PlanProof.scopes, "nonce": nonce, "state": state, "code_challenge_method": "S256",
        "code_challenge": PlanProof.url64(Data(SHA256.hash(data: Data(verifier.utf8)))),
      ]
      if previous == nil { params["agent_name_hint"] = "Parley" }
      return URL(string: PlanProof.origin + "/api/accounts/authorize?" + encode(params.merging(common) { a, _ in a }))!
    }
    func exchange(_ input: String) -> (String, Data)? {
      let lines = input.components(separatedBy: "\r\n")
      let parts = lines.first?.components(separatedBy: " ") ?? []
      guard input.hasSuffix("\r\n\r\n"),
        lines.map({ $0.lowercased() }).filter({ $0.hasPrefix("host:") }) == ["host: 127.0.0.1:\(port)"],
        parts.count == 3, parts[0] == "GET", parts[1].hasPrefix("/auth/callback?"), parts[2] == "HTTP/1.1",
        let uri = URLComponents(string: parts[1]), uri.fragment == nil, let items = uri.queryItems,
        Set(items.map(\.name)).count == items.count, items.allSatisfy({ $0.name != "error" && $0.value != nil })
      else { return nil }
      let params = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value!) })
      guard params["state"] == state, let code = params["code"], !code.isEmpty,
        let id = params["client_id"] ?? previous,
        !id.isEmpty, id != Self.first, previous == nil || previous == id
      else { return nil }
      let fields = ["grant_type": "authorization_code", "client_id": id, "code_verifier": verifier, "code": code]
      return (id, Data(encode(fields.merging(common) { a, _ in a }).utf8))
    }
  }

  @MainActor final class PlanRun: ObservableObject {
    @Published var status = "只有按下 Continue with ChatGPT 才會開啟 auth.openai.com。"
    @Published private(set) var active = false
    @Published var checkTrial = false
    @Published var exercise = ""
    @Published var trial: Task<Void, Never>?
    func endPractice() {
      trial?.cancel()
      trial = nil
      exercise = ""
    }
    func practice(_ gate: PlanTrialGate = .synthetic) {
      guard trial == nil, !active, gate.allows(optedIn: checkTrial) else { return }
      exercise = "正在本機演練…"
      trial = Task {
        // Local deterministic exercise, not a model or a substitute for a rejected sign-in.
        let (stream, pipe) = AsyncStream<UInt8>.makeStream()
        let player = Task {
          defer { pipe.finish() }
          let parts = ["先找兩人試用，", "各記下一個卡住的地方。"]
          for frame in parts.map({ "{\"delta\":\"\($0)\"}" }) + [
            "{\"answer\":\"\(parts.joined())\",\"mock\":true,\"route\":\"exercise\",\"reservedMicros\":0}"
          ] {
            try await Task.sleep(for: .milliseconds(320))
            for byte in "data: \(frame)\n\n".utf8 { pipe.yield(byte) }
          }
        }
        defer { player.cancel() }
        do {
          let end = try await Frames.read(stream, sse: true) { [weak self] text in
            guard !Task.isCancelled, let self, gate.allows(optedIn: self.checkTrial) else { return }
            self.exercise = text
          }
          try Task.checkCancellation()
          guard gate.allows(optedIn: checkTrial), end.str("route") == "exercise", end["mock"] as? Bool == true,
            end["reservedMicros"] as? Int == 0
          else { throw Trouble(code: "approval_invalid") }
          exercise = end.str("answer")
        } catch {
          if Task.isCancelled { return }
          exercise = "條件不符，已停止。"
        }
        trial = nil
      }
    }
    private var attempt: PlanAttempt?, listener: NWListener?, network: URLSession?
    private static let saved = "personal.registration", device = "personal.host"
    static func forget() {
      for key in [saved, device] { UserDefaults.standard.removeObject(forKey: key) }
    }
    private var timeout: Task<Void, Never>?, connection: NWConnection?
    private let failure = "這次沒有完成登入。已停止，也沒有留下登入憑證。"
    func stop(_ message: String = "已取消。") {
      endPractice()
      timeout?.cancel()
      listener?.cancel()
      connection?.cancel()
      network?.invalidateAndCancel()
      (timeout, listener, network, attempt, connection, active, status) = (nil, nil, nil, nil, nil, false, message)
    }
    func start() {
      guard !active else { return }
      endPractice()
      checkTrial = false
      let p = NWParameters.tcp
      p.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
      guard let server = try? NWListener(using: p) else { return stop(failure) }
      (listener, active, status) = (server, true, "等待本人授權，兩分鐘後停止。")
      timeout = Task {
        try? await Task.sleep(for: .seconds(120))
        if !Task.isCancelled { stop(failure) }
      }
      server.stateUpdateHandler = { [weak self, weak server] state in
        Task { @MainActor in
          guard let self, let server, self.listener === server else { return }
          if case .ready = state { self.open(server) }
          if case .failed = state { self.stop(self.failure) }
        }
      }
      server.newConnectionHandler = { [weak self, weak server] c in
        Task { @MainActor in
          guard let self, let server, self.listener === server, self.connection == nil, let a = self.attempt else {
            return c.cancel()
          }
          self.connection = c
          c.start(queue: .main)
          @Sendable func read(_ prefix: Data) {
            c.receive(minimumIncompleteLength: 1, maximumLength: 8192 - prefix.count) { piece, _, ended, error in
              let data = prefix + (piece ?? Data())
              if !ended, error == nil, data.count < 8192, data.range(of: Data("\r\n\r\n".utf8)) == nil {
                return read(data)
              }
              let done =
                "HTTP/1.1 200 OK\r\nConnection: close\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nContent-Type: text/plain\r\n\r\nReturn to Parley to check the result."
              c.send(content: Data(done.utf8), completion: .contentProcessed { _ in c.cancel() })
              Task { @MainActor in
                guard self.listener === server else { return }
                guard error == nil, let line = String(data: data, encoding: .utf8), let (id, body) = a.exchange(line)
                else { return self.stop(self.failure) }
                self.listener = nil
                server.cancel()
                await self.finish(a, id, body)
              }
            }
          }
          read(Data())
        }
      }
      server.start(queue: .main)
    }
    private func open(_ server: NWListener) {
      let defaults = UserDefaults.standard
      let (registered, stored) = (defaults.stringArray(forKey: Self.saved), defaults.string(forKey: Self.device))
      guard attempt == nil,
        defaults.object(forKey: Self.saved) == nil
          || (stored != nil && registered?.count == 2 && registered?.first?.isEmpty == false
            && registered?.first != PlanAttempt.first)
      else { return stop(failure) }
      let host = stored ?? "urn:uuid:" + UUID().uuidString
      guard let port = server.port?.rawValue, host.hasPrefix("urn:uuid:"),
        UUID(uuidString: String(host.dropFirst(9))) != nil
      else { return stop(failure) }
      defaults.set(host, forKey: Self.device)
      let pending = PlanAttempt(host: host, previous: registered?.first, port: port)
      attempt = pending
      if !NSWorkspace.shared.open(pending.request) { stop(failure) }
    }
    private func finish(_ a: PlanAttempt, _ client: String, _ body: Data) async {
      let ephemeral = URLSessionConfiguration.ephemeral
      (ephemeral.urlCache, ephemeral.httpCookieStorage, ephemeral.urlCredentialStorage) = (nil, nil, nil)
      ephemeral.httpShouldSetCookies = false
      let session = URLSession(configuration: ephemeral, delegate: NoRedirect(), delegateQueue: nil)
      network = session
      let defaults = UserDefaults.standard
      let old = defaults.stringArray(forKey: Self.saved)
      func fetch(_ path: String, _ form: Data? = nil) async throws -> Object {
        guard attempt?.state == a.state else { throw CancellationError() }
        var r = URLRequest(
          url: URL(string: PlanProof.origin + path)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        if let form {
          r.httpMethod = "POST"
          r.httpBody = form
          r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await session.data(for: r)
        guard response.url == r.url, (response as? HTTPURLResponse)?.statusCode == 200, data.count < 262144,
          let parsed = try JSONSerialization.jsonObject(with: data) as? Object
        else { throw CancellationError() }
        return parsed
      }
      do {
        let config = try await fetch("/.well-known/openid-configuration")
        let (token, jwks) = ("/api/accounts/oauth/token", "/.well-known/jwks.json")
        guard config.str("issuer") == PlanProof.origin, config.str("jwks_uri") == PlanProof.origin + jwks,
          config.str("authorization_endpoint") == PlanProof.origin + "/api/accounts/authorize",
          config.str("token_endpoint") == PlanProof.origin + token, old?.first == a.previous
        else { throw CancellationError() }
        let keys = try await fetch(jwks).list("keys")
        let reply = try await fetch(token, body)
        guard attempt?.state == a.state, reply.str("token_type").lowercased() == "bearer",
          !reply.str("access_token").isEmpty, let expiry = reply["expires_in"] as? NSNumber,
          CFGetTypeID(expiry) != CFBooleanGetTypeID(), expiry.doubleValue > 0,
          let sub = PlanProof.verify(
            reply.str("id_token"), keys: keys, issuer: PlanProof.origin, client: client, nonce: a.nonce,
            grant: reply.str("scope"), now: Date().timeIntervalSince1970)
        else { throw CancellationError() }
        let binding = [client, PlanProof.url64(Data(SHA256.hash(data: Data(sub.utf8))))]
        guard old == nil || old == binding, defaults.stringArray(forKey: Self.saved) == old,
          defaults.string(forKey: Self.device) == a.host
        else { throw CancellationError() }
        defaults.set(binding, forKey: Self.saved)
        stop("已確認你的身分，但還不能用這個帳號發問。這次的登入憑證已丟棄。")
      } catch { if attempt?.state == a.state { stop(failure) } }
    }
  }
  // The ID check proves neither a workspace binding nor a pre-send credit decision.
  struct PlanTrialGate {
    static var synthetic: Self {
      Self(
        scope: PlanProof.scopes, subject: "local", currentSubject: "local", workspace: "local",
        currentWorkspace: "local",
        validUntil: .now.addingTimeInterval(10), withinPlan: true, usesCredits: false)
    }
    var scope = "", subject: String?, currentSubject: String?, workspace: String?, currentWorkspace: String?,
      validUntil: Date?
    var withinPlan: Bool?, usesCredits: Bool?
    func allows(optedIn: Bool, now: Date = .now) -> Bool {
      optedIn && Set(scope.split(separator: " ")) == Set(PlanProof.scopes.split(separator: " "))
        && subject?.isEmpty == false && subject == currentSubject && workspace?.isEmpty == false
        && workspace == currentWorkspace
        && (validUntil ?? .distantPast) > now && withinPlan == true && usesCredits == false
    }
  }
  struct PlanLogin: View {
    @StateObject private var run: PlanRun
    init(model: PlanRun? = nil) { _run = StateObject(wrappedValue: model ?? PlanRun()) }
    @Environment(\.tones) var t
    var body: some View {
      Viewport {
        VStack(alignment: .leading, spacing: 16) {
          Text("ChatGPT 方案").font(TypeScale.key)
          Text("僅供個人測試。請使用同一帳號和工作區。首次會在 OpenAI 登記 Parley，向你要求基本身分、離線存取及使用方案的權限。")
          Text("登入只核對身分，不會啟用 API 計費。").bold()
          Text("這裡還不能發問，也不會改用你的金鑰。").font(TypeScale.small)
          VStack(alignment: .leading, spacing: 6) {
            Button {
              run.endPractice()
              run.checkTrial.toggle()
            } label: {
              Label("我想先在本機演練（模擬）", systemImage: run.checkTrial ? "checkmark.square.fill" : "square").rowHit()
            }.buttonStyle(.plain).accessibilityValue(run.checkTrial ? "已開啟" : "未開啟")
            if run.checkTrial {
              Text("範例：試用前，先做什麼？").bold()
              if !run.exercise.isEmpty { Text(run.exercise) }
              Button(run.trial == nil ? "跑一次模擬回覆" : "停止演練") {
                if run.trial == nil { run.practice() } else { run.endPractice() }
              }.frame(minHeight: 44)
            }
            Text("固定範例，不登入、不連線、不扣額度。").font(TypeScale.caption).foregroundStyle(t.quiet)
          }.disabled(run.active).padding(12).paper(t.wash)
          Divider()
          Text(run.status).accessibilityLabel(run.status)
          if run.active { Button("取消驗證") { run.stop() } } else { MainAction("Continue with ChatGPT") { run.start() } }
          Text("這台 Mac 只留裝置、登記及帳號比對碼。離開不會解除授權；請到 ChatGPT 設定解除連結。").font(TypeScale.caption).foregroundStyle(t.quiet)
        }.padding(20).paper(t.card).padding(20)
      }.background(t.canvas).navigationTitle("驗證登入").onDisappear { run.stop() }
    }
  }
#endif
