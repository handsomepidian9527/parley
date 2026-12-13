import Foundation
import ParleyCore

enum Bridge {
  static func call(_ request: [String: Any]) throws -> [String: Any] {
    guard JSONSerialization.isValidJSONObject(request) else { throw CocoaError(.coderInvalidValue) }
    let data = try JSONSerialization.data(withJSONObject: request, options: [.sortedKeys])
    guard let result = String(decoding: data, as: UTF8.self).withCString({ parley_invoke($0) })
    else { throw CocoaError(.coderInvalidValue) }
    defer { parley_free_string(result) }
    let response = Data(bytes: result, count: strlen(result))
    guard let object = try JSONSerialization.jsonObject(with: response) as? [String: Any]
    else { throw CocoaError(.coderInvalidValue) }
    return object
  }
}
