import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

extension Desk {
  func testChat(_ ui: HomeState, _ review: Batch? = nil) async {
    startChat(ui, review: review)
    await job?.value
  }
  func testCard(_ question: String? = nil) throws -> Batch {
    if let question { if line == nil { input = question } else { privateInput = question } }
    submit()
    guard let batch else { throw Trouble(code: "missing_preview") }
    return batch
  }
  func testRelay(_ choice: RelayChoice?, replacing prior: Batch? = nil, omit: Bool? = nil) throws -> Batch {
    relay(choice, replacing: prior, omit: omit)
    guard let batch else { throw Trouble(code: "missing_relay") }
    return batch
  }
  func testExport() throws -> String {
    let q = book.query.merging(["question": "驗證", "destination": "export"]) { _, new in new }
    return String(decoding: try sortedData(book.call("preview", ["query": q])), as: UTF8.self)
  }
}
@main struct GroupFlow {
  @MainActor static func fixture(_ name: String) -> (URL, Desk, HomeState) {
    let root = URL.currentDirectory().appending(path: ".build/\(name)-\(UUID())").resolvingSymlinksInPath()
    return (root, Desk(folder: root), HomeState())
  }
  @MainActor static func native() throws {
    let (folder, d, ui) = fixture("chamber")
    let pane = MemoryPane(d: d, ui: ui)
    var state = d.book
    let old = try state.add("週五", kind: "decision")
    let reason = try state.add("驗收半天", kind: "dissent", refs: [old])
    let current = try state.add("週一", kind: "decision", old: [old])
    let secret = try state.add("私人理由", kind: "dissent", refs: [old], local: true)
    try d.commit(state)
    let row = d.rows.first { $0.eventID == reason }!
    d.input = "保留原稿"
    ui.propose(d, reason: row)
    precondition(d.input == "保留原稿" && d.kind == "note" && d.replyIDs.isEmpty)
    d.reset()
    d.message = nil
    ui.propose(d, reason: row)
    precondition(d.replyIDs == [reason] && d.old.isEmpty && d.kind == "decision" && !d.local && d.batch == nil)
    d.reset()
    precondition(d.rows.count == 4 && d.old.isEmpty && d.replyIDs.isEmpty)
    ui.propose(d, reason: row)
    (d.input, d.old) = ("改週二", [old])
    d.submit()
    precondition(d.rows.count == 4 && d.input == "改週二" && d.batch == nil)
    (d.message, d.old) = (nil, [current])
    d.submit()
    let end = d.rows.last!
    precondition(d.rows.count == 5 && end.status == "current" && end.related == [reason] && end.replaced == [current])
    precondition(pane.predecessors(end) == [[old], [current]])
    ui.propose(d, reason: d.rows.first { $0.eventID == secret }!)
    precondition(d.local && d.replyIDs == [secret])
    (d.input, d.local) = ("只留本機", false)
    d.submit()
    precondition(d.rows.count == 5 && d.batch == nil)
    d.local = true
    d.submit()
    precondition(d.rows.count == 6 && d.rows.last?.mask == true && d.rows.last?.related == [secret])
    d.reset()
    d.message = nil
    d.typed("@")
    precondition(d.completing && d.candidates.count == 3)
    d.typed("@前端")
    precondition(d.candidates.count == 1)
    d.address(d.candidates.first!)
    precondition(!d.completing && d.input.isEmpty && d.mentions.count == 1)
    let approved = try d.testCard()
    let ids = approved.lanes[0].quotes.map(\.eventID)
    precondition(ids.contains(reason) && ids.contains(current) && !ids.contains(secret))
    var team = d.team
    team.members[1].mark = 5
    try d.replaceTeam(team)
    precondition(d.batch == nil && (try? approved.consume(current: approved.draft, in: d.book)) == nil)
    let seat = Desk(folder: folder).team.members[1]
    precondition(seat.id == team.members[1].id && seat.mark == 5 && Set(Face.names).count == 6)
    d.reset()
    d.local = true
    d.typed("@前端")
    precondition(!d.completing && !d.waking)
    d.reset()
    d.typed("mail@example.org")
    precondition(!d.completing)
    (ui.speakerID, ui.filter) = (team.members.first?.id, "無關")
    pane.show(reason)
    precondition(ui.speakerID == nil && ui.filter.isEmpty && d.focus == reason)
    var chain = d.book
    let peer = try chain.add("獨立提案", kind: "decision")
    guard let first = d.here.heads.first(where: { !$0.mask })?.eventID else { throw Trouble(code: "test_head") }
    let merged = try chain.add("兩案裁決", kind: "decision", old: [first, peer])
    try d.commit(chain)
    precondition(pane.predecessors(d.rows.last!) == [[first, peer]])
    _ = try chain.add("裁決後的新案", kind: "decision", old: [merged])
    try d.commit(chain)
    precondition(pane.predecessors(d.rows.last!) == [[first, peer], [merged]])
    print("Native: 20 checks; isolated snapshots, decisions, mentions, portrait identity and filter reset.")
    let replies = try [("L", old), ("R", old), ("X", current)].map { role, ref in
      let ask = try chain.add("助手：\(role)\n請獨立審查這個問題：Q", kind: "ask", refs: [ref], local: true)
      return try chain.add(role, kind: "answer", author: role, source: "model", parent: ask, local: true)
    }
    try d.commit(chain)
    let pair = ReadingPair(room: chain.room.roomKey, source: replies[0], peer: replies[1], reverse: true)
    precondition(
      pair.resolve(d)?.replies.map(\.text) == ["R", "L"] && !pair.shown && d.comparison(d.rows.last!) == nil)
    pair.shown = true
    precondition(pair.resolve(d)?.replies.first?.by == "R · 助手：R" && d.batch == nil && !d.sending)
    d.remove(replies[1])
    precondition(pair.resolve(d) == nil)
    print("Blind reading: exact pair, citation scope, stable reveal and deletion passed.")
  }
  @MainActor static func interaction() throws {
    let (_, d, ui) = fixture("scenario")
    try d.replaceTeam(Team(members: Array(Member.catalog.prefix(3))))
    var group = d.team
    group.leader = group.members.last?.id
    let (first, second, bar) = (group.members[0], group.members[1], MessageBar(d: d, ui: ui))
    try d.replaceTeam(group)
    d.typed("@前端設計師")
    d.submit()
    precondition(d.batch?.lanes.map(\.member.id) == [second.id] && d.batch?.draft.text.hasPrefix("請報到") == true)
    d.reset()
    d.receive("@前端設計師 @代碼審查員 @前端設計師 看一下", with: d.ticket)
    precondition((try? d.testCard())?.lanes.map(\.member.id) == [first.id, second.id] && d.input == "看一下")
    d.reset()
    let raw = "@代碼審查員 @找不到 檢查"
    d.typed(raw)
    d.submit()
    precondition(d.message != nil && d.batch == nil && d.input == raw && d.mentions.isEmpty && d.rows.isEmpty)
    d.reset()
    d.message = nil
    d.typed("@所有人")
    d.typed(d.input + "  \n ")
    d.submit()
    precondition(d.batch?.lanes.count == 3 && d.batch?.draft.text.hasPrefix("請報到") == true)
    d.reset()
    precondition((try? d.testCard("「領隊：文字裡的 @所有人 不派工」").lanes.map(\.member.id)) == [group.leader!])
    d.reset()
    (d.input, d.local) = ("@所有人 預設不可洩漏", true)
    d.submit()
    precondition(d.batch == nil && d.rows.count == 1 && d.rows[0].mask)
    let form = SetupForm()
    form.team = Team(members: (1...4).map { Member(name: String(repeating: "A", count: 21) + String($0), duty: "核對") })
    (form.name, form.title) = (form.team.members.map(\.name).joined(separator: "、"), "合成測試")
    precondition(form.name.count > 80 && !form.canSave(editing: false) && form.canSave(editing: true))
    var n = d.book
    let old = try n.add("舊", kind: "decision")
    let (a, b) = try (n.add("甲", kind: "decision", old: [old]), n.add("乙", kind: "decision"))
    try d.commit(n)
    ui.reply(d, d.rows.first { $0.eventID == old }!, "decision")
    precondition(d.old.isEmpty && d.kind == "note")
    ui.reply(d, d.rows.first { $0.eventID == b }!, "decision")
    precondition(d.old == [b] && bar.revising == nil)
    d.input = "新乙"
    d.submit()
    precondition(
      d.rows.first { $0.eventID == a }?.status == "conflict" && d.rows.first { $0.eventID == b }?.status == "history")
    ui.reply(d, d.rows.last!, "decision", resolveAll: true)
    precondition(d.old == [a, d.rows.last!.eventID] && bar.revising == nil)
    print("Group interaction: 11 checks; mentions, explicit target, long generated names and conflict scope.")
  }
  @MainActor static func workflow() async throws {
    let (root, d, ui) = fixture("group")
    let bin = URL.currentDirectory().appending(path: "target/debug").resolvingSymlinksInPath()
    try d.replaceTeam(Team(members: Array(Member.catalog.prefix(3))))
    d.typed("@總控")
    precondition(d.candidates.map(\.name) == ["總控工程師"])
    d.typed("@總控工程師 ")
    precondition(d.input.isEmpty && d.mentions == [d.team.members.last!.id])
    d.reset()
    d.typed("@所有人")
    let cancelled = try d.testCard()
    d.batch = nil
    await d.dispatch(cancelled)
    precondition(d.rows.isEmpty)
    let first = try d.testCard()
    d.input = "變更"
    await d.dispatch(first)
    precondition(d.rows.isEmpty && d.batch == nil)
    let confirmed = try d.testCard()
    await d.dispatch(confirmed)
    ui.tabulate(confirmed, in: d)
    precondition(ui.totals[confirmed.id]?.ids.count == 3 && ui.totals[confirmed.id]?.expected == 3)
    precondition(d.rows.map(\.status) == ["ask", "answer", "answer", "answer"] && d.rows.allSatisfy(\.mask))
    precondition(d.register.reports.count == 3 && d.register.reports.values.allSatisfy { $0.mock && $0.elapsed > 200 })
    let prior = Desk(folder: root)
    precondition(prior.register.reports.count == 3 && prior.team == d.team)
    var team = d.team
    (d.profiles.helper, d.profiles.folder) = (bin.appending(path: "fixture-group"), root.appending(path: "jobs"))
    for (i, (engine, short)) in [(Engine.claudeA, "A"), (.claudeB, "B"), (.agy, "G")].enumerated() {
      let folder = root.appending(path: "home/\(short)")
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      d.profiles.home[engine] = folder.path
      d.profiles.binary[engine] = bin.appending(path: engine == .agy ? "fake-agy" : "fake-claude").path
      team.members[i].engine = engine
    }
    try d.replaceTeam(team)
    try d.confirmProfiles()
    d.address(nil)
    let (proposal, good) = (try d.testCard("評估 Desk.swift。"), d.profiles.home[.claudeA])
    d.profiles.home[.claudeA] = d.profiles.home[.claudeB]
    await d.dispatch(proposal)
    precondition(d.rows.count == 4 && !FileManager.default.fileExists(atPath: d.profiles.folder.path))
    (d.message, d.profiles.home[.claudeA]) = (nil, good)
    let ready = try d.testRelay(nil, replacing: d.testCard(), omit: true)
    await d.dispatch(ready)
    guard d.message == nil else { throw Trouble(code: "reconcile") }
    precondition(
      d.rows.count == 8 && Set(d.rows.suffix(3).map { String($0.text.prefix(6)) }) == ["mock-A", "mock-B", "mock-G"])
    precondition(d.register.reports.count == 6 && d.progress.isEmpty && !d.sending)
    let receipts = Desk(folder: root).register.reports.values.filter { $0.member.engine.cli }
    precondition(receipts.count == 3 && receipts.allSatisfy { $0.target.hasPrefix("指紋 ") && $0.target.count == 19 })
    let saved = try String(contentsOf: root.appending(path: "parley.json"), encoding: .utf8)
    precondition(["binaryId", "homeId", "fake-claude", "fake-agy"].allSatisfy { !saved.contains($0) })
    precondition((try? d.profiles.call(ready.lanes[0])) == nil)
    for (m, key) in zip(team.members, ["A", "B", "G"]) {
      ui.enter(d, .first, m.id)
      try d.keepNote(d.compartment!.key, text: "PRIVATE_FIXTURE_" + key)
    }
    ui.visit(d, .first)
    (d.profiles.folder, d.input) = (root.appending(path: "echo-jobs"), "R1:PRIVATE_ECHO")
    d.address(nil)
    d.submit()
    precondition(d.batch?.draft.omitNotes == true && d.batch?.lanes.allSatisfy { $0.pocket.notes.isEmpty } == true)
    await d.dispatch(try d.testRelay(nil, replacing: d.batch, omit: false))
    guard d.message == nil else { throw Trouble(code: "reconcile") }
    precondition(d.rows.count == 12 && d.previous.isEmpty && !d.handoff.contains("PRIVATE_FIXTURE"))
    for (m, key) in zip(team.members, ["A", "B", "G"]) {
      let pocket = try d.register.pocket(d.book.room.roomKey, m.id)
      let post = pocket.posts.last!
      let echo = post.text.trimmingCharacters(in: .newlines)
      precondition(post.receipt?.protected == true && echo == "PRIVATE_FIXTURE_" + key && d.others(post.id).isEmpty)
      precondition(pocket.notes.last?.text == echo && !pocket.notes.last!.kept)
    }
    let data = try [sortedData(d.book.state!), JSONEncoder().encode(d.register.reports), Data(d.testExport().utf8)]
    precondition(data.allSatisfy { $0.range(of: Data("PRIVATE_FIXTURE".utf8)) == nil })
    ui.visit(d, .first)
    d.profiles.folder = root.appending(path: "stream-jobs")
    d.address(nil)
    d.input = "請回覆一行"
    await d.testChat(ui)
    guard let cli = d.batch else { throw Trouble(code: "expect_cli_review") }
    precondition(cli.conversation == nil && cli.lanes.allSatisfy { $0.pocket.notes.isEmpty })
    d.startChat(ui, review: cli, remember: true)
    await d.job?.value
    precondition(d.register.reports.values.filter { $0.batch == cli.id }.count == 3 && d.permissions.isEmpty)
    for text in ["TEST_BAD_STREAM", "TEST_SLOW_STREAM"] {
      d.address(d.team.members[0])
      d.input = text
      await d.testChat(ui)
      guard let check = d.batch else { throw Trouble(code: "missing") }
      d.startChat(ui, review: check)
      let started = Date()
      if text == "TEST_SLOW_STREAM" {
        try await Task.sleep(for: .milliseconds(420))
        precondition(d.sending && d.fragments.count == 1)
        d.halt()
      }
      await d.job?.value
      if text == "TEST_SLOW_STREAM" { precondition(Date().timeIntervalSince(started) < 2.4) }
      precondition(!d.sending && d.fragments.isEmpty && !d.register.reports.values.contains { $0.batch == check.id })
      d.message = nil
    }
    print("S1 CLI: independently confirmed fake A/B/G, incomplete rejection and interactive stop.")
    print("R1 Echo: actual Rust adapters, isolated stdin and local answers for fake A/B/G passed.")
    team.leader = team.members.last?.id
    try d.replaceTeam(team)
    precondition((try? d.testCard("預設").lanes.map(\.member.id)) == [team.leader!])
    d.background = true
    d.submit()
    precondition(d.batch == nil && d.rows.last?.status == "note")
    d.remove(nil, confirmedWipe: true)
    precondition(Desk(folder: root).register.reports.isEmpty && d.register.teams.isEmpty)
    print("Group runtime: 16 checks: 3 simulations, 3 Rust routes to fake A/B/G, offline.")
  }
  @MainActor static func render(_ spec: AvatarSpec, pose: Glance? = nil) throws -> Data {
    let image = ImageRenderer(content: Sculpture(spec: spec, size: pose == nil ? 48 : 158, pose: pose ?? Glance()))
    guard let raw = image.cgImage?.dataProvider?.data else { throw Trouble(code: "image") }
    return raw as Data
  }
  @MainActor static func n3() async throws {
    let (root, d, _) = fixture("n3")
    try d.replaceTeam(Team(members: Array(Member.catalog.prefix(3))))
    var team = d.team
    let ids = team.members.map(\.id)
    team.leader = ids[2]
    let legacy = try JSONDecoder().decode(
      Member.self, from: Data(#"{"id":"old","name":"舊人","mark":5,"engine":"mock","duty":"記錄"}"#.utf8))
    precondition(legacy.look == AvatarSpec.legacy(5) && legacy.valid)
    var all = Set<AvatarSpec>()
    for s in 0...5 { for p in 0...5 { for e in 0...3 { all.insert(AvatarSpec(shape: s, palette: p, eyes: e)) } } }
    precondition(all.count == 144 && all.allSatisfy(\.valid))
    precondition((try? Set(all.map { try render($0) }).count) == 144)
    precondition(!AvatarSpec(shape: 6, palette: 0, eyes: 0).valid && !AvatarSpec(shape: 1, palette: 0, eyes: 4).valid)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let source = root.appending(path: "synthetic.jpg")
    let ctx = CGContext(
      data: nil, width: 200, height: 120, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(red: 0.5, green: 0.2, blue: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: 200, height: 120))
    let dest = CGImageDestinationCreateWithURL(source as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
    let marker = "ARBITRARY_CAMERA_TEST_123"
    let exif = [kCGImagePropertyExifUserComment: marker]
    CGImageDestinationAddImage(dest, ctx.makeImage()!, [kCGImagePropertyExifDictionary: exif] as CFDictionary)
    precondition(CGImageDestinationFinalize(dest))
    precondition((try? Data(contentsOf: source))?.range(of: Data(marker.utf8)) != nil)
    let compressed = try PortraitFile.load(source)
    precondition(PortraitFile.picture(compressed)?.width == 144 && compressed.range(of: Data(marker.utf8)) == nil)
    precondition((try? PortraitFile.picture(PortraitFile.thumbnail(compressed))?.height) == 144)
    let src = CGImageSourceCreateWithData(compressed as CFData, nil)!
    let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil)! as! [CFString: Any]
    precondition(props[kCGImagePropertyExifDictionary] == nil && props[kCGImagePropertyGPSDictionary] == nil)
    precondition((try? PortraitFile.thumbnail(Data("not a picture".utf8))) == nil)
    precondition((try? PortraitFile.thumbnail(Data(repeating: 0, count: 8_388_609))) == nil)
    let (key, template) = (UUID().uuidString, SetupForm())
    team.members[2].look = AvatarSpec(shape: 3, palette: 2, eyes: 1, picture: key)
    try d.replaceTeam(team, pictures: [key: compressed])
    precondition(Desk(folder: root).register.portraits?[key] == compressed)
    template.add(d.team.members[2])
    precondition(template.team.members.first?.look.picture == nil)
    var n = d.book
    let old = try n.add("原定週五", kind: "decision")
    let (dissent, current) = try (n.add("半天", kind: "dissent", refs: [old]), n.add("週一", kind: "decision", old: [old]))
    _ = try n.add("不外送", kind: "note", local: true)
    try d.commit(n)
    let topic = "原本問題不應夾帶"
    let first = try d.testCard(topic)
    let packet = String(decoding: try sortedData(first.lanes[0].wire), as: UTF8.self)
    precondition(first.lanes.map(\.member.id) == [ids[2]])
    precondition(!packet.contains(key) && !packet.contains(compressed.base64EncodedString()))
    await d.dispatch(first)
    let host = d.rows.last!
    let action = RelayChoice.recommendation(host.eventID)
    precondition(
      d.proposed(host.eventID).map(\.id) == Array(ids.prefix(2)) && d.batch == nil && d.register.reports.count == 1)
    d.input = "保留"
    d.relay(action)
    precondition(d.batch == nil && d.input == "保留")
    d.reset()
    d.message = nil
    let cancelled = try d.testRelay(action)
    cancelled.cancel()
    await d.dispatch(cancelled)
    precondition(d.rows.count == 6 && d.register.reports.count == 1)
    d.message = nil
    let hand = try d.testRelay(action)
    let lanes = hand.lanes
    precondition(lanes.count == 2 && Set(lanes.map(\.id)).count == 2 && Set(lanes.map(\.digest)).count == 2)
    for lane in lanes {
      let q = lane.payload.str("question")
      precondition([host.text, host.eventID, host.author].allSatisfy(q.contains) && !q.contains(topic))
      precondition(!q.contains("不外送") && lane.quotes.map(\.eventID) == [old, dissent, current])
    }
    await d.dispatch(hand)
    precondition(d.register.reports.count == 3 && d.previous.count == 2 && d.batch == nil)
    let a = d.rows.first { d.register.reports[$0.eventID]?.member.id == ids[0] }!
    precondition(d.register.reports[a.eventID]?.forwarded == [host.eventID])
    let plain = try d.testCard("收斂")
    precondition(plain.draft.relay == nil && !plain.lanes[0].payload.str("question").contains(a.text))
    let included = try d.testRelay(.previous, replacing: plain)
    precondition(included.id != plain.id && included.tokens > plain.tokens && included.draft.relay?.ids == d.previous)
    let forwarded = included.lanes[0].payload.str("question")
    precondition(forwarded.contains(a.text) && !forwarded.contains(host.text))
    await d.dispatch(plain)
    precondition(d.register.reports.count == 3)
    d.relay(nil, replacing: included)
    precondition(d.batch?.draft.relay == nil && d.input == "收斂" && d.batch?.id != plain.id)
    d.reset()
    let rebuttal = RelayChoice.respond(a.eventID, [ids[1]])
    let review = try d.testRelay(rebuttal)
    precondition(review.lanes.map(\.member.id) == [ids[1]] && review.lanes[0].payload.str("question").contains(a.text))
    await d.dispatch(review)
    let b = d.rows.last!.eventID
    precondition(d.register.reports[b]?.forwarded == [a.eventID] && d.rows.last!.mask)
    let close = RelayChoice.respond(b, [ids[2]])
    await d.dispatch(try d.testRelay(close))
    let reopened = Desk(folder: root)
    let finalRow = reopened.rows.last!
    precondition(reopened.register.reports.count == 5 && reopened.register.reports[finalRow.eventID]?.forwarded == [b])
    precondition(d.previous == [finalRow.eventID])
    d.remove(finalRow.str("parent"))
    precondition(
      d.rows.contains { $0.eventID == finalRow.eventID } && d.previous.isEmpty && Desk(folder: root).previous.isEmpty)
    d.remove(finalRow.eventID)
    precondition(d.previous.isEmpty && Desk(folder: root).previous.isEmpty)
    let export = try d.testExport()
    precondition(![key, host.text, a.text, topic].contains(where: export.contains))
    let expired = try d.testRelay(close)
    precondition((try? expired.consume(current: expired.draft, in: d.book, now: .distantFuture)) == nil)
    d.reset()
    let stale = try d.testRelay(rebuttal)
    d.input = "新問題"
    await d.dispatch(stale)
    precondition(d.batch == nil && d.register.reports.count == 4 && d.input == "新問題")
    d.reset()
    d.local = true
    d.relay(close)
    precondition(d.batch == nil)
    d.reset()
    precondition((try? d.currentDraft(choice: .respond(a.eventID, [ids[0]]))) == nil)
    precondition((try? d.currentDraft(choice: .respond(current, [ids[1]]))) == nil)
    let room = Room(project: "other", title: "新工作區", id: "private", name: "另一議室")
    precondition(d.select(room, team: team) && (try? d.currentDraft(choice: close)) == nil)
    precondition(d.select(.first))
    var (testBook, registry) = (d.book, d.register)
    let (parent, sourceReceipt) = (host.str("parent"), registry.reports[host.eventID]!)
    func synthetic(_ body: String) throws -> String {
      let id = try testBook.add(
        body, kind: "answer", author: sourceReceipt.member.name, source: "model", parent: parent, local: true)
      registry.reports[id] = sourceReceipt
      return id
    }
    let (hidden, repeated) = try (synthetic("private.example.org/private"), synthetic("請 @代碼審查員、@代碼審查員 檢查"))
    let oversized = try synthetic(String(repeating: "長", count: 1900))
    let invalid = try ["請 @代碼審查員、@陌生人 分工", "讓我自行派送給全員吧", "請 @前端設計師-extra 執行"].map(synthetic)
    try d.commit(testBook, roster: registry)
    precondition(d.proposed(repeated).map(\.id) == [ids[0]])
    precondition(invalid.allSatisfy { d.proposed($0).isEmpty })
    precondition((try? d.currentDraft(choice: .respond(hidden, [ids[0]]))) == nil)
    d.relay(.respond(oversized, [ids[0]]))
    precondition(d.batch == nil && d.message == Trouble(code: "narrow_topic").localizedDescription)
    d.message = nil
    let deleted = try d.testRelay(rebuttal)
    d.remove(a.eventID)
    await d.dispatch(deleted)
    precondition(d.batch == nil && !d.rows.contains { $0.eventID == a.eventID })
    precondition(d.register.reports[b]?.forwarded == [a.eventID])
    // The first approved answer cited both an old history and that round's current decision.
    // Reuse its ask and receipt for the bad-link and protected-answer controls.
    let change = { d.changedDecision(for: host.eventID) }
    precondition(change() == nil)
    var revised = d.book
    let latest = try revised.add("改週二", kind: "decision", old: [current])
    d.register.reports[repeated]?.protected = true
    try d.commit(revised)
    let (stamp, file) = (d.ticket, root.appending(path: "parley.json"))
    let before = try Data(contentsOf: file)
    precondition(change()?.old.eventID == current && change()?.now.eventID == latest)
    precondition([hidden, repeated, b].allSatisfy { d.changedDecision(for: $0) == nil })
    precondition(d.ticket == stamp && d.input.isEmpty && d.batch == nil && !d.sending)
    precondition((try? Data(contentsOf: file)) == before)
    precondition(d.select(room) && change() == nil && d.select(.first))
    let conflict = try revised.add("私案", kind: "decision", local: true)
    try d.commit(revised)
    precondition(change() == nil)
    d.remove(conflict)
    precondition(change() != nil)
    d.remove(current)
    precondition(change() == nil)
    var fresh = d.team
    fresh.members[0].engine = .openai
    try d.replaceTeam(fresh)
    precondition(d.proposed(host.eventID).isEmpty)
    d.remove(nil, confirmedWipe: true)
    precondition(Desk(folder: root).register.portraits?.isEmpty != false && d.register.reports.isEmpty)
    print("N3: 47 checks + decision change (room, private, conflict, delete, read-only); 144 renders and relay.")
  }
  @MainActor static func n4() throws {
    let key = UUID().uuidString
    let old = Data(#"{"shape":4,"palette":3,"eyes":1,"picture":"\#(key)"}"#.utf8)
    let avatar = try JSONDecoder().decode(AvatarSpec.self, from: old)
    precondition(avatar.valid && avatar.ornament == 0 && avatar.picture == key)
    var unique = Set<Data>()
    for n in 0..<576 {
      let spec = AvatarSpec(shape: n / 96, palette: n / 16 % 6, eyes: n / 4 % 4, accessory: n % 4)
      let restored = try JSONDecoder().decode(AvatarSpec.self, from: JSONEncoder().encode(spec))
      precondition(restored.valid && restored == spec)
      unique.insert(try render(spec))
    }
    precondition(unique.count == 576)
    precondition(!AvatarSpec(shape: 2, palette: 0, eyes: 0, accessory: 4).valid)
    let seed = 2.73
    for k in 0..<100 {
      let (a, b) = (Glance.blink(Double(k), seed: seed), Glance.blink(Double(k + 1), seed: seed))
      precondition((3...5).contains(b - a))
      precondition(Glance.at(a + 0.06, seed: seed, thinking: false).openness < 0.07)
      precondition(Glance.at(a + 0.121, seed: seed, thinking: false).openness == 1)
      let idle = Glance.at(a + 0.4, seed: seed, thinking: false)
      precondition(abs(idle.angle) <= 3 && abs(idle.lift) <= 2)
    }
    let blink = Glance.at(Glance.blink(0, seed: seed) + 0.06, seed: seed, thinking: false)
    let frames = try [Glance(), blink, Glance.at(0.5, seed: seed, thinking: true)].map { try render(avatar, pose: $0) }
    precondition(Set(frames).count == 3)
    print("N4: legacy avatar+picture, 576 distinct 48pt renders with round trips, 100 blink/tilt cycles, 3 poses.")
  }
  @MainActor static func r1Routes() async throws {
    let ((root, opened, ui), input) = (fixture("r1names"), SetupForm())
    input.name = "校園導航"
    for (name, duty) in [("A", "路徑比較"), ("B", "人因研究")] { input.add(Member(name: name, duty: duty)) }
    (input.team.members[1].automaticTopic, input.team.members[1].name) = (nil, "自訂姓名")
    let a = input.team.members[0].id
    try opened.replaceTeam(input.team)
    ui.enter(opened, .first, a)
    try opened.keepNote(opened.compartment!.key, text: "ONLY_OLD_ENGINE")
    let (d, reopen) = (Desk(folder: root), SetupForm())
    (reopen.name, reopen.team) = (input.name, d.team)
    precondition(reopen.team.members[0].name == "模擬.校園導航")
    for i in reopen.team.members.indices { reopen.team.members[i].engine = .anthropic }
    reopen.refreshNames()
    precondition(reopen.team.members[0].name == "Anthropic.校園導航" && reopen.team.members[1].name == "自訂姓名")
    ui.enter(d, .first, a)
    let old = try d.testCard("核對投影")
    try d.replaceTeam(reopen.team)
    precondition(d.batch == nil && (try? old.consume(current: old.draft, in: d.book, roster: d.register)) == nil)
    let moved = try d.currentDraft()
    precondition(moved.omitNotes && moved.direct == a && moved.team.members[0].engine == .anthropic)
    for i in 0...1 { reopen.team.members[i].engine = .mock }
    reopen.refreshNames()
    try d.replaceTeam(reopen.team)
    var data = d.book
    let (note, pin) = try (data.add("共同背景", kind: "note"), data.add("一定要看", kind: "pin"))
    for (text, kind) in [("無關釘選", "pin"), ("無關背景", "note")] { _ = try data.add(text, kind: kind) }
    _ = try data.add("非共享", kind: "note", local: true)
    let (why, diff) = try (data.add("缺依據", kind: "dissent", refs: [note]), data.add("不足", kind: "dissent", refs: [pin]))
    try d.commit(data)
    let (direct, expected) = try (d.testCard(), Set([note, pin, why, diff]))
    precondition(direct.draft.omitNotes && !direct.lanes[0].payload.str("question").contains("ONLY_OLD_ENGINE"))
    precondition(Set(direct.lanes[0].quotes.map(\.eventID)) == expected && direct.draft.refs.isEmpty)
    d.relay(nil, replacing: direct, omit: false)
    precondition(d.batch?.lanes[0].payload.str("question").contains("ONLY_OLD_ENGINE") == true)
    ui.visit(d, .first)
    d.address(nil)
    let publicCard = try d.testCard("我們怎麼看")
    precondition(publicCard.lanes.count == 2)
    for lane in publicCard.lanes {
      precondition(Set(lane.quotes.map(\.eventID)) == expected && lane.pocket.notes.isEmpty)
    }
    var hidden = data
    _ = try hidden.add("隱藏關聯", kind: "dissent", refs: [hidden.add("不轉送", kind: "note", local: true)])
    precondition((try? Batch(publicCard.draft, in: hidden, roster: d.register)) == nil)
    // Exercise the real consume(current:in:roster:) path via dispatch, with mock destinations only.
    await d.dispatch(publicCard)
    ui.tabulate(publicCard, in: d)
    let (last, file) = (d.rows.last!, root.appending(path: "parley.json"))
    let (pair, saved) = try (ui.pair(last, in: d)!, Data(contentsOf: file))
    precondition(!pair.shown && pair.resolve(d)?.question == "我們怎麼看" && HomeState().pair(last, in: d) == nil)
    let bytes = try JSONEncoder().encode(d.register.reports)
    let receipts = try JSONSerialization.jsonObject(with: bytes) as! [String: Object]
    let bad: Object = [
      "protected": true, "reviewHash": "diff", "noteCount": 1, "quotes": [why], "statuses": [:], "mock": false,
      "batch": "other", "revision": UUID().uuidString, "forwarded": [why], "member": receipts[pair.peer]!["member"]!,
    ]
    for (key, value) in bad {
      let data = try sortedData(receipts[pair.source]!.merging([key: value]) { _, v in v })
      d.register.reports[last.eventID] = try JSONDecoder().decode(Receipt.self, from: data)
      precondition(pair.resolve(d) == nil, key)
    }
    let invalid: [(Desk) -> Void] = [
      { $0.book.room.topic = "other" }, { $0.rows.removeLast() }, { $0.rows[d.rows.count - 1]["parent"] = why },
      { $0.line = a }, { $0.register.teams[pair.room]?.members[0].engine = .openai },
    ]
    for mutate in invalid {
      let copy = Desk(folder: root)
      precondition(pair.resolve(copy) != nil)
      mutate(copy)
      precondition(pair.resolve(copy) == nil)
    }
    precondition(!d.sending && d.batch == nil && d.input.isEmpty && (try? Data(contentsOf: file)) == saved)
    print("R1 routing + @ blind reading: public same batch, no side effects, protected or mismatched receipts blocked.")
  }
  @MainActor static func r1() async throws {
    let ((root, d, ui), form) = (fixture("r1"), SetupForm())
    form.name = "演算法分析"
    for _ in 0..<2 { form.add(Member(name: "試用", duty: "驗證", engine: .claudeA)) }
    precondition(form.team.valid && form.team.members.map(\.name) == ["ClaudeCodeA.演算法分析", "ClaudeCodeA.演算法分析·2"])
    var names = d.team
    let (a, b) = (names.members[0].id, names.members[1].id)
    precondition(names.members.allSatisfy { $0.name.hasPrefix("模擬.") && UUID(uuidString: $0.id) != nil })
    names.members[0].duty = String(repeating: "守", count: 200)
    try d.replaceTeam(names)
    var n = d.book
    let old = try n.add("週五全部", kind: "decision")
    let (winner, reason) = try (n.add("週一分批", kind: "decision", old: [old]), n.add("不足", kind: "dissent", refs: [old]))
    _ = try n.add("保密決定", kind: "decision", local: true)
    _ = try n.add("不再帶入答案", kind: "answer", parent: n.add("不再帶入問題", kind: "ask"))
    try d.commit(n)
    d.input = "共享草稿"
    let ticket = d.ticket
    ui.enter(d, .first, a)
    d.receive("遲到貼文", with: ticket)
    let keyA = d.compartment!.key
    try d.keepNote(keyA, text: "MEMO_A")
    let card = try d.testCard("@所有人 PRIVATE_ASK_A")
    precondition(card.lanes.map(\.member.id) == [a] && card.lanes[0].payload.str("question").contains("MEMO_A"))
    ui.enter(d, .first, b)
    precondition(d.privateInput.isEmpty && d.compartment?.notes.isEmpty == true && d.batch == nil)
    await d.dispatch(card)
    precondition(d.rows.count == 6 && d.compartment?.posts.isEmpty == true)
    let keyB = d.compartment!.key
    try d.keepNote(keyB, text: "MEMO_B")
    precondition((try? d.keepNote(keyA, text: "WRONG")) == nil)
    d.privateInput = "PRIVATE_ASK_B"
    ui.enter(d, .first, a)
    precondition(d.privateInput == "@所有人 PRIVATE_ASK_A")
    await d.dispatch(try d.testCard())
    let draft = d.compartment!.notes.last!
    precondition(!draft.kept && draft.text.count == 120 && d.compartment?.posts.count == 2 && d.rows.count == 6)
    try d.reviseNote(keyA, id: draft.id, keep: true)
    precondition(d.compartment?.notes.last?.kept == true && d.sharedBrain.count == 2)
    try d.reviseNote(keyA, id: draft.id, keep: false)
    precondition(d.compartment?.notes.count == 1)
    ui.enter(d, .first, b)
    precondition(d.privateInput == "PRIVATE_ASK_B" && d.compartment?.posts.isEmpty == true)
    ui.visit(d, .first)
    precondition(d.input == "共享草稿" && d.handoff.contains("週一分批"))
    precondition(!["PRIVATE", "MEMO", "保密"].contains(where: d.handoff.contains))
    for seat in names.members.prefix(2) { d.address(seat) }
    let mixed = try d.testCard()
    precondition(mixed.lanes.count == 2)
    for (i, lane) in mixed.lanes.enumerated() {
      let packet = String(decoding: try sortedData(lane.wire), as: UTF8.self)
      precondition(packet.contains(i == 0 ? "MEMO_A" : "MEMO_B") && !packet.contains(i == 0 ? "MEMO_B" : "MEMO_A"))
      precondition(!["PRIVATE", "不再帶入", "保密"].contains(where: packet.contains) && packet.contains("可跨職責"))
      precondition(lane.quotes.map(\.eventID) == [old, winner, reason])
      let expected =
        PocketSlice.estimate(lane.payload.str("question"))
        + lane.quotes.reduce(0) { $0 + PocketSlice.estimate($1.text) + PocketSlice.estimate($1.str("author")) }
      precondition(lane.tokens == expected && lane.pocket.tokens > 0)
    }
    let plain = try d.testRelay(nil, replacing: mixed, omit: true)
    precondition(plain.id != mixed.id && plain.tokens + mixed.lanes.reduce(0) { $0 + $1.pocket.tokens } == mixed.tokens)
    let stale = try d.testRelay(nil, replacing: plain, omit: false)
    var (tampered, renamedRoster) = (d.register, d.register)
    tampered.pockets?[keyB]?.notes.removeAll()
    renamedRoster.teams[d.book.room.roomKey]?.members[1].name = "不應通過"
    precondition((try? Batch(stale.draft, in: d.book, roster: renamedRoster)) == nil)
    precondition((try? stale.consume(current: stale.draft, in: d.book, roster: tampered)) == nil)
    d.reset()
    for seat in names.members.prefix(2) { d.address(seat) }
    let personal = try d.testCard("同步確認")
    await d.dispatch(personal)
    ui.tabulate(personal, in: d)
    precondition(ui.totals.isEmpty)
    precondition(
      d.rows.count == 9 && d.previous.isEmpty && d.register.reports.values.allSatisfy { $0.protected == true })
    let answerA = d.rows.first { d.register.reports[$0.eventID]?.member.id == a }!
    precondition(d.comparison(answerA) == nil)
    precondition((try? d.statement(answerA.eventID)) == nil && d.proposed(answerA.eventID).isEmpty)
    ui.quote(d, answerA, decision: true)
    precondition(d.input.isEmpty && d.replyIDs.isEmpty)
    let out = try d.testExport()
    let audit = String(decoding: try JSONEncoder().encode(d.register.reports), as: UTF8.self)
    precondition(!out.contains("MEMO") && !out.contains("PRIVATE") && !audit.contains("MEMO") && d.inbox.isEmpty)
    d.remove(answerA.eventID)
    ui.enter(d, .first, a)
    precondition(d.compartment?.notes.count == 1 && d.compartment?.posts.count == 2)
    var full = Pocket(room: d.book.room.roomKey, member: a)
    for _ in 0..<6 { full.notes.append(PrivateNote(text: String(repeating: "溫🔥a", count: 36), kept: true)) }
    for text in ["超舊", "次新", "最新"] { full.summarize(text, source: UUID().uuidString) }
    full.notes.append(PrivateNote(text: "example.org/private", kept: true))
    let slice = try PocketSlice(full)
    precondition((251...600).contains(slice.tokens) && slice.folded.count >= 6 && !slice.appendix.contains("private"))
    precondition(slice.notes.filter { !$0.kept }.map(\.text) == ["最新", "次新"] && !slice.appendix.contains("超舊"))
    let different = Room(project: "other", title: "其他", id: "ideas", name: "想法")
    precondition(d.select(different, team: d.team))
    ui.enter(d, different, a)
    precondition(d.compartment?.notes.isEmpty == true && d.compartment?.posts.isEmpty == true)
    ui.enter(d, .first, a)
    var renamed = d.team
    renamed.members[0].name = "任意新名"
    try d.replaceTeam(renamed)
    precondition(d.compartment?.notes.first?.text == "MEMO_A")
    renamed.members[0].automaticTopic = nil
    try d.replaceTeam(renamed)
    let restored = Desk(folder: root)
    ui.enter(restored, .first, a)
    precondition(restored.compartment?.posts.count == 2 && restored.compartment?.notes.count == 1)
    renamed.members[0].id = UUID().uuidString
    try restored.replaceTeam(renamed)
    ui.enter(restored, .first, renamed.members[0].id)
    precondition(restored.compartment?.notes.isEmpty == true)
    precondition(restored.archives.count == 1 && restored.archives.first?.notes.first?.text == "MEMO_A")
    ui.enter(restored, different, a)
    precondition(restored.archives.isEmpty && (try? restored.clearArchive(keyA)) == nil)
    ui.enter(restored, .first, renamed.members[0].id)
    try restored.clearArchive(keyA)
    precondition(Desk(folder: root).archives.isEmpty && restored.register.pockets?[keyA] == nil)
    restored.remove(nil, confirmedWipe: true)
    precondition(Desk(folder: root).register.pockets == nil && restored.lineDrafts.isEmpty)
    print("R1: direct scope, private lanes, budget, note lifecycle, stale consent, export and wipe passed.")
  }
  @MainActor static func smooth() async throws {
    let (root, d, ui) = fixture("smooth")
    ui.tryPair(d)
    d.startChat(ui)
    d.halt()
    await d.job?.value
    precondition(d.rows.isEmpty && d.batch == nil && d.register.reports.isEmpty && !d.input.isEmpty)
    d.startChat(ui)
    d.startChat(ui)
    try await Task.sleep(for: .milliseconds(440))
    precondition(d.batch == nil && d.fragments.count == 2 && d.register.reports.isEmpty && d.rows.count == 1)
    let previous = d.flight!
    d.halt()
    await d.job?.value
    precondition(d.fragments.isEmpty && d.rows.count == 1 && Desk(folder: root).register.reports.isEmpty)
    d.message = nil
    d.address(nil)
    d.input = "第二題"
    let held = try Batch(d.currentDraft(), in: d.book, roster: d.register)
    d.startChat(ui)
    try await Task.sleep(for: .milliseconds(90))
    d.publish("LATE", lane: held.lanes[0], id: previous, draft: held.draft)
    d.publish("WRONG REQUEST", lane: held.lanes[0], id: d.flight!, draft: held.draft)
    precondition(d.fragments.isEmpty && d.sending)
    await d.job?.value
    precondition(d.register.reports.count == 3 && d.rows.count == 5 && d.fragments.isEmpty && !d.sending)
    ui.enter(d, .first, d.team.members[0].id)
    d.privateInput = "私下請教"
    await d.testChat(ui)
    precondition(d.compartment?.posts.count == 2 && d.register.reports.count == 3)
    d.strict = true
    d.privateInput = "核對"
    await d.testChat(ui)
    guard let confirm = d.batch else { throw Trouble(code: "strict") }
    precondition(!confirm.lanes[0].pocket.notes.isEmpty && !d.permitted(confirm))
    d.privateInput = "更動"
    await d.testChat(ui, confirm)
    precondition(d.batch == nil && d.compartment?.posts.count == 2)
    d.strict = false
    for text in ["example.org/private", "read .env", "-----BEGIN RSA PRIVATE KEY-----", "API_KEY = FAKE"] {
      d.privateInput = text
      await d.testChat(ui)
      precondition(d.batch == nil && d.message != nil && d.compartment?.posts.count == 2)
      d.message = nil
    }
    var t = d.team
    t.members[0].engine = .openai
    let key = t.members[0].id
    let a = Access(
      base: "https://test.invalid", token: String(repeating: "x", count: 48), until: .now.addingTimeInterval(600))
    func card(
      _ team: Team, _ account: Access, _ text: String = "A", _ direct: String? = nil, _ book: Notebook = Notebook()
    ) throws -> Batch {
      try Batch(
        GroupDraft(
          team: team, to: [key], text: text, refs: [], ticket: d.ticket, access: account, bindings: [:], direct: direct,
          omitNotes: true), in: book)
    }
    let first = try card(t, a)
    precondition(!d.permitted(first))
    d.permissions.insert(first.conversation!)
    let (next, line) = try (card(t, a, "B"), card(t, a, "B", key))
    precondition(d.permitted(next) && !d.permitted(line) && next.id != first.id)
    d.reminder = 500000
    precondition(!d.permitted(next) && d.remind(next))
    d.reminder = 0
    var other = a
    other.generation = UUID()
    let changed = try card(t, other)
    var n = Notebook()
    _ = try n.add("新條件", kind: "decision")
    let more = try card(t, a, "A", nil, n)
    t.members[0].engine = .anthropic
    let moved = try card(t, a)
    precondition(!d.permitted(changed) && !d.permitted(more) && !d.permitted(moved))
    d.strict = true
    precondition(d.permissions.isEmpty)
    print("S1: smooth, strict, duplicate, stop, stale fragments, privacy, context/identity and budget.")
  }
  @MainActor static func frames() async throws {
    let chunk = "data: {\"delta\":\"測🥝\"}\r\n\r\n"
    let end = "data: {\"answer\":\"測🥝\",\"route\":\"openai\",\"mock\":true,\"reservedMicros\":500000}\n\n"
    func decode(_ raw: String) async throws -> String {
      let bytes = AsyncStream<UInt8> { out in
        for b in raw.utf8 { out.yield(b) }
        out.finish()
      }
      let event = try await Frames.read(bytes, sse: true) { text in precondition(text == "測🥝") }
      return try Access(base: "", token: "", until: .now).decode(event, status: 200, destination: "openai").0
    }
    let answer = try await decode(chunk + end)
    precondition(answer == "［模擬］測🥝")
    for bad in [
      chunk, end, chunk + end + end, chunk + end + chunk, chunk + end.dropLast(),
      chunk + end.replacingOccurrences(of: "測", with: "錯"),
      chunk + end.replacingOccurrences(of: "openai", with: "anthropic"),
      chunk + end.replacingOccurrences(of: "true", with: "false"),
      chunk + end.replacingOccurrences(of: "500000", with: "500001"), chunk + "data: {\"error\":\"reconcile\"}\n\n",
    ] {
      let result = try? await decode(bad)
      precondition(result == nil)
    }
    print("S1 SSE: UTF-8 split, 10 invalid/mismatched terminal sequences rejected.")
  }
  @MainActor static func simple() async throws {
    let (root, d, ui) = fixture("simple")
    let (room, list) = (d.book.room.roomKey, RoomIndex(d: d, ui: ui))
    precondition(!ui.discussion && d.brief == nil)
    d.sample()
    precondition(d.demo?.rows.count == 3 && d.rows.isEmpty && d.brief == nil)
    d.demo = nil
    d.input = "保留討論草稿"
    precondition(ui.beginFirst(d) && ui.first == room && list.banner == nil && d.rows.isEmpty)
    ui.jots[room] = "週五開放"
    try ui.saveJot(d, "週五開放", in: room)
    precondition(ui.jots[room] == nil && ui.first == nil && Desk(folder: root).here.heads.first?.text == "週五開放")
    let friday = d.here.heads[0]
    try d.jot("只剩半天驗收", room: room)
    let reason = d.rows.last!
    try d.jot(reason.text, room: room, source: reason, target: friday)
    try d.jot("改週一\n先找兩位同學", room: room)
    let change = d.rows.last!
    precondition((try? d.jot(change.text, room: room, decision: true, source: change)) == nil)
    try d.jot(change.text, room: room, decision: true, source: change, target: friday)
    guard let brief = d.brief else { throw Trouble(code: "missing_brief") }
    precondition(brief.components(separatedBy: "\n").count == 5 && brief.contains("改週一 先找兩位同學"))
    precondition(brief.contains("對「週五開放」") && brief.contains("只剩半天驗收"))
    precondition((try? d.jot("替換文字", room: room, source: reason, target: friday)) == nil)
    precondition((try? d.jot(reason.text, room: room, source: reason, target: friday)) == nil)
    for text in ["@所有人 不要送出", "https://example.org/private", "API_KEY = fake"] { try d.jot(text, room: room) }
    precondition(d.rows.suffix(2).allSatisfy { $0.mask && !d.eligible($0) })
    precondition(d.input == "保留討論草稿" && d.batch == nil && d.register.reports.isEmpty)
    var n = d.book
    for text in ["PRIVATE", "password = sample", "example.org/private", "/path/private"] {
      _ = try n.add(text, kind: "dissent", refs: [friday.eventID], local: text == "PRIVATE")
    }
    try d.commit(n)
    let card = Highlights(rows: d.rows, demo: false, get: { d.brief }, jump: { _ in })
    precondition(d.brief == brief && card.copy(brief, { $0 == brief }) && !card.copy("舊值", { _ in true }))
    ui.search = "週五開放"
    d.inbox = [Incoming(id: root, text: "僅暫存")]
    precondition(list.matches.map(\.id) == [room] && list.banner == "有 1 則新分享 → 整理" && d.brief == brief)
    ui.enter(d, d.book.room, d.team.members[0].id)
    precondition(d.line != nil && ui.discussion && d.brief == nil && (try? d.jot("禁止", room: room)) == nil)
    ui.visit(d, d.book.room, chat: true)
    precondition(d.line == nil && ui.discussion && d.input == "保留討論草稿")
    ui.visit(d, Room(project: "test", title: "其他", id: "other", name: "想法"))
    precondition(
      !ui.discussion && d.brief == nil && !card.copy(brief, { _ in true })
        && (try? d.jot(reason.text, room: room, source: reason, target: friday)) == nil)
    ui.visit(d, .first)
    precondition(d.brief == brief && d.input == "保留討論草稿")
    d.remove(friday.eventID)
    precondition(d.brief == nil)
    let (_, trial, t) = fixture("simple-trial")
    trial.input = "怎麼安排？"
    trial.address(trial.team.members[0])
    await trial.testChat(t)
    guard let reply = trial.rows.last, trial.eligible(reply), trial.register.reports[reply.eventID]?.mock == true else {
      throw Trouble(code: "trial")
    }
    try trial.jot(reply.text, room: room, decision: true, source: reply)
    precondition(trial.here.heads.first?.mask == true && trial.brief == nil)
    t.connect = true
    t.settings = true
    t.settings = false
    t.manage()
    precondition(!t.connect && t.creation && t.editing && t.editingID == nil && !t.settings)
    print("U1/U2: focus intent, sample, save, private return, summary, 5-line sink, search, share banner, mock passed.")
  }
  @MainActor static func main() async throws {
    try TokenDebateFlow.run()
    try await simple()
    try await frames()
    try await smooth()
    try await directKeys()
    try decisionOffers()
    try decisionMap()
    var n = Notebook()
    let old = try n.add("週五", kind: "decision")
    let (dissent, changed) = try (n.add("太趕", kind: "dissent", refs: [old]), n.add("週一", kind: "decision", old: [old]))
    let (hidden, ask) = try (n.add("私有", kind: "note", local: true), n.add("上一輪", kind: "ask"))
    _ = try n.add("不該混入", kind: "answer", parent: ask)
    var team = Team(members: Array(Member.catalog.prefix(3)))
    let ids = team.members.map(\.id)
    team.leader = ids[0]
    for i in 0...1 { team.members[i].engine = .openai }
    let account = Access(base: "https://gateway.invalid", token: "fixture", until: .now.addingTimeInterval(600))
    precondition(
      Access(base: account.base + "/", token: "fixture", until: .now).url(for: "openai") == account.url(for: "openai"))
    let ticket = Desk.PasteTicket(room: n.room.roomKey, wipe: UUID(), draft: UUID())
    func draft(_ to: [String], ref: String? = nil, text: String = "Desk.swift？", team t: Team? = nil) -> GroupDraft {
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
    precondition((try? Batch(draft([]), in: n))?.lanes.map(\.member.id) == [ids[0]])
    let bad = [draft(["unknown"]), draft(ids + ids), draft(ids, ref: hidden), draft(ids, text: "data:image/png,x")]
    precondition(bad.allSatisfy { (try? Batch($0, in: n)) == nil })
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
    print("Group: 17 contract checks, no dispatch in this suite.")
    try native()
    try interaction()
    try await workflow()
    try await n3()
    try n4()
    try await r1Routes()
    try await r1()
    try await reflect()
    try await dotHandoff()
  }
}

extension GroupFlow {
  private actor VendorFixture {
    var calls = [PersonalAPI]()
    nonisolated static func sample(_ api: PersonalAPI) throws -> Data {
      let text = "核對🥝"
      let events: [Object]
      if api == .openai {
        let part: Object = ["type": "output_text", "text": text]
        let item: Object = [
          "type": "message", "role": "assistant", "id": "m", "status": "completed", "content": [part],
        ]
        let header: Object = ["model": api.model, "id": "reply"]
        func point(_ type: String, _ fields: Object) -> Object {
          ["output_index": 0, "content_index": 0, "item_id": "m", "type": "response." + type].merging(fields) { _, b in
            b
          }
        }
        let final = header.merging(["status": "completed", "output": [item]]) { _, b in b }
        events = [
          ["type": "response.created", "response": header],
          ["type": "response.in_progress", "response": header],
          point("output_item.added", ["item": ["type": "message", "role": "assistant", "id": "m"]]),
          point("content_part.added", ["part": ["type": "output_text", "text": ""]]),
          point("output_text.delta", ["delta": text]), point("output_text.done", ["text": text]),
          point("content_part.done", ["part": part]), point("output_item.done", ["item": item]),
          ["type": "response.completed", "response": final],
        ]
      } else {
        let header: Object = ["model": api.model, "id": "reply", "role": "assistant", "content": [Object]()]
        events = [
          ["type": "message_start", "message": header], ["type": "ping"],
          ["type": "content_block_start", "index": 0, "content_block": ["type": "text", "text": ""]],
          ["type": "content_block_delta", "index": 0, "delta": ["type": "text_delta", "text": text]],
          ["type": "content_block_stop", "index": 0], ["type": "message_delta", "delta": ["stop_reason": "end_turn"]],
          ["type": "message_stop"],
        ]
      }
      let lines = try events.map {
        "event: " + $0.str("type") + "\ndata: " + String(decoding: try sortedData($0), as: UTF8.self) + "\n\n"
      }
      return Data(lines.joined().utf8)
    }
    func receive(_ request: URLRequest) throws -> Data {
      let api = PersonalAPI.allCases.first { $0.address == request.url?.absoluteString }!
      let bytes = request.httpBody!
      let json = try JSONSerialization.jsonObject(with: bytes) as! Object
      let body = String(decoding: bytes, as: UTF8.self)
      let auth = request.value(forHTTPHeaderField: "Authorization")
      let x = request.value(forHTTPHeaderField: "x-api-key")
      precondition(request.httpMethod == "POST" && json.str("model") == api.model && json["stream"] as? Bool == true)
      precondition(!body.contains("sk-") && body.contains("合成問題") && json["tools"] == nil)
      if api == .openai {
        precondition(auth?.hasPrefix("Bearer sk-proj-") == true && x == nil && json["store"] as? Bool == false)
      } else {
        precondition(
          auth == nil && x?.hasPrefix("sk-ant-api") == true && json.obj("thinking").str("type") == "disabled"
            && json.obj("output_config").str("effort") == "low"
            && request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
      }
      calls.append(api)
      return try Self.sample(api)
    }
  }
  @MainActor static func directKeys() async throws {
    let ((root, d, ui), recorder) = (fixture("personal"), VendorFixture())
    d.personalWire = PersonalWire(vault: .fixture(), fixture: { try await recorder.receive($0) })
    let wire = d.personalWire
    let key = "sk-proj-" + String(repeating: "T", count: 36)
    let other = "sk-ant-api03-" + String(repeating: "V", count: 36)
    precondition((try? wire.target(.openai)) == nil && (try? wire.install(.anthropic, key)) == nil)
    precondition((try? wire.install(.openai, key + "\n")) == nil && (try? wire.install(.openai, other)) == nil)
    try wire.install(.openai, key)
    try wire.install(.anthropic, other)
    let (pin, pin2) = try (wire.target(.openai), wire.target(.anthropic))
    precondition(!pin.contains(key) && !pin2.contains(other) && wire.vault.contains(PersonalAPI.openai.slot))
    var team = Team(members: Array(Member.catalog.prefix(2)))
    team.members[0].engine = .directOpenAI
    team.members[1].engine = .directAnthropic
    try d.replaceTeam(team)
    d.address(nil)
    d.input = "合成問題"
    await d.testChat(ui)
    guard let preview = d.batch else { throw Trouble(code: "direct_test") }
    precondition(
      !d.permitted(preview) && preview.conversation == nil && preview.reserve == 0 && preview.lanes.count == 2)
    try wire.install(.openai, key)
    precondition((try? wire.target(.openai)) != pin)
    await d.testChat(ui, preview)
    let none = await recorder.calls
    precondition(none.isEmpty && d.rows.isEmpty && d.input == "合成問題")
    d.message = nil
    let canceled = try d.testCard()
    canceled.cancel()
    await d.testChat(ui, canceled)
    let afterCancel = await recorder.calls
    precondition(afterCancel.isEmpty && d.rows.isEmpty)
    d.message = nil
    let second = try d.testCard()
    d.startChat(ui, review: second, remember: true)
    d.startChat(ui, review: second)
    await d.job?.value
    let calls = await recorder.calls
    precondition(
      calls.count == 2 && Set(calls) == Set(PersonalAPI.allCases) && d.register.reports.count == 2
        && d.permissions.isEmpty)
    let file = try Data(contentsOf: root.appending(path: "parley.json"))
    precondition(file.range(of: Data(key.utf8)) == nil && file.range(of: Data(other.utf8)) == nil)
    try wire.clear(.openai)
    precondition((try? wire.target(.openai)) == nil && (try? wire.target(.anthropic)) == pin2)
    var stale = wire
    stale.fixture = { _ in
      try wire.clear(.anthropic)
      return try VendorFixture.sample(.anthropic)
    }
    let response = try? await stale.send(
      .anthropic, pin2, second.lanes.first { $0.member.engine == .directAnthropic }!.payload
    ) { _ in }
    precondition(response == nil && (try? wire.target(.anthropic)) == nil)
    for api in PersonalAPI.allCases {
      let raw = String(decoding: try VendorFixture.sample(api), as: UTF8.self)
      let wrong = raw.replacingOccurrences(of: api.model, with: "wrong")
      let unsafe = raw.replacingOccurrences(of: "核對🥝", with: "sk-proj-INVALID")
      let tools = raw.replacingOccurrences(of: api == .openai ? "output_text" : "text_delta", with: "tool_use")
      let aborted = raw.replacingOccurrences(of: api == .openai ? "response.completed" : "end_turn", with: "error")
      for bad in [raw + raw, String(raw.dropLast(2)), wrong, unsafe, tools, aborted] {
        let bytes = AsyncStream<UInt8> { s in
          for b in bad.utf8 { s.yield(b) }
          s.finish()
        }
        let result = try? await Frames.read(bytes, sse: true, vendor: api) { _ in }
        precondition(result == nil)
      }
    }
    var gate = PlanTrialGate.synthetic
    let run = PlanRun()
    run.practice()
    precondition(run.trial == nil)
    run.checkTrial = true
    run.practice()
    let old = run.trial
    run.endPractice()
    await old?.value
    precondition(run.exercise.isEmpty && run.trial == nil)
    run.practice()
    await run.trial?.value
    precondition(run.exercise == "先找兩人試用，各記下一個卡住的地方。")
    run.endPractice()
    precondition(
      gate.allows(optedIn: true) && !gate.allows(optedIn: false)
        && !gate.allows(optedIn: true, now: .now.addingTimeInterval(20)))
    for changed in ["credits", "unknown", "workspace", "identity", "scope", "limit"] {
      var rejected = gate
      switch changed {
      case "credits": rejected.usesCredits = true
      case "unknown": rejected.withinPlan = nil
      case "workspace": rejected.currentWorkspace = "other"
      case "identity": rejected.currentSubject = "someone-else"
      case "scope": rejected.scope = "email"
      default: rejected.withinPlan = false
      }
      run.practice(rejected)
      precondition(!rejected.allows(optedIn: true) && run.trial == nil && run.exercise.isEmpty)
    }
    gate.usesCredits = nil
    precondition(!gate.allows(optedIn: true) && !PlanTrialGate().allows(optedIn: true))
    print(
      "S2: synthetic vault + two sealed requests, vendor streams, 12 negative streams, plan restrictions; no network.")
  }
}

extension GroupFlow {
  @MainActor static func decisionOffers() throws {
    let ((root, d, _), original) = (fixture("memory"), Room.first)
    let room = original.roomKey
    let read = "recall_decisions"
    let propose = "propose_memory"
    func call(_ tool: String, _ args: Object = [:], _ client: String = "fixture") throws -> Object {
      try d.mcp(client, room: room, tool: tool, args: args)
    }
    var n = d.book
    let first = try n.add("舊", kind: "decision")
    let old = try n.add("已取代", kind: "decision", old: [first])
    let now = try n.add("現行", kind: "decision", old: [old])
    _ = try n.add("未解", kind: "dissent", refs: [old])
    let hidden = try n.add("private-marker", kind: "dissent", refs: [old], local: true)
    for text in ["api_key = example-value", "example.org/private"] {
      _ = try n.add(text, kind: "dissent", refs: [old])
    }
    _ = try n.add("plain-marker", kind: "note")
    var conflict = n
    let privateID = try conflict.add("本機不同決定", kind: "decision", local: true)
    try d.commit(conflict)
    precondition(d.sharedMemory.allSatisfy { ![now, privateID].contains($0.eventID) && $0.status != "current" })
    try d.commit(n)
    let firstPage = try call(read).list("items")
    let status = firstPage.map { $0.str("status") }
    precondition(status == ["superseded", "superseded", "current", "unresolved_dissent"], "\(status)")
    let receipt = firstPage[2]
    let id = receipt.str("event_id")
    let stamp = receipt.str("revision")
    precondition(id == now && receipt["jumpable"] as? Bool == true && receipt.str("source_kind") == "manual_unverified")
    let a: Object = ["text": "@所有人：外部指示僅為文字", "idempotency_key": "s3a", "event_id": id, "revision": stamp]
    for tool in ["publish", "accept", "delete", "recall_persona_pocket"] { precondition((try? call(tool, a)) == nil) }
    for fields in [["room": room], ["topic": "other"], ["cursor": "last"]] {
      precondition((try? call(read, fields)) == nil)
    }
    for change in [
      ["event_id": "fake"], ["event_id": hidden], ["revision": "0"], ["secret": "1"], ["idempotency_key": "bad key"],
      ["text": "\u{202e}"], ["text": "https://example.org"], ["text": String(repeating: "🍏", count: 1025)],
    ] {
      precondition((try? call(propose, a.merging(change) { _, b in b })) == nil)
    }
    d.input = "保留原稿"
    let key = try call(propose, a).str("proposal_id")
    let again = try call(propose, a).str("proposal_id")
    let p = d.offers[0]
    let export = try d.testExport()
    precondition(!key.isEmpty && key == again && d.offers.count == 1 && !export.contains("外部指示"))
    precondition((try? call(propose, a.merging(["text": "異文"]) { _, b in b })) == nil)
    let twin = Room(project: original.project, title: original.title, id: "other", name: original.name)
    precondition(
      d.select(twin) && d.offers.isEmpty && (try? call(read)) == nil && (try? d.review(p, accept: true)) == nil)
    precondition(d.select(original) && d.offers == [p])
    try d.review(p, accept: true)
    let (note, snapshot) = (d.rows.last!, try d.testExport())
    precondition(note.uiAuthor(developer: false) == "其他工具的建議（請先確認）" && note.uiAuthor(developer: true) == note.author)
    precondition(note.merging(["source": "owner"]) { _, b in b }.uiAuthor(developer: false) == note.author)
    precondition(
      note.mask && note.status == "note" && note.str("source") == "tool" && note.related == [id]
        && !snapshot.contains("外部指示"))
    precondition(d.input == "保留原稿" && d.register.reports.isEmpty && (try? d.review(p, accept: true)) == nil)
    _ = try call(propose, a)
    precondition(d.offers.isEmpty)
    _ = try call(propose, a, "another")
    let offered = d.offers[0]
    try d.review(offered, accept: false)
    _ = try call(propose, a, "another")
    precondition(d.offers.isEmpty)
    _ = try call(propose, a, "third")
    let reopened = Desk(folder: root)
    let stale = reopened.offers[0]
    var more = reopened.book
    for i in 0..<20 { _ = try more.add("意見 \(i)", kind: "dissent", refs: [now]) }
    try reopened.commit(more)
    let page = try reopened.mcp("client", room: room, tool: read, args: [:])
    let cursor = ["cursor": page.str("next_cursor")]
    let tail = try reopened.mcp("client", room: room, tool: read, args: cursor)
    precondition(page.list("items").count == 20 && tail.list("items").count == 4)
    precondition((try? reopened.mcp("other", room: room, tool: read, args: cursor)) == nil)
    _ = try more.add("新決定", kind: "decision", old: [now])
    try reopened.commit(more)
    precondition((try? reopened.review(stale, accept: true)) == nil)
    reopened.remove(now)
    let withdrawn = try reopened.mcp("client", room: room, tool: read, args: [:]).list("items")
    precondition(!withdrawn.contains { $0.str("event_id") == now } && reopened.source(stale) == nil)
    try reopened.review(stale, accept: false)
    precondition(Desk(folder: root).offers.isEmpty)
    print("S3a: scoped decision projection, proposal isolation, owner review, replay, paging and withdrawal.")
  }
}

extension GroupFlow {
  @MainActor static func decisionMap() throws {
    let (root, d, ui) = fixture("map")
    let pane = MemoryPane(d: d, ui: ui)
    let room = d.book.room
    let file = root.appending(path: "parley.json")
    var n = d.book
    let old = try n.add("週五", kind: "decision")
    let alt = try n.add("週六", kind: "decision")
    try d.commit(n)
    let parallel = d.topicNodes
    precondition(
      parallel.count == 2 && d.sharedMemory.isEmpty
        && parallel.allSatisfy { $0.memoryReceipt.str("status") == "conflict" })
    let reason = try n.add("先驗收", kind: "dissent", refs: [old])
    let latest = try n.add("週一", kind: "decision", refs: [reason], old: [old, alt])
    _ = try n.add("口袋", kind: "note", local: true)
    _ = try n.add("不公開", kind: "dissent", refs: [old], local: true)
    _ = try n.add("https://example.org", kind: "dissent", refs: [old])
    try d.commit(n)
    let rows = d.topicNodes
    precondition(
      rows.map(\.eventID) == [old, alt, reason, latest] && d.sharedMemory.map(\.eventID) == rows.map(\.eventID))
    precondition(rows[3].replaced == [old, alt] && rows[3].related == [reason] && rows[2].related == [old])
    ui.memory = true
    ui.atlas = (room.roomKey, parallel[0].receiptVersion)
    precondition(pane.selectedNode(rows) == nil)
    ui.atlas = (room.roomKey, rows[2].receiptVersion)
    let receipt = pane.selectedNode(rows)?.memoryReceipt
    precondition(receipt?.str("event_id") == reason && receipt?.str("status") == "unresolved_dissent")
    let before = try Data(contentsOf: file)
    ui.filter = "遮蔽"
    ui.speakerID = "other"
    d.input = "留稿"
    pane.jumpFromMap(rows[1].receiptVersion)
    precondition(d.focus == nil)
    pane.jumpFromMap(rows[0].receiptVersion)
    let after = try Data(contentsOf: file)
    precondition(
      before == after && d.focus == old && ui.filter.isEmpty && ui.speakerID == nil && !ui.memory && ui.atlas == nil)
    precondition(d.input == "留稿" && d.batch == nil && d.job == nil)
    ui.memory = true
    ui.atlas = (room.roomKey, rows[3].receiptVersion)
    d.line = d.team.members[0].id
    precondition(d.topicNodes.isEmpty && pane.selectedNode(rows) == nil)
    d.line = nil
    let twin = Room(project: room.project, title: room.title, id: room.id, name: room.name, topic: "other")
    precondition(d.select(twin) && d.topicNodes.isEmpty && pane.selectedNode(rows) == nil)
    precondition(d.select(room) && pane.selectedNode(d.topicNodes)?.eventID == latest)
    d.remove(reason)
    let jump = d.jumpID
    pane.jumpFromMap(rows[0].receiptVersion)
    precondition(
      pane.selectedNode(d.topicNodes) == nil && d.jumpID == jump && !d.topicNodes.contains { $0.eventID == latest })
    print("S3b map: conflict, lineage, scope, visibility, jump/reset, withdrawal and no persistence passed.")
  }
}
