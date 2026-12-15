import SwiftUI
import UniformTypeIdentifiers

struct Pack: FileDocument {
  static let markdown = UTType(filenameExtension: "md") ?? .plainText
  static var readableContentTypes: [UTType] { [markdown, .plainText] }
  var text: String
  init(_ text: String) { self.text = text }
  init(configuration: ReadConfiguration) throws {
    text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: Data(text.utf8))
  }
}
struct Preview: Identifiable {
  let id = UUID()
  var scope: UUID? = nil
  var gatewayUntil: Date? = nil
  let query: Object, proof: Object, estimate: Int

  var payload: Object { proof.obj("payload") }
  var destination: String { query.str("destination") }
}
// Private in-memory example. It cannot call a real Desk or write to a vault.
final class Walkthrough: ObservableObject, Identifiable {
  @Published var found = false
  let id = UUID()
  let rows: [Object]
  let original: String
  init() throws {
    var n = Notebook(room: Room(project: "demo", title: "範例", id: "demo", name: "發版時程"))
    let first = try n.add("週五上線", kind: "decision", author: "我（範例）", local: true)
    _ = try n.add(
      "週五太趕，驗收剩半天。", kind: "dissent", author: "同伴 B（範例）", source: "model",
      refs: [first], local: true)
    _ = try n.add("改成週一上線", kind: "decision", author: "我（範例）", old: [first], local: true)
    rows = try n.call("view").list("timeline")
    guard let source = rows.first(where: { $0.status == "dissent" })?.related.first,
      source == first, rows.contains(where: { $0.eventID == source && $0.status == "history" })
    else { throw Trouble(code: "invalid_state") }
    original = source
  }
}
@MainActor final class Desk: ObservableObject {
  @Published var rooms = [Room.first]
  @Published var book = Notebook()
  @Published var rows = [Object]()
  @Published var inbox = [Incoming]()
  @Published var library = [String: [Object]]()
  @Published var draftStack = [String: Draft]()
  @Published var jumpID = UUID()
  var overview: [Overview] { rooms.map { Overview(room: $0, events: library[$0.roomKey] ?? []) } }
  var here: Overview { Overview(room: book.room, events: rows) }
  func jump(_ id: String) {
    focus = id
    jumpID = UUID()
  }
  struct Draft {
    var input: String, kind: String, local: Bool, reply: [String], old: [String], work: Bool, to: [String], wake: Bool,
      background: Bool
  }
  @Published var line: String? {
    didSet {
      if line != oldValue {
        #if os(macOS)
          stopMCP()
        #endif
        halt()
        invalidateDraft()
      }
    }
  }
  @Published var lineDrafts = [String: String]() { didSet { invalidateDraft() } }
  var member: Member? { team.members.first { $0.id == line } }
  var compartment: Pocket? {
    guard let member else { return nil }
    return try? register.pocket(book.room.roomKey, member.id)
  }
  var privateInput: String {
    get {
      guard let pocket = compartment else { return "" }
      return lineDrafts[pocket.key] ?? ""
    }
    set { if let pocket = compartment { lineDrafts[pocket.key] = newValue } }
  }
  func changePocket(_ key: String, _ change: (inout Pocket) throws -> Void) throws {
    guard !sending, var section = compartment, section.key == key else { throw Trouble(code: "hidden") }
    try change(&section)
    var r = register
    r.teams[book.room.roomKey] = team
    r.store(section)
    try commit(book, roster: r)
  }
  func keepNote(_ key: String, text: String) throws {
    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty, value.utf8.count <= 8192 else { throw Trouble(code: "invalid_text") }
    try changePocket(key) { $0.notes.append(PrivateNote(text: value, kept: true)) }
  }
  func reviseNote(_ key: String, id: String, keep: Bool) throws {
    try changePocket(key) { p in
      guard let index = p.notes.firstIndex(where: { $0.id == id }) else { throw Trouble(code: "hidden") }
      if keep {
        p.notes[index].kept = true
      } else {
        p.notes.remove(at: index)
        p.trimTraces()
      }
    }
  }
  func history(_ key: String, noteID: String) -> [NoteTrace] {
    guard let p = compartment, p.key == key, p.archiveName == nil,
      p.notes.contains(where: { $0.id == noteID }), let items = p.traces
    else { return [] }
    return items.reversed().filter { $0.noteIDs.contains(noteID) }
  }
  func reviewed(_ key: String, noteID: String, batch: String) -> (question: String, response: String?)? {
    guard let p = compartment, let item = history(key, noteID: noteID).first(where: { $0.id == batch })
    else { return nil }
    func belongs(_ r: Receipt?) -> Bool {
      guard let r else { return false }
      return r.member.id == p.member && r.member.engine == item.engine && r.batch == batch && r.request == item.request
    }
    let answer = p.posts.first { $0.fromRoom != item.direct && belongs($0.receipt) }?.text
    if item.direct {
      guard let q = p.posts.first(where: { !$0.fromRoom && $0.id == item.ask && $0.receipt == nil }) else { return nil }
      return (q.text, answer)
    }
    guard register.mentions[item.ask] != nil,
      let q = rows.first(where: { $0.eventID == item.ask && $0.str("kind") == "ask" })
    else { return nil }
    let open = rows.first { row in
      guard row.str("parent") == item.ask, let r = register.reports[row.eventID] else { return false }
      return r.protected == false && belongs(r)
    }
    return (q.text, answer ?? open?.text)
  }
  var sharedBrain: [Object] {
    rows.filter { !$0.mask && ["current", "conflict", "dissent"].contains($0.status) && !privateLink($0.text) }
  }
  func portable(_ text: String) -> Bool {
    text.range(of: #"[/\\]|(?i:password|secret|token|api[_ -]?key|bearer|私鑰|密碼)"#, options: .regularExpression)
      == nil
  }
  var handoff: String {
    let lines = sharedBrain.filter { portable($0.text) }.prefix(5).map {
      (labels[$0.status] ?? "決定") + "：" + String($0.text.prefix(90))
    }
    return "Parley · 共享摘要（不含專線）\n" + (lines.isEmpty ? "尚無可交接的現行拍板或異議。" : lines.joined(separator: "\n"))
  }
  @Published var input = "" { didSet { if input != oldValue { invalidateDraft() } } }
  @Published var kind = "note" {
    didSet {
      if kind == "bookmark" && !local { local = true }
      if kind != oldValue { invalidateDraft() }
    }
  }
  @Published var message: String?
  @Published var focus: String?
  @Published var preview: Preview?
  @Published var codeReview: CodeReview? { didSet { invalidateDraft() } }
  #if os(macOS)
    @Published var profiles = Profiles() { didSet { invalidateDraft() } }
    var localPins: URL { localFolder.appending(path: "parley-tools-v1.json") }
    func confirmProfiles() throws {
      guard !sending, !locked else { throw Trouble(code: "profile") }
      var next = profiles
      try next.confirm()
      try FileManager.default.createDirectory(at: localFolder, withIntermediateDirectories: true)
      try JSONEncoder().encode(next.pins).write(to: localPins, options: [.atomic, .completeFileProtection])
      profiles = next
    }
    func clearProfiles() throws {
      guard !sending else { throw Trouble(code: "profile") }
      profiles = Profiles()
      if FileManager.default.fileExists(atPath: localPins.path) { try FileManager.default.removeItem(at: localPins) }
    }
  #endif
  @Published private(set) var dotDraft: DotDraft?
  @Published var register = Register()
  #if os(macOS)
    @Published private(set) var mcpGrant: MCPGrant?
    private var acknowledged = [String: String]()
  #endif
  @Published var batch: Batch?
  @Published var mentions = [String]() { didSet { if mentions != oldValue { invalidateDraft() } } }
  @Published var background = false { didSet { if background != oldValue { invalidateDraft() } } }
  @Published var wake = false { didSet { if wake != oldValue { invalidateDraft() } } }
  @Published var progress = [String]()
  @Published var fragments = [String: String]()
  @Published var strict = UserDefaults.standard.bool(forKey: "chat.strict") { didSet { permissions.removeAll() } }
  @Published var reminder = UserDefaults.standard.integer(forKey: "chat.threshold")
  var permissions = Set<String>()
  var personalWire = PersonalWire()
  var job: Task<Void, Never>?
  weak var activeRelay: RelayEngine?
  var flight: String?
  var activeRequests = [String: String]()
  @Published var demo: Walkthrough?
  @Published var pack: Pack?
  @Published var exporting = false
  @Published var sending = false
  @Published var delay: Object?
  @Published var loading = false
  @Published var wipeID = UUID() { didSet { permissions.removeAll() } }
  @Published var work = false { didSet { if work != oldValue { invalidateDraft() } } }
  private(set) var generation = UUID()
  struct PasteTicket: Equatable { let room: String, wipe: UUID, draft: UUID }
  var ticket: PasteTicket { PasteTicket(room: book.room.roomKey, wipe: wipeID, draft: generation) }
  func receive(_ text: String, with key: PasteTicket, inbox: Bool = false) {
    guard key == ticket else { return }
    if inbox {
      stage(text)
    } else if input.utf8.count + text.utf8.count <= 65536 {
      input += text
    } else {
      message = "貼上後會超過 64 KiB，請縮短內容。"
    }
  }
  private func invalidateDraft() {
    activeRelay?.endTrial(self)
    dotDraft = nil
    generation = UUID()
    batch?.cancel()
    batch = nil
    request = UUID()
    if loading { loading = false }
    if preview != nil { preview = nil }
    if delay != nil { delay = nil }
  }
  private var request = UUID()
  @Published var replyIDs = [String]() { didSet { if replyIDs != oldValue { invalidateDraft() } } }
  @Published var old = [String]() { didSet { if old != oldValue { invalidateDraft() } } }
  @Published var local = false { didSet { if local != oldValue { invalidateDraft() } } }
  private var locked = false
  private let file: URL
  private var revision = UUID()
  #if os(iOS)
    init() {
      file = URL.applicationSupportDirectory.appending(path: "parley.json")
      restore()
    }
  #else
    // The production Mac app supplies an application-specific directory; renderer has no write access.
    init(folder: URL? = nil) {
      file = (folder ?? URL(fileURLWithPath: ".build/read-only-preview")).appending(path: "parley.json")
      locked = folder == nil
      if !locked {
        restore()
        profiles.restore(localPins)
      }
    }
  #endif
  private func restore() {
    if FileManager.default.fileExists(atPath: file.path) {
      do {
        let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? Int.max
        guard size <= 12_000_000 else { throw Trouble(code: "storage") }
        let data = try Data(contentsOf: file)
        guard let saved = try JSONSerialization.jsonObject(with: data) as? Object,
          saved["state"] is Object
        else { throw Trouble(code: "storage") }
        rooms = try JSONDecoder().decode(
          [Room].self, from: JSONSerialization.data(withJSONObject: saved["rooms"] as Any))
        guard let r = rooms.first else { throw Trouble(code: "storage") }
        #if os(iOS)
          let savedRoom = UserDefaults.standard.string(forKey: "recentRoom")
        #else
          let savedRoom: String? = nil
        #endif
        book.room = rooms.first { $0.roomKey == savedRoom } ?? r
        if let value = saved["register"] {
          register = try JSONDecoder().decode(Register.self, from: JSONSerialization.data(withJSONObject: value))
          for (id, report) in register.reports where report.member.engine.cli && !report.target.hasPrefix("指紋 ") {
            register.reports[id]?.target = Batch.auditTarget(report.target, report.member.engine)
          }
        }
        book.state = saved.obj("state")
        library = try allRecords(book)
        rows = library[book.room.roomKey] ?? []
      } catch {
        locked = true
        message = Trouble(code: "storage").localizedDescription
      }
    }
    refresh()
  }
  func attempt(_ action: () throws -> Void) {
    do { try action() } catch { message = error.localizedDescription }
  }
  private func allRecords(_ book: Notebook) throws -> [String: [Object]] {
    let timeline = try book.call("view", ["query": NSNull()]).list("timeline")
    return Dictionary(grouping: timeline, by: \.roomKey)
  }
  var sharedFolder: URL? {
    #if os(iOS)
      FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.dev.parley.app")
    #else
      localFolder.appending(path: "share")
    #endif
  }
  var localFolder: URL { file.deletingLastPathComponent() }
  func refresh() {
    let folders = [localFolder, sharedFolder].compactMap { $0 }
    let files = folders.flatMap {
      (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? []
    }
    inbox = files.filter { $0.pathExtension == "parleyin" }.map(Incoming.init).sorted {
      $0.id.lastPathComponent < $1.id.lastPathComponent
    }
  }
  func stage(_ text: String) {
    attempt {
      guard !locked, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, text.utf8.count <= 65536
      else { throw Trouble(code: "invalid_text") }
      try FileManager.default.createDirectory(at: localFolder, withIntermediateDirectories: true)
      try Data(text.utf8).write(
        to: localFolder.appending(path: UUID().uuidString + ".parleyin"), options: [.atomic, .completeFileProtection])
      refresh()
    }
  }
  func commit(_ next: Notebook, rooms choices: [Room]? = nil, roster: Register? = nil) throws {
    guard !locked else { throw Trouble(code: "storage") }
    var updated = next
    if updated.state == nil { _ = try updated.apply("view") }
    let grouped = try allRecords(updated)
    let all = choices ?? rooms
    var registry = roster ?? register
    let pictures = Set(registry.teams.values.flatMap { $0.members.compactMap { $0.look.picture } })
    registry.portraits = registry.portraits?.filter { pictures.contains($0.key) }
    let data = try JSONSerialization.data(withJSONObject: [
      "register": try JSONSerialization.jsonObject(with: JSONEncoder().encode(registry)),
      "rooms": try JSONSerialization.jsonObject(with: JSONEncoder().encode(all)),
      "state": updated.state as Any,
    ])
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard data.count <= 12_000_000 else { throw Trouble(code: "too_large") }
    try data.write(to: file, options: [.atomic, .completeFileProtection])
    revision = UUID()
    invalidateDraft()
    register = registry
    book = updated
    rooms = all
    library = grouped
    rows = grouped[book.room.roomKey] ?? []
    preview = nil
  }
  func select(_ room: Room, team: Team? = nil, pictures: [String: Data] = [:]) -> Bool {
    guard !sending else {
      message = "正在等待回覆，完成後可切換議室。"
      return false
    }
    do {
      let previous = book.room.roomKey
      codeReview = nil
      line = nil
      let draft = Draft(
        input: input, kind: kind, local: local, reply: replyIDs, old: old, work: work, to: mentions, wake: wake,
        background: background)
      var next = book
      next.room = room
      if !rooms.contains(room) {
        var roster = register
        if let team { roster.teams[room.roomKey] = team }
        if !pictures.isEmpty { roster.portraits = (roster.portraits ?? [:]).merging(pictures) { a, _ in a } }
        try commit(next, rooms: rooms + [room], roster: roster)
      }
      #if os(iOS)
        if !locked { UserDefaults.standard.set(room.roomKey, forKey: "recentRoom") }
      #endif
      if previous != room.roomKey {
        #if os(macOS)
          stopMCP()
        #endif
        draftStack[previous] = draft
        work = false
        reset()
        if let prior = draftStack.removeValue(forKey: room.roomKey) {
          input = prior.input
          kind = prior.kind
          local = prior.local
          replyIDs = prior.reply
          old = prior.old
          work = prior.work
          mentions = prior.to
          wake = prior.wake
          background = prior.background
        }
      }
      invalidateDraft()
      focus = nil
      book = next
      rows = library[room.roomKey] ?? []
      return true
    } catch {
      message = error.localizedDescription
      return false
    }
  }
  func reset() {
    codeReview = nil
    invalidateDraft()
    mentions = []
    background = false
    wake = false
    input = ""
    kind = "note"
    local = false
    focus = nil
    old = []
    replyIDs = []
  }
  func discard(_ item: Incoming) throws {
    guard !locked, inbox.contains(where: { $0.id == item.id }) else { throw Trouble(code: "storage") }
    try FileManager.default.removeItem(at: item.id)
    refresh()
  }
  func suggestion(_ text: String) -> (Room, String)? {
    let projects = rooms.filter { $0.project == book.room.project && $0.topic == nil }.map {
      ["id": $0.id, "allowed": true, "aliases": [$0.name], "keywords": [$0.name, $0.title]] as Object
    }
    guard let hit = (try? book.call("suggest", ["text": text, "projects": projects]))?.list("suggestions").first,
      let room = rooms.first(where: { $0.project == book.room.project && $0.id == hit.str("id") && $0.topic == nil })
    else { return nil }
    return (room, hit.str("why"))
  }
  func accept(_ item: Incoming, in room: Room) {
    attempt {
      guard let text = item.body, rooms.contains(room), inbox.contains(where: { $0.id == item.id }),
        Incoming(item.id).body == text
      else { throw Trouble(code: "storage") }
      var next = book
      next.room = room
      let bookmark = privateLink(text)
      _ = try next.add(text, kind: bookmark ? "bookmark" : "note", source: bookmark ? "link" : "owner", local: true)
      next.room = book.room
      try commit(next)
      do { try discard(item) } catch { message = "已收錄，暫存尚未移除。請捨棄該筆，避免重複收錄。" }
    }
  }
  func save() {
    guard line == nil else { return }
    attempt {
      guard !(kind == "dissent" && replyIDs.isEmpty), !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else {
        throw Trouble(code: "empty")
      }
      var n = book
      let bookmark = kind == "bookmark" || privateLink(input)
      if kind == "decision", !replyIDs.isEmpty {
        guard !bookmark,
          replyIDs.allSatisfy({ id in
            rows.contains {
              $0.eventID == id && $0.status != "foreign" && (!$0.mask || local)
            }
          }),
          old.allSatisfy({ id in
            rows.contains {
              $0.eventID == id && $0.status == "current" && $0.mask == local
            }
          })
        else { throw Trouble(code: "hidden") }
      }
      let id = try n.add(
        input, kind: bookmark ? "bookmark" : kind, source: bookmark ? "link" : "owner",
        refs: replyIDs, old: kind == "decision" && !bookmark ? old : [], local: local)
      try commit(n)
      reset()
      jump(id)
    }
  }
  func addHelper(_ name: String, _ task: String) {
    let fields = [name, task].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    guard !loading, !sending, fields.allSatisfy({ !$0.isEmpty && !$0.contains(where: \.isNewline) }),
      fields[0].count <= 16, fields[1].count <= 200, !fields.contains(where: privateLink)
    else {
      message = "名稱限 16 字，任務限 200 字。請填兩欄，不要加網址或換行。"
      return
    }
    attempt {
      var next = book
      let key = try next.add(fields.joined(separator: "："), kind: "review", author: "Parley 助手", local: true)
      try commit(next)
      jump(key)
    }
  }
  func sample() {
    guard rows.allSatisfy(\.helper), !loading, !sending else { return }
    attempt { demo = try Walkthrough() }
  }
  func remove(_ id: String?, confirmedWipe: Bool = false) {
    guard !sending, id != nil || confirmedWipe else { return }
    attempt {
      var n = book
      _ = try n.apply(id == nil ? "clear" : "delete", ["confirmed": true, "id": id ?? ""])
      if id == nil { n.room = .first }
      var roster = Register()
      if let id {
        roster = register
        roster.forget(id)
        roster.reports[id] = nil
        roster.mentions[id] = nil
      }
      try commit(n, rooms: id == nil ? [.first] : nil, roster: roster)
      pack = nil
      if let id {
        if old.contains(id) || replyIDs.contains(id) {
          old = []
          replyIDs = []
          kind = "note"
        }
        if focus == id { focus = nil }
      } else {
        reset()
        work = false
        draftStack.removeAll()
        line = nil
        lineDrafts.removeAll()
        #if os(macOS)
          stopMCP()
          profiles = Profiles()
        #endif
        demo = nil
        request = UUID()
        loading = false
        delay = nil
        wipeID = UUID()
        var failed = false
        #if os(macOS)
          #if PARLEY_MAC
            do { try BridgeHost.shared.forgetAll() } catch { failed = true }
          #endif
          do { try clearProfiles() } catch { failed = true }
        #endif
        #if os(iOS) || PARLEY_MAC
          for key in ["letter", "round", "warm", "recentRoom"] { UserDefaults.standard.removeObject(forKey: key) }
          do { try Access.clear() } catch { failed = true }
          for api in PersonalAPI.allCases {
            do { try personalWire.clear(api) } catch { failed = true }
          }
          do { try BridgeClient.forget() } catch { failed = true }
        #endif
        do {
          let files = FileManager.default
          for url in try files.contentsOfDirectory(at: localFolder, includingPropertiesForKeys: nil)
          where url.pathExtension == "parleyin" {
            do { try files.removeItem(at: url) } catch { failed = true }
          }
          #if os(iOS)
            guard let shared = sharedFolder
            else { throw Trouble(code: "partial_clear") }
            for url in try files.contentsOfDirectory(at: shared, includingPropertiesForKeys: nil)
            where url.pathExtension == "parleyin" {
              do { try files.removeItem(at: url) } catch { failed = true }
            }
          #endif
        } catch { failed = true }
        refresh()
        if failed { throw Trouble(code: "partial_clear") }
      }
    }
  }
  func loadPack(_ url: URL) {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    attempt {
      var n = book
      let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? Int.max
      guard size <= 16_777_216 else { throw Trouble(code: "too_large") }
      _ = try n.apply("import", ["packet": try String(contentsOf: url, encoding: .utf8)])
      var all = rooms
      for e in n.state?.list("events") ?? []
      where !all.contains(where: { $0.roomKey == e.roomKey }) {
        all.append(
          Room(
            project: e.str("project"), title: "匯入資料", id: e.str("room"), name: e.str("room"),
            topic: e.str("topic") == "main" ? nil : e.str("topic")))
      }
      try commit(n, rooms: all)
      message = "匯入完成。外來原句只留本機，不會自動當成定案。"
    }
  }
  func prepare(
    _ destination: String, refs: [String] = [], question: String? = nil, work: Bool = false,
    only: Bool = false, helper: String? = nil
  ) {
    attempt {
      guard line == nil else { throw Trouble(code: "hidden") }
      var q = book.query
      q["question"] = question ?? (destination == "export" ? "匯出這個議室" : input)
      guard !q.str("question").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw Trouble(code: "empty")
      }
      if let helper {
        guard !loading, !sending, !work, !self.work, kind == "note", !local, replyIDs.count <= 1, old.isEmpty,
          refs.isEmpty, question == nil, !only, !privateLink(input), ["openai", "anthropic"].contains(destination),
          let row = rows.first(where: { $0.eventID == helper && $0.helper })
        else { throw Trouble(code: "approval_invalid") }
        q["helper"] = helper
        q["question"] = "助手：\(row.text)\n請獨立審查這個問題：\(input)"
      }
      if !["local", "export"].contains(destination) {
        guard question != nil || (!local && kind != "bookmark") else { throw Trouble(code: "private_link") }
        try checkOutbound(q.str("question"), [])
        #if os(iOS) || PARLEY_MAC
          guard UserDefaults.standard.bool(forKey: "developerMode") else { throw Trouble(code: "advanced") }
          if let access = Access.load(), access.url(for: destination) != nil {
            q["endpoint"] = access.binding
            q["gatewayBase"] = access.base
            q["gatewayMode"] = access.modeLabel
          } else {
            q["endpoint"] = ""
          }
        #else
          q["endpoint"] = ""
        #endif
      }
      q["destination"] = destination
      q["refs"] = refs
      q["mode"] = (work || self.work) ? "work" : "chat"
      if only || helper != nil {
        let targets = helper == nil ? [] : replyIDs
        q["classes"] = targets.compactMap { id in rows.first { $0.eventID == id && !$0.mask }?.str("kind") }
        q["refs"] = targets
      }
      calculate(q)
    }
  }
  func calculate(_ q: Object, wait: Bool = false) {
    let id = UUID()
    let snapshot = book
    let version = revision
    let active = ticket
    request = id
    loading = true
    preview = nil
    DispatchQueue.main.asyncAfter(deadline: .now() + (wait ? 15 : 3)) {
      guard self.request == id && self.loading else { return }
      self.loading = false
      self.request = UUID()
      if self.revision == version && self.book.room == snapshot.room && self.ticket == active {
        self.delay = q
      }
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let result = Result { try snapshot.call("preview", ["query": q]) }
      DispatchQueue.main.async {
        guard self.request == id else { return }
        self.loading = false
        guard self.revision == version, self.book.room == snapshot.room, self.ticket == active
        else { return }
        self.attempt {
          let value = try result.get()
          var result = Preview(
            scope: active.draft, query: q, proof: value.obj("preview"), estimate: value["tokens"] as? Int ?? 0)
          #if os(iOS) || PARLEY_MAC
            if result.network && !result.host.isEmpty {
              let access = Access.load()
              result.gatewayUntil = access?.binding == q.str("endpoint") ? access?.until : .distantPast
            }
          #endif
          if q["helper"] != nil
            && (result.rows.map(\.eventID) != q["refs"] as? [String] || (result.payload["missing"] as? [String]) != [])
          {
            self.message = "這句不能單獨分享。請換成沒有其他關聯的原句，或取消引用。"
            return
          }
          self.preview = result
        }
      }
    }
  }
  private func active(_ p: Preview) -> Bool {
    p.id == preview?.id && p.scope == generation && p.query.str("project") == book.room.project
      && p.query.str("room") == book.room.id && p.query.str("topic") == (book.room.topic ?? "main") && !sending
  }
  func lookBack(_ p: Preview) {
    guard p.query["helper"] == nil, active(p), p.disconnected(at: Date()) else { return }
    prepare("local", refs: p.query["refs"] as? [String] ?? [], question: p.question)
  }
  func storeReply(_ body: String, for p: Preview) throws {
    var next = book
    let isolated = p.query["helper"] != nil
    let ask = try next.add(p.question, kind: "ask", refs: p.query["refs"] as? [String] ?? [], local: isolated)
    let reply = try next.add(
      body, kind: "answer", author: p.destination, source: "model", parent: ask,
      local: isolated || privateLink(body))
    let unchanged = !isolated && p.scope == generation && input == p.question
    try commit(next)
    if unchanged { reset() }
    jump(reply)
  }
  func confirm(_ p: Preview) async {
    guard active(p), !p.disconnected(at: Date()), p.issue == nil else { return }
    preview = nil
    do {
      let proof = try book.call(
        "approve", ["confirmed": true, "query": p.query, "preview": p.proof]
      ).obj("approved")
      if p.destination == "export" {
        pack = Pack(proof.obj("payload").str("packet"))
        exporting = true
        return
      }
      #if os(iOS) || PARLEY_MAC
        guard UserDefaults.standard.bool(forKey: "developerMode"), let access = Access.load(),
          access.binding == p.query.str("endpoint")
        else {
          throw Trouble(code: "unconfigured")
        }
        try checkOutbound(p.query.str("question"), p.payload.list("quotes"))
        let ticket = revision
        sending = true
        defer { sending = false }
        let (body, _) = try await access.send(proof, to: p.destination)
        do {
          guard ticket == revision, book.room.id == p.query.str("room"), book.room.project == p.query.str("project")
          else {
            throw Trouble(code: "reconcile")
          }
          try storeReply(body, for: p)
        } catch { throw Trouble(code: "reconcile") }
      #else
        throw Trouble(code: "unconfigured")
      #endif
    } catch { message = error.localizedDescription }
  }
}

struct Incoming: Identifiable {
  let id: URL
  let body: String?
  init(_ url: URL) {
    id = url
    guard let info = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey]),
      info.isRegularFile == true, info.isSymbolicLink == false, (info.fileSize ?? Int.max) <= 65536
    else {
      body = nil
      return
    }
    body = try? String(contentsOf: url, encoding: .utf8)
  }
  #if !os(iOS)
    init(id: URL, text: String) {
      self.id = id
      body = text
    }
  #endif
}

// Untrusted text only. Never enters the conversational posts, note selector or batch.
struct DotNote: Codable, Identifiable {
  let id: UUID
  let text: String
}
struct DotDraft: Identifiable {
  let id = UUID(), until = Date().addingTimeInterval(300)
  let key: String, raw: String, text: String, ticket: Desk.PasteTicket, seat: Member?, revision: UUID
  private struct Envelope: Decodable { let v: Int, kind: String, note: String }
  static func parse(_ raw: String) throws -> String {
    let bad = Trouble(code: "bad_dot")
    guard raw.utf8.count <= 2048 else { throw bad }
    var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if value.hasPrefix("{") {
      // Exactly three fields, any order; Decodable also requires every key. No duplicate or loose JSON.
      let field = #"(?:\"v\"\s*:\s*1|\"kind\"\s*:\s*\"handoff\"|\"note\"\s*:\s*\"(?:[^\"\\]|\\.)*\")"#
      let pattern = #"\A\{\s*"# + field + #"(?:\s*,\s*"# + field + #"){2}\s*\}\z"#
      guard value.range(of: pattern, options: .regularExpression) != nil,
        let item = try? JSONDecoder().decode(Envelope.self, from: Data(value.utf8)), item.v == 1, item.kind == "handoff"
      else { throw bad }
      value = item.note.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    let blocked = #"(?i)[\p{Cc}\p{Cf}\p{Zl}\p{Zp}{}@\[\]\\/]|^\s*(?:[a-z][a-z0-9+.-]*:|[">]|send to |route to )"#
    guard !value.isEmpty, value.count <= 120, value.utf8.count <= 512, !privateLink(value),
      value.range(of: blocked, options: .regularExpression) == nil
    else { throw bad }
    return value
  }
}
extension Desk {
  // Empty IDs cannot be a seat. Gemini lives in its own room-keyed store, never in a routed pocket.
  var geminiKey: String { book.room.roomKey + "/" }
  func manualScope(_ key: String) -> Bool {
    if line == nil { return key == geminiKey }
    guard let p = compartment else { return false }
    return p.key == key && p.archiveName == nil
  }
  func dotNotes(_ key: String) -> [DotNote] {
    guard manualScope(key) else { return [] }
    return (line == nil ? register.gemini?[key] : compartment?.dot) ?? []
  }
  private func saveManual(_ key: String, _ list: [DotNote]) throws {
    guard !sending, manualScope(key) else { throw Trouble(code: "approval_invalid") }
    let notes = list.isEmpty ? nil : list
    if line != nil { return try changePocket(key) { $0.dot = notes } }
    var next = register
    if next.gemini == nil { next.gemini = [:] }
    next.gemini?[key] = notes
    try commit(book, roster: next)
  }
  func cancelDot() { dotDraft = nil }
  @discardableResult func previewDot(_ key: String, raw: String) throws -> DotDraft {
    cancelDot()
    guard manualScope(key), !loading, !sending, batch == nil
    else { throw Trouble(code: "approval_invalid") }
    let text = try DotDraft.parse(raw)
    guard line != nil || text.utf8.elementsEqual(raw.utf8) else { throw Trouble(code: "bad_dot") }
    guard !dotNotes(key).contains(where: { $0.text == text }) else { throw Trouble(code: "dot_repeat") }
    let draft = DotDraft(key: key, raw: raw, text: text, ticket: ticket, seat: member, revision: team.revision)
    dotDraft = draft
    return draft
  }
  func confirmDot(_ draft: DotDraft, raw: String, now: Date = .now) throws {
    defer { cancelDot() }
    guard let held = dotDraft, held.id == draft.id, held.raw.utf8.elementsEqual(raw.utf8), now < held.until,
      held.ticket == ticket, held.seat == member, held.revision == team.revision, batch == nil, !loading
    else { throw Trouble(code: "approval_invalid") }
    let saved = dotNotes(held.key)
    guard !saved.contains(where: { $0.text == held.text }) else { throw Trouble(code: "dot_repeat") }
    try saveManual(held.key, [DotNote(id: held.id, text: held.text)] + saved)
  }
  func deleteDot(_ key: String, id: UUID, confirmed: Bool) throws {
    guard confirmed, dotNotes(key).contains(where: { $0.id == id }) else { throw Trouble(code: "approval_invalid") }
    try saveManual(key, dotNotes(key).filter { $0.id != id })
  }
}

#if os(macOS)
  extension Desk {
    func stopMCP() {
      mcpGrant?.revoke()
      mcpGrant = nil
      acknowledged.removeAll()
    }
    func authorizeMCP(propose: Bool, in expected: Room? = nil) throws {
      #if PARLEY_MAC
        guard UserDefaults.standard.bool(forKey: "developerMode") else { throw Trouble(code: "advanced") }
      #endif
      guard !locked, line == nil, mcpGrant == nil, expected == nil || expected == book.room else {
        throw Trouble(code: "hidden")
      }
      mcpGrant = try MCPGrant(room: book.room.roomKey, recall: true, propose: propose) {
        [weak self] client, room, tool, args in
        guard let self, let grant = self.mcpGrant, grant.until > .now, grant.room == room,
          tool == "recall_decisions" || grant.propose
        else { throw Trouble(code: "hidden") }
        return try self.mcp(client, room: room, tool: tool, args: args)
      }
      mcpGrant?.onExpiry = { [weak self, weak grant = mcpGrant] in
        if self?.mcpGrant === grant { self?.stopMCP() }
      }
    }
    var offers: [MemoryOffer] { (register.offers ?? []).filter { $0.room == book.room.roomKey } }
    private var canFile: Bool {
      !locked && line == nil && !loading && !sending && job == nil && preview == nil && batch == nil && dotDraft == nil
        && delay == nil
    }
    var sharedMemory: [Object] { topicNodes.filter { $0.status != "conflict" } }
    func source(_ p: MemoryOffer) -> Object? {
      sharedMemory.first { $0.eventID == p.event && $0.receiptVersion == p.revision }
    }
    // Only MCPGrant calls this projection from IPC, after authentication and scope checks.
    func mcp(_ client: String, room: String, tool: String, args: Object) throws -> Object {
      let denied = Trouble(code: "hidden")
      guard !locked, line == nil, !client.isEmpty, room == book.room.roomKey, let a = args as? [String: String] else {
        throw denied
      }
      if tool == "recall_decisions" {
        guard Set(a.keys).isSubset(of: ["topic", "cursor"]),
          a["topic"] == nil || a["topic"] == (book.room.topic ?? "main")
        else { throw denied }
        let events = sharedMemory
        func pointer(_ r: Object) -> String { Batch.hash(Data((client + "/" + room + "/" + r.receiptVersion).utf8)) }
        var page = events[...]
        if let cursor = a["cursor"] {
          guard let k = events.firstIndex(where: { pointer($0) == cursor }) else { throw denied }
          page = events[(k + 1)...]
        }
        let items = page.prefix(20)
        var out: Object = ["items": items.map(\.memoryReceipt)]
        if page.count > items.count, let last = items.last { out["next_cursor"] = pointer(last) }
        return out
      }
      guard tool == "propose_memory", canFile, a.count == 4, let event = a["event_id"], let version = a["revision"],
        let key = a["idempotency_key"], key.range(of: #"^[A-Za-z0-9_-]{1,64}\z"#, options: .regularExpression) != nil,
        let text = a["text"], text.utf8.count <= 4096, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        text.range(
          of: #"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f\x{202a}-\x{202e}\x{2066}-\x{2069}]"#, options: .regularExpression)
          == nil
      else { throw denied }
      try checkOutbound(text, [])
      let id = Batch.hash(try sortedData(["client": client, "room": room, "id": key]))
      let p = MemoryOffer(id: id, room: room, event: event, revision: version, text: text)
      guard source(p) != nil else { throw denied }
      let result = ["proposal_id": id]
      if let seen = acknowledged[id] ?? offers.first(where: { $0.id == id })?.digest {
        guard seen == p.digest else { throw denied }
        return result
      }
      var r = register
      guard offers.count < 12, (r.offers?.count ?? 0) < 48 else { throw denied }
      r.offers = (r.offers ?? []) + [p]
      try commit(book, roster: r)
      return result
    }
    func review(_ p: MemoryOffer, accept: Bool) throws {
      guard canFile, offers.contains(p) else { throw Trouble(code: "hidden") }
      var n = book
      var r = register
      r.offers?.removeAll { $0.id == p.id }
      if accept {
        guard source(p) != nil else { throw Trouble(code: "hidden") }
        try checkOutbound(p.text, [])
        _ = try n.add(p.text, kind: "note", author: "MCP（來源未驗證）", source: "tool", refs: [p.event], local: true)
      }
      try commit(n, roster: r)
      acknowledged[p.id] = p.digest
    }
  }
#endif

extension Desk {
  // The Rust timeline is topologically ordered. A hidden or withdrawn ancestor closes its whole branch.
  var topicNodes: [Object] {
    guard line == nil else { return [] }
    var allowed = Set<String>()
    return rows.filter { row in
      guard row.roomKey == book.room.roomKey, row.str("visibility") == "share", !row.mask,
        !row.str("hash").isEmpty, (try? checkOutbound("", [row])) != nil,
        (row.related + row.replaced + [row.str("parent")]).allSatisfy({ $0.isEmpty || allowed.contains($0) })
      else { return false }
      allowed.insert(row.eventID)
      return ["current", "history", "dissent", "conflict"].contains(row.status)
    }
  }
}
extension Dictionary where Key == String, Value == Any {
  var receiptVersion: String { str("hash") + "-" + status }
  var memoryReceipt: Object {
    let statusName = status == "dissent" ? "unresolved_dissent" : status == "history" ? "superseded" : status
    return [
      "event_id": eventID, "revision": receiptVersion, "status": statusName, "jumpable": true,
      "excerpt": String(text.unicodeScalars.prefix(140)), "author_kind": str("source"),
      "source_kind": str("source") == "owner" ? "manual_unverified" : "external_unverified",
    ]
  }
}

extension Desk {
  var brief: String? {
    let nodes = topicNodes.filter { portable($0.text) && portable($0.author) }
    guard here.heads.count == 1, let head = nodes.first(where: { $0.status == "current" }) else { return nil }
    func clip(_ text: String) -> String {
      let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
      return String(line.prefix(96)) + (line.count > 96 ? "…" : "")
    }
    let old = nodes.filter { head.replaced.contains($0.eventID) && $0.status == "history" }
    let issues = nodes.filter { $0.status == "dissent" }.compactMap { reason -> String? in
      guard reason.related.count == 1, let target = nodes.first(where: { $0.eventID == reason.related.first }) else {
        return nil
      }
      return clip(reason.author) + " 對「" + clip(target.text) + "」：" + clip(reason.text)
    }
    let result = [
      "這個話題的可分享重點", "現在的決定：" + clip(head.text),
      "原本是：" + (old.isEmpty ? "沒有可分享的舊決定" : old.map { clip($0.text) }.joined(separator: "、")),
      "不同意見：" + (issues.isEmpty ? "沒有可分享的不同意見" : issues.joined(separator: "；")),
      "請接著這些重點，幫我想下一步。",
    ].joined(separator: "\n")
    return (try? checkOutbound(result, [])) == nil || result.utf8.count > 4096 ? nil : result
  }
  func eligible(_ row: Object) -> Bool {
    row.roomKey == book.room.roomKey && !row.helper
      && ((["note", "pin"].contains(row.status) && row.str("source") == "owner" && row.related.isEmpty
        && row.str("parent").isEmpty)
        || (try? statement(row.eventID))?.matches(row) == true)
      && (try? checkOutbound("", [row])) != nil
  }
  // Never change the discussion draft. A local original can only produce another local record.
  func jot(
    _ text: String, room: String, decision: Bool = false, source: Object? = nil, target: Object? = nil,
    keepLocal: Bool = false
  ) throws {
    guard !sending, !loading, job == nil, line == nil, room == book.room.roomKey, batch == nil, preview == nil,
      !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { throw Trouble(code: "occupied") }
    var body = text
    let link = privateLink(text)
    var onlyHere = keepLocal || link || sensitiveText(text)
    if let source {
      guard let current = rows.first(where: { $0.receiptVersion == source.receiptVersion }), eligible(current),
        current.text.utf8.elementsEqual(text.utf8)
      else { throw Trouble(code: "hidden") }
      onlyHere = keepLocal || current.mask
      if current.status == "answer" {
        body = "「" + current.author + (register.reports[current.eventID]?.mock == true ? "（試用）" : "") + "：" + text + "」"
      }
    }
    let heads = here.heads
    if let target {
      guard let now = heads.first(where: { $0.receiptVersion == target.receiptVersion }), now.roomKey == room,
        !decision || (heads.count == 1 && now.mask == onlyHere)
      else { throw Trouble(code: "hidden") }
      onlyHere = onlyHere || now.mask
    } else if decision && !heads.isEmpty || source != nil && !decision {
      throw Trouble(code: "hidden")
    }
    var next = book
    let ids = target.map { [$0.eventID] } ?? []
    _ = try next.add(
      body, kind: link ? "bookmark" : decision ? "decision" : source == nil ? "note" : "dissent",
      source: link ? "link" : "owner", refs: decision ? source.map { [$0.eventID] } ?? [] : ids,
      old: decision ? ids : [], local: onlyHere)
    try commit(next)
  }
}
