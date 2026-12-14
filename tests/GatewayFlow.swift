import Foundation

@main struct GatewayFlow {
  static func main() throws {
    let token = String(repeating: "x", count: 48)
    let account = Access(base: "https://gateway.invalid", token: token, until: .now.addingTimeInterval(900))
    var book = Notebook()
    _ = try book.add("改到週二", kind: "decision")
    var q = book.query
    q["endpoint"] = account.binding
    for (provider, topic) in [("openai", "怎麼調整？"), ("anthropic", "怎麼調整？"), ("openai", "API_KEY = FAKE")] {
      (q["destination"], q["question"]) = (provider, topic)
      let preview = try book.call("preview", ["query": q]).obj("preview")
      let proof = try book.call("approve", ["query": q, "preview": preview, "confirmed": true]).obj("approved")
      if topic.hasPrefix("API_") {
        precondition((try? account.request(proof, to: provider)) == nil)
        continue
      }
      let req = try account.request(proof, to: provider, key: "A")
      precondition(req.url?.absoluteString == account.base + "/v2/chat/" + provider)
      precondition(
        req.value(forHTTPHeaderField: "X-Parley-Mode") == "mock"
          && req.value(forHTTPHeaderField: "Idempotency-Key") == "A")
      precondition(req.value(forHTTPHeaderField: "X-Parley-Approved") == preview.str("digest"))
      let body = String(decoding: req.httpBody!, as: UTF8.self)
      precondition(!body.contains(token) && !body.contains(account.base))
      precondition((try? account.request(proof, to: provider, key: "A\n")) == nil)
      var next = account
      (next.live, next.scope) = (true, provider)
      let other = provider == "openai" ? "anthropic" : "openai"
      precondition(next.url(for: other) == nil && (try? account.request(proof, to: other)) == nil)
      var changed = q
      changed["endpoint"] = next.binding
      precondition((try? book.call("approve", ["query": changed, "preview": preview, "confirmed": true])) == nil)
      let response: Object = ["route": provider, "mock": true, "reservedMicros": 500000, "answer": "測試"]
      let reply = try account.decode(response, status: 200, destination: provider)
      precondition(reply.1 && reply.0.hasPrefix("［模擬］"))
      precondition((try? next.decode(response, status: 200, destination: provider)) == nil)
      for (name, bad) in [("mock", 1), ("reservedMicros", 500001), ("reservedMicros", 0)] {
        var invalid = response
        invalid[name] = bad
        precondition((try? account.decode(invalid, status: 200, destination: provider)) == nil)
      }
    }
    for invalid in [
      "http://example.test", "http://localhost:7921", "http://127.0.0.1:7921@evil.test", "http://127.0.0.1:7922",
      "https://example.test/path", "https://x.test?q", "https://user@x.test", "https://x.test:99999",
      "https://x.test#frag",
    ] {
      precondition(Access.root(invalid) == nil)
    }
    precondition(Access.root(Access.local) != nil && web(Access.local) == nil)
    var old = account
    old.generation = nil
    precondition(!old.valid)
    for invalid in ["sk-" + token, token + " ", token + "\n", "short"] {
      old = account
      old.token = invalid
      precondition(!old.valid)
    }
    print("GatewayFlow: Rust approvals, blocked singleton secret, scope/mode, URLs, replies; no Keychain or network.")
  }
}
