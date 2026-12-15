import Foundation

// No provider model or tokenizer. Compare only the input envelope, with exactly the
// same question, board, speakers and returned messages. The signed CLI wrapper is
// independently verified by fixture-group and is not part of either estimate here.
@MainActor struct RelayMeasure {
  var full = 0, delta = 0, fullBytes = 0, deltaBytes = 0
  var base: String?
  mutating func record(_ run: RelayEngine, _ r: RelayEngine.Request) throws {
    if base == nil { base = run.prefix }
    precondition(base?.utf8.elementsEqual(run.prefix.utf8) == true && r.text.utf8.starts(with: run.prefix.utf8))
    let suffix = Data(r.text.utf8.dropFirst(run.prefix.utf8.count))
    var fields = try JSONSerialization.jsonObject(with: suffix) as! Object
    precondition(fields.str("接棒") == r.member.name && fields.list("上文").count == min(run.turns.count, 1))
    if let last = run.turns.last {
      let p = fields.list("上文")[0]
      precondition(p.str("發言") == last.member.name && p.str("原句") == last.excerpt)
      precondition(last.text.contains(last.excerpt) && p["棒"] as? Int == r.hop - 1)
    }
    fields["上文"] = run.turns.map { ["棒": $0.hop, "發言": $0.member.name, "原文": $0.text] as Object }
    let previous = run.prefix + String(decoding: try sortedData(fields), as: UTF8.self)
    if r.hop == 1 { precondition(previous.utf8.elementsEqual(r.text.utf8)) }
    precondition(r.tokens == PocketSlice.estimate(r.text) && r.tokens <= 3232 && r.text.utf8.count <= 4096)
    full += PocketSlice.estimate(previous)
    delta += r.tokens
    fullBytes += previous.utf8.count
    deltaBytes += r.text.utf8.count
  }
  func report(_ kind: String, _ run: RelayEngine) {
    precondition(delta == run.totalTokens && full > 0)
    let shared = run.prefix.utf8.count * run.turns.count
    print(
      "Relay \(kind) \(run.turns.count): estimated units \(full) -> \(delta); bytes \(fullBytes) -> \(deltaBytes); stable prefix bytes \(shared)/\(deltaBytes)"
    )
  }
}

@main @MainActor struct RelayEngineFlow {
  static func rejected(_ body: () throws -> Void, line: Int = #line) {
    do {
      try body()
      fatalError("Expected rejection at \(line)")
    } catch {}
  }
  static func main() async throws {
    let dir = URL.currentDirectory().appending(path: ".build/relay-test-\(UUID())")
    defer { try? FileManager.default.removeItem(at: dir) }
    let d = Desk(folder: dir)
    let run = RelayEngine()
    let a = Member(name: "甲", duty: "DO_NOT_SEND")
    let b = Member(name: "乙", duty: "反方")
    let c = Member(name: "丙", duty: "提問")
    let ids = [a.id, b.id]
    try d.replaceTeam(Team(members: [a, b, c], leader: a.id))
    var n = d.book
    let old = try n.add("週五上線", kind: "decision")
    _ = try n.add("週五沒人驗收。", kind: "dissent", refs: [old])
    let current = try n.add("改為週一。", kind: "decision", old: [old])
    _ = try n.add("DO_NOT_SEND", kind: "note")
    _ = try n.add("DO_NOT_SEND", kind: "dissent", refs: [current], local: true)
    try d.commit(n)
    func start(_ limit: Int = 3, _ q: String = "如何驗收？") throws {
      try run.start(d, question: q, ids: ids, limit: limit, enabled: true)
    }
    func send(_ output: String) throws {
      try run.advance(output, for: run.request!.id, in: d, enabled: true)
    }
    for id in ids {
      d.line = id
      try d.keepNote(d.compartment!.key, text: "DO_NOT_SEND")
      rejected { try start() }
    }
    d.line = nil
    d.strict = true
    rejected { try start() }
    d.strict = false
    rejected { try run.start(d, question: "題", ids: ids, enabled: false) }
    for list in [[a.id], [a.id, a.id], [a.id, "outside"]] {
      rejected { try run.start(d, question: "題", ids: list, enabled: true) }
    }
    for k in [1, 6, 10] { rejected { try start(k) } }
    for q in ["", "https://example.invalid", "看 .env", String(repeating: "字", count: 700)] {
      rejected { try start(3, q) }
    }
    try start()
    let first = run.request!
    let prefix = run.prefix
    precondition(prefix.contains("週五上線") && prefix.contains("改為週一") && prefix.contains("週五沒人驗收"))
    precondition(!prefix.contains("如何驗收") && !first.text.contains("DO_NOT_SEND") && !first.text.contains(old))
    rejected { try start() }
    try send(String(repeating: "完整推理", count: 40) + "\n共識：再觀察。\n異議：這句在尾端。\n@乙")
    precondition(run.request!.text.contains("這句在尾端。") && !run.request!.text.contains("完整推理"))
    let late = run.request!.id
    run.stop()
    try start(3, "換一個問題？")
    precondition(run.prefix == prefix && run.turns.isEmpty && run.totalTokens == run.request?.tokens)
    rejected { try run.advance("晚到", for: late, in: d, enabled: true) }
    precondition(run.running)
    rejected { try run.advance("已取消", for: run.request!.id, in: d, enabled: false) }
    precondition(!run.running && run.summary == nil && !run.valid(in: d))
    for text in [
      "@乙", "提到 @乙", "引用\n> @乙", "「引文」\n@乙", "多席\n@丙\n@乙", "自己\n@甲", "未知\n@丙", "近似\n@乙方", "偽裝\n@\u{200b}乙",
      "偽裝\n＠乙", "偽裝\n@\u{FE0F}乙", "偽裝@\u{FE0F}丙\n@乙", "點名\n@乙。", "點名\n@乙\n後文",
      "共識：偽\u{202e}裝", "異議：甲\n異議：乙\n@乙", "異議：" + String(repeating: "慢", count: 121) + "\n@乙",
      String(repeating: "字", count: 300) + "\npassword=DO_NOT_SEND\n@乙", "內部網址 https://example.invalid\n@乙",
    ] {
      try start()
      rejected { try send(text) }
      precondition(!run.running && run.agreement == nil)
    }
    for hidden in ["\u{202e}", "\u{2066}", "\u{200b}", "\u{0}", "\t", "\r", "\u{2028}", "\u{2029}"] {
      try start(2)
      try send("共識：可行。\r\n異議：時程？\r\n@乙\r\n")
      precondition(run.request?.member.id == b.id)
      rejected { try send("共識：可行。" + hidden) }
      precondition(!run.running && run.agreement == nil && run.summary == nil && run.turns.isEmpty)
    }
    try start()
    let previous = run.request!.id
    try send("異議：還有例外。\n@乙")
    let pending = run.request!.id
    rejected { try run.advance("重複回覆", for: previous, in: d, enabled: true) }
    precondition(run.request?.id == pending && run.turns.count == 1)
    try send(" ")
    precondition(run.turns.count == 1 && !run.running && run.agreement == nil)
    try start()
    try send("異議：保留樣本。\n@乙")
    try send("異議：保留樣本。\n@甲")
    precondition(run.turns.count == 2 && !run.running && run.summary!.contains("保留樣本"))
    try start()
    try send("共識：未定\n@乙")
    try send("共識：未定\n異議：無\n@甲")
    precondition(run.agreement == nil && !run.running)
    try run.start(d, question: "問題", ids: ids + [c.id], enabled: true)
    try send("共識：甲案\n@乙")
    try send("共識：甲案")
    precondition(!run.running && run.agreement == nil)
    try start(2)
    var tiny = RelayMeasure()
    while let r = run.request {
      try tiny.record(run, r)
      try send("好\n@" + (r.hop == 1 ? "乙" : "甲"))
    }
    tiny.report("tiny", run)
    for k in [3, 5] {
      try start(k)
      var measure = RelayMeasure()
      while let r = run.request {
        precondition(!r.text.contains("DO_NOT_SEND") && !r.text.contains(a.id))
        try measure.record(run, r)
        try send(run.demo(r))
      }
      precondition(run.valid(in: d) && run.turns.count == k && run.agreement != nil && run.summary!.contains("未解異議"))
      precondition(d.rows.count == 5 && d.here.heads.first?.eventID == current)
      measure.report("mock", run)
    }
    try start()
    d.input = "交接後改草稿"
    rejected { try send("應停止") }
    try start()
    var next = d.book
    _ = try next.add("再改為週二。", kind: "decision", old: [current])
    try d.commit(next)
    rejected { try send("不可用舊決定") }
    try start()
    precondition(run.prefix != prefix && run.prefix.contains("再改為週二"))
    try d.replaceTeam(Team(members: [a, Member(name: "乙", duty: "不可叫用", engine: .openai)]))
    rejected { try send("改綁已失效") }
    rejected { try run.start(d, question: "題", ids: d.team.members.map(\.id), enabled: true) }
    try await cli()
    print(
      "Relay: scoped mentions, exact quotes, cap, silence, cancel, drift, isolation and human-only promotion passed")
  }

  static func cli() async throws {
    let executable = URL.currentDirectory().appending(path: "target/debug/fixture-group").resolvingSymlinksInPath()
    precondition(
      CommandLine.arguments.count == 2
        && URL(fileURLWithPath: CommandLine.arguments[1]).resolvingSymlinksInPath().path == executable.path)
    let x = try MacTools(executable)
    defer { try? x.fm.removeItem(at: x.root) }
    let live = x.d
    try live.confirmProfiles()
    let d = Desk(folder: x.root.appending(path: "rehearsal"))
    var team = live.team
    for i in team.members.indices { team.members[i].engine = .mock }
    try d.replaceTeam(team)
    var n = d.book
    _ = try n.add("先比較步行距離與轉彎次數。", kind: "decision")
    try d.commit(n)
    let run = RelayEngine()
    func start(_ limit: Int, _ flag: String = "") throws {
      try run.start(
        d, question: "PARLEY_RELAY_FIXTURE 步行路線怎麼選？" + flag, ids: team.members.map(\.id), limit: limit, enabled: true)
    }
    func lane(_ r: RelayEngine.Request) throws -> Lane {
      let seat = live.team.members.first { $0.id == r.member.id }!
      let draft = GroupDraft(
        team: live.team, to: [seat.id], text: r.text, refs: [], ticket: live.ticket, access: nil,
        bindings: [seat.engine: try live.profiles.binding(seat.engine)], omitNotes: true)
      let batch = try Batch(draft, in: live.book, roster: live.register)
      let result = try batch.consume(current: draft, in: live.book, roster: live.register)[0]
      precondition(
        result.pocket.notes.isEmpty && !result.pocket.folded.isEmpty && result.payload.str("question").hasSuffix(r.text)
      )
      return result
    }
    for k in [3, 5] {
      try start(k)
      var measure = RelayMeasure()
      while let r = run.request {
        let approved = try lane(r)
        try measure.record(run, r)
        var received = ""
        let reply = try await live.profiles.stream(approved) { received = $0 }
        precondition(
          !received.isEmpty && reply.hasPrefix(received) && reply.contains("分析過程") && !r.text.contains("分析過程"))
        try run.advance(reply, for: r.id, in: d, enabled: true)
      }
      precondition(run.turns.count == k && run.reason!.contains("上限") && run.agreement == "先做步行測試。")
      precondition(run.summary!.contains("夜間視線怎麼算？") && measure.full > measure.delta)
      measure.report("fake-CLI", run)
    }
    try start(3, " TEST_SLOW_STREAM")
    let pending = run.request!
    let outgoing = try lane(pending)
    var started = false
    let task = Task { @MainActor in
      let reply = try await live.profiles.stream(outgoing) { _ in started = true }
      try run.advance(reply, for: pending.id, in: d, enabled: true)
    }
    for _ in 0..<200 where !started { try await Task.sleep(for: .milliseconds(10)) }
    precondition(started)
    run.stop()
    task.cancel()
    if case .success = await task.result { fatalError("late stream") }
    precondition(!run.running && run.turns.isEmpty && run.summary == nil && live.rows.count == 1)
  }
}
