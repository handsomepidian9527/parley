import Foundation

@main struct BridgeSmoke {
  static func main() throws {
    for (op, k, v) in [("ping", "ok", "pong"), ("version", "version", "0.1.0"), ("missing", "error", "invalid_input")] {
      guard try Bridge.call(["op": op])[k] as? String == v else { throw CocoaError(.coderReadCorrupt) }
    }
    do {
      _ = try Bridge.call(["op": Date()])
      throw CocoaError(.coderReadCorrupt)
    } catch CocoaError.coderInvalidValue {}
    print("Host Swift bridge: 4 checks passed")
  }
}
