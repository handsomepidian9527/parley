import SwiftUI
import UniformTypeIdentifiers

@MainActor final class HomeState: ObservableObject {
  @Published var tab = 0
  @Published var path = [Room]()
  @Published var settings = false
  @Published var importing = false
  struct RoomDraft { var project = "", name = "", open = false }
  @Published var newRoom = RoomDraft()
  struct Helper { var name = "", task = "", open = false }
  @Published var helper = Helper()
  func startRoom(_ d: Desk) { newRoom = RoomDraft(project: d.book.room.title, open: true) }
  @Published var search = ""
  @Published var filter = ""
  @Published var expanded = false
  @Published var deleting: String?
  @Published var link: URL?
  @Published var targets = [URL: Room]()
  @Published var edit = UUID()
  @Published var discard: Incoming?
  func visit(_ d: Desk, _ room: Room, at target: String? = nil) {
    guard d.select(room) else { return }
    expanded = false
    filter = ""
    tab = 0
    path = [room]
    if let target { d.jump(target) }
  }
  func clear() {
    tab = 0
    path = []
    newRoom = RoomDraft()
    search = ""
    filter = ""
    expanded = false
    helper = Helper()
    targets = [:]
    deleting = nil
    link = nil
    discard = nil
  }
  func canBegin(_ d: Desk) -> Bool {
    d.input.isEmpty && d.kind == "note" && d.replyIDs.isEmpty && d.old.isEmpty
  }
  func firstDecision(_ d: Desk) {
    guard d.rows.isEmpty, !d.sending, !d.loading else { return }
    if canBegin(d) { d.kind = "decision" }
    edit = UUID()
  }
  func reply(_ d: Desk, _ row: Object, _ kind: String) {
    if kind == "decision" && d.local && !row.mask {
      d.message = "目前只留本機。請先收錄草稿，或選擇非書籤類別後自行關閉「只留本機」，再更新可分享的決定。"
      return
    }
    d.replyIDs = kind == "decision" ? [] : [row.eventID]
    d.old = kind == "decision" ? row.decisions(in: d.rows) : []
    d.kind = kind
    d.local = row.mask || d.local && kind != "decision"
    edit = UUID()
  }
}
#if os(iOS)
  @main struct ParleyApp: App {
    @StateObject private var desk = Desk()
    var body: some Scene { WindowGroup { Home(d: desk) } }
  }
  struct Home: View {
    @ObservedObject var d: Desk
    @StateObject private var ui = HomeState()
    @Environment(\.scenePhase) var phase
    @Environment(\.colorScheme) var scheme
    @Environment(\.openURL) var openURL
    private var t: Tones { Tones(scheme) }
    @ToolbarContentBuilder private func tools(create: Bool = false, room: Bool = false) -> some ToolbarContent {
      ToolbarItemGroup(placement: .topBarTrailing) {
        if create { Button("新增專案或房間", systemImage: "plus") { ui.startRoom(d) } }
        if room {
          Menu("＋助手") {
            Button("自訂助手") { ui.helper = .init(open: true) }
            Button("時程風險範本") { ui.helper = .init(name: "小點", task: "找出時程風險", open: true) }
            Button("測試覆蓋範本") { ui.helper = .init(name: "小林", task: "檢查測試覆蓋率", open: true) }
          }.disabled(d.sending || d.loading)
        }
        Menu("檔案", systemImage: "ellipsis.circle") {
          Button("預覽匯出「\(d.book.room.name)」", systemImage: "square.and.arrow.up") {
            d.prepare("export")
          }.disabled(d.loading || d.sending)
          Button("匯入 Markdown", systemImage: "square.and.arrow.down") { ui.importing = true }.disabled(d.sending)
        }.accessibilityLabel("匯入或預覽匯出")
        Button("設定", systemImage: "gearshape") { ui.settings = true }.accessibilityLabel("設定與隱私")
      }
    }
    var body: some View {
      TabView(selection: $ui.tab) {
        NavigationStack(path: $ui.path) {
          ScrollView { RoomIndex(d: d, ui: ui) }.background(t.canvas).navigationTitle("房間")
            .navigationBarTitleDisplayMode(.inline).toolbar { tools(create: true) }
            .searchable(text: $ui.search, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜尋房間、專案或決定")
            .navigationDestination(for: Room.self) { room in
              CanvasRoom(d: d, ui: ui).navigationTitle(room.name).navigationBarTitleDisplayMode(.inline)
                .toolbar { tools(room: true) }.toolbar(.hidden, for: .tabBar)
            }
        }.tabItem { Label("房間", systemImage: "bubble.left.and.bubble.right") }.tag(0)
        NavigationStack {
          ScrollView { Decisions(d: d, ui: ui) }.background(t.canvas)
            .navigationTitle("決策與異議").navigationBarTitleDisplayMode(.inline).toolbar { tools() }
        }.tabItem { Label("決策與異議", systemImage: "checkmark.seal") }.tag(1)
        NavigationStack {
          Inbox(d: d, ui: ui).navigationTitle("收件匣").navigationBarTitleDisplayMode(.inline).toolbar { tools() }
        }.tabItem { Label("收件匣", systemImage: "tray") }.badge(d.inbox.count).tag(2)
      }.typePage(t)
        .onChange(of: phase) { _, next in if next == .active { d.refresh() } }
        .onChange(of: d.wipeID) { _, _ in ui.clear() }
        .sheet(isPresented: $ui.settings) { Settings(d: d).typePage(t) }
        .sheet(item: $d.demo) { example in DemoPanel(example: example).typePage(t) }
        .sheet(item: $d.preview) { p in Review(d: d, p: p).typePage(t) }
        .fileImporter(isPresented: $ui.importing, allowedContentTypes: [Pack.markdown, .plainText]) { result in
          d.attempt { d.loadPack(try result.get()) }
        }
        .fileExporter(
          isPresented: $d.exporting, document: d.pack, contentType: Pack.markdown, defaultFilename: "Parley.md"
        ) { result in
          d.attempt { _ = try result.get() }
          d.pack = nil
        }
        .alert("新增 Parley 助手", isPresented: $ui.helper.open) {
          TextField("名稱，例如：小點", text: $ui.helper.name)
          TextField("任務，例如：找出時程風險", text: $ui.helper.task)
          Button("新增到本房") {
            d.addHelper(ui.helper.name, ui.helper.task)
            ui.helper = .init()
          }
          Button("取消", role: .cancel) { ui.helper = .init() }
        } message: {
          Text("這是本機角色，不是帳號。名稱、任務和題目會一起預覽，確認後才送給你選的模型。")
        }
        .alert("新增房間", isPresented: $ui.newRoom.open) {
          TextField("專案名稱", text: $ui.newRoom.project)
          TextField("房間名稱", text: $ui.newRoom.name)
          Button("建立") {
            let id = d.rooms.first { $0.title == ui.newRoom.project }?.project ?? UUID().uuidString
            ui.visit(d, Room(project: id, title: ui.newRoom.project, id: UUID().uuidString, name: ui.newRoom.name))
          }.disabled(
            [ui.newRoom.project, ui.newRoom.name].contains {
              $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || $0.count > 80
            }
              || d.rooms.contains { $0.title == ui.newRoom.project && $0.name == ui.newRoom.name })
          Button("取消", role: .cancel) {}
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
        }
    }
  }
  func present<T>(_ value: Binding<T?>) -> Binding<Bool> {
    Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
  }
#endif
