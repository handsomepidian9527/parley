import Foundation
import Security

struct Access: Codable, Equatable {
  var base: String, token: String, until: Date
  // Old credentials remain removable, but cannot silently opt into provider traffic.
  var live: Bool? = false
  var scope: String? = "both"
  var generation: UUID? = UUID()
  var modeLabel: String { live == true ? "正式 API · 另計費" : "模擬 · 不呼叫模型" }
  var binding: String { "\(base)#\(modeLabel):\(scope ?? ""):\(generation?.uuidString ?? "")" }
  static let local = "http://127.0.0.1:7921"
  static func root(_ base: String) -> URL? {
    #if os(macOS)
      if base == local || base == local + "/" { return URL(string: local) }
    #endif
    guard let url = web(base), ["", "/"].contains(url.path(percentEncoded: true)),
      url.query == nil, url.fragment == nil, (1...65535).contains(url.port ?? 443)
    else { return nil }
    return url
  }
  var valid: Bool {
    Self.root(base) != nil && generation != nil && live != nil && ["both", "openai", "anthropic"].contains(scope ?? "")
      && (24...512).contains(token.utf8.count)
      && !["sk-", "aiza", "ghp_", "github_pat_", "akia"].contains(where: { token.lowercased().hasPrefix($0) })
      && token.utf8.allSatisfy { (33...126).contains($0) }
      && until > Date() && until.timeIntervalSinceNow <= 86400
  }
  static let key: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: "test",
    kSecAttrService as String: "dev.parley.gateway",
  ]
  static func load() -> Self? {
    guard let item = stored(), item.valid else { return nil }
    return item
  }
  static func stored() -> Self? {
    var q = key
    q[kSecReturnData as String] = true
    var item: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data
    else { return nil }
    return try? JSONDecoder().decode(Self.self, from: data)
  }
  static func clear() throws {
    let status = SecItemDelete(key as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw Trouble(code: "storage")
    }
  }
  func save() throws {
    guard valid else { throw Trouble(code: "unconfigured") }
    var item = self
    item.generation = UUID()
    let attributes: [String: Any] = [
      kSecValueData as String: try JSONEncoder().encode(item),
      kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
    ]
    let result = SecItemUpdate(Self.key as CFDictionary, attributes as CFDictionary)
    guard
      result == errSecSuccess
        || (result == errSecItemNotFound
          && SecItemAdd(Self.key.merging(attributes) { _, b in b } as CFDictionary, nil)
            == errSecSuccess)
    else { throw Trouble(code: "storage") }
  }
  func url(for destination: String) -> URL? {
    guard ["openai", "anthropic"].contains(destination), scope == "both" || scope == destination else { return nil }
    return Self.root(base)?.appending(path: "v2/chat/\(destination)")
  }
  func request(_ proof: Object, to destination: String, key: String? = nil) throws -> URLRequest {
    guard valid, let url = url(for: destination) else { throw Trouble(code: "unconfigured") }
    let payload = proof.obj("payload")
    let digest = proof.str("digest")
    let requestID = key ?? digest
    guard payload.str("destination") == destination, payload.str("budget") == "gateway",
      digest.range(of: #"^[a-f0-9]{64}\z"#, options: .regularExpression) != nil,
      requestID.range(of: #"^[a-zA-Z0-9_-]{1,72}\z"#, options: .regularExpression) != nil,
      !privateLink(payload.str("question")),
      !payload.list("quotes").contains(where: { privateLink($0.str("body")) || privateLink($0.str("author")) })
    else { throw Trouble(code: "approval_invalid") }
    var req = URLRequest(url: url, timeoutInterval: 25)
    req.httpMethod = "POST"
    req.httpBody = try JSONSerialization.data(withJSONObject: proof, options: .withoutEscapingSlashes)
    guard (req.httpBody?.count ?? 0) <= 16384 else { throw Trouble(code: "narrow_topic") }
    req.setValue(live == true ? "live" : "mock", forHTTPHeaderField: "X-Parley-Mode")
    req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    req.setValue(requestID, forHTTPHeaderField: "Idempotency-Key")
    req.setValue(proof.str("digest"), forHTTPHeaderField: "X-Parley-Approved")
    return req
  }
  func decode(_ response: Object, status: Int, destination: String) throws -> (String, Bool) {
    let answer = try gatewayAnswer(response, status: status, destination: destination)
    guard let flag = response["mock"] as? NSNumber, CFGetTypeID(flag) == CFBooleanGetTypeID(),
      let live, flag.boolValue != live,
      let cost = response["reservedMicros"] as? NSNumber, CFGetTypeID(cost) != CFBooleanGetTypeID(),
      let reserve = cost as? Int, (1...500000).contains(reserve)
    else { throw Trouble(code: "reconcile") }
    return (!live && !answer.hasPrefix("［模擬］") ? "［模擬］" + answer : answer, !live)
  }
  func send(_ proof: Object, to destination: String, key: String? = nil) async throws -> (String, Bool) {
    let req = try request(proof, to: destination, key: key)
    let config = URLSessionConfiguration.ephemeral
    #if os(macOS)
      if req.url?.scheme == "http" {
        config.connectionProxyDictionary = [
          "HTTPEnable": 0, "HTTPSEnable": 0, "SOCKSEnable": 0, "ProxyAutoConfigEnable": 0,
          "ProxyAutoDiscoveryEnable": 0,
        ]
      }
    #endif
    config.httpShouldSetCookies = false
    config.urlCredentialStorage = nil
    config.httpCookieStorage = nil
    config.urlCache = nil
    let session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    defer { session.finishTasksAndInvalidate() }
    guard let (data, res) = try? await session.data(for: req), let http = res as? HTTPURLResponse,
      http.url == req.url, http.mimeType == "application/json", data.count <= 524288,
      let response = try? JSONSerialization.jsonObject(with: data) as? Object
    else { throw Trouble(code: "reconcile") }
    return try decode(response, status: http.statusCode, destination: destination)
  }
}
final class NoRedirect: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) { completionHandler(nil) }
}
