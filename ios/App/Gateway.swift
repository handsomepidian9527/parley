import Foundation
import Security

struct Access: Codable, Equatable {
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
      token.count >= 24, token.count <= 512,
      !["sk-", "aiza", "ghp_", "github_pat_", "akia"].contains(where: { token.lowercased().hasPrefix($0) }),
      token.utf8.allSatisfy({ (33...126).contains($0) }),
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
  func url(for destination: String) -> URL? {
    web(base)?.appending(path: "v1/chat/\(destination)")
  }
  func send(_ proof: Object, to destination: String, key: String? = nil) async throws -> (String, Bool) {
    guard let url = url(for: destination), until > Date(), ["openai", "anthropic"].contains(destination) else {
      throw Trouble(code: "unconfigured")
    }
    var req = URLRequest(url: url, timeoutInterval: 25)
    req.httpMethod = "POST"
    req.httpBody = try JSONSerialization.data(withJSONObject: proof)
    req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    req.setValue(key ?? proof.str("digest"), forHTTPHeaderField: "Idempotency-Key")
    req.setValue(proof.str("digest"), forHTTPHeaderField: "X-Parley-Approved")
    let config = URLSessionConfiguration.ephemeral
    config.httpShouldSetCookies = false
    config.urlCredentialStorage = nil
    config.httpCookieStorage = nil
    config.urlCache = nil
    let session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    defer { session.finishTasksAndInvalidate() }
    guard let (data, res) = try? await session.data(for: req), let http = res as? HTTPURLResponse,
      let response = try? JSONSerialization.jsonObject(with: data) as? Object
    else { throw Trouble(code: "reconcile") }
    let answer = try gatewayAnswer(response, status: http.statusCode, destination: destination)
    guard let mock = response["mock"] as? Bool else { throw Trouble(code: "reconcile") }
    return (mock && !answer.hasPrefix("［模擬］") ? "［模擬］" + answer : answer, mock)
  }
}
final class NoRedirect: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) { completionHandler(nil) }
}
