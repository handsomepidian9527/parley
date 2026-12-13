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
  let query: Object, proof: Object, estimate: Int

  var payload: Object { proof.obj("payload") }
  var destination: String { query.str("destination") }
}
@MainActor final class Desk: ObservableObject {
  @Published var rooms = [Room.first]
  @Published var book = Notebook()
  @Published var rows = [Object]()
  @Published var inbox = [URL]()
  @Published var input = ""
  @Published var kind = "note"
  @Published var message: String?
  @Published var focus: String?
  @Published var source: URL?
  @Published var preview: Preview?
  @Published var pack: Pack?
  @Published var exporting = false
  @Published var sending = false
  @Published var delay: Object?
  @Published var loading = false
  @Published var wipeID = UUID()
  private var request = UUID()
  @Published var replyIDs = [String]()
  @Published var old = [String]()
  @Published var local = false
  private var locked = false
  private let file = URL.applicationSupportDirectory.appending(path: "parley.json")
  private var revision = UUID()
  init() {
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
        book.room = r
        book.state = saved.obj("state")
        rows = try book.apply("view")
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
  func refresh() {
    let files = FileManager.default
    guard let shared = files.containerURL(forSecurityApplicationGroupIdentifier: "group.dev.parley.app") else { return }
    inbox = ((try? files.contentsOfDirectory(at: shared, includingPropertiesForKeys: nil)) ?? []).filter {
      $0.pathExtension == "parleyin"
    }
  }
  func commit(_ next: Notebook, rooms choices: [Room]? = nil) throws {
    guard !locked else { throw Trouble(code: "storage") }
    var updated = next
    let timeline = try updated.apply("view")
    let all = choices ?? rooms
    let data = try JSONSerialization.data(withJSONObject: [
      "rooms": try JSONSerialization.jsonObject(with: JSONEncoder().encode(all)),
      "state": updated.state as Any,
    ])
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard data.count <= 12_000_000 else { throw Trouble(code: "too_large") }
    try data.write(to: file, options: [.atomic, .completeFileProtection])
    revision = UUID()
    book = updated
    rooms = all
    rows = timeline
    preview = nil
  }
  func select(_ room: Room) {
    attempt {
      var next = book
      next.room = room
      let timeline = try next.apply("view")
      if !rooms.contains(room) { try commit(next, rooms: rooms + [room]) }
      rows = timeline
      book = next
      preview = nil
      focus = nil
      old = []
      replyIDs = []
    }
  }
  func reset() {
    input = ""
    kind = "note"
    local = false
    focus = nil
    old = []
    replyIDs = []
    source = nil
  }
  func discard(_ url: URL) throws {
    try FileManager.default.removeItem(at: url)
    if source == url { reset() }
    refresh()
  }
  func capture(_ text: String, from url: URL? = nil) {
    reset()
    input = text
    source = url
    if privateLink(input) {
      kind = "bookmark"
      local = true
    }
    let projects = rooms.map {
      ["id": $0.id, "allowed": $0.project == book.room.project, "aliases": [$0.name], "keywords": [$0.title, $0.name]]
        as Object
    }
    if let result = try? book.call("suggest", ["text": input, "projects": projects]),
      let hit = result.list("suggestions").first,
      let r = rooms.first(where: { $0.id == hit.str("id") })
    {
      if result.str("selected") == r.id { select(r) }
      message = "「\(hit.str("why"))」可能屬於 \(r.label)，請核對房間。尚未收錄。"
    }
  }
  func save() {
    attempt {
      guard !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw Trouble(code: "empty")
      }
      var n = book
      let bookmark = kind == "bookmark" || privateLink(input)
      let id = try n.add(
        input, kind: bookmark ? "bookmark" : kind, source: bookmark ? "link" : "owner",
        refs: replyIDs, old: kind == "decision" && !bookmark ? old : [], local: local)
      try commit(n)
      if let source { try discard(source) }
      reset()
      focus = id
    }
  }
  func sample() {
    attempt {
      var n = book
      let a = try n.add("週五上線", kind: "decision")
      _ = try n.add("週五太趕，驗收剩半天。", kind: "dissent", author: "同伴 B（範例）", source: "model", refs: [a])
      _ = try n.add("改成週一上線", kind: "decision", old: [a])
      try commit(n)
      input = "哪一句改過了？當時 B 為什麼反對？"
    }
  }
  func remove(_ id: String?, confirmedWipe: Bool = false) {
    guard !sending, id != nil || confirmedWipe else { return }
    attempt {
      var n = book
      _ = try n.apply(id == nil ? "clear" : "delete", ["confirmed": true, "id": id ?? ""])
      if id == nil { n.room = .first }
      try commit(n, rooms: id == nil ? [.first] : nil)
      reset()
      pack = nil
      if id == nil {
        request = UUID()
        loading = false
        delay = nil
        wipeID = UUID()
        for key in ["letter", "round", "warm", "recentRoom"] { UserDefaults.standard.removeObject(forKey: key) }
        var failed = false
        do { try Access.clear() } catch { failed = true }
        do {
          let files = FileManager.default
          guard let shared = files.containerURL(forSecurityApplicationGroupIdentifier: "group.dev.parley.app")
          else { throw Trouble(code: "partial_clear") }
          for url in try files.contentsOfDirectory(at: shared, includingPropertiesForKeys: nil)
          where url.pathExtension == "parleyin" {
            do { try files.removeItem(at: url) } catch { failed = true }
          }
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
      where !all.contains(where: { $0.id == e.str("room") && $0.project == e.str("project") }) {
        all.append(
          Room(project: e.str("project"), title: "匯入資料", id: e.str("room"), name: e.str("room")))
      }
      try commit(n, rooms: all)
      message = "匯入完成。外來原句只留本機，不會自動當成定案。"
    }
  }
  func prepare(
    _ destination: String, refs: [String] = [], question: String? = nil, work: Bool = false,
    only: Bool = false
  ) {
    attempt {
      var q = book.query
      q["question"] = question ?? (destination == "export" ? "匯出這個房間" : input)
      guard !q.str("question").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw Trouble(code: "empty")
      }
      if !["local", "export"].contains(destination) {
        guard !privateLink(q.str("question")) else { throw Trouble(code: "private_link") }
        q["endpoint"] = Access.load()?.base ?? ""
      }
      q["destination"] = destination
      q["refs"] = refs
      q["mode"] = work ? "work" : "chat"
      if only { q["classes"] = [String]() }
      calculate(q)
    }
  }
  func calculate(_ q: Object, wait: Bool = false) {
    let id = UUID()
    let snapshot = book
    let version = revision
    let draft = input
    request = id
    loading = true
    preview = nil
    DispatchQueue.main.asyncAfter(deadline: .now() + (wait ? 15 : 3)) {
      guard self.request == id && self.loading else { return }
      self.loading = false
      self.request = UUID()
      if self.revision == version && self.book.room == snapshot.room && self.input == draft { self.delay = q }
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let result = Result { try snapshot.call("preview", ["query": q]) }
      DispatchQueue.main.async {
        guard self.request == id else { return }
        self.loading = false
        guard self.revision == version, self.book.room == snapshot.room, self.input == draft else { return }
        self.attempt {
          let value = try result.get()
          self.preview = Preview(query: q, proof: value.obj("preview"), estimate: value["tokens"] as? Int ?? 0)
        }
      }
    }
  }
  func confirm(_ p: Preview) async {
    guard p.id == preview?.id, !sending else { return }
    preview = nil
    do {
      let proof = try book.call(
        "approve", ["confirmed": true, "query": p.query, "preview": p.proof]
      ).obj("approved")
      if p.destination == "export" {
        pack = Pack(p.payload.str("packet"))
        exporting = true
        return
      }
      guard let access = Access.load(), access.base == p.query.str("endpoint") else {
        throw Trouble(code: "unconfigured")
      }
      guard !privateLink(p.query.str("question")),
        !p.payload.list("quotes").contains(where: { privateLink($0.str("body")) })
      else { throw Trouble(code: "private_link") }
      let ticket = revision
      sending = true
      defer { sending = false }
      let body = try await access.send(proof, to: p.destination)
      do {
        guard ticket == revision, book.room.id == p.query.str("room"), book.room.project == p.query.str("project")
        else {
          throw Trouble(code: "reconcile")
        }
        var next = book
        let ask = try next.add(p.query.str("question"), kind: "ask", refs: p.query["refs"] as? [String] ?? [])
        let reply = try next.add(
          body, kind: "answer", author: p.destination, source: "model", parent: ask, local: privateLink(body))
        try commit(next)
        if input == p.query.str("question") { reset() }
        focus = reply
      } catch { throw Trouble(code: "reconcile") }
    } catch { message = error.localizedDescription }
  }
}
