import Foundation

// Only fabricated data and project-built mock binaries. No login or service discovery.
@MainActor struct MacTools {
  let root: URL, repo: URL, bin: URL, helper: URL
  let d: Desk
  let ui = HomeState()
  let room = Room(project: "demo", title: "離線試驗", id: "trail", name: "步行路線評估")
  let before = "func score(_ meters: Int, _ turns: Int) -> Int {\n    return meters\n}\n"
  let after = "func score(_ meters: Int, _ turns: Int) -> Int {\n    return meters + turns * 25\n}\n"
  let fm = FileManager.default
  init(_ actual: URL) throws {
    helper = actual
    bin = URL.currentDirectory().appending(path: "target/debug").resolvingSymlinksInPath()
    root = URL.currentDirectory().appending(path: ".build/e2e-\(UUID())").resolvingSymlinksInPath()
    repo = root.appending(path: "CampusWalk")
    d = Desk(folder: root.appending(path: "data"))
    for dir in ["CampusWalk/build", "CampusWalk/.env", "A", "B", "G", "Other"] {
      try fm.createDirectory(at: root.appending(path: dir), withIntermediateDirectories: true)
    }
    try run(["init", "-q"])
    for file in [
      "scoring.swift", ".env/demo.swift", "signing.key", "build/out.swift", "binary.swift", "escape.swift",
      "auth.swift", "url.swift", "before.swift", "hidden.pem", "private.swift",
    ] {
      try write(file, file == "before.swift" ? "password = DO_NOT_SEND\n" : before)
    }
    try run(["add", "-f", "."])
    try run(["commit", "-qm", "offline baseline"])
    try write("scoring.swift", after)
    for file in [".env/demo.swift", "signing.key", "build/out.swift", "untracked.swift", "hidden.pem", "private.swift"]
    { try write(file, "DO_NOT_SEND") }
    try write("auth.swift", "api_key = DO_NOT_SEND")
    try write("url.swift", "let doc = \"/tmp/DO_NOT_SEND\"")
    try write("before.swift", "let removed = true")
    try write("binary.swift", "\u{0}DO_NOT_SEND")
    try fm.moveItem(at: repo.appending(path: "escape.swift"), to: root.appending(path: "not-in-repo.swift"))
    try fm.createSymbolicLink(
      at: repo.appending(path: "escape.swift"), withDestinationURL: root.appending(path: "not-in-repo.swift"))
    var roles = [Member]()
    for (i, pair) in zip(Profiles.tools, ["A", "B", "G"]).enumerated() {
      let (engine, name) = pair
      d.profiles.edit(
        engine, folder: false, path: bin.appending(path: engine == .agy ? "fake-agy" : "fake-claude").path)
      d.profiles.edit(engine, folder: true, path: root.appending(path: name).path)
      let duty = ["列出需補記的決策。", "檢查路線評分。", "檢視測試是否足夠。"][i]
      var seat = Member(name: "", duty: duty, engine: engine, mark: i)
      seat.name = seat.defaultName(["決策日誌", "演算法分析", "驗證"][i], in: roles)
      roles.append(seat)
    }
    d.profiles.helper = helper
    d.profiles.folder = root.appending(path: "jobs")
    guard d.select(room, team: Team(members: roles)) else { throw Trouble(code: "storage") }
    var book = d.book
    _ = try book.add("先比較步行距離與轉彎次數。", kind: "decision")
    try d.commit(book)
    for (m, note) in zip(roles, ["先確認 25 的依據。", "比較多走 30 公尺的影響。", "補一條零轉彎的案例。"]) {
      ui.enter(d, room, m.id)
      try d.keepNote(d.compartment!.key, text: note)
    }
    ui.visit(d, room)
  }
  func write(_ file: String, _ text: String) throws {
    try Data(text.utf8).write(to: repo.appending(path: file), options: .atomic)
  }
  func run(_ args: [String]) throws {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    p.currentDirectoryURL = repo
    p.environment = [
      "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_ALLOW_PROTOCOL": "",
      "GIT_TERMINAL_PROMPT": "0",
    ]
    p.arguments =
      [
        "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid", "-c", "core.hooksPath=/dev/null", "-c",
        "commit.gpgSign=false",
      ] + args
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    try p.run()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw Trouble(code: "git") }
  }
  func patch() throws -> CodeReview { try d.profiles.review(repo.path, in: room.roomKey) }
  func ready(_ code: CodeReview, all: Bool = false) throws -> Batch {
    d.reset()
    d.message = nil
    d.codeReview = code
    d.input = all ? "請三席分別檢查這段改動。" : "這次改動會影響哪些人？"
    for member in d.team.members.prefix(all ? 3 : 2) { d.address(member) }
    d.submit()
    guard let confirmed = d.batch else { throw Trouble(code: "not_ready") }
    return confirmed
  }
}

extension MacTools {
  func gateway() throws -> Batch {
    let team = Team(members: [
      Member(name: "OpenAI.步行指標", duty: "比較距離。", engine: .openai, mark: 2),
      Member(name: "Anthropic.路口辨識", duty: "比較轉彎。", engine: .anthropic, mark: 4),
    ])
    let room = Room(project: "demo", title: "離線試驗", id: "test", name: "測試閘道")
    guard d.select(room, team: team) else { throw Trouble(code: "storage") }
    var book = d.book
    _ = try book.add("提供最短和少轉彎兩條路。", kind: "decision")
    try d.commit(book)
    let access = Access(
      base: "https://gateway.invalid", token: String(repeating: "x", count: 48), until: Date().addingTimeInterval(1800))
    let draft = GroupDraft(
      team: d.team, to: d.team.members.map(\.id), text: "兩條路怎麼比較？", refs: [], ticket: d.ticket, access: access,
      bindings: [:])
    return try Batch(draft, in: d.book, roster: d.register)
  }
}
