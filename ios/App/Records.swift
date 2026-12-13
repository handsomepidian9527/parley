import Foundation

typealias Object = [String: Any]
extension Dictionary where Key == String, Value == Any {
  var eventID: String { str("id") }
  func decisions(in rows: [Object]) -> [String] {
    rows.filter { $0.str("visibility") == str("visibility") && ["current", "conflict"].contains($0.str("status")) }.map(
      \.eventID)
  }
  func str(_ key: String) -> String { self[key] as? String ?? "" }
  func obj(_ key: String) -> Object { self[key] as? Object ?? [:] }
  func list(_ key: String) -> [Object] { self[key] as? [Object] ?? [] }
}
struct Room: Codable, Hashable, Identifiable {
  let project: String, title: String, id: String, name: String
  var topic: String? = nil
  static let first = Room(project: "start", title: "我的筆記", id: "ideas", name: "想法")
  var scope: Object { ["project": project, "room": id, "topic": topic ?? "main"] }
  var label: String { "\(title) / \(name)" }
}
struct Notebook {
  var state: Object?
  var room = Room.first
  var lastWrite = 0
  var query: Object {
    room.scope.merging([
      "mode": "chat",
      "classes": ["decision", "dissent", "pin", "ask", "answer", "review", "note", "work"],
      "refs": [String](),
    ]) { _, b in b }
  }
  func call(_ op: String, _ fields: Object = [:]) throws -> Object {
    var r: Object = ["op": op, "query": query, "now": Int(Date().timeIntervalSince1970)]
    r["state"] = state
    let reply = try Bridge.call(r.merging(fields) { _, b in b })
    if !reply.str("error").isEmpty { throw Trouble(code: reply.str("error")) }
    return reply
  }
  mutating func apply(_ op: String, _ fields: Object = [:]) throws -> [Object] {
    let r = try call(op, fields)
    guard r["state"] is Object else { throw Trouble(code: "invalid_state") }
    state = r.obj("state")
    return r.list("timeline")
  }
  mutating func add(
    _ body: String, kind: String, author: String = "我", source: String = "owner",
    refs: [String] = [], old: [String] = [], parent: String = "", local: Bool = false
  ) throws -> String {
    let id = UUID().uuidString
    lastWrite = max(lastWrite + 1, Int(Date().timeIntervalSince1970 * 1000))
    let fields: Object = [
      "id": id, "device": "phone", "at": lastWrite, "author": author,
      "source": source, "kind": kind, "body": body,
      "parent": parent, "refs": refs, "supersedes": old,
      "visibility": local || kind == "bookmark" ? "local" : "share",
    ]
    _ = try apply("save", ["confirmed": true, "event": fields.merging(room.scope) { _, b in b }])
    return id
  }
}
struct Trouble: LocalizedError {
  var code: String
  var errorDescription: String? {
    switch code {
    case "narrow_topic": return "資料太多。請縮小範圍或另開房間，重要異議不會自動刪減。"
    case "hash_mismatch", "quarantined", "invalid_pack": return "檔案內容有衝突或已變更。這批未匯入。"
    case "expired", "approval_invalid": return "預覽過期、缺少引用或內容已更動，請重新核對。"
    case "unconfigured": return "請先設定 HTTPS 測試閘道與限時憑證。本機功能不受影響。"
    case "reconcile": return "這次請求的結果不明，先核對帳務，請勿直接重送。"
    case "too_large": return "這次寫入會超過本機容量限制，原檔仍保留。請先匯出。 "
    case "private_link": return "網址只作私人書籤，不會交給模型。請先移除連結。"
    case "partial_clear": return "本機內容已清空，但收件匣或鑰匙圈尚未完整移除。請確認 App Group 及解鎖狀態後再試。"
    case "empty": return "請先輸入想保留的一句話。"
    case "storage": return "無法讀取本機資料，為保留原檔，已暫停寫入。"
    case "blocked": return "閘道已拒絕這次要求。請檢查授權、預算或速率限制。"
    default: return "未完成，請確認內容、引用與權限後再試。"
    }
  }
}
func isLink(_ text: String) -> Bool {
  let scheme = #"^(?:[A-Za-z][A-Za-z0-9+.-]*://|(?i:mailto|javascript|data|tel):)"#
  return text.range(of: scheme, options: .regularExpression) != nil
}
func privateLink(_ text: String) -> Bool {
  let scheme = #"(?i)([a-z][a-z0-9+.-]*://|//[^\s/]|\b(?:mailto:|javascript:|data:text/|tel:|www\.))"#
  let domain = #"(?i)(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+(?:[a-z]{2,63}|xn--[a-z0-9-]+)(?![a-z0-9-])"#
  return isLink(text.trimmingCharacters(in: .whitespacesAndNewlines))
    || [scheme, domain].contains(where: { text.range(of: $0, options: .regularExpression) != nil })
}
func gatewayAnswer(_ response: Object, status: Int, destination: String) throws -> String {
  let rejects = [
    400: ["invalid_request", "invalid_input", "invalid_payload", "not_approved", "expired", "approval_invalid"],
    401: ["unauthorized"], 429: ["budget", "rate_limit"],
  ]
  if response.count == 1, rejects[status]?.contains(response.str("error")) == true {
    throw Trouble(code: "blocked")
  }
  let answer = response.str("answer")
  guard status == 200, response["error"] == nil, response.str("route") == destination,
    !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
    answer.utf8.count <= 65_536
  else { throw Trouble(code: "reconcile") }
  return answer
}
func web(_ text: String) -> URL? {
  guard let u = URL(string: text, encodingInvalidCharacters: false),
    u.scheme?.lowercased() == "https",
    u.user == nil, u.password == nil, let host = u.host(percentEncoded: true), !host.isEmpty,
    !host.contains("%"), !text.contains("\\"), !text.contains(where: \.isWhitespace)
  else { return nil }
  return u
}
