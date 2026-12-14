import Foundation
import Network

@main struct Integration {
  @MainActor static func main() async throws {
    if !CommandLine.arguments.contains("--bridge-only") {
      try await memoryIPC()
      try mcpHTTP()
    }
    if CommandLine.arguments.contains("--mcp-only") { return }
    try await privateBridge()
    if CommandLine.arguments.contains("--bridge-only") { return }
    let x = try MacTools(URL(fileURLWithPath: CommandLine.arguments[1]))
    let (d, fm) = (x.d, x.fm)
    let (saved, a) = (d.profiles.home[.claudeB]!, d.profiles.home[.claudeA]!)
    precondition((try? d.profiles.binding(.claudeA)) == nil)
    for dir in [a, a + "/Inside", x.root.path] {
      if dir.hasSuffix("/Inside") { try fm.createDirectory(atPath: dir, withIntermediateDirectories: true) }
      d.profiles.edit(.claudeB, folder: true, path: dir)
      precondition((try? d.confirmProfiles()) == nil && d.profiles.health(.claudeA).contains("拒絕"))
    }
    d.profiles.edit(.claudeB, folder: true, path: saved)
    try d.confirmProfiles()
    let reopened = Desk(folder: d.localFolder)
    reopened.profiles.helper = x.helper
    precondition(
      !reopened.profiles.verified && reopened.profiles.home[.claudeB] == saved
        && (try? reopened.profiles.binding(.claudeB)) == nil)
    try reopened.confirmProfiles()
    for (index, engine) in [Engine.claudeA, .claudeB].enumerated() {
      let location = x.root.appending(path: "solo-\(index)")
      let solo = Desk(folder: location)
      solo.profiles.helper = x.helper
      solo.profiles.edit(engine, folder: false, path: x.bin.appending(path: "fake-claude").path)
      solo.profiles.edit(engine, folder: true, path: index == 0 ? a : saved)
      try solo.confirmProfiles()
      let copy = Desk(folder: location)
      copy.profiles.helper = x.helper
      precondition(
        copy.profiles.binary[.claudeA] == x.bin.appending(path: "fake-claude").path
          && copy.profiles.binary[.claudeB] == copy.profiles.binary[.claudeA])
      try copy.confirmProfiles()
      copy.profiles.edit(index == 0 ? .claudeB : .claudeA, folder: true, path: index == 0 ? saved : a)
      try copy.confirmProfiles()
      precondition(copy.profiles.pins.count == 2)
    }
    let code = try x.patch()
    d.profiles.fixture = false
    precondition(ProfileEditor(d: d).agyLock.hasPrefix("AGY 派送仍鎖定"))
    let drill = ToolForm()
    drill.checkLock { preconditionFailure("default off") }
    drill.rehearsal = true
    drill.checkLock { ProfileEditor(d: d).agyLock }
    precondition(!drill.rehearsal && drill.feedback.hasPrefix("AGY 派送仍鎖定"))
    drill.checkLock { preconditionFailure("one shot") }
    precondition((try? x.ready(code, all: true)) == nil && d.message?.contains("取消點名 AGY") == true && d.batch == nil)
    d.profiles.fixture = true
    precondition(ProfileEditor(d: d).agyLock.contains("停止測試"))
    precondition(
      code.summary?.files.map(\.alias) == ["F1.swift"] && code.summary?.files[0].added == 1
        && code.summary?.files[0].removed == 1)
    precondition(
      !code.text.contains("DO_NOT_SEND") && !code.text.contains("scoring.swift") && !code.text.contains(x.root.path))
    let cancelled = try x.ready(code)
    d.batch = nil
    await d.dispatch(cancelled)
    let changed = try x.ready(code)
    try x.write("scoring.swift", x.after + "// changed\n")
    await d.dispatch(changed)
    precondition(d.codeReview == nil && d.message != nil)
    try x.write("scoring.swift", x.after)
    let moved = try x.ready(code)
    try fm.moveItem(atPath: saved, toPath: saved + "-old")
    precondition((try? reopened.profiles.binding(.claudeB)) == nil && d.profiles.health(.claudeB).contains("凍結"))
    try fm.createDirectory(atPath: saved, withIntermediateDirectories: true)
    precondition((try? reopened.confirmProfiles()) == nil)
    await d.dispatch(moved)
    try fm.moveItem(atPath: saved, toPath: saved + "-replacement")
    try fm.createSymbolicLink(atPath: saved, withDestinationPath: a)
    precondition((try? d.profiles.binding(.claudeB)) == nil)
    try fm.moveItem(atPath: saved, toPath: saved + "-alias")
    try fm.moveItem(atPath: saved + "-old", toPath: saved)
    let removed = try x.ready(code)
    d.codeReview = nil
    await d.dispatch(removed)
    let offRoom = try x.ready(code)
    x.ui.visit(d, .first)
    await d.dispatch(offRoom)
    precondition(d.codeReview == nil)
    x.ui.visit(d, x.room)
    precondition(d.register.reports.isEmpty && !fm.fileExists(atPath: d.profiles.folder.path))
    let two = try x.ready(code)
    let wires = try two.lanes.map { String(decoding: try sortedData($0.payload), as: UTF8.self) }
    precondition(
      wires.count == 2 && wires[0] != wires[1]
        && wires.allSatisfy {
          !$0.contains(x.root.path) && !$0.contains("DO_NOT_SEND") && $0.contains(code.summary!.baseline)
        })
    await d.dispatch(two)
    precondition(
      d.message == nil && d.register.reports.count == 2
        && d.register.reports.values.allSatisfy { $0.reviewHash == code.hash && $0.protected == true && $0.mock })
    precondition(d.previous.isEmpty && d.codeReview == nil)
    await d.dispatch(two)
    precondition(d.register.reports.count == 2)
    d.profiles.folder = x.root.appending(path: "blocked")
    let denied = try x.ready(code, all: true)
    let g = denied.lanes.first { $0.member.engine == .agy }!
    let approved = try denied.consume(current: denied.draft, in: d.book, roster: d.register)
    precondition(approved.count == 3 && (try? d.profiles.call(g)) == nil)
    precondition(!fm.fileExists(atPath: d.profiles.folder.appending(path: "G").path))
    d.profiles.helper = x.bin.appending(path: "fixture-group")
    d.profiles.folder = x.root.appending(path: "all-jobs")
    let three = try x.ready(code, all: true)
    await d.dispatch(three)
    precondition(
      d.message == nil && d.register.reports.count == 5 && d.rows.allSatisfy { !$0.text.contains("turns * 25") })
    let local = try String(contentsOf: d.localFolder.appending(path: "parley.json"), encoding: .utf8)
    precondition(!local.contains(x.root.path) && !local.contains("scoring.swift") && !local.contains("DO_NOT_SEND"))
    let remote = try x.gateway()
    precondition(
      remote.lanes.count == 2
        && remote.lanes.allSatisfy {
          $0.target.hasPrefix("模擬") && $0.target.contains("https://gateway.invalid/v2/chat/")
        })
    var review = remote.draft
    review.review = CodeReview(room: review.ticket.room, root: code.root, rootID: code.rootID, bytes: code.bytes)
    precondition((try? Batch(review, in: d.book, roster: d.register)) == nil)
    let original = remote.draft
    var mode = original.access!
    mode.live = true
    let changedAccount = GroupDraft(
      team: original.team, to: original.to, text: original.text, refs: original.refs, ticket: original.ticket,
      access: mode, bindings: original.bindings)
    precondition((try? remote.consume(current: changedAccount, in: d.book, roster: d.register)) == nil)
    try x.run(["config", "filter.test.clean", "not-a-real-filter"])
    precondition((try? x.patch()) == nil)
    try d.clearProfiles()
    precondition(!fm.fileExists(atPath: d.localPins.path))
    print("R2 PASS: bundled helper, fake Claude A/B, AGY blocked; fixture A/B/G, Git, pins, approvals, isolation.")
  }
}

extension Integration {
  @MainActor static func privateBridge() async throws {
    let host = "mac.example.ts.net"
    let vault = DeviceVault.fixture()
    let store = DeviceVault.fixture()
    var server = BridgeHost(vault: store)
    defer { server.stop() }
    let realSocket = CommandLine.arguments.contains("--loopback-smoke")
    func activate() async throws {
      if realSocket {
        try server.loopbackFixture(host)
        for _ in 0..<100 where !server.ready { try await Task.sleep(for: .milliseconds(20)) }
        guard server.ready else { throw Trouble(code: "fixture_listen_failed") }
      } else {
        try server.syntheticFixture(host)
      }
    }
    try await activate()
    precondition(SettingsIndex(host: server, clear: {}, sending: false).sharing)
    for bad in [
      "localhost", "::1", "100.64.0.1", "https://mac.example.ts.net", "m.x.ts.net/", "x.ts.net",
      "mac.example.ts.net.evil", "a@b.c.ts.net", "m.n.ts.net:443",
    ] { precondition(!PairWire.valid(bad)) }
    func packet(_ e: BridgeEnvelope, _ append: String = "") -> Data {
      Data(
        ("POST " + e.path + " HTTP/1.1\r\nHost: " + e.pass.host + "\r\nContent-Length: " + String(e.body.count)
          + "\r\nContent-Type: " + PairWire.mime + "\r\nX-Parley-Device: " + e.pass.id + "\r\nIdempotency-Key: " + e.id
          + "\r\n" + append + "Tailscale-User-Login: synthetic\r\n\r\n").utf8) + e.body
    }
    func post(_ e: BridgeEnvelope) throws -> LocalPost {
      guard let p = try LocalPost.parse(packet(e), host: host) else { throw PairWire.denied }
      return p
    }
    func unpack(_ e: BridgeEnvelope, _ body: Data) async throws -> Object {
      try await e.receive(
        AsyncStream(UInt8.self) { c in
          for b in body { c.yield(b) }
          c.finish()
        }
      ) { _ in }
    }
    func invoke(_ e: BridgeEnvelope, revoke: Bool = false) async throws -> Object {
      if let port = server.fixturePort {
        let c = NWConnection(host: .ipv4(.loopback), port: port, using: .tcp)
        defer { c.cancel() }
        c.start(queue: .main)
        c.send(content: packet(e), completion: .contentProcessed { _ in })
        var response = Data()
        while response.count < 16384 {
          let next: Data? = await withCheckedContinuation { done in
            c.receive(minimumIncompleteLength: 1, maximumLength: 16384) { d, _, _, _ in done.resume(returning: d) }
          }
          guard let next, !next.isEmpty else { break }
          response += next
          if revoke && server.peers[e.pass.id] != nil { try server.revoke(e.pass.id) }
        }
        guard let i = response.range(of: Data("\r\n\r\n".utf8))?.upperBound else { throw PairWire.denied }
        return try await unpack(e, Data(response[i...]))
      }
      let frames = try server.respond(post(e))
      if revoke {
        try server.revoke(e.pass.id)
        return try await unpack(e, frames[0] + Data([10]))
      }
      return try await unpack(e, frames.reduce(Data()) { $0 + $1 + Data([10]) })
    }
    server.invite()
    let offer = try BridgeClient.invitation(host, server.offer!.key.base64EncodedString())
    let r = try offer.request()
    precondition(
      r.url?.absoluteString == "https://mac.example.ts.net/parley/v1/pair"
        && r.value(forHTTPHeaderField: "Authorization") == nil)
    for extra in [
      "Origin: https://test.invalid", "Transfer-Encoding: chunked", "Content-Length: 4", "host: spoof", " Cookie: a",
      "Tailscale-Funnel-Request: true",
    ] {
      precondition((try? LocalPost.parse(packet(offer, extra + "\r\n"), host: host)) == nil)
    }
    precondition((try? LocalPost.parse(packet(offer), host: "other.example.ts.net")) == nil)
    let fake = try BridgeClient.invitation(host, PairWire.secret().base64EncodedString())
    precondition((try? server.respond(post(fake))) == nil)
    let pass = try BridgeClient.save(try await invoke(offer), offer, vault: vault)
    precondition((try? BridgeClient.current(vault)) == pass && server.offer == nil)
    precondition(
      (try? server.respond(post(offer))) == nil && (try? pass.target(.agy)) == nil
        && (try? pass.target(.claudeA)) == nil)
    let expired = MacPass(host: pass.host, id: pass.id, key: pass.key, until: 0)
    precondition(!expired.active && (try? expired.target(.bridgeB)) == nil)
    server.invite()
    let second = try BridgeClient.invitation(host, server.offer!.key.base64EncodedString())
    let swapped = try BridgeClient.save(try await invoke(second), second, vault: .fixture())
    precondition(swapped.key != pass.key && server.peers.count == 2)
    let members = [
      Member(name: "甲", duty: "不送出角色", engine: .bridgeA), Member(name: "乙", duty: "不送出角色", engine: .bridgeB),
    ]
    var book = Notebook()
    _ = try book.add("不送出決定", kind: "decision")
    let d = try GroupDraft(
      team: Team(members: members), to: members.map(\.id), text: "請檢查", refs: [],
      ticket: .init(room: book.room.roomKey, wipe: UUID(), draft: UUID()), access: nil,
      bindings: [.bridgeA: pass.target(.bridgeA), .bridgeB: pass.target(.bridgeB)], omitNotes: true)
    func prepare() throws -> [BridgeEnvelope] {
      let batch = try Batch(d, in: book)
      let lanes = try batch.consume(current: d, in: book)
      precondition((try? batch.consume(current: d, in: book)) == nil)
      return try lanes.map { lane in
        precondition(lane.payload.str("question") == d.text && lane.quotes.isEmpty && lane.pocket.notes.isEmpty)
        return try BridgeClient.prepared(lane, pass)
      }
    }
    let allowed = try prepare()
    let original = allowed[0]
    precondition((try? swapped.open(original.body, path: original.path, request: original.id)) == nil)
    try server.revoke(swapped.id)
    let plain = try pass.open(original.body, path: original.path, request: original.id)
    let signed = try PairWire.exact(plain, ["engine", "binding", "proof"])
    precondition(!String(decoding: plain, as: UTF8.self).contains("不送出"))
    for forged: Object in [
      ["engine": "agy"], ["engine": "bridgeB"], ["exec": "ignored"], ["binding": String(repeating: "a", count: 64)],
      ["proof": [:]],
    ] {
      let changed = try BridgeEnvelope(
        pass, path: original.path, id: original.id, object: signed.merging(forged) { _, v in v })
      precondition((try? server.respond(post(changed))) == nil)
    }
    precondition((try? pass.open(original.body, path: original.path, request: original.id, part: 0)) == nil)
    var withNotes = d
    withNotes.omitNotes = false
    precondition((try? Batch(withNotes, in: book)) == nil)
    let duplicate = try BridgeEnvelope(pass, path: original.path, id: original.id, object: signed)
    precondition(duplicate.body != original.body)
    for forbidden in ["API_KEY = FAKE", ".env", "https://private.example/"] {
      let query: Object = book.room.scope.merging([
        "question": forbidden, "destination": "local", "mode": "work",
        "classes": [], "refs": [],
        "endpoint": BridgeClient.endpoint(.bridgeA, try pass.target(.bridgeA), original.id, signed.str("binding")),
      ]) { _, v in v }
      let badProof = try book.call("preview", ["query": query]).obj("preview")
      let next = try BridgeEnvelope(
        pass, path: original.path, id: original.id, object: signed.merging(["proof": badProof]) { _, v in v })
      precondition((try? server.respond(post(next))) == nil)
    }
    for (i, e) in allowed.enumerated() {
      let response = try await invoke(e)
      precondition(response.str("route") == members[i].engine.rawValue && response.str("answer").contains("沒有呼叫模型"))
      precondition((try? server.respond(post(e))) == nil)
    }
    server.stop()
    server = BridgeHost(vault: store)
    precondition(!server.ready && server.peers.isEmpty && (try? server.syntheticFixture("other.example.ts.net")) == nil)
    try await activate()
    precondition(
      server.peers[pass.id] == pass && server.peers[swapped.id] == nil && (try? server.respond(post(original))) == nil)
    precondition(pass.until > Int(Date().timeIntervalSince1970) + 89 * 86400)
    let more = try prepare()
    let frames = try server.respond(post(more[0]))
    let wrongOrder = try? await unpack(more[0], frames[1] + Data([10]) + frames[0] + Data([10]))
    precondition(wrongOrder == nil)
    let interrupted = try? await invoke(more[1], revoke: true)
    precondition(interrupted == nil && server.peers.isEmpty && (try? server.respond(post(try prepare()[0]))) == nil)
    server.stop()
    let reopened = BridgeHost(vault: store)
    try reopened.syntheticFixture(host)
    precondition(reopened.peers.isEmpty && (try? reopened.respond(post(try prepare()[0]))) == nil)
    let rollback = try sortedData([
      "peers": Object(), "used": Object(), "floor": Int(Date().timeIntervalSince1970) + 600,
    ])
    for invalid in [Data("{}".utf8), rollback] {
      try store.write("bridge.server", invalid)
      precondition((try? BridgeHost(vault: store).syntheticFixture(host)) == nil)
    }
    try reopened.forgetAll()
    print(
      "S2 PASS: \(realSocket ? "loopback" : "in-memory") · paired mocks A/B, Rust approval, isolated text, refused routing/tamper/origin/replay, restarted with device pairing, revoked mid-stream; no provider."
    )
  }
}
