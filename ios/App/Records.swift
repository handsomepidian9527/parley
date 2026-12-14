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
    case "hidden": return "指定原句、關聯或網址無法分享。請改選這個話題的共享原句，或只在本機記錄。"
    case "image": return "請選擇本機單張 PNG 或 JPEG（8 MiB、4,000 萬像素以內）。"
    case "occupied": return "請先完成或清空草稿，再選擇跨席回應。"
    case "vault": return "無法使用本機鑰匙圈。請確認裝置已解鎖及 App 已正確簽署。"
    case "direct_key": return "請到「設定 → 連接 AI」確認這家服務的金鑰。這次沒有送出。"
    case "advanced": return "此選擇需要開發者模式。請改選其他夥伴，這次沒有送出。"
    case "bridge": return "Mac 橋接無法核對。請確認 Mac 保持開啟、同在私有網路與配對有效。保留本機內容，不改走其他通道。"
    case "bridge_only": return "橋接模擬僅限橋接席與純文字問題（最多 4096 UTF-8 位元組）。請移除別席、附件及引用。"
    case "mention": return "請在開頭輸入 @名字 加空格，或直接選擇夥伴。未送出。"
    case "members": return "請選擇這個話題的夥伴，並檢查名稱、任務和主控設定。"
    case "agy_disabled": return "AGY 目前只可核對路徑，這批未派送。請取消點名 AGY，或另選可用席位。"
    case "profile": return "本機工具尚未綁定或設定已變更。請先核對電腦上的路徑與身分。"
    case "narrow_topic": return "資料太多。請縮小範圍或另開話題，重要的不同意見不會自動刪減。"
    case "hash_mismatch", "quarantined", "invalid_pack": return "檔案內容有衝突或已變更。這批未匯入。"
    case "confidential": return "可能含敏感檔案或憑證。未派送，請先移除或遮蔽。"
    case "expired", "approval_invalid": return "預覽過期、缺少引用或內容已更動，請重新核對。"
    case "unconfigured": return "請到「設定 → 連接模型」核對供應商、閘道根網址與限時憑證。勿填 API 金鑰。"
    case "reconcile": return "這次請求的結果不明，先核對帳務，請勿直接重送。"
    case "too_large": return "這次寫入會超過本機容量限制，原檔仍保留。請先匯出。 "
    case "private_link": return "網址只作私人書籤，不會交給模型。請先移除連結。"
    case "partial_clear": return "本機內容已清空，但收件匣或鑰匙圈尚未完整移除。請確認 App Group 及解鎖狀態後再試。"
    case "bad_dot": return "請用 1–120 字單行短文，移除前後空白、網址、點名和指令格式。只有 Dot 交接接受指定的 v1 JSON。"
    case "dot_repeat": return "這裡已經有相同的內容，未重複加入。"
    case "empty": return "請先輸入想保留的一句話。"
    case "storage": return "無法讀取本機資料，為保留原檔，已暫停寫入。"
    case "blocked": return "閘道已拒絕這次要求。請核對模式、供應商、憑證與預算。"
    default: return "未完成，請確認內容、引用與權限後再試。"
    }
  }
}
func isLink(_ text: String) -> Bool {
  let scheme = #"^(?:[A-Za-z][A-Za-z0-9+.-]*://|(?i:mailto|javascript|data|tel):)"#
  return text.range(of: scheme, options: .regularExpression) != nil
}
func checkOutbound(_ question: String, _ quotes: [Object]) throws {
  let fields = [question] + quotes.flatMap { [$0.str("body"), $0.str("author")] }
  if fields.contains(where: sensitiveText) { throw Trouble(code: "confidential") }
  if fields.contains(where: privateLink) { throw Trouble(code: "private_link") }
}
func sensitiveText(_ text: String) -> Bool {
  let files =
    #"(?i)\.env\b|(?:^|[^a-z0-9])id_(?:rsa|ed25519)\b|\.(?:pem|p12|pfx|key|keychain)\b|BEGIN [A-Z ]*PRIVATE KEY"#
  let values =
    #"(?i)(?:api[_-]?key|password|secret|token|密碼|私鑰)\W{0,4}[:=]|\bbearer\s+\S+|\b(?:sk[-_]|ghp_|github_pat_|AIza|AKIA)[a-z0-9_-]{8,}"#
  return [files, values].contains { text.range(of: $0, options: .regularExpression) != nil }
}
func privateLink(_ text: String) -> Bool {
  // Check protocols separately: a real absolute URL can itself end in a source extension.
  let protocolName = #"(?i)://|(?<![a-z0-9_])(?:mailto:|javascript:|data:|tel:|www\.)"#
  let tlds =
    "com|org|net|edu|gov|mil|int|info|biz|name|museum|app|dev|tech|xyz|cloud|blog|site|shop|online|pro|link|moe|test|example|local|onion|life|news|today|website|store|studio|tools|design|space|live|world|digital|agency|company|network|travel|ai|social|art|email|one|top|team|chat|page|wiki|codes|xn--[a-z0-9-]+"
  // A bare source suffix is ambiguous. Explicit host syntax with a path still wins.
  let country = #"(?!(?:rs|md|js|ts|go|py|sh|rb|kt|cs|pl|fs|vb|tx|h|mm)\b)[a-z]{2}"#
  let path = #"[a-z]{2,63}(?=[/?#]|:\d{1,5}/)"#
  let host =
    #"(?i)(?<![a-z0-9-])(?:[a-z0-9][a-z0-9-]{0,62}\.){1,24}(?:"# + [tlds, country, path].joined(separator: "|")
    + #")(?![a-z0-9-]|\.[a-z0-9])"#
  let address =
    #"(?:\b\d{1,3}\.){3}\d{1,3}(?!\d)|//(?:\[[a-fA-F0-9:]+\]|[\w-]+(?:\.[\w-]+)+|[\w-]+(?=[:/])|localhost\b)"#
  return [protocolName, host, address].contains { text.range(of: $0, options: .regularExpression) != nil }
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
