import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@main struct GroupFlow {
  @MainActor static func native() throws {
    let folder = URL.currentDirectory().appending(path: ".build/chamber-\(UUID())")
    let d = Desk(folder: folder)
    let ui = HomeState()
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
    d.input = "改週二"
    d.old = [old]
    d.submit()
    precondition(d.rows.count == 4 && d.input == "改週二" && d.batch == nil)
    d.message = nil
    d.old = [current]
    d.submit()
    precondition(
      d.rows.count == 5 && d.rows.last?.status == "current" && d.rows.last?.related == [reason]
        && d.rows.last?.replaced == [current])
    precondition(pane.predecessors(d.rows.last!) == [[old], [current]])
    ui.propose(d, reason: d.rows.first { $0.eventID == secret }!)
    precondition(d.local && d.replyIDs == [secret])
    d.input = "只留本機"
    d.local = false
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
    d.submit()
    guard let approved = d.batch else { throw Trouble(code: "preview") }
    let ids = approved.lanes[0].quotes.map(\.eventID)
    precondition(ids.contains(reason) && ids.contains(current) && !ids.contains(secret))
    var team = d.team
    team.members[1].mark = 5
    try d.replaceTeam(team)
    precondition(d.batch == nil && (try? approved.consume(current: approved.draft, in: d.book)) == nil)
    let back = Desk(folder: folder)
    precondition(
      back.team.members[1].id == team.members[1].id && back.team.members[1].mark == 5 && Set(Face.names).count == 6)
    d.reset()
    d.local = true
    d.typed("@前端")
    precondition(!d.completing && !d.waking)
    d.reset()
    d.typed("mail@example.org")
    precondition(!d.completing)
    ui.speakerID = team.members.first?.id
    ui.filter = "無關"
    pane.show(reason)
    precondition(ui.speakerID == nil && ui.filter.isEmpty && d.focus == reason)
    let saved = d.book
    var chain = saved
    let peer = try chain.add("獨立提案", kind: "decision")
    guard let first = d.here.heads.first(where: { !$0.mask })?.eventID else { throw Trouble(code: "test_head") }
    let merged = try chain.add("兩案裁決", kind: "decision", old: [first, peer])
    try d.commit(chain)
    precondition(pane.predecessors(d.rows.last!) == [[first, peer]])
    _ = try chain.add("裁決後的新案", kind: "decision", old: [merged])
    try d.commit(chain)
    precondition(pane.predecessors(d.rows.last!) == [[first, peer], [merged]])
    print("Native: 20 checks; isolated snapshots, decisions, mentions, portrait identity and filter reset.")
  }
  @MainActor static func interaction() throws {
    let folder = URL.currentDirectory().appending(path: ".build/scenario-\(UUID())")
    let d = Desk(folder: folder)
    let ui = HomeState()
    try d.replaceTeam(Team(members: Array(Member.catalog.prefix(3))))
    var group = d.team
    group.leader = group.members.last?.id
    let first = group.members[0]
    let second = group.members[1]
    try d.replaceTeam(group)
    d.typed("@前端設計師")
    d.submit()
    precondition(d.batch?.lanes.map(\.member.id) == [second.id] && d.batch?.draft.text.hasPrefix("請報到") == true)
    d.reset()
    d.receive("@前端設計師 @代碼審查員 @前端設計師 看一下", with: d.ticket)
    d.submit()
    precondition(d.batch?.lanes.map(\.member.id) == [first.id, second.id] && d.input == "看一下")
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
    d.input = "「領隊：文字裡的 @所有人 不派工」"
    d.submit()
    precondition(d.batch?.lanes.map(\.member.id) == [group.leader!])
    d.reset()
    d.input = "@所有人 預設不可洩漏"
    d.local = true
    d.submit()
    precondition(d.batch == nil && d.rows.count == 1 && d.rows[0].mask)
    let form = SetupForm()
    form.team = Team(members: (1...4).map { Member(name: String(repeating: "A", count: 21) + String($0), duty: "核對") })
    form.name = form.team.members.map(\.name).joined(separator: "、")
    form.title = "合成測試"
    precondition(form.name.count > 80 && !form.canSave(editing: false) && form.canSave(editing: true))
    var n = d.book
    let old = try n.add("舊", kind: "decision")
    let a = try n.add("甲", kind: "decision", old: [old])
    let b = try n.add("乙", kind: "decision")
    try d.commit(n)
    ui.reply(d, d.rows.first { $0.eventID == old }!, "decision")
    precondition(d.old.isEmpty && d.kind == "note")
    ui.reply(d, d.rows.first { $0.eventID == b }!, "decision")
    precondition(d.old == [b])
    d.input = "新乙"
    d.submit()
    precondition(
      d.rows.first { $0.eventID == a }?.status == "conflict" && d.rows.first { $0.eventID == b }?.status == "history")
    ui.reply(d, d.rows.last!, "decision", resolveAll: true)
    precondition(d.old == [a, d.rows.last!.eventID])
    print("Group interaction: 11 checks; mentions, explicit target, long generated names and conflict scope.")
  }
  @MainActor static func workflow() async throws {
    let root = URL.currentDirectory().appending(path: ".build/group-\(UUID().uuidString)").resolvingSymlinksInPath()
    let bin = URL.currentDirectory().appending(path: "target/debug").resolvingSymlinksInPath()
    let d = Desk(folder: root)
    try d.replaceTeam(Team(members: Array(Member.catalog.prefix(3))))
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
    d.profiles.helper = bin.appending(path: "fixture-group")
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
    try d.confirmProfiles()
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
    d.relay(nil, replacing: d.batch, omit: true)
    guard let ready = d.batch else { throw Trouble(code: "profile") }
    await d.dispatch(ready)
    guard d.message == nil else { throw Trouble(code: "reconcile") }
    precondition(
      d.rows.count == 8 && Set(d.rows.suffix(3).map { String($0.text.prefix(6)) }) == ["mock-A", "mock-B", "mock-G"])
    precondition(d.register.reports.count == 6 && d.progress.isEmpty && !d.sending)
    let restored = Desk(folder: root)
    let receipts = restored.register.reports.values.filter { $0.member.engine.cli }
    precondition(receipts.count == 3 && receipts.allSatisfy { $0.target.hasPrefix("指紋 ") && $0.target.count == 19 })
    let saved = try String(contentsOf: root.appending(path: "parley.json"), encoding: .utf8)
    precondition(
      !saved.contains("binaryId") && !saved.contains("homeId") && !saved.contains("fake-claude")
        && !saved.contains("fake-agy"))
    precondition((try? d.profiles.call(ready.lanes[0])) == nil)
    let ui = HomeState()
    for (m, key) in zip(team.members, ["A", "B", "G"]) {
      ui.enter(d, .first, m.id)
      try d.keepNote(d.compartment!.key, text: "PRIVATE_FIXTURE_" + key)
    }
    ui.visit(d, .first)
    d.profiles.folder = root.appending(path: "echo-jobs")
    d.input = "R1:PRIVATE_ECHO"
    d.address(nil)
    d.submit()
    precondition(d.batch?.draft.omitNotes == true && d.batch?.lanes.allSatisfy { $0.pocket.notes.isEmpty } == true)
    d.relay(nil, replacing: d.batch, omit: false)
    guard let echo = d.batch else { throw Trouble(code: "profile") }
    await d.dispatch(echo)
    guard d.message == nil else { throw Trouble(code: "reconcile") }
    precondition(d.rows.count == 12 && d.previous.isEmpty && !d.handoff.contains("PRIVATE_FIXTURE"))
    for (m, key) in zip(team.members, ["A", "B", "G"]) {
      let pocket = try d.register.pocket(d.book.room.roomKey, m.id)
      let post = pocket.posts.last!
      precondition(
        post.receipt?.protected == true && post.text.trimmingCharacters(in: .newlines) == "PRIVATE_FIXTURE_" + key
          && d.others(post.id).isEmpty)
      precondition(pocket.notes.last?.text == post.text.trimmingCharacters(in: .newlines) && !pocket.notes.last!.kept)
    }
    let stream = String(decoding: try sortedData(d.book.state!), as: UTF8.self)
    let reports = String(decoding: try JSONEncoder().encode(d.register.reports), as: UTF8.self)
    precondition(!stream.contains("PRIVATE_FIXTURE") && !reports.contains("PRIVATE_FIXTURE"))
    var q = d.book.query
    q["question"] = "驗證"
    q["destination"] = "export"
    let bundle = String(decoding: try sortedData(d.book.call("preview", ["query": q])), as: UTF8.self)
    precondition(!bundle.contains("PRIVATE_FIXTURE"))
    print(
      "R1 Echo: 3 real adapter processes with fake-claude A/B + fake-agy, private markers checked on stdin, local answers isolated."
    )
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
      "Group runtime: 16 checks; 3 simulated, 3 concurrent actual Rust adapters with fake A/B/G binaries; no network.")
  }
  @MainActor static func n3() async throws {
    let root = URL.currentDirectory().appending(path: ".build/n3-\(UUID())")
    let d = Desk(folder: root)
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
    var samples = Set<Data>()
    for spec in all {
      let image = ImageRenderer(content: Sculpture(spec: spec, size: 48))
      guard let raw = image.cgImage?.dataProvider?.data else { throw Trouble(code: "image") }
      samples.insert(raw as Data)
    }
    precondition(samples.count == 144)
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
    CGImageDestinationAddImage(
      dest, ctx.makeImage()!,
      [kCGImagePropertyExifDictionary: [kCGImagePropertyExifUserComment: marker]] as CFDictionary)
    precondition(CGImageDestinationFinalize(dest))
    let original = try Data(contentsOf: source)
    precondition(original.range(of: Data(marker.utf8)) != nil)
    let compressed = try PortraitFile.load(source)
    precondition(PortraitFile.picture(compressed)?.width == 144 && compressed.range(of: Data(marker.utf8)) == nil)
    let png = try PortraitFile.thumbnail(compressed)
    precondition(PortraitFile.picture(png)?.height == 144)
    let src = CGImageSourceCreateWithData(compressed as CFData, nil)!
    let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil)! as! [CFString: Any]
    precondition(props[kCGImagePropertyExifDictionary] == nil && props[kCGImagePropertyGPSDictionary] == nil)
    precondition((try? PortraitFile.thumbnail(Data("not a picture".utf8))) == nil)
    precondition((try? PortraitFile.thumbnail(Data(repeating: 0, count: 8_388_609))) == nil)
    let key = UUID().uuidString
    team.members[2].look = AvatarSpec(shape: 3, palette: 2, eyes: 1, picture: key)
    try d.replaceTeam(team, pictures: [key: compressed])
    precondition(Desk(folder: root).register.portraits?[key] == compressed)
    let template = SetupForm()
    template.add(d.team.members[2])
    precondition(template.team.members.first?.look.picture == nil)
    var n = d.book
    let old = try n.add("原定週五", kind: "decision")
    let dissent = try n.add("只剩半天", kind: "dissent", refs: [old])
    let current = try n.add("改到週一", kind: "decision", old: [old])
    _ = try n.add("不外送", kind: "note", local: true)
    try d.commit(n)
    let topic = "原本問題不應夾帶"
    d.input = topic
    d.submit()
    guard let first = d.batch else { throw Trouble(code: "host") }
    let packet = String(decoding: try sortedData(first.lanes[0].wire), as: UTF8.self)
    precondition(
      first.lanes.count == 1 && first.lanes[0].member.id == ids[2] && !packet.contains(key)
        && !packet.contains(compressed.base64EncodedString()))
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
    d.relay(action)
    let cancelled = d.batch!
    cancelled.cancel()
    await d.dispatch(cancelled)
    precondition(d.rows.count == 6 && d.register.reports.count == 1)
    d.message = nil
    d.relay(action)
    guard let hand = d.batch else { throw Trouble(code: "handoff") }
    precondition(
      hand.lanes.count == 2 && Set(hand.lanes.map(\.id)).count == 2 && Set(hand.lanes.map(\.digest)).count == 2)
    precondition(
      hand.lanes.allSatisfy {
        let q = $0.payload.str("question")
        return q.contains(host.text) && q.contains(host.eventID) && q.contains(host.author) && !q.contains(topic)
          && !q.contains("不外送")
          && $0.quotes.map(\.eventID) == [old, dissent, current]
      })
    await d.dispatch(hand)
    precondition(d.register.reports.count == 3 && d.previous.count == 2 && d.batch == nil)
    let a = d.rows.first { d.register.reports[$0.eventID]?.member.id == ids[0] }!
    precondition(d.register.reports[a.eventID]?.forwarded == [host.eventID])
    d.input = "收斂"
    d.submit()
    let plain = d.batch!
    precondition(plain.draft.relay == nil && !plain.lanes[0].payload.str("question").contains(a.text))
    d.relay(.previous, replacing: plain)
    guard let included = d.batch else { throw Trouble(code: "previous") }
    precondition(included.id != plain.id && included.tokens > plain.tokens && included.draft.relay?.ids == d.previous)
    precondition(
      included.lanes[0].payload.str("question").contains(a.text)
        && !included.lanes[0].payload.str("question").contains(host.text))
    await d.dispatch(plain)
    precondition(d.register.reports.count == 3)
    d.relay(nil, replacing: included)
    precondition(d.batch?.draft.relay == nil && d.input == "收斂" && d.batch?.id != plain.id)
    d.reset()
    let rebuttal = RelayChoice.respond(a.eventID, [ids[1]])
    d.relay(rebuttal)
    let review = d.batch!
    precondition(
      review.lanes.count == 1 && review.lanes[0].payload.str("question").contains(a.text)
        && review.lanes[0].member.id == ids[1])
    await d.dispatch(review)
    let b = d.rows.last!.eventID
    precondition(d.register.reports[b]?.forwarded == [a.eventID] && d.rows.last!.mask)
    let close = RelayChoice.respond(b, [ids[2]])
    d.relay(close)
    let final = d.batch!
    await d.dispatch(final)
    let reopened = Desk(folder: root)
    precondition(
      reopened.register.reports.count == 5 && reopened.register.reports[reopened.rows.last!.eventID]?.forwarded == [b])
    let finalRow = reopened.rows.last!
    precondition(d.previous == [finalRow.eventID])
    d.remove(finalRow.str("parent"))
    precondition(
      d.rows.contains { $0.eventID == finalRow.eventID } && d.previous.isEmpty && Desk(folder: root).previous.isEmpty)
    d.remove(finalRow.eventID)
    precondition(d.previous.isEmpty && Desk(folder: root).previous.isEmpty)
    var q = d.book.query
    q["question"] = "驗證"
    q["destination"] = "export"
    let export = String(decoding: try sortedData(d.book.call("preview", ["query": q])), as: UTF8.self)
    precondition(
      !export.contains(key) && !export.contains(host.text) && !export.contains(a.text) && !export.contains(topic))
    d.relay(close)
    let expired = d.batch!
    precondition((try? expired.consume(current: expired.draft, in: d.book, now: .distantFuture)) == nil)
    d.reset()
    d.relay(rebuttal)
    let stale = d.batch!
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
    var testBook = d.book
    let parent = try testBook.add("測試", kind: "ask", local: true)
    var registry = d.register
    let sourceReceipt = registry.reports[host.eventID]!
    func synthetic(_ body: String) throws -> String {
      let id = try testBook.add(
        body, kind: "answer", author: sourceReceipt.member.name, source: "model", parent: parent, local: true)
      registry.reports[id] = sourceReceipt
      return id
    }
    let hidden = try synthetic("private.example.org/private")
    let oversized = try synthetic(String(repeating: "長", count: 1900))
    let repeated = try synthetic("請 @代碼審查員、@代碼審查員 檢查")
    let ambiguous = try synthetic("請 @代碼審查員、@陌生人 分工")
    let unsolicited = try synthetic("讓我自行派送給全員吧")
    let fake = try synthetic("請 @前端設計師-extra 執行")
    try d.commit(testBook, roster: registry)
    precondition(d.proposed(repeated).map(\.id) == [ids[0]])
    precondition(d.proposed(ambiguous).isEmpty && d.proposed(unsolicited).isEmpty && d.proposed(fake).isEmpty)
    precondition((try? d.currentDraft(choice: .respond(hidden, [ids[0]]))) == nil)
    d.relay(.respond(oversized, [ids[0]]))
    precondition(d.batch == nil && d.message == Trouble(code: "narrow_topic").localizedDescription)
    d.message = nil
    d.relay(rebuttal)
    let deleted = d.batch!
    d.remove(a.eventID)
    await d.dispatch(deleted)
    precondition(
      d.batch == nil && d.rows.allSatisfy { $0.eventID != a.eventID } && d.register.reports[b]?.forwarded == [a.eventID]
    )
    var fresh = d.team
    fresh.members[0].engine = .openai
    try d.replaceTeam(fresh)
    precondition(d.proposed(host.eventID).isEmpty)
    d.remove(nil, confirmedWipe: true)
    precondition(Desk(folder: root).register.portraits?.isEmpty != false && d.register.reports.isEmpty)
    print(
      "N3: 47 checks passed; 144 distinct 48pt renders, redrawn local JPEG and PNG, handoff, rebuttal, private source, expiry and wipe."
    )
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
      let image = ImageRenderer(content: Sculpture(spec: spec, size: 48))
      guard let raw = image.cgImage?.dataProvider?.data else { throw Trouble(code: "image") }
      unique.insert(raw as Data)
    }
    precondition(unique.count == 576)
    precondition(!AvatarSpec(shape: 2, palette: 0, eyes: 0, accessory: 4).valid)
    let seed = 2.73
    var poses = Set<Data>()
    for k in 0..<100 {
      let a = Glance.blink(Double(k), seed: seed)
      let b = Glance.blink(Double(k + 1), seed: seed)
      precondition((3...5).contains(b - a))
      precondition(Glance.at(a + 0.06, seed: seed, thinking: false).openness < 0.07)
      precondition(Glance.at(a + 0.121, seed: seed, thinking: false).openness == 1)
      let idle = Glance.at(a + 0.4, seed: seed, thinking: false)
      precondition(abs(idle.angle) <= 3 && abs(idle.lift) <= 2)
    }
    for pose in [
      Glance(), Glance.at(Glance.blink(0, seed: seed) + 0.06, seed: seed, thinking: false),
      Glance.at(0.5, seed: seed, thinking: true),
    ] {
      let image = ImageRenderer(content: Sculpture(spec: avatar, size: 158, pose: pose))
      guard let raw = image.cgImage?.dataProvider?.data else { throw Trouble(code: "image") }
      poses.insert(raw as Data)
    }
    precondition(poses.count == 3)
    print("N4: legacy avatar+picture, 576 distinct 48pt renders with round trips, 100 blink/tilt cycles, 3 poses.")
  }
  @MainActor static func r1Routes() throws {
    let root = URL.currentDirectory().appending(path: ".build/r1names-\(UUID())")
    let opened = Desk(folder: root)
    let ui = HomeState()
    let input = SetupForm()
    input.name = "校園導航"
    input.add(Member(name: "A", duty: "路徑比較"))
    input.add(Member(name: "B", duty: "人因研究"))
    input.team.members[1].automaticTopic = nil
    input.team.members[1].name = "自訂姓名"
    let a = input.team.members[0].id
    try opened.replaceTeam(input.team)
    ui.enter(opened, .first, a)
    try opened.keepNote(opened.compartment!.key, text: "ONLY_OLD_ENGINE")
    let d = Desk(folder: root)
    let reopen = SetupForm()
    reopen.name = input.name
    reopen.team = d.team
    precondition(reopen.team.members[0].name == "模擬.校園導航")
    for i in reopen.team.members.indices { reopen.team.members[i].engine = .anthropic }
    reopen.refreshNames()
    precondition(reopen.team.members[0].name == "Anthropic.校園導航" && reopen.team.members[1].name == "自訂姓名")
    ui.enter(d, .first, a)
    d.privateInput = "核對投影"
    d.submit()
    let old = d.batch!
    try d.replaceTeam(reopen.team)
    precondition(d.batch == nil && (try? old.consume(current: old.draft, in: d.book, roster: d.register)) == nil)
    let moved = try d.currentDraft()
    precondition(moved.omitNotes && moved.direct == a && moved.team.members[0].engine == .anthropic)
    reopen.team.members[0].engine = .mock
    reopen.team.members[1].engine = .mock
    reopen.refreshNames()
    try d.replaceTeam(reopen.team)
    var data = d.book
    let note = try data.add("共同背景", kind: "note")
    let pin = try data.add("一定要看", kind: "pin")
    _ = try data.add("無關釘選", kind: "pin")
    _ = try data.add("無關背景", kind: "note")
    _ = try data.add("非共享", kind: "note", local: true)
    let why = try data.add("補上依據", kind: "dissent", refs: [note])
    let diff = try data.add("不該只看一項", kind: "dissent", refs: [pin])
    try d.commit(data)
    d.submit()
    let direct = d.batch!
    precondition(direct.draft.omitNotes && !direct.lanes[0].payload.str("question").contains("ONLY_OLD_ENGINE"))
    let expected = Set([note, pin, why, diff])
    precondition(Set(direct.lanes[0].quotes.map(\.eventID)) == expected && direct.draft.refs.isEmpty)
    d.relay(nil, replacing: direct, omit: false)
    precondition(d.batch?.lanes[0].payload.str("question").contains("ONLY_OLD_ENGINE") == true)
    ui.visit(d, .first)
    d.address(nil)
    d.input = "我們怎麼看"
    d.submit()
    let publicCard = d.batch!
    let lanes = try publicCard.consume(current: d.currentDraft(), in: d.book, roster: d.register)
    precondition(
      lanes.count == 2 && lanes.allSatisfy { Set($0.quotes.map(\.eventID)) == expected && $0.pocket.notes.isEmpty })
    var hidden = data
    let sensitive = try hidden.add("不轉送", kind: "note", local: true)
    _ = try hidden.add("隱藏關聯", kind: "dissent", refs: [sensitive])
    precondition((try? Batch(publicCard.draft, in: hidden, roster: d.register)) == nil)
    print(
      "R1 routing: retained auto names and custom names, binding change, public note+pin dependencies only, no missing/private bypass."
    )
  }
  @MainActor static func r1() async throws {
    let root = URL.currentDirectory().appending(path: ".build/r1-\(UUID())")
    let d = Desk(folder: root)
    let ui = HomeState()
    let form = SetupForm()
    form.name = "演算法分析"
    form.add(Member(name: "試用", duty: "驗證", engine: .claudeA))
    form.add(Member(name: "試用", duty: "驗證", engine: .claudeA))
    precondition(form.team.valid && form.team.members.map(\.name) == ["ClaudeCodeA.演算法分析", "ClaudeCodeA.演算法分析·2"])
    var names = d.team
    let a = names.members[0].id
    let b = names.members[1].id
    precondition(names.members.allSatisfy { $0.name.hasPrefix("模擬.") && UUID(uuidString: $0.id) != nil })
    names.members[0].duty = String(repeating: "守", count: 200)
    try d.replaceTeam(names)
    var n = d.book
    let old = try n.add("週五全部", kind: "decision")
    let winner = try n.add("週一分批", kind: "decision", old: [old])
    let reason = try n.add("驗收不足", kind: "dissent", refs: [old])
    _ = try n.add("保密決定", kind: "decision", local: true)
    let before = try n.add("不再帶入問題", kind: "ask")
    _ = try n.add("不再帶入答案", kind: "answer", parent: before)
    try d.commit(n)
    d.input = "共享草稿"
    let ticket = d.ticket
    ui.enter(d, .first, a)
    d.receive("遲到貼文", with: ticket)
    let keyA = d.compartment!.key
    try d.keepNote(keyA, text: "MEMO_A")
    d.privateInput = "@所有人 PRIVATE_ASK_A"
    d.submit()
    let card = d.batch!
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
    d.submit()
    await d.dispatch(d.batch!)
    let draft = d.compartment!.notes.last!
    precondition(!draft.kept && draft.text.count == 120 && d.compartment?.posts.count == 2 && d.rows.count == 6)
    try d.reviseNote(keyA, id: draft.id, keep: true)
    precondition(d.compartment?.notes.last?.kept == true && d.sharedBrain.count == 2)
    try d.reviseNote(keyA, id: draft.id, keep: false)
    precondition(d.compartment?.notes.count == 1)
    ui.enter(d, .first, b)
    precondition(d.privateInput == "PRIVATE_ASK_B" && d.compartment?.posts.isEmpty == true)
    ui.visit(d, .first)
    precondition(
      d.input == "共享草稿" && !d.handoff.contains("PRIVATE") && !d.handoff.contains("MEMO") && d.handoff.contains("週一分批")
        && !d.handoff.contains("保密"))
    d.address(names.members[0])
    d.address(names.members[1])
    d.submit()
    let mixed = d.batch!
    precondition(mixed.lanes.count == 2)
    for (i, lane) in mixed.lanes.enumerated() {
      let packet = String(decoding: try sortedData(lane.wire), as: UTF8.self)
      precondition(packet.contains(i == 0 ? "MEMO_A" : "MEMO_B") && !packet.contains(i == 0 ? "MEMO_B" : "MEMO_A"))
      precondition(
        !packet.contains("PRIVATE") && !packet.contains("不再帶入") && !packet.contains("保密") && packet.contains("可跨職責"))
      precondition(lane.quotes.map(\.eventID) == [old, winner, reason])
      let expected =
        PocketSlice.estimate(lane.payload.str("question"))
        + lane.quotes.reduce(0) { $0 + PocketSlice.estimate($1.text) + PocketSlice.estimate($1.str("author")) }
      precondition(lane.tokens == expected && lane.pocket.tokens > 0)
    }
    d.relay(nil, replacing: mixed, omit: true)
    let plain = d.batch!
    precondition(plain.id != mixed.id && plain.tokens + mixed.lanes.reduce(0) { $0 + $1.pocket.tokens } == mixed.tokens)
    d.relay(nil, replacing: plain, omit: false)
    var tampered = d.register
    tampered.pockets?[keyB]?.notes.removeAll()
    let stale = d.batch!
    var renamedRoster = d.register
    renamedRoster.teams[d.book.room.roomKey]?.members[1].name = "不應通過"
    precondition((try? Batch(stale.draft, in: d.book, roster: renamedRoster)) == nil)
    precondition((try? stale.consume(current: stale.draft, in: d.book, roster: tampered)) == nil)
    d.reset()
    d.address(names.members[0])
    d.address(names.members[1])
    d.input = "同步確認"
    d.submit()
    let authorized = d.batch!
    await d.dispatch(authorized)
    precondition(
      d.rows.count == 9 && d.previous.isEmpty && d.register.reports.values.allSatisfy { $0.protected == true })
    let answerA = d.rows.first { d.register.reports[$0.eventID]?.member.id == a }!
    precondition((try? d.statement(answerA.eventID)) == nil && d.proposed(answerA.eventID).isEmpty)
    ui.quote(d, answerA, decision: true)
    precondition(d.input.isEmpty && d.replyIDs.isEmpty)
    var q = d.book.query
    q["question"] = "驗證"
    q["destination"] = "export"
    let out = String(decoding: try sortedData(d.book.call("preview", ["query": q])), as: UTF8.self)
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
    precondition(
      slice.tokens <= 600 && slice.tokens > 250 && slice.folded.count >= 6 && !slice.appendix.contains("private"))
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
    print(
      "R1: scoped private lines, isolated lane bytes, token cap, note lifecycle, stale consent, export and wipe passed."
    )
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
    print("Group: 17 contract checks, no dispatch in this suite.")
    try native()
    try interaction()
    try await workflow()
    try await n3()
    try n4()
    try r1Routes()
    try await r1()
    try await reflect()
  }
}
