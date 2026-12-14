import Foundation

@main struct PhoneFlow {
  static func main() throws {
    var book = Notebook()
    let first = try book.add("先走東岸", kind: "decision")
    let against = try book.add("不走，沿岸封路", kind: "dissent", author: "B", source: "model", refs: [first])
    _ = try book.add("改走西岸", kind: "decision", old: [first])
    _ = try book.add("https://example.test/private", kind: "bookmark", source: "link")
    let rows = try book.apply("view")
    precondition(Set(rows.map { $0.str("status") }) == Set(["current", "history", "dissent", "bookmark"]))
    var q = book.query
    q["question"] = "為什麼改？"
    q["destination"] = "openai"
    let p = try book.call("preview", ["query": q]).obj("preview")
    let quotes = p.obj("payload").list("quotes")
    precondition(quotes.count == 3 && quotes.contains { $0.str("id") == against && $0.str("author") == "B" })
    let proof = try book.call("approve", ["confirmed": true, "query": q, "preview": p])
    precondition(proof.obj("approved").str("digest").count == 64)
    q["destination"] = "anthropic"
    precondition((try? book.call("approve", ["confirmed": true, "query": q, "preview": p])) == nil)
    q["destination"] = "export"
    let out = try book.call("preview", ["query": q]).obj("preview")
    let md = try book.call("approve", ["confirmed": true, "query": q, "preview": out]).obj("approved").obj("payload")
      .str("packet")
    var copy = Notebook()
    let foreign = try copy.apply("import", ["packet": md])
    precondition(foreign.count == 3 && foreign.allSatisfy { $0.str("status") == "foreign" })
    _ = try copy.apply("delete", ["id": against])
    let after = try copy.apply("import", ["packet": md])
    precondition(after.count == 2)
    _ = try copy.apply("clear", ["confirmed": true])
    let replay = try copy.apply("import", ["packet": md])
    precondition(replay.isEmpty)
    precondition(
      web("https://example.test") != nil
        && ["javascript:x", "data:x", "http://test", "https://a@b"].allSatisfy { web($0) == nil })
    let phrases = ["B:反對", "A: yes", "Q1:why?", "TODO: 改週一", " mailto:a@b", "1bad://a", "錯://a"]
    let links = [
      "https://example.test/a", "http://a.test", "javascript:x", "data:text/plain,a", "mailto:a@b.c", "TeL:123",
      "a+b.1-x://z",
    ]
    precondition(!phrases.contains(where: isLink) && links.allSatisfy(isLink))
    var mixed = book
    let hidden = try mixed.add("私人", kind: "decision", local: true)
    let both = try mixed.apply("view")
    let share = rows.first { $0.str("status") == "current" }!
    precondition(
      share.decisions(in: both) == [share.eventID]
        && both.first { $0.eventID == hidden }?.decisions(in: both) == [hidden])
    let privateCases = [
      "example.org/private", "//example.org/private", "請看 example.org/private", " 想法：https://example.org",
      "www.example.org",
    ]
    precondition(privateCases.allSatisfy(privateLink))
    precondition(!["B:反對", "A: yes", "Q1:why?", "TODO: 改週一", "版本 1.2", "hotel:好"].contains(where: privateLink))
    let technical = [
      "Desk.swift", "main.rs", "Node.js", "app.json", "Cargo.toml", "README.md", "// comment", "//comment",
      "檢查 Node.js 與 Desk.swift；不是網址", "main.rs:25", "B:反對", "docs.app.json",
    ]
    let urls = [
      "youtu.be/abc", "example.it/private", "example.nl", "example.es?a=1", "README.md；example.techies#test",
      "README.md 與 example.org/private", "// 註解 (https://host)", "//host/path", "請看 https://example.org/Desk.swift",
      "MAILTO:a@b", "data:image/png;base64,xx", "javascript:x", "tel:8",
      "www.example.test", "https://README.md", "來看example.tw", "//example.org/path", "example.com.tw:8080/api",
      "例：192.168.1.12/data", "see custom://host", "example.dev", "test.co.uk", "foo.ai/", "這筆data:application/pdf",
    ]
    precondition(!technical.contains(where: privateLink) && urls.allSatisfy(privateLink))
    print("PrivateLink: \(technical.count + urls.count) filename, comment and URL regressions")
    func outcome(_ code: Int, _ object: Object) -> String {
      do { return try gatewayAnswer(object, status: code, destination: "openai") } catch let e as Trouble {
        return e.code
      } catch { return "unexpected" }
    }
    let ok: Object = ["route": "openai", "answer": "answer"]
    precondition(outcome(200, ok) == "answer")
    for r: Object in [
      [:], ["route": "anthropic", "answer": "yes"], ["route": "openai", "answer": " \n"],
      ["route": "openai", "answer": "yes", "error": "x"],
    ] {
      precondition(outcome(200, r) == "reconcile")
    }
    for code in [201, 204, 302, 307, 400, 401, 409, 429, 500] { precondition(outcome(code, ok) == "reconcile") }
    for (code, reason) in [(400, "not_approved"), (401, "unauthorized"), (429, "rate_limit")] {
      precondition(outcome(code, ["error": reason]) == "blocked")
    }
    print("Privacy: 11 text cases; gateway: 17 result cases (offline)")
    print("Swift workflow: 10 checks passed (real Rust, including 14 link cases and mixed decisions)")
  }
}
