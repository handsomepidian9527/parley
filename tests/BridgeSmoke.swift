import Foundation

@main
struct BridgeSmoke {
  static func main() throws {
    let ping = try Bridge.call(["op": "ping"])
    let version = try Bridge.call(["op": "version"])
    let unknown = try Bridge.call(["op": "missing"])
    guard ping["ok"] as? String == "pong", version["version"] as? String == "0.1.0",
      unknown["error"] as? String == "invalid_input"
    else { throw CocoaError(.coderReadCorrupt) }
    do {
      _ = try Bridge.call(["op": Date()])
      throw CocoaError(.coderReadCorrupt)
    } catch CocoaError.coderInvalidValue {}
    print("Host Swift bridge: 4 checks passed")
  }
}
