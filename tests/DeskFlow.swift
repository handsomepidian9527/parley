import Foundation

@main struct DeskFlow {
  @MainActor static func main() async throws {
    let folder = URL(fileURLWithPath: ".build/desk-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: folder.appending(path: "share"), withIntermediateDirectories: true)
    let (d, ui) = (Desk(folder: folder), HomeState())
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
    let (first, dissent, current) = (d.rows[0], d.rows[1], d.rows[2])
    precondition(dissent.related == [first.eventID] && current.replaced == [first.eventID])
    d.input = "本機草稿"
    d.local = true
    ui.reply(d, current, "decision")
    precondition(d.local && d.old.isEmpty && d.message != nil)
    d.message = nil
    let other = Room(project: "second", title: "另一個專案", id: Room.first.id, name: "第二間")
    let pending = d.ticket
    ui.visit(d, other)
    d.receive("前房", with: pending)
    precondition(d.input.isEmpty && d.rows.isEmpty && d.rooms.count == 2)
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
    d.input = "改成週二"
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
    precondition(!d.loading && d.preview == nil)
    precondition(d.local && !privateLink(d.input))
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
    restored.input = "保留草稿"
    restored.local = true
    restored.remove(dissent.eventID)
    precondition(restored.input == "保留草稿" && restored.local && restored.rows.count == 3)
    let stale = restored.ticket
    restored.remove(nil, confirmedWipe: true)
    restored.receive("過期貼上", with: stale, inbox: true)
    restored.receive("過期貼上", with: stale)
    precondition(restored.input.isEmpty && restored.inbox.isEmpty)
    let cleared = Desk(folder: folder)
    precondition(
      cleared.library.isEmpty && cleared.rooms == [.first] && cleared.inbox.isEmpty && restored.message == nil)
    print("Desk: 24 checks (isolated fixture; no Keychain, App Group, provider or simulator)")
  }
}
