import Foundation
import Security

struct Access: Codable {
  var base: String, token: String, until: Date
  static let key: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: "test",
    kSecAttrService as String: "dev.parley.gateway",
  ]
  static func load() -> Self? {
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
    guard let url = web(base), url.path.isEmpty || url.path == "/", url.query == nil,
      url.fragment == nil,
      token.count >= 24, !token.hasPrefix("sk-"), !token.contains(where: \.isWhitespace),
      until > Date(), until.timeIntervalSinceNow <= 86400
    else { throw Trouble(code: "unconfigured") }
    let attributes: [String: Any] = [
      kSecValueData as String: try JSONEncoder().encode(self),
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
  func send(_ proof: Object, to destination: String) async throws -> String {
    guard let url = web(base), until > Date(), ["openai", "anthropic"].contains(destination) else {
      throw Trouble(code: "unconfigured")
    }
    var req = URLRequest(url: url.appending(path: "v1/chat/\(destination)"), timeoutInterval: 25)
    req.httpMethod = "POST"
    req.httpBody = try JSONSerialization.data(withJSONObject: proof)
    req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    for k in ["Idempotency-Key", "X-Parley-Approved"] {
      req.setValue(proof.str("digest"), forHTTPHeaderField: k)
    }
    let config = URLSessionConfiguration.ephemeral
    config.httpShouldSetCookies = false
    config.urlCache = nil
    let session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    defer { session.finishTasksAndInvalidate() }
    guard let (data, res) = try? await session.data(for: req), let http = res as? HTTPURLResponse,
      let response = try? JSONSerialization.jsonObject(with: data) as? Object
    else { throw Trouble(code: "reconcile") }
    guard http.statusCode == 200, response.str("route") == destination,
      !response.str("answer").isEmpty
    else {
      throw Trouble(
        code: http.statusCode == 409 || http.statusCode >= 500 ? "reconcile" : "blocked")
    }
    return response.str("answer")
  }
}
final class NoRedirect: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) { completionHandler(nil) }
}
