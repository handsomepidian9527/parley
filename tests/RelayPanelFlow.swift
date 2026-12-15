import Foundation

@main @MainActor struct RelayPanelFlow {
  static func main() throws {
    let base = URL.currentDirectory().appending(path: ".build/relay-panel-\(UUID())")
    let d = Desk(folder: base)
    let room = Room(project: "trial", title: "離線", id: "demo", name: "示範")
    let members = Array(Member.catalog.prefix(3))
    let ids = members.map(\.id)
    guard d.select(room, team: Team(members: members)) else { throw Trouble(code: "trial") }
    d.strict = false
    let sample = "改在週一開放？"
    func begin(_ run: RelayEngine, _ limit: Int = 3, enabled: Bool = true) throws {
      try run.beginTrial(d, question: sample, ids: ids, limit: limit, enabled: enabled)
    }
    func complete(_ run: RelayEngine) throws {
      while let next = run.request { try run.nextTrial(next.id, in: d, enabled: true) }
    }
    let a = RelayEngine()
    let b = RelayEngine()
    precondition((try? begin(a, enabled: false)) == nil && d.activeRelay == nil)
    d.strict = true
    precondition((try? begin(a)) == nil && d.activeRelay == nil)
    d.strict = false
    try begin(a)
    guard let staleID = a.request?.id else { throw Trouble(code: "trial") }
    precondition((try? begin(b)) == nil && d.activeRelay === a)
    d.halt()
    precondition(!a.running && a.summary == nil && d.activeRelay == nil)
    try begin(b)
    let nextID = b.request!.id
    try a.nextTrial(staleID, in: d, enabled: true)
    a.endTrial(d)
    try b.nextTrial(staleID, in: d, enabled: false)
    precondition(d.activeRelay === b && b.request?.id == nextID && b.turns.isEmpty)
    precondition((try? b.nextTrial(nextID, in: d, enabled: false)) == nil && d.activeRelay == nil)
    try begin(a, 2)
    try complete(a)
    precondition(a.turns.count == 2 && a.agreement == nil && RelayReview(d, a) == nil)
    a.endTrial(d)
    try begin(a)
    d.input = "手上的草稿，不能改動"
    precondition(!a.running && d.activeRelay == nil && a.turns.isEmpty && a.summary == nil)
    try begin(a)
    try complete(a)
    guard let old = RelayReview(d, a), old.decision, old.previous == nil else { throw Trouble(code: "trial") }
    precondition(d.rows.isEmpty && d.register.reports.isEmpty && d.activeRequests.isEmpty)
    precondition((try? old.adopt(d, a, enabled: false)) == nil && d.rows.isEmpty)
    a.endTrial(d)
    try begin(b, 5)
    try complete(b)
    precondition((try? old.adopt(d, b, enabled: true)) == nil && d.rows.isEmpty)
    guard let first = RelayReview(d, b) else { throw Trouble(code: "trial") }
    try first.adopt(d, b, enabled: true)
    precondition(d.here.heads.count == 1 && d.here.heads[0].mask && d.here.heads[0].text == first.body)
    precondition(d.brief == nil && d.topicNodes.isEmpty && d.input == "手上的草稿，不能改動")
    precondition((try? first.adopt(d, b, enabled: true)) == nil && d.rows.count == 1 && d.activeRelay == nil)
    try begin(a)
    try complete(a)
    guard let replace = RelayReview(d, a), replace.decision, replace.previous == first.body else {
      throw Trouble(code: "trial")
    }
    let target = d.here.heads[0]
    try d.jot("我另有決定", room: room.roomKey, decision: true, target: target, keepLocal: true)
    precondition((try? replace.adopt(d, a, enabled: true)) == nil && d.here.heads.first?.text == "我另有決定")
    try begin(b)
    try complete(b)
    guard let update = RelayReview(d, b), update.previous == "我另有決定" else { throw Trouble(code: "trial") }
    try update.adopt(d, b, enabled: true)
    precondition(d.here.heads[0].mask && d.here.heads[0].text == update.body && d.topicNodes.isEmpty)
    try begin(a)
    try complete(a)
    guard let switched = RelayReview(d, a) else { throw Trouble(code: "trial") }
    let other = Room(project: "trial", title: "離線", id: "other", name: room.name)
    guard d.select(other, team: Team(members: members)) else { throw Trouble(code: "trial") }
    precondition((try? switched.adopt(d, a, enabled: true)) == nil && d.rows.isEmpty && d.activeRelay == nil)
    try d.jot("保留原決定", room: other.roomKey, decision: true)
    let shared = d.here.heads[0].receiptVersion
    let brief = d.brief
    try begin(b)
    try complete(b)
    guard let note = RelayReview(d, b), !note.decision, note.previous == nil else { throw Trouble(code: "trial") }
    try note.adopt(d, b, enabled: true)
    precondition(d.here.heads[0].receiptVersion == shared && d.rows.count == 2)
    precondition(d.rows.last?.mask == true && d.rows.last?.status == "note" && d.brief == brief && brief != nil)
    precondition(d.topicNodes.count == 1 && d.activeRelay == nil && d.job == nil && d.batch == nil)
    print(
      "Relay panel: gates, stop, stale callbacks, partial attendance, explicit local decisions and unchanged shared head passed."
    )
  }
}
