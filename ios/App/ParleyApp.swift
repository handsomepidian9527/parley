import CryptoKit
import SwiftUI
import UniformTypeIdentifiers

extension Desk {
  // Only a decision actually included as current for this reply, with a single direct successor.
  func changedDecision(for id: String) -> (old: Object, now: Object)? {
    guard line == nil, let r = register.reports[id], r.protected == false, r.noteCount == 0,
      r.reviewHash == nil, r.forwarded == nil, let statuses = r.statuses
    else { return nil }
    let keys = r.quotes.filter { statuses[$0] == "current" }
    let room = book.room.roomKey
    guard keys.count == 1, let key = keys.first,
      let old = rows.first(where: { $0.eventID == key && $0.status == "history" }),
      let now = rows.first(where: { $0.status == "current" && $0.replaced == keys }),
      [old, now].allSatisfy({
        $0.roomKey == room && $0.str("kind") == "decision" && $0.str("source") == "owner"
          && $0.str("visibility") == "share" && !$0.text.isEmpty && !privateLink($0.text)
      }),
      rows.filter({ $0.replaced.contains(key) }).count == 1,
      let answer = rows.first(where: { $0.eventID == id }), (try? statement(id)) != nil,
      let ask = rows.first(where: { $0.eventID == answer.str("parent") && $0.roomKey == room && $0.status == "ask" }),
      register.mentions[ask.eventID]?.contains(r.member.name) == true
    else { return nil }
    return (old, now)
  }
}

@MainActor final class HomeState: ObservableObject {
  @Published var discussion = false
  @Published var autoRelay: RelayEngine?
  @Published var jots = [String: String]()
  @Published var first: String?
  func beginFirst(_ d: Desk) -> Bool {
    guard d.line == nil, d.rows.allSatisfy(\.helper), !d.loading, !d.sending else { return false }
    first = d.book.room.roomKey
    return true
  }
  func saveJot(_ d: Desk, _ text: String, in room: String) throws {
    guard jots[room] == text else { throw Trouble(code: "occupied") }
    try d.jot(text, room: room, decision: first == room && d.here.heads.isEmpty)
    jots[room] = nil
    first = nil
  }
  func locate(_ d: Desk, _ key: String) {
    guard d.rows.contains(where: { $0.eventID == key && $0.roomKey == d.book.room.roomKey }) else { return }
    discussion = true
    resetFilter()
    d.jump(key)
  }
  @Published var openPatch = false
  @Published var pocketOpen = false
  @Published var manual: String?
  func enter(_ d: Desk, _ room: Room, _ id: String) {
    guard !d.sending, d.roster(room).members.contains(where: { $0.id == id }) else { return }
    visit(d, room, chat: true)
    guard d.book.room.roomKey == room.roomKey else { return }
    d.line = id
    pocketOpen = false
    memory = false
  }
  @Published var tab = 0
  @Published var path = [Room]()
  var connect = false
  @Published var settings = false { didSet { if !settings { connect = false } } }
  @Published var importing = false
  @Published var creation = false
  @Published var editing = false
  @Published var editingID: String?
  @Published var atlas: (room: String, source: String?)?
  @Published var memory = false { didSet { if !memory { atlas = nil } } }
  @Published var sharing = false
  @Published var seats = false
  @Published var speakerID: String?
  func resetFilter() {
    manual = nil
    speakerID = nil
    filter = ""
    seats = false
  }
  func manage(_ member: Member? = nil) {
    seats = false
    editingID = member?.id
    editing = true
    creation = true
  }
  func propose(_ d: Desk, reason: Object) {
    guard canBegin(d), !d.sending, !d.loading, !d.work, !d.wake,
      let live = d.rows.first(where: { $0.eventID == reason.eventID && $0.status == "dissent" })
    else {
      d.message = "請先完成目前的草稿，或重新選擇反對理由。"
      return
    }
    d.kind = "decision"
    d.local = d.local || live.mask
    d.replyIDs = [live.eventID]
    d.mentions = []
    memory = false
    editDiscussion()
  }
  // This session retains only IDs, approved lane counts and an optional fingerprint of public rows.
  @Published private(set) var totals = [
    String: (
      room: String, ask: String, last: String, expected: Int, ids: [String: (event: String, seat: String)],
      pin: SHA256.Digest?
    )
  ]()
  func tabulate(_ b: Batch, in d: Desk) {
    let room = b.draft.ticket.room
    guard totals[b.id] == nil, !d.sending, d.line == nil, b.draft.direct == nil, b.draft.review == nil,
      d.book.room.roomKey == room, b.lanes.count > 1, b.lanes.allSatisfy({ $0.pocket.notes.isEmpty }),
      let ask = d.register.latest?[room], d.register.mentions[ask] != nil,
      let question = d.rows.first(where: { $0.eventID == ask && $0.status == "ask" && $0.roomKey == room })
    else { return }
    var ids = [String: (event: String, seat: String)]()
    var last: String?
    for row in d.rows where row.roomKey == room && row.status == "answer" && row.str("parent") == ask {
      guard row.mask, row.str("source") == "model", let r = d.register.reports[row.eventID],
        r.batch == b.id, r.protected == false,
        r.revision == b.draft.team.revision, ids[r.request] == nil,
        b.lanes.contains(where: { $0.id == r.request && $0.member.id == r.member.id })
      else { continue }
      ids[r.request] = (row.eventID, r.member.id)
      last = row.eventID
    }
    guard let last else { return }
    totals[b.id] = (room, ask, last, b.lanes.count, ids, nil)
    guard b.draft.relay == nil, b.lanes.count == 2, ids.count == 2,
      question.text.utf8.elementsEqual(b.draft.text.utf8), question.related == b.draft.refs,
      b.lanes.allSatisfy({ lane in
        guard let key = ids[lane.id], let r = d.register.reports[key.event] else { return false }
        return r.digest == lane.digest && r.member == lane.member && r.quotes == lane.quotes.map(\.eventID)
          && lane.quotes.allSatisfy { item in
            r.statuses?[item.eventID] == item.status
              && d.rows.contains { $0.eventID == item.eventID && $0.str("hash") == item.str("hash") }
          }
      })
    else { return }
    let pin = sharedRead(b.id, d)?.pin
    totals[b.id]?.pin = pin
  }
  // Only the current session's complete, independently approved two-seat run can be read.
  // Re-derive from visible rows; never retain reply bodies or reach into a pocket.
  private func sharedRead(_ id: String, _ d: Desk) -> (pin: SHA256.Digest, value: ReadingPair.Value)? {
    guard let t = totals[id], let ask = d.rows.first(where: { $0.eventID == t.ask && $0.roomKey == t.room }),
      ask.mask, ask.status == "ask", ask.str("source") == "owner", !ask.text.isEmpty, !privateLink(ask.text),
      let names = d.register.mentions[t.ask], names.count == 2
    else { return nil }
    let rows = d.rows.filter { $0.str("parent") == t.ask }
    guard rows.count == 2, rows[1].eventID == t.last,
      let a = d.register.reports[rows[0].eventID], let b = d.register.reports[t.last],
      a.batch == id, b.batch == id, received(b, at: rows[1], in: d) != nil, a.mock == b.mock,
      a.member.id != b.member.id,
      Set(names) == Set([a.member.name, b.member.name]), a.quotes == b.quotes,
      let states = a.statuses, b.statuses == states, states.count == a.quotes.count,
      Set(ask.related).isSubset(of: Set(a.quotes))
    else { return nil }
    let team = d.team
    for (row, r) in zip(rows, [a, b]) {
      guard r.noteCount == 0, r.forwarded == nil, r.reviewHash == nil, r.revision == team.revision,
        team.members.contains(r.member), t.ids[r.request]?.event == row.eventID,
        (try? d.statement(row.eventID)) != nil
      else { return nil }
    }
    let quotes = d.rows.filter { states[$0.eventID] != nil }
    guard quotes.count == states.count,
      quotes.allSatisfy({
        $0.roomKey == t.room && !$0.mask && $0.str("visibility") == "share" && states[$0.eventID] == $0.status
          && !privateLink($0.text) && !privateLink($0.str("author"))
      }),
      let data = try? sortedData([
        "rows": [ask] + rows + quotes, "replies": try JSONSerialization.jsonObject(with: JSONEncoder().encode([a, b])),
      ])
    else { return nil }
    return (
      SHA256.hash(data: data), (ask.text, zip(rows, [a, b]).map { ($1.member.name + " · " + $1.badge, $0.text) })
    )
  }
  func pair(_ row: Object, in d: Desk) -> ReadingPair? {
    guard let report = d.register.reports[row.eventID], let t = totals[report.batch], t.last == row.eventID,
      let pin = t.pin, let other = t.ids.values.first(where: { $0.event != t.last })
    else { return nil }
    let pair = ReadingPair(room: t.room, source: t.last, peer: other.event)
    pair.title = report.mock ? "雙席盲讀 · 模擬" : "雙席盲讀"
    pair.checked = { [weak self, batch = report.batch] current in
      guard let self, speakerID == nil, filter.isEmpty, let read = sharedRead(batch, current), read.pin == pin else {
        return nil
      }
      return read.value
    }
    return pair.resolve(d) == nil ? nil : pair
  }
  func received(_ r: Receipt, at row: Object, in d: Desk) -> String? {
    guard let t = totals[r.batch], row.eventID == t.last, d.line == nil, t.room == d.book.room.roomKey,
      t.room == row.roomKey, row.str("parent") == t.ask, d.register.mentions[t.ask] != nil,
      t.ids.allSatisfy({ request, id in
        guard let proof = d.register.reports[id.event] else { return false }
        return proof.batch == r.batch && proof.request == request && proof.member.id == id.seat
          && proof.protected == false
      })
    else { return nil }
    return "本批已收到 \(t.ids.count)/\(t.expected) 份回覆" + (t.ids.count == t.expected ? "" : " · 其餘結果不明")
  }
  @Published var reading: ReadingPair?
  @Published var report: String?
  @Published var removing: String?
  func quote(_ d: Desk, _ row: Object, decision: Bool = false, dissent: Bool = false) {
    guard d.line == nil, d.register.reports[row.eventID]?.protected != true else { return }
    guard canBegin(d), !d.local, !d.work, !d.wake else {
      d.message = "請先完成目前草稿。"
      return
    }
    let source = d.register.reports[row.eventID]?.mock == true ? "（模擬）" : ""
    d.input = "「\(row.author)\(source)：\(row.text)」\n"
    d.kind = decision ? "decision" : dissent ? "dissent" : "note"
    attaching = dissent
    if !dissent && !decision { d.wake = true }
    editDiscussion()
  }
  @Published var attaching = false
  func startRoom(_ d: Desk) {
    editing = false
    editingID = nil
    creation = true
  }
  @Published var search = ""
  @Published var filter = ""
  @Published var deleting: String?
  @Published var link: URL?
  @Published var targets = [URL: Room]()
  @Published var edit = UUID()
  func editDiscussion() {
    discussion = true
    edit = UUID()
  }
  @Published var discard: Incoming?
  func visit(_ d: Desk, _ room: Room, at target: String? = nil, chat: Bool = false) {
    guard d.select(room) else { return }
    resetFilter()
    tab = 0
    path = [room]
    discussion = chat || target != nil
    if let target { d.jump(target) }
  }
  func clear() {
    discussion = false
    jots.removeAll()
    first = nil
    openPatch = false
    pocketOpen = false
    tab = 0
    path = []
    creation = false
    editing = false
    memory = false
    reading = nil
    totals.removeAll()
    report = nil
    removing = nil
    editingID = nil
    attaching = false
    resetFilter()
    search = ""

    targets = [:]
    deleting = nil
    link = nil
    discard = nil
  }
  func canBegin(_ d: Desk) -> Bool {
    d.input.isEmpty && d.kind == "note" && d.replyIDs.isEmpty && d.old.isEmpty
  }
  func canTryPair(_ d: Desk) -> Bool {
    canBegin(d) && d.rows.isEmpty && d.book.room == .first && d.register.teams[d.book.room.roomKey] == nil
      && d.line == nil && d.codeReview == nil && !d.work && !d.local && !d.wake && !d.background && d.mentions.isEmpty
      && !d.sending && !d.loading && d.preview == nil && d.batch == nil && d.demo == nil
      && d.team.members.count >= 2 && d.team.members.allSatisfy { $0.engine == .mock }
      && d.register.pockets?.values.contains { $0.room == d.book.room.roomKey } != true
  }
  func tryPair(_ d: Desk) {
    guard canTryPair(d) else { return }
    d.input = "（範例）上線前，你們各會先檢查什麼？"
    for seat in d.team.members.prefix(2) { d.address(seat) }
  }
  func firstDecision(_ d: Desk) {
    guard d.rows.allSatisfy(\.helper), !d.sending, !d.loading else { return }
    if canBegin(d) {
      d.kind = "decision"
      d.wake = false
      d.mentions = []
    }
    editDiscussion()
  }
  func reply(_ d: Desk, _ row: Object, _ kind: String, resolveAll: Bool = false) {
    guard kind != "decision" || ["current", "conflict"].contains(row.status) else { return }
    if kind == "decision" && d.local && !row.mask {
      d.message = "目前只留本機。請先收錄草稿，或選擇非書籤類別後自行關閉「只留本機」，再更新可分享的決定。"
      return
    }
    d.mentions = []
    d.wake = false
    d.replyIDs = kind == "decision" ? [] : [row.eventID]
    d.old = kind == "decision" ? (resolveAll ? row.decisions(in: d.rows) : [row.eventID]) : []
    d.kind = kind
    d.local = row.mask || d.local && kind != "decision"
    editDiscussion()
  }
}
extension View {
  @ViewBuilder func inlineBar() -> some View {
    #if os(iOS)
      navigationBarTitleDisplayMode(.inline)
    #else
      self
    #endif
  }
  @ViewBuilder func fittedSheet(_ width: CGFloat = 640) -> some View {
    #if os(macOS)
      frame(minWidth: width, minHeight: 580)
    #else
      self
    #endif
  }
}
#if os(iOS) || PARLEY_MAC
  @main struct ParleyApp: App {
    #if os(iOS)
      @StateObject private var desk = Desk()
      var body: some Scene { WindowGroup { Home(d: desk) } }
    #else
      @StateObject private var desk = Desk(
        folder: URL.applicationSupportDirectory.appending(path: "dev.parley.localdesktop"))
      var body: some Scene {
        Window("Parley", id: "workspace") { Home(d: desk).frame(minWidth: 880, minHeight: 570) }.defaultSize(
          width: 1280, height: 800
        ).windowToolbarStyle(.unified)
      }
    #endif
  }
  struct Home: View {
    @ObservedObject var d: Desk
    @StateObject private var ui = HomeState()
    @AppStorage("developerMode") var developerMode = false
    @Environment(\.scenePhase) var phase
    @Environment(\.colorScheme) var scheme
    @Environment(\.openURL) var openURL
    private var t: Tones { Tones(scheme) }
    #if os(iOS)
      @Environment(\.horizontalSizeClass) private var sizeClass
      @ToolbarContentBuilder private func tools(create: Bool = false) -> some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
          if create { Button("新話題", systemImage: "plus") { ui.startRoom(d) } }
          Button("設定", systemImage: "gearshape") { ui.settings = true }
        }
      }
      var topics: some View {
        NavigationStack(path: $ui.path) {
          ScrollView { RoomIndex(d: d, ui: ui) }.background(t.canvas).navigationTitle("話題").inlineBar().toolbar {
            tools(create: true)
          }
          .searchable(text: $ui.search, prompt: "找話題或決定")
          .navigationDestination(for: Room.self) { _ in
            Studio(d: d, ui: ui, wide: false).onDisappear { d.halt() }.toolbar(.hidden, for: .tabBar)
          }
        }
      }
      @ViewBuilder var compact: some View {
        if !developerMode {
          if ui.tab == 2 {
            NavigationStack { Inbox(d: d, ui: ui).navigationTitle("整理分享").toolbar { Button("返回話題") { ui.tab = 0 } } }
          } else {
            topics
          }
        } else {
          TabView(selection: $ui.tab) {
            topics.tabItem { Label("話題", systemImage: "bubble.left.and.bubble.right") }.tag(0)
            NavigationStack {
              ScrollView { Decisions(d: d, ui: ui) }.background(t.canvas).navigationTitle("決策與異議").inlineBar().toolbar {
                tools()
              }
            }.tabItem { Label("決策與異議", systemImage: "checkmark.seal") }.tag(1)
            NavigationStack {
              Inbox(d: d, ui: ui).navigationTitle("收件匣").inlineBar().toolbar { tools() }
            }.tabItem { Label("收件匣", systemImage: "tray") }.badge(d.inbox.count).tag(2)
          }
        }
      }
    #endif
    var split: some View {
      NavigationSplitView {
        GroupIndex(d: d, ui: ui).navigationSplitViewColumnWidth(min: 210, ideal: 244, max: 360)
      } detail: {
        if developerMode && ui.tab == 1 {
          ScrollView { Decisions(d: d, ui: ui) }.navigationTitle("決策總覽")
        } else if ui.tab == 2 {
          Inbox(d: d, ui: ui).navigationTitle("整理分享").toolbar { Button("返回話題") { ui.tab = 0 } }
        } else {
          Studio(d: d, ui: ui, wide: true).onDisappear { d.halt() }
        }
      }.navigationSplitViewStyle(.balanced)
    }
    var body: some View {
      Group {
        #if os(iOS)
          if sizeClass == .compact { compact } else { split }
        #else
          split
        #endif
      }.typePage(t)
        .accessibilityHidden(ui.reading != nil)
        .overlay { if ui.reading != nil { t.canvas.ignoresSafeArea() } }
        .sheet(item: $ui.reading) { pair in ReadingPanel(d: d, pair: pair).id(pair.id).typePage(t).fittedSheet(580) }
        .sheet(isPresented: $ui.pocketOpen) {
          if let pocket = d.compartment, let seat = d.member {
            PocketPanel(d: d, ui: ui, seat: seat, key: pocket.key).id(pocket.key).typePage(t).fittedSheet(500)
          }
        }
        #if PARLEY_MAC
          .onDisappear { d.stopMCP() }
          .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.screensDidSleepNotification)) {
            _ in d.stopMCP()
          }
          .onReceive(
            NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.sessionDidResignActiveNotification)
          ) { _ in d.stopMCP() }
          .sheet(isPresented: $ui.openPatch) { PatchPanel(d: d, ui: ui).typePage(t).fittedSheet(665) }
        #endif
        .sheet(isPresented: $ui.creation) { GroupEditor(d: d, ui: ui).typePage(t).fittedSheet(525) }
        .sheet(isPresented: $ui.attaching) { PickQuote(d: d, ui: ui).typePage(t).fittedSheet() }
        .sheet(isPresented: present($ui.report)) {
          if let id = ui.report { AuditPane(d: d, ui: ui, id: id).typePage(t).fittedSheet() }
        }
        .sheet(isPresented: present($d.batch)) {
          if let batch = d.batch { BatchPane(d: d, batch: batch, ui: ui).id(batch.id).typePage(t).fittedSheet() }
        }
        .onChange(of: phase) { _, next in
          if next == .active {
            d.refresh()
          } else if next == .background {
            #if PARLEY_MAC
              d.stopMCP()
            #endif
            d.halt()
            d.permissions.removeAll()
          }
        }
        .onChange(of: developerMode) { _, enabled in
          d.halt()
          d.permissions.removeAll()
          d.batch?.cancel()
          d.batch = nil
          d.preview = nil
          ui.memory = false
          ui.tab = 0
          ui.resetFilter()
          if !enabled {
            if d.member?.engine.basicLabel == nil { d.line = nil }
            #if os(macOS)
              d.stopMCP()
              BridgeHost.shared.stop()
            #endif
          }
        }
        .onChange(of: d.wipeID) { _, _ in ui.clear() }
        .sheet(isPresented: $ui.settings) { Settings(d: d, connect: ui.connect).typePage(t).fittedSheet() }
        .sheet(item: $d.demo) { example in DemoPanel(example: example).typePage(t).fittedSheet() }
        .sheet(item: $d.preview) { p in Review(d: d, p: p).typePage(t).fittedSheet() }
        .fileImporter(isPresented: $ui.importing, allowedContentTypes: [Pack.markdown, .plainText]) { result in
          d.attempt { d.loadPack(try result.get()) }
        }
        .fileExporter(
          isPresented: $d.exporting, document: d.pack, contentType: Pack.markdown, defaultFilename: "Parley.md"
        ) { result in
          d.attempt { _ = try result.get() }
          d.pack = nil
        }
        .alert("移除夥伴？問答和筆記會保留，不交給同名的新夥伴。", isPresented: present($ui.removing), presenting: ui.removing) { id in
          Button("取消", role: .cancel) {}
          Button("移除", role: .destructive) {
            var team = d.team
            team.members.removeAll { $0.id == id }
            if team.leader == id { team.leader = nil }
            d.attempt { try d.replaceTeam(team) }
          }
        }
        .alert("刪除這句原文？", isPresented: present($ui.deleting), presenting: ui.deleting) { id in
          Button("取消", role: .cancel) {}
          Button("刪除", role: .destructive) { d.remove(id) }
        }
        .alert("捨棄待核對的內容？", isPresented: present($ui.discard), presenting: ui.discard) { item in
          Button("取消", role: .cancel) {}
          Button("捨棄", role: .destructive) {
            d.attempt { try d.discard(item) }
            ui.targets[item.id] = nil
          }
        }
        .alert("離開 Parley？", isPresented: present($ui.link), presenting: ui.link) { url in
          Button("取消", role: .cancel) {}
          Button("開啟網頁") { openURL(url) }
        } message: { url in
          Text(verbatim: "瀏覽器將連線至 \(url.host(percentEncoded:true) ?? "")。")
        }
        .alert("核對原句逾時，尚未送出", isPresented: present($d.delay), presenting: d.delay) { q in
          Button("繼續等") { d.calculate(q, wait: true) }
          if q.str("destination") != "export" && q["helper"] == nil {
            Button("只預覽這句") { d.prepare(q.str("destination"), question: q.str("question"), only: true) }
          }
          Button("取消", role: .cancel) {}
        }
        .alert(
          "Parley", isPresented: Binding(get: { d.message != nil && !ui.settings }, set: { if !$0 { d.message = nil } })
        ) {
          Button("好") {}
        } message: {
          Text(d.message ?? "")
        }.environment(\.portraits, d.register.portraits ?? [:])
    }
  }
#endif
func present<T>(_ value: Binding<T?>) -> Binding<Bool> {
  Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
}
