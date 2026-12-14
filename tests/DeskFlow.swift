import Foundation

@main struct DeskFlow {
  static func verifyRegistration() throws {
    // RFC 7515 Appendix A.2 public test modulus. Signed, expired, synthetic fixtures only; never a private key.
    let f = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(filePath: "tests/plan-rs256.json"))) as! Object
    let (k, t, s, issuer) = (f.obj("jwk"), f.str("token"), PlanProof.scopes, "https://issuer.example.invalid")
    func ok(
      _ text: String, _ keys: [Object], iss: String = issuer, id: String = "example-client",
      nonce: String = "fixture-nonce", scope: String = s, at: TimeInterval = 946_684_810
    ) -> Bool {
      PlanProof.verify(text, keys: keys, issuer: iss, client: id, nonce: nonce, grant: scope, now: at)
        == "example-subject"
    }
    let altered = t.prefix(through: t.lastIndex(of: ".")!) + f.str("other").split(separator: ".").last!
    precondition(ok(t, [k]) && ok(f.str("other"), [k]) && !ok(String(altered), [k]) && !ok(f.str("none"), [k]))
    precondition(!ok(t, [k, k]) && !ok(t, [k.merging(["kid": "unknown"]) { $1 }]))
    precondition(!ok(t, [k], iss: PlanProof.origin) && !ok(t, [k], id: "x") && !ok(t, [k], nonce: "x"))
    precondition(!ok(t, [k], scope: "openid") && !ok(t, [k], scope: s + " extra") && !ok(t, [k], at: 946_684_860))
    let a = PlanAttempt(host: "test", previous: "client", port: 1480)
    let input = "GET /auth/callback?code=x&state=\(a.state)"
    let end = " HTTP/1.1\r\nHost: 127.0.0.1:1480\r\n\r\n"
    precondition(a.exchange(input + end)?.0 == "client" && !a.request.absoluteString.contains(a.verifier))
    let errors = ["x", "&client_id=other", "&state=x", "&error=access_denied"]
    for bad in errors { precondition(a.exchange(input + bad + end) == nil) }
    print("Plan: native RS256/JWKS, claims, grants, state and callback identity passed offline")
  }
  @MainActor static func main() async throws {
    try verifyRegistration()
    let folder = URL(fileURLWithPath: ".build/desk-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: folder.appending(path: "share"), withIntermediateDirectories: true)
    let (d, ui) = (Desk(folder: folder), HomeState())
    let trial = Desk(folder: folder.appending(path: "connection"))
    trial.personalWire.vault = .fixture()
    let team = trial.team
    precondition(!SettingsIndex(clear: {}, sending: false, desk: trial).sharing)
    precondition((try? trial.addPersonal(.openai)) == nil && trial.team == team)
    let paths = Set(Engine.allCases.filter { $0.basicLabel != nil })
    precondition(paths == [.mock, .directOpenAI, .directAnthropic])
    try trial.personalWire.install(.openai, "sk-proj-" + String(repeating: "A", count: 40))
    try trial.addPersonal(.openai)
    let added = trial.team
    precondition(added.members.dropLast() == team.members[...] && added.members.last?.engine == .directOpenAI)
    precondition(
      (try? trial.addPersonal(.openai)) == nil && trial.team == added && trial.batch == nil && !trial.sending)
    let mixed = added.members + [Member(name: "舊夥伴", duty: "核對", engine: .claudeA)]
    precondition(Engine.allows(added.members, review: false, developer: false))
    precondition(!Engine.allows(added.members, review: true, developer: false))
    precondition(
      !Engine.allows(mixed, review: false, developer: false) && Engine.allows(mixed, review: true, developer: true))
    try trial.personalWire.clear(.openai)
    precondition((try? trial.personalWire.target(.openai)) == nil && trial.team == added)
    print("Simple: explicit add, inert key removal, route visibility and old team isolation passed")
    d.sample()
    precondition(d.input.isEmpty && d.library.isEmpty && d.rows.isEmpty && d.demo?.rows.count == 3)
    precondition(d.demo?.rows.allSatisfy(\.mask) == true && d.demo?.original == d.demo?.rows.first?.eventID)
    d.demo = nil
    ui.tryPair(d)
    precondition(d.mentions.count == 2 && !d.input.isEmpty && d.rows.isEmpty && d.batch == nil && !ui.canTryPair(d))
    d.reset()
    ui.firstDecision(d)
    d.input = "週五上線"
    d.save()
    precondition(d.here.heads.count == 1 && d.overview.first?.summary == "週五上線")
    var n = d.book
    _ = try n.add("週五太趕", kind: "dissent", refs: [d.rows[0].eventID])
    _ = try n.add("改成週一上線", kind: "decision", old: [d.rows[0].eventID])
    try d.commit(n)
    precondition(d.rows.map(\.status) == ["history", "dissent", "current"])
    let (first, dissent, current, bar) = (d.rows[0], d.rows[1], d.rows[2], MessageBar(d: d, ui: ui))
    precondition(dissent.related == [first.eventID] && current.replaced == [first.eventID])
    (d.input, d.local) = ("本機草稿", true)
    ui.reply(d, current, "decision")
    precondition(d.local && d.old.isEmpty && d.message != nil && bar.revising == nil)
    d.message = nil
    let (other, pending) = (Room(project: "second", title: "另一個專案", id: Room.first.id, name: "第二間"), d.ticket)
    ui.visit(d, other)
    d.receive("前房", with: pending)
    precondition(d.input.isEmpty && d.rows.isEmpty && d.rooms.count == 2 && bar.revising == nil)
    d.stage("example.org/private")
    guard let item = d.inbox.first else { throw Trouble(code: "stage") }
    d.accept(item, in: other)
    precondition(d.inbox.isEmpty && d.rows.first?.status == "bookmark" && d.rows.first?.mask == true)
    ui.visit(d, .first, at: dissent.eventID)
    precondition(d.input == "本機草稿" && d.local && d.focus == dissent.eventID && d.rows.count == 3)
    let key = d.jumpID
    d.jump(dissent.eventID)
    precondition(key != d.jumpID)
    d.reset()
    ui.reply(d, current, "decision")
    d.typed("https://example.test")
    precondition(bar.revising == nil)
    d.typed("改成週二")
    precondition(bar.revising?.eventID == current.eventID && d.input == "改成週二" && d.batch == nil)
    d.old = []
    precondition(bar.revising == nil && d.input == "改成週二" && d.rows.count == 3)
    ui.reply(d, current, "decision")
    d.save()
    precondition(d.here.heads.count == 1 && d.here.heads.first?.replaced == [current.eventID])
    d.input = "本輪交接"
    d.prepare("openai", only: true)
    for _ in 0..<100 where d.loading { try await Task.sleep(for: .milliseconds(20)) }
    guard let p = d.preview, p.disconnected(at: .now), !p.canRemoveContext else { throw Trouble(code: "offline") }
    d.lookBack(p)
    for _ in 0..<100 where d.loading { try await Task.sleep(for: .milliseconds(20)) }
    precondition(d.preview?.local == true && d.preview?.rows.isEmpty == false && d.input == "本輪交接")
    d.prepare("local", refs: [first.eventID], only: true)
    for _ in 0..<100 where d.loading { try await Task.sleep(for: .milliseconds(20)) }
    precondition(d.preview?.rows.isEmpty == true && d.preview?.local == true)
    d.work.toggle()
    precondition(d.preview == nil)
    d.prepare("local")
    d.kind = "bookmark"
    try await Task.sleep(for: .milliseconds(120))
    precondition(!d.loading && d.preview == nil && d.local && !privateLink(d.input))
    d.kind = "note"
    precondition(d.local)
    d.kind = "bookmark"
    ui.reply(d, first, "note")
    precondition(d.input == "本輪交接" && d.local && d.replyIDs == [first.eventID])
    d.stage("待整理")
    let restored = Desk(folder: folder)
    precondition(restored.rooms.count == 2 && restored.inbox.count == 1 && restored.rows.count == 4)
    restored.remove(nil)
    precondition(restored.rows.count == 4 && restored.inbox.count == 1)
    (restored.input, restored.local) = ("保留草稿", true)
    restored.remove(dissent.eventID)
    precondition(restored.input == "保留草稿" && restored.local && restored.rows.count == 3)
    let stale = restored.ticket
    restored.remove(nil, confirmedWipe: true)
    for inbox in [true, false] { restored.receive("過期貼上", with: stale, inbox: inbox) }
    precondition(restored.input.isEmpty && restored.inbox.isEmpty)
    let empty = Desk(folder: folder)
    precondition(empty.library.isEmpty && empty.rooms == [.first] && empty.inbox.isEmpty && restored.message == nil)
    print("Desk: preflight, cancel, private link, storage; no Keychain, App Group, provider or simulator")
  }
}
