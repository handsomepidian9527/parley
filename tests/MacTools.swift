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
    let local = { (path: String) in URL.currentDirectory().appending(path: path).resolvingSymlinksInPath() }
    (helper, bin, root) = (actual, local("target/debug"), local(".build/e2e-\(UUID())"))
    (repo, d) = (root.appending(path: "CampusWalk"), Desk(folder: root.appending(path: "data")))
    for dir in ["CampusWalk/build", "CampusWalk/.env", "A", "B", "G", "Other"] {
      try fm.createDirectory(at: root.appending(path: dir), withIntermediateDirectories: true)
    }
    try run(["init", "-q"])
    let excluded = [".env/demo.swift", "signing.key", "build/out.swift", "hidden.pem", "private.swift"]
    let changes = [
      "scoring.swift": after, "auth.swift": "api_key = DO_NOT_SEND",
      "url.swift": "let doc = \"/tmp/DO_NOT_SEND\"", "before.swift": "let removed = true",
      "binary.swift": "\u{0}DO_NOT_SEND",
    ]
    for file in excluded + Array(changes.keys) + ["escape.swift"] {
      try write(file, file == "before.swift" ? "password = DO_NOT_SEND\n" : before)
    }
    try run(["add", "-f", "."])
    try run(["commit", "-qm", "offline baseline"])
    for file in excluded + ["untracked.swift"] { try write(file, "DO_NOT_SEND") }
    for (file, text) in changes { try write(file, text) }
    let (link, external) = (repo.appending(path: "escape.swift"), root.appending(path: "not-in-repo.swift"))
    try fm.moveItem(at: link, to: external)
    try fm.createSymbolicLink(at: link, withDestinationURL: external)
    var roles = [Member]()
    for (i, (engine, name)) in zip(Profiles.tools, ["A", "B", "G"]).enumerated() {
      d.profiles.edit(
        engine, folder: false, path: bin.appending(path: engine == .agy ? "fake-agy" : "fake-claude").path)
      d.profiles.edit(engine, folder: true, path: root.appending(path: name).path)
      let duty = ["列出需補記的決策。", "檢查路線評分。", "檢視測試是否足夠。"][i]
      var seat = Member(name: "", duty: duty, engine: engine, mark: i)
      seat.name = seat.defaultName(["決策日誌", "演算法分析", "驗證"][i], in: roles)
      roles.append(seat)
    }
    (d.profiles.helper, d.profiles.folder) = (helper, root.appending(path: "jobs"))
    try setup(room, Team(members: roles), "先比較步行距離與轉彎次數。")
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
    (p.executableURL, p.currentDirectoryURL) = (URL(fileURLWithPath: "/usr/bin/git"), repo)
    p.environment = [
      "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_ALLOW_PROTOCOL": "",
      "GIT_TERMINAL_PROMPT": "0",
    ]
    let git = [
      "user.name=Fixture", "user.email=fixture@example.invalid", "core.hooksPath=/dev/null", "commit.gpgSign=false",
    ]
    p.arguments = git.flatMap { ["-c", $0] } + args
    let closed = FileHandle.nullDevice
    (p.standardInput, p.standardOutput, p.standardError) = (closed, closed, closed)
    try p.run()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw Trouble(code: "git") }
  }
  func patch() throws -> CodeReview { try d.profiles.review(repo.path, in: room.roomKey) }
  func ready(_ code: CodeReview, all: Bool = false) throws -> Batch {
    d.reset()
    (d.message, d.codeReview) = (nil, code)
    d.input = all ? "請三席分別檢查這段改動。" : "這次改動會影響哪些人？"
    for member in d.team.members.prefix(all ? 3 : 2) { d.address(member) }
    d.submit()
    guard let confirmed = d.batch else { throw Trouble(code: "not_ready") }
    return confirmed
  }
  func setup(_ room: Room, _ team: Team, _ decision: String) throws {
    guard d.select(room, team: team) else { throw Trouble(code: "storage") }
    var book = d.book
    _ = try book.add(decision, kind: "decision")
    try d.commit(book)
  }
  func gateway() throws -> Batch {
    let team = Team(members: [
      Member(name: "OpenAI.步行指標", duty: "比較距離。", engine: .openai, mark: 2),
      Member(name: "Anthropic.路口辨識", duty: "比較轉彎。", engine: .anthropic, mark: 4),
    ])
    let room = Room(project: "demo", title: "離線試驗", id: "test", name: "測試閘道")
    try setup(room, team, "提供最短和少轉彎兩條路。")
    let access = Access(
      base: "https://gateway.invalid", token: String(repeating: "x", count: 48), until: Date().addingTimeInterval(1800))
    let draft = GroupDraft(
      team: d.team, to: d.team.members.map(\.id), text: "兩條路怎麼比較？", refs: [], ticket: d.ticket, access: access,
      bindings: [:])
    return try Batch(draft, in: d.book, roster: d.register)
  }
}
