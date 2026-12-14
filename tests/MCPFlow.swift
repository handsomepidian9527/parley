import Foundation

extension Integration {
  // Only this fixture uses a fixed shell redirection to inject a random, synthetic grant over a pipe.
  nonisolated static func rpc(_ code: String, _ frames: [String]) async throws -> [Object] {
    try await Task.detached {
      let p = Process()
      let input = Pipe()
      let output = Pipe()
      let errors = Pipe()
      p.executableURL = URL(fileURLWithPath: "/bin/sh")
      p.arguments = ["-c", "exec target/debug/parley-mcp --grant-fd3 3<&0"]
      p.environment = [:]
      (p.standardInput, p.standardOutput, p.standardError) = (input, output, errors)
      try p.run()
      let stream = Data((frames.joined(separator: "\n") + "\n").utf8)
      try input.fileHandleForWriting.write(contentsOf: Data(base64Encoded: code)! + stream)
      try input.fileHandleForWriting.close()
      let result = output.fileHandleForReading.readDataToEndOfFile()
      let diagnostics = errors.fileHandleForReading.readDataToEndOfFile()
      p.waitUntilExit()
      precondition(p.terminationStatus == 0 && diagnostics.isEmpty)
      precondition(!String(decoding: result, as: UTF8.self).contains(code))
      return try result.split(separator: 10).map { try JSONSerialization.jsonObject(with: Data($0)) as! Object }
    }.value
  }

  @MainActor static func memoryIPC() async throws {
    let d = Desk(folder: URL.currentDirectory().appending(path: ".build/mcp-\(UUID())"))
    let version = "io.modelcontextprotocol/protocolVersion"
    let meta: Object = [version: "2026-07-28", "io.modelcontextprotocol/clientCapabilities": Object()]
    func frame(_ id: Int, _ method: String, _ params: Object = [:], legacy: Bool = false) -> String {
      let fields = legacy ? params : params.merging(["_meta": meta]) { v, _ in v }
      let r: Object = ["id": id, "jsonrpc": "2.0", "method": method, "params": fields]
      return String(decoding: try! sortedData(r), as: UTF8.self)
    }
    func call(_ id: Int, _ args: Object = [:], _ tool: String = "recall_decisions") -> String {
      frame(id, "tools/call", ["name": tool, "arguments": args])
    }
    let listing = frame(1, "tools/list")
    let recall = call(2)
    var n = d.book
    _ = try n.add("別間議室", kind: "decision")
    try d.commit(n)
    let same = Room(project: "other", title: n.room.title, id: n.room.id, name: n.room.name)
    precondition(d.select(same))
    n = d.book
    let first = try n.add("週五", kind: "decision")
    _ = try n.add("再測一次", kind: "dissent", refs: [first])
    _ = try n.add("週一", kind: "decision", old: [first])
    _ = try n.add("專屬私密", kind: "dissent", refs: [first], local: true)
    try d.commit(n)
    try d.authorizeMCP(propose: true)
    let gate = SettingsIndex(clear: {}, sending: false, desk: d)
    precondition(gate.sharing)
    let capability = d.mcpGrant!.code
    let firstPass = try await rpc(capability, [frame(0, "server/discover"), listing, recall])
    precondition(firstPass.count == 3 && firstPass[0].obj("result").str("resultType") == "complete")
    precondition(
      firstPass[1].obj("result").list("tools").map { $0.str("name") } == ["recall_decisions", "propose_memory"])
    let items = firstPass[2].obj("result").obj("structuredContent").list("items")
    precondition(Set(items.map { $0.str("status") }) == ["superseded", "unresolved_dissent", "current"])
    precondition(items.count == 3 && Set(items.map { $0.str("excerpt") }) == ["週五", "週一", "再測一次"])
    let original = items.first { $0.str("event_id") == first }!
    var a = ["text": "外部提案", "event_id": first, "revision": original.str("revision"), "idempotency_key": "memo"]
    func proposal(_ i: Int) -> String { call(i, a, "propose_memory") }
    let request = proposal(3)
    let retry = proposal(4)
    a["event_id"] = UUID().uuidString
    let fake = proposal(5)
    a["event_id"] = first
    a["text"] = "不同內容"
    let check = try await rpc(
      capability,
      [request, retry, fake, proposal(6), call(7, ["room": "other"]), call(8, [:], "recall_persona_pocket")])
    let ids = check.prefix(2).map { $0.obj("result").obj("structuredContent").str("proposal_id") }
    precondition(check.count == 6 && d.offers.count == 1 && ids == [d.offers[0].id, d.offers[0].id])
    precondition(check.suffix(4).allSatisfy { $0["error"] != nil } && d.rows.count == 4)
    try d.review(d.offers[0], accept: false)
    _ = try await rpc(capability, [request])
    precondition(d.offers.isEmpty)
    let initFrame = frame(
      1, "initialize",
      ["protocolVersion": "2025-11-25", "clientInfo": ["name": "local", "version": "1"], "capabilities": Object()],
      legacy: true)
    let ack = #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#
    let l = try await rpc(
      capability, [initFrame, frame(2, "tools/list", legacy: true), ack, frame(3, "tools/list", legacy: true)])
    precondition(l.count == 3 && l[0].obj("result").str("protocolVersion") == "2025-11-25")
    precondition(l[1]["error"] != nil && l[2].obj("result").list("tools").count == 2)
    let malformed = try await rpc(
      capability,
      [
        String(repeating: "!", count: 32769),
        listing.replacingOccurrences(of: "2026-07-28", with: "2099-01-01"),
        #"{"jsonrpc":"2.0","method":"tools/list","method":"tools/call","id":3}"#,
        frame(4, "tools/list", ["_meta": [version: "2026-07-28"]]), call(5, [:], "approve"), recall,
      ])
    precondition(
      malformed.count == 6 && malformed.prefix(5).allSatisfy { $0["error"] != nil } && malformed.last?["result"] != nil)
    d.remove(first)
    let removed = try await rpc(capability, [request, recall])
    precondition(removed[0]["error"] != nil && !String(describing: removed).contains("週五"))
    precondition(d.select(.first) && d.mcpGrant == nil)
    precondition(!gate.sharing)
    let revoked = try await rpc(capability, [listing, recall])
    precondition(revoked.allSatisfy { $0["error"] != nil })
    try d.authorizeMCP(propose: false)
    let readOnly = try await rpc(d.mcpGrant!.code, [listing, request])
    precondition(readOnly[0].obj("result").list("tools").count == 1 && readOnly[1]["error"] != nil)
    d.stopMCP()
    let expires = try MCPGrant(room: "test", recall: true, propose: false, seconds: 0.05) { _, _, _, _ in [:] }
    try await Task.sleep(for: .milliseconds(100))
    let stale = try await rpc(expires.code, [recall])
    precondition(stale.count == 1 && stale[0]["error"] != nil)
    print(
      "Local MCP · stdio ↔ granted Mac IPC ↔ Desk: room isolation, receipts, proposals, two revisions, denial, expiry and redaction OK"
    )
  }
}
