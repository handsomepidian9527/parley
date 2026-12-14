import Foundation

@main struct GroupFlow {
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
    print(
      "Group: 17 route, scope, replay, budget and memory checks passed. Rust plus synthetic paths; zero dispatches.")
  }
}
