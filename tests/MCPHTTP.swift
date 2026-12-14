import CryptoKit
import Darwin
import Foundation

// Conformance fixture only. No App target, network discovery, real issuer, CLI forwarding or Vault selector.
@MainActor private final class ReadEndpoint {
  static let authority = "mcp.parley.example.invalid"
  static let issuer = "https://issuer.example.invalid"
  static let origin = "https://reader.example.invalid"
  static let scope = "parley:decisions:read"
  static let resource = "https://" + authority + "/mcp"
  static let now = 1_700_000_000
  let key: P256.Signing.PublicKey, desk: Desk
  weak var grant: MCPGrant?
  let binding = UUID().uuidString
  var calls = 0, clock = ReadEndpoint.now

  init(_ d: Desk, _ pinned: P256.Signing.PublicKey) {
    (desk, grant, key) = (d, d.mcpGrant, pinned)
  }

  // Bind one validated access token to one pre-authorized local grant. Never reuse a vendor ID token.
  private func scopeOf(_ header: String, at now: Int) -> String? {
    struct Claims: Decodable {
      let iss, aud, scope, sub, grant: String
      let iat, nbf, exp: Int
    }
    guard header.hasPrefix("Bearer "), header.utf8.count < 2048 else { return nil }
    let p = header.dropFirst(7).components(separatedBy: ".")
    guard p.count == 3, let h = PlanProof.decode(p[0]), let meta = MCP.unpack(h) as? [String: String],
      meta == ["typ": "at+jwt", "alg": "ES256"], let sig = PlanProof.decode(p[2]),
      let proof = try? P256.Signing.ECDSASignature(rawRepresentation: sig),
      key.isValidSignature(proof, for: Data((p[0] + "." + p[1]).utf8)),
      let bytes = PlanProof.decode(p[1]), MCP.unpack(bytes)?.str("client_id") == "fixture-reader",
      let c = try? JSONDecoder().decode(Claims.self, from: bytes),
      c.iss == Self.issuer, c.aud == Self.resource, c.sub == "fixture-user",
      c.grant == binding, c.iat > now - 600, c.iat <= now, c.nbf <= now, c.exp > now, c.exp <= c.iat + 600
    else { return nil }
    return c.scope
  }

  struct Reply {
    let status: Int, body: Object, challenge: String
    init(_ code: Int, _ result: Object = [:], challenge: String = "") {
      (status, body, self.challenge) = (code, result, challenge)
    }
    var wire: Data {
      let json = try! sortedData(body)
      var head = "HTTP/1.1 \(status) MCP\r\nCache-Control: no-store\r\nContent-Type: application/json\r\n"
      if status == 405 { head += "Allow: POST\r\n" }
      if !challenge.isEmpty { head += "WWW-Authenticate: Bearer \(challenge)\r\n" }
      return Data((head + "Content-Length: \(json.count)\r\nConnection: close\r\n\r\n").utf8) + json
    }
  }

  func post(_ bytes: Data) -> Reply {
    guard bytes.count <= MCP.maximum + 8192,
      let end = bytes.range(of: Data("\r\n\r\n".utf8)), end.upperBound <= 8192,
      let text = String(data: bytes[..<end.lowerBound], encoding: .ascii)
    else { return Reply(400) }
    let lines = text.components(separatedBy: "\r\n")
    let route = lines[0].components(separatedBy: " ")
    var h = [String: String]()
    for line in lines.dropFirst() {
      let pair = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
      guard pair.count == 2, pair[0].range(of: #"^[a-zA-Z0-9-]+\z"#, options: .regularExpression) != nil,
        pair[1].utf8.allSatisfy({ (32...126).contains($0) })
      else { return Reply(400) }
      let name = pair[0].lowercased()
      guard h[name] == nil else { return Reply(name == "origin" ? 403 : 400) }
      h[name] = String(pair[1]).trimmingCharacters(in: .whitespaces)
    }
    guard h["origin"] == Self.origin, h["host"] == Self.authority else { return Reply(403) }
    guard route.count == 3, route[1] == "/mcp", route[2] == "HTTP/1.1" else { return Reply(404) }
    guard route[0] == "POST" else { return Reply(405) }
    let body = Data(bytes[end.upperBound...])
    guard h["content-length"] == String(body.count), body.count <= MCP.maximum,
      h["transfer-encoding"] == nil, h["content-encoding"] == nil, h["cookie"] == nil,
      h["content-type"]?.lowercased() == "application/json"
    else { return Reply(400) }
    let accept = (h["accept"] ?? "").lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    guard accept.contains("application/json"), accept.contains("text/event-stream") else { return Reply(406) }
    let resource = "resource_metadata=\"https://\(Self.authority)/.well-known/oauth-protected-resource/mcp\""
    let denied = Reply(403, challenge: "error=\"insufficient_scope\", scope=\"\(Self.scope)\", \(resource)")
    let auth = h["authorization"] ?? ""
    guard let scope = scopeOf(auth, at: clock) else {
      return Reply(401, challenge: auth.isEmpty ? resource : "error=\"invalid_token\", \(resource)")
    }
    guard let grant, scope == Self.scope, desk.mcpGrant === grant, grant.recall, grant.until > .now,
      desk.book.room.roomKey == grant.room, desk.line == nil
    else { return denied }
    guard let q = MCP.unpack(body), let id = q["id"], let method = q["method"] as? String,
      q.str("jsonrpc") == "2.0", let canonical = try? sortedData(q),
      canonical.range(of: Data(auth.dropFirst(7).utf8)) == nil,
      (id as? String).map({ $0.utf8.count <= 128 }) == true
        || (id as? NSNumber).map({
          CFGetTypeID($0) != CFBooleanGetTypeID() && !CFNumberIsFloatType($0) && Int64($0.stringValue) != nil
        }) == true
    else { return Reply(400) }
    let p = q.obj("params")
    func fail(_ code: Int, _ message: String, _ data: Object = [:]) -> Reply {
      let error: Object = ["code": code, "message": message, "data": data]
      return Reply(code == -32601 ? 404 : 400, ["jsonrpc": "2.0", "id": id, "error": error])
    }
    var name = h["mcp-name"]
    if let n = name, n.hasPrefix("=?base64?"), n.hasSuffix("?=") {
      guard let b = Data(base64Encoded: String(n.dropFirst(9).dropLast(2))),
        let v = String(data: b, encoding: .utf8), b.base64EncodedString() == n.dropFirst(9).dropLast(2)
      else { return fail(-32020, "Header mismatch") }
      name = v
    }
    let parameter = ["tools/call", "prompts/get", "resources/read"].contains(method)
    guard let version = h["mcp-protocol-version"], version == p.obj("_meta").str(MCP.metadata), !version.isEmpty,
      method == h["mcp-method"], !h.keys.contains(where: { $0.hasPrefix("mcp-param-") }),
      parameter ? (name != nil && name == p[method == "resources/read" ? "uri" : "name"] as? String) : name == nil
    else { return fail(-32020, "Header mismatch") }
    guard version.range(of: #"^[0-9]{4}-[0-9]{2}-[0-9]{2}\z"#, options: .regularExpression) != nil else {
      return fail(-32602, "Invalid params")
    }
    guard version == MCP.modern else {
      return fail(-32022, "Unsupported protocol version", ["requested": version, "supported": [MCP.modern]])
    }
    guard ["server/discover", "tools/list", "tools/call", "ping"].contains(method) else {
      return fail(-32601, "Method not found")
    }
    guard method != "tools/call" || name == MCP.read else { return denied }
    var parser = MCP { [self] tool, args in
      if tool == "tools/list" { return ["recall": true, "propose": false] }
      guard tool == MCP.read else { return nil }
      guard args["topic"] == nil || args["topic"] == (desk.book.room.topic ?? "main"),
        args["cursor"] == nil || args["cursor"]?.range(of: #"^[a-f0-9]{64}\z"#, options: .regularExpression) != nil
      else { return nil }
      calls += 1
      return try? desk.mcp(binding, room: grant.room, tool: tool, args: args)
    }
    guard var answer = parser.reply(body) else { return Reply(400) }
    if method == "server/discover", var result = answer["result"] as? Object {
      result["supportedVersions"] = [MCP.modern]
      answer["result"] = result
    }
    return Reply(answer["error"] == nil ? 200 : 400, answer)
  }
}

extension Integration {
  // Byte-for-byte local exchange only; no TLS, DNS, real HTTP client or permanent listener.
  private static func loop(_ request: Data, _ receive: (Data) -> Data) throws {
    func tcp() throws -> Int32 {
      let fd = socket(AF_INET, SOCK_STREAM, 0)
      guard fd >= 0 else { throw Trouble(code: "socket") }
      var t = timeval(tv_sec: 2, tv_usec: 0)
      precondition(setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &t, socklen_t(MemoryLayout<timeval>.size)) == 0)
      return fd
    }
    let listener = try tcp()
    defer { close(listener) }
    let client = try tcp()
    defer { close(client) }
    var addr = sockaddr_in()
    var size = socklen_t(MemoryLayout.size(ofValue: addr))
    addr.sin_len = UInt8(size)
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_addr = in_addr(s_addr: INADDR_LOOPBACK.bigEndian)
    let ok = withUnsafeMutablePointer(to: &addr) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { pointer in
        bind(listener, pointer, size) == 0 && listen(listener, 1) == 0
          && getsockname(listener, pointer, &size) == 0 && connect(client, pointer, size) == 0
      }
    }
    guard ok else { throw Trouble(code: "loopback_unavailable") }
    let peer = accept(listener, nil, nil)
    guard peer >= 0 else { throw Trouble(code: "accept") }
    defer { close(peer) }
    func transfer(_ bytes: Data, _ sender: Int32, _ socket: Int32) -> Data {
      precondition(
        bytes.count < 8192 && bytes.withUnsafeBytes { send(sender, $0.baseAddress, bytes.count, 0) } == bytes.count)
      var copy = Data(count: bytes.count)
      precondition(
        copy.withUnsafeMutableBytes { recv(socket, $0.baseAddress, bytes.count, MSG_WAITALL) } == bytes.count)
      precondition(copy == bytes)
      return copy
    }
    let reply = receive(transfer(request, client, peer))
    precondition(transfer(reply, peer, client).starts(with: Data("HTTP/1.1 200 ".utf8)))
  }

  @MainActor static func mcpHTTP() throws {
    typealias R = ReadEndpoint
    let d = Desk(folder: URL.currentDirectory().appending(path: ".build/http-\(UUID())"))
    var book = d.book
    let source = try book.add("已同意", kind: "decision")
    _ = try book.add("尚未同意", kind: "dissent", refs: [source])
    _ = try book.add("private-only", kind: "dissent", refs: [source], local: true)
    try d.commit(book)
    try d.authorizeMCP(propose: false)
    defer { d.stopMCP() }
    let signer = P256.Signing.PrivateKey()
    let endpoint = R(d, signer.publicKey)
    func jwt(_ edits: Object = [:], variant: Bool = false) throws -> String {
      let head = ["typ": "at+jwt", "alg": "ES256"]
      let claims: Object = [
        "iss": R.issuer, "aud": R.resource, "sub": "fixture-user", "client_id": "fixture-reader",
        "scope": R.scope, "grant": endpoint.binding, "iat": R.now, "nbf": R.now, "exp": R.now + 60,
      ]
      let prefix =
        try PlanProof.url64(sortedData(head)) + "." + PlanProof.url64(sortedData(claims.merging(edits) { _, b in b }))
      let key = variant ? P256.Signing.PrivateKey() : signer
      return try "Bearer " + prefix + "." + PlanProof.url64(key.signature(for: Data(prefix.utf8)).rawRepresentation)
    }
    let credential = try jwt()
    func packet(
      _ method: String = "tools/call", tool: String = MCP.read, args: Object = [:], version: String = MCP.modern,
      auth: String? = nil, headers: [String: String] = [:], extra: String = "", route: String = "POST /mcp"
    ) -> Data {
      let meta: Object = [MCP.metadata: version, MCP.prefix + "clientCapabilities": Object()]
      var p: Object = ["_meta": meta]
      var h = [
        "host": R.authority, "origin": R.origin, "authorization": auth ?? credential,
        "Mcp-Method": method, "MCP-Protocol-Version": version, "Accept": "application/json, text/event-stream",
        "Content-Type": "application/json",
      ]
      if method == "tools/call" {
        h["Mcp-Name"] = tool
        p["name"] = tool
        p["arguments"] = args
      }
      let body = try! sortedData(["jsonrpc": "2.0", "id": 3, "method": method, "params": p])
      h["content-length"] = String(body.count)
      let fields = h.merging(headers) { _, b in b }.filter { !$0.value.isEmpty }.map { "\($0): \($1)\r\n" }.joined()
      return Data("\(route) HTTP/1.1\r\n\(fields)\(extra)\r\n".utf8) + body
    }
    func expect(_ data: Data, _ status: Int, _ code: Int? = nil) -> Object {
      let r = endpoint.post(data)
      precondition(r.status == status && (code == nil || r.body.obj("error")["code"] as? Int == code))
      let wire = String(decoding: r.wire, as: UTF8.self)
      precondition(!wire.contains(credential.dropFirst(7)) && !wire.contains("private-only"))
      if status >= 400 { precondition(!wire.contains("已同意")) }
      if status == 401 {
        precondition(wire.contains("WWW-Authenticate: Bearer") && wire.contains("resource_metadata="))
      }
      precondition(wire.contains("Cache-Control: no-store"))
      return r.body.obj("result")
    }
    precondition(expect(packet("server/discover"), 200)["supportedVersions"] as? [String] == [MCP.modern])
    precondition(expect(packet("tools/list"), 200).list("tools").map { $0.str("name") } == [MCP.read])
    let items = expect(packet(), 200).obj("structuredContent").list("items")
    precondition(items.map { $0.str("excerpt") } == ["已同意", "尚未同意"])
    let name = "=?base64?" + Data(MCP.read.utf8).base64EncodedString() + "?="
    _ = expect(packet(headers: ["Mcp-Name": name]), 200)
    if CommandLine.arguments.contains("--mcp-http-loopback") {
      try loop(packet()) { endpoint.post($0).wire }
      print("MCP HTTP: one 127.0.0.1 POST → JSON, ephemeral synthetic fixture only.")
    }
    let prior = endpoint.calls
    for edit: Object in [
      ["iss": "different"], ["sub": "other"], ["aud": "different"], ["aud": [R.resource]], ["exp": R.now],
      ["nbf": R.now + 1], ["iat": R.now + 1], ["client_id": "other"], ["grant": "stale"],
    ] {
      _ = try expect(packet(auth: jwt(edit)), 401)
    }
    _ = try expect(packet(auth: jwt(variant: true)), 401)
    for bad in ["", "Bearer unknown", "Basic local"] { _ = expect(packet(auth: bad), 401) }
    for scope in ["", "other", R.scope + " extra"] { _ = try expect(packet(auth: jwt(["scope": scope])), 403) }
    for tool in [MCP.write, "recall_persona_pocket", "approve", "cli"] { _ = expect(packet(tool: tool), 403) }
    for h in [["host": "attacker.invalid"], ["origin": ""], ["origin": R.origin + ".invalid"]] {
      _ = expect(packet(headers: h), 403)
    }
    for h in [
      ["Mcp-Name": ""], ["Mcp-Name": MCP.write], ["Mcp-Name": "=?base64?!?="], ["Mcp-Method": "ping"],
      ["MCP-Protocol-Version": ""], ["MCP-Protocol-Version": MCP.legacy], ["Mcp-Param-Room": "x"],
    ] {
      _ = expect(packet(headers: h), 400, -32020)
    }
    _ = expect(packet(version: "malformed"), 400, -32602)
    _ = expect(packet(version: MCP.legacy), 400, -32022)
    _ = expect(packet("unknown"), 404, -32601)
    _ = expect(packet(route: "GET /mcp"), 405)
    _ = expect(packet(route: "POST /mcp?access_token=bad"), 404)
    _ = expect(packet(headers: ["Accept": "application/json"]), 406)
    _ = expect(packet(extra: "Authorization: Bearer wrong\r\n"), 400)
    _ = expect(packet(extra: "Transfer-Encoding: chunked\r\n"), 400)
    _ = expect(packet(args: ["room": "other"]), 400)
    _ = expect(packet(args: ["topic": "other"]), 400)
    endpoint.clock += 60
    _ = expect(packet(), 401)
    endpoint.clock = R.now
    _ = expect(packet(args: ["cursor": credential]), 400)
    precondition(endpoint.calls == prior && d.offers.isEmpty)
    d.remove(source)
    precondition(expect(packet(), 200).obj("structuredContent").list("items").isEmpty)
    d.stopMCP()
    _ = expect(packet(), 403)
    try d.authorizeMCP(propose: false)
    _ = expect(packet(), 403)
    print(
      "MCP HTTP: read-only contract, signed synthetic tokens, origin, binding, scope, receipts, withdrawal and revocation OK."
    )
  }
}
