import Foundation

@main struct GroupFlow {
  @MainActor static func workflow() async throws {
    let root = URL.currentDirectory().appending(path: ".build/group-\(UUID().uuidString)").resolvingSymlinksInPath()
    let bin = URL.currentDirectory().appending(path: "target/debug").resolvingSymlinksInPath()
    let d = Desk(folder: root)
    d.typed("@總控")
    precondition(d.candidates.map(\.name) == ["總控工程師"])
    d.typed("@總控工程師 ")
    precondition(d.input.isEmpty && d.mentions == [d.team.members.last!.id])
    d.reset()
    d.typed("@所有人")
    d.submit()
    guard let cancelled = d.batch else { throw Trouble(code: "members") }
    d.batch = nil
    await d.dispatch(cancelled)
    precondition(d.rows.isEmpty)
    d.submit()
    guard let first = d.batch else { throw Trouble(code: "members") }
    d.input = "變更"
    await d.dispatch(first)
    precondition(d.rows.isEmpty && d.batch == nil)
    d.submit()
    guard let batch = d.batch else { throw Trouble(code: "members") }
    await d.dispatch(batch)
    precondition(d.rows.map(\.status) == ["ask", "answer", "answer", "answer"] && d.rows.allSatisfy(\.mask))
    precondition(d.register.reports.count == 3 && d.register.reports.values.allSatisfy { $0.mock && $0.elapsed > 200 })
    let prior = Desk(folder: root)
    precondition(prior.register.reports.count == 3 && prior.team == d.team)
    var team = d.team
    d.profiles.helper = bin.appending(path: "parley-group")
    d.profiles.folder = root.appending(path: "jobs")
    for (i, item) in [(Engine.claudeA, "A"), (.claudeB, "B"), (.agy, "G")].enumerated() {
      let (engine, short) = item
      let folder = root.appending(path: "home/\(short)")
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      d.profiles.home[engine] = folder.path
      d.profiles.binary[engine] = bin.appending(path: engine == .agy ? "fake-agy" : "fake-claude").path
      team.members[i].engine = engine
    }
    try d.replaceTeam(team)
    d.address(nil)
    d.input = "評估 Desk.swift。"
    d.submit()
    guard let proposal = d.batch else { throw Trouble(code: "profile") }
    let good = d.profiles.home[.claudeA]
    d.profiles.home[.claudeA] = d.profiles.home[.claudeB]
    await d.dispatch(proposal)
    precondition(d.rows.count == 4 && !FileManager.default.fileExists(atPath: d.profiles.folder.path))
    d.message = nil
    d.profiles.home[.claudeA] = good
    d.submit()
    guard let ready = d.batch else { throw Trouble(code: "profile") }
    await d.dispatch(ready)
    guard d.message == nil else { throw Trouble(code: "reconcile") }
    precondition(
      d.rows.count == 8 && Set(d.rows.suffix(3).map { String($0.text.prefix(6)) }) == ["mock-A", "mock-B", "mock-G"])
    precondition(d.register.reports.count == 6 && d.progress.isEmpty && !d.sending)
    team.leader = team.members.last?.id
    try d.replaceTeam(team)
    d.input = "預設"
    d.submit()
    precondition(d.batch?.lanes.map(\.member.id) == [team.leader!])
    d.background = true
    d.submit()
    precondition(d.batch == nil && d.rows.last?.status == "note")
    d.remove(nil, confirmedWipe: true)
    precondition(Desk(folder: root).register.reports.isEmpty && d.register.teams.isEmpty)
    print(
      "Group runtime: 13 checks; 3 simulated, 3 concurrent actual Rust adapters with fake A/B/G binaries; no network.")
  }
  @MainActor static func main() async throws {
    var n = Notebook()
    let old = try n.add("週五", kind: "decision")
    let dissent = try n.add("太趕", kind: "dissent", refs: [old])
    let changed = try n.add("週一", kind: "decision", old: [old])
    let hidden = try n.add("私有", kind: "note", local: true)
    let ask = try n.add("上一輪", kind: "ask")
    _ = try n.add("不該混入", kind: "answer", parent: ask)
    var team = Team(members: Array(Member.catalog.prefix(3)))
    let ids = team.members.map(\.id)
    team.leader = ids[0]
    for i in 0...1 { team.members[i].engine = .openai }
    let account = Access(base: "https://gateway.invalid", token: "fixture", until: .now.addingTimeInterval(600))
    precondition(
      Access(base: account.base + "/", token: "fixture", until: .now).url(for: "openai") == account.url(for: "openai"))
    let ticket = Desk.PasteTicket(room: n.room.roomKey, wipe: UUID(), draft: UUID())
    func draft(_ to: [String], ref: String? = nil, text: String = "Desk.swift 何時交？", team t: Team? = nil) -> GroupDraft
    {
      GroupDraft(
        team: t ?? team, to: to, text: text, refs: [ref ?? dissent], ticket: ticket, access: account, bindings: [:])
    }
    let proposal = draft(ids)
    let preview = try Batch(proposal, in: n)
    let grants = try preview.consume(current: proposal, in: n)
    precondition(grants.count == 3 && Set(grants.map(\.id)).count == 3 && Set(grants.map(\.digest)).count == 3)
    precondition(preview.reserve == 1_000_000 && preview.tokens == grants.map(\.tokens).reduce(0, +))
    precondition(grants.allSatisfy { $0.quotes.map(\.eventID) == [old, dissent, changed] })
    precondition((try? preview.consume(current: proposal, in: n)) == nil)
    let cancelled = try Batch(proposal, in: n)
    cancelled.cancel()
    precondition((try? cancelled.consume(current: proposal, in: n)) == nil)
    let implicit = try Batch(draft([]), in: n)
    precondition(implicit.lanes.map(\.member.id) == [ids[0]])
    for invalid in [
      draft(["unknown"]), draft(ids + ids), draft(ids, ref: hidden), draft(ids, text: "data:image/png,x"),
    ] {
      precondition((try? Batch(invalid, in: n)) == nil)
    }
    var changedTeam = team
    changedTeam.members[0].engine = .anthropic
    for change in [draft(ids, team: changedTeam), draft(ids, ref: changed), draft(ids, text: "改問題"), draft([])] {
      let before = try Batch(proposal, in: n)
      precondition((try? before.consume(current: change, in: n)) == nil)
    }
    let expired = try Batch(proposal, in: n)
    precondition((try? expired.consume(current: proposal, in: n, now: .distantFuture)) == nil)
    let stale = try Batch(proposal, in: n)
    _ = try n.add("週二", kind: "decision", old: [changed])
    precondition((try? stale.consume(current: proposal, in: n)) == nil)
    try await workflow()
    print(
      "Group: 17 route, scope, replay, budget and memory checks passed. Rust plus synthetic paths; zero dispatches.")
  }
}
