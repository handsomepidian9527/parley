import Foundation

@MainActor enum TokenDebateFlow {
  static func run() throws {
    let root = URL.currentDirectory().appending(path: ".build/token-debate-\(UUID())")
    let desk = Desk(folder: root)
    defer { try? FileManager.default.removeItem(at: root) }
    var team = desk.team
    team.members[0].engine = .claudeA
    let from = team.members[0]
    team.members[1].engine = .openai
    team.members[2].engine = .anthropic
    try desk.replaceTeam(team)
    let to = desk.team.members[1]
    let peer = desk.team.members[2]
    var state = desk.book
    let current = try state.add("改在週一分批上線", kind: "decision")
    let ask = try state.add("只留本機的歷史問題", kind: "ask", local: true)
    let quote = "值班只排了半天，請先補交接。"
    let answer = try state.add(quote, kind: "answer", author: from.name, source: "model", parent: ask, local: true)
    var roster = desk.register
    roster.reports[answer] = Receipt(
      member: from, digest: "fixture", request: "request", batch: "batch", leader: false,
      target: "test", estimates: 0, reserve: 0, elapsed: 0, mock: false, expires: 0, quotes: [], protected: false)
    let personal = [(to.id, "MY_PERSONAL_A"), (peer.id, "MY_PERSONAL_B")]
    for (id, canary) in personal {
      var pocket = try roster.pocket(desk.book.room.roomKey, id)
      pocket.notes = [PrivateNote(text: canary, kept: true)]
      roster.store(pocket)
    }
    try desk.commit(state, roster: roster)
    let shell = try desk.currentDraft(choice: .respond(answer, [to.id, peer.id]))
    let access = Access(
      base: "https://parley-gateway.invalid", token: String(repeating: "x", count: 32),
      until: .now.addingTimeInterval(600))
    let draft = GroupDraft(
      team: shell.team, to: shell.to, text: shell.text, refs: shell.refs, ticket: shell.ticket,
      access: access, bindings: [:], relay: shell.relay)
    let batch = try Batch(draft, in: desk.book, roster: desk.register)
    precondition(!batch.lanes.isEmpty && batch.conversation == nil)
    let approved = try batch.consume(current: draft, in: desk.book, roster: desk.register)
    for lane in approved {
      let debate = lane.payload.obj("debate")
      for (owner, value) in personal {
        precondition(lane.payload.str("question").contains(value) == (owner == lane.member.id))
        precondition(!lane.quotes.contains { $0.text.contains(value) })
      }
      precondition(
        debate.str("statement") == quote && debate.str("opponent") == from.name
          && debate.str("seat") == lane.member.name && debate.str("ref") == answer)
      precondition(!lane.payload.str("question").contains(quote) && lane.quotes.map(\.eventID) == [current])
      let req = try access.request(lane.proof, to: lane.member.engine.rawValue, key: lane.id)
      precondition(req.url?.path == "/v2/debate/" + lane.member.engine.rawValue)
      precondition(req.value(forHTTPHeaderField: "X-Parley-Approved") == lane.digest)
      precondition(String(decoding: req.httpBody ?? Data(), as: UTF8.self).components(separatedBy: quote).count == 2)
    }
    func rejects(_ receipt: Receipt?) throws {
      var changed = desk.register
      changed.reports[answer] = receipt
      precondition((try? Batch(draft, in: desk.book, roster: changed)) == nil)
      let pending = try Batch(draft, in: desk.book, roster: desk.register)
      precondition((try? pending.consume(current: draft, in: desk.book, roster: changed)) == nil)
    }
    try rejects(nil)
    let original = desk.register.reports[answer]!
    for flag in [true, nil] as [Bool?] {
      var copy = original
      copy.protected = flag
      try rejects(copy)
    }
    func forged(_ member: Member, mock: Bool = false, batch: String = "batch") -> Receipt {
      Receipt(
        member: member, digest: "fixture", request: "request", batch: batch, leader: false,
        target: "test", estimates: 0, reserve: 0, elapsed: 0, mock: mock, expires: 0, quotes: [], protected: false)
    }
    try rejects(forged(from, mock: true))
    try rejects(forged(from, batch: "wrong"))
    try rejects(forged(peer))
    var fake = from
    fake.engine = .mock
    try rejects(forged(fake))
    let pending = try Batch(draft, in: desk.book, roster: desk.register)
    var swapped = desk.register
    swapped.reports[answer]?.target = "different"
    precondition((try? pending.consume(current: draft, in: desk.book, roster: swapped)) == nil)
    let cancelled = try Batch(draft, in: desk.book, roster: desk.register)
    cancelled.cancel()
    precondition((try? cancelled.consume(current: draft, in: desk.book, roster: desk.register)) == nil)
    let withdrawn = try Batch(draft, in: desk.book, roster: desk.register)
    desk.remove(answer)
    precondition((try? withdrawn.consume(current: draft, in: desk.book, roster: desk.register)) == nil)
    print("Token debate: local statement, explicit approval, typed gateway route, cancel and withdrawal passed")
  }
}
