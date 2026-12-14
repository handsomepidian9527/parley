import SwiftUI

let labels = [
  "current": "現在的決定", "history": "以前的決定", "conflict": "尚待裁決", "dissent": "不同意見", "foreign": "外來紀錄",
  "decision": "決定", "note": "筆記", "work": "工作證據", "review": "互審", "ask": "提問", "answer": "回覆", "pin": "置頂",
  "bookmark": "私人書籤", "reference": "原句", "explicit": "指定原句", "recent": "近期問答",
]

enum TypeScale {
  #if os(iOS) || PARLEY_MAC
    static let title = Font.title2.bold(), key = Font.title3.bold(), body = Font.body
    static let small = Font.subheadline, caption = Font.footnote, compact = Font.caption, micro = Font.caption2
  #else
    // Fixed approximations for the macOS renderer, not native iOS Dynamic Type measurements.
    static let previewLarge = CommandLine.arguments.contains("--reading")
    static let micro = Font.system(size: previewLarge ? 13 : 11)
    static let title = Font.system(size: previewLarge ? 24 : 22, weight: .bold)
    static let key = Font.system(size: previewLarge ? 22 : 20, weight: .bold),
      body = Font.system(size: previewLarge ? 19 : 17)
    static let small = Font.system(size: previewLarge ? 17 : 15)
    static let caption = Font.system(size: previewLarge ? 15 : 13), compact = Font.system(size: previewLarge ? 14 : 12)
  #endif
}
struct ReadingSize: ViewModifier {
  static let key = "largerReadingText"
  #if os(iOS) || PARLEY_MAC
    @AppStorage(ReadingSize.key) private var larger = false
  #else
    var larger = TypeScale.previewLarge
  #endif
  func body(content: Content) -> some View {
    content.dynamicTypeSize((larger ? DynamicTypeSize.xLarge : .xSmall)...)
  }
}

struct Tones {
  let scheme: ColorScheme
  init(_ scheme: ColorScheme = .light) { self.scheme = scheme }
  func pair(_ light: Int, _ dark: Int) -> Color {
    let n = scheme == .dark ? dark : light
    return Color(.sRGB, red: Double(n >> 16) / 255, green: Double(n >> 8 & 255) / 255, blue: Double(n & 255) / 255)
  }
  var canvas: Color { pair(0xF9F9F7, 0x101012) }
  var paperTone: Color { canvas }
  var card: Color { pair(0xFFFFFF, 0x18181B) }
  var side: Color { pair(0xF2F2EF, 0x141416) }
  var ink: Color { pair(0x141417, 0xF4F4F6) }
  var quiet: Color { pair(0x5F616B, 0x9A9DA8) }
  // Decorative marks only: the pale metadata inks do not meet AA for text.
  var marker: Color { pair(0x9295A0, 0x666974) }
  var action: Color { pair(0x18181B, 0xF4F4F6) }
  var onAction: Color { pair(0xFFFFFF, 0x101012) }
  var wash: Color { pair(0xF0F0ED, 0x252528) }
  var edge: Color { scheme == .light ? .black.opacity(0.08) : .white.opacity(0.10) }
  var jade: Color { pair(0x417A65, 0x8BBFA7) }
  var clay: Color { pair(0xAD614F, 0xD89783) }
  func spot(_ status: String) -> Color {
    status == "current" ? jade : ["conflict", "dissent"].contains(status) ? clay : marker
  }
  func speaker(_ row: Object) -> (String, Color) {
    if row.str("status") == "foreign" { return ("doc.text", quiet) }
    switch row.str("author").lowercased() {
    case "openai": return ("circle.hexagongrid", action)
    case "anthropic": return ("triangle", quiet)
    case "我": return ("person.fill", ink)
    default: return ("person.crop.circle", ink)
    }
  }
}
private struct ToneKey: EnvironmentKey { static let defaultValue = Tones() }
extension EnvironmentValues {
  var tones: Tones {
    get { self[ToneKey.self] }
    set { self[ToneKey.self] = newValue }
  }
}
private struct Lift: View {
  @Environment(\.tones) var t
  let color: Color
  let radius: CGFloat
  let raised: Bool
  var body: some View {
    if color != .clear {
      let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
      let light = raised && t.scheme == .light
      shape.fill(color)
        .overlay(shape.strokeBorder(t.edge, lineWidth: 0.5))
        .shadow(color: .black.opacity(light ? 0.04 : 0), radius: 12, y: 4)
        .shadow(color: .black.opacity(light ? 0.03 : 0), radius: 2, y: 1)
    }
  }
}
private struct Frost: View {
  @Environment(\.accessibilityReduceTransparency) var opaque
  let color: Color
  var body: some View {
    #if os(iOS) || PARLEY_MAC
      if opaque { color } else { Rectangle().fill(.regularMaterial).overlay(color.opacity(0.93)) }
    #else
      color
    #endif
  }
}
struct StatusPoint: View {
  @Environment(\.tones) var t
  let status: String
  var body: some View { Circle().fill(t.spot(status)).frame(width: 6, height: 6).accessibilityHidden(true) }
}
extension View {
  func paper(_ color: Color, _ radius: CGFloat = 18, raised: Bool = true) -> some View {
    background { Lift(color: color, radius: radius, raised: raised) }
  }
  func frost(_ color: Color) -> some View { background { Frost(color: color) } }
  func minorAction(_ t: Tones) -> some View {
    font(TypeScale.caption.weight(.medium)).foregroundStyle(t.ink)
      .padding(.horizontal, 11).padding(.vertical, 8).paper(t.canvas, 10, raised: false)
      .frame(minHeight: 44).contentShape(Rectangle())
  }
  func miniPrimary(_ t: Tones) -> some View {
    font(TypeScale.small.weight(.semibold)).foregroundStyle(t.onAction)
      .padding(.horizontal, 14).padding(.vertical, 10).paper(t.action, 12, raised: false)
      .frame(minHeight: 44).contentShape(Rectangle())
  }
  func iconHit(_ label: String) -> some View {
    frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()).accessibilityLabel(label)
  }
  func rowHit() -> some View {
    frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 44).contentShape(Rectangle())
  }
  func typePage(_ tones: Tones) -> some View {
    environment(\.tones, tones).tint(tones.action).foregroundStyle(tones.ink)
      .font(TypeScale.body).background(tones.canvas).modifier(ReadingSize())
  }
}
struct MainAction: View {
  @Environment(\.tones) var t
  let title: String
  let disabled: Bool
  let action: () -> Void
  init(_ title: String, disabled: Bool = false, action: @escaping () -> Void) {
    (self.title, self.disabled, self.action) = (title, disabled, action)
  }
  var body: some View {
    Button(action: action) {
      Text(title).font(TypeScale.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48)
        .foregroundStyle(disabled ? t.quiet : t.onAction).paper(disabled ? t.wash : t.action, 15)
    }.accessibilityLabel(title).buttonStyle(.plain).disabled(disabled)
  }
}
struct Blank: View {
  @Environment(\.tones) var t
  let symbol: String, title: String, detail: String
  var body: some View {
    VStack(spacing: 12) {
      Image(systemName: symbol).font(.system(size: 34, weight: .light)).foregroundStyle(t.action)
        .frame(width: 74, height: 74).background(t.wash, in: Circle()).accessibilityHidden(true)
      Text(title).font(TypeScale.key).accessibilityAddTraits(.isHeader)
      Text(detail).font(TypeScale.small).foregroundStyle(t.quiet).lineSpacing(3).multilineTextAlignment(.center)
    }.padding(.horizontal, 20).frame(maxWidth: .infinity).padding(.vertical, 24)
  }
}
struct SectionLabel: View {
  @Environment(\.tones) var t
  let name: String
  var body: some View {
    Text(name).font(TypeScale.small.weight(.semibold)).foregroundStyle(t.quiet).padding(.horizontal, 4)
      .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
  }
}
func speaker(_ raw: String) -> String {
  switch raw {
  case "openai": return "OpenAI"
  case "anthropic": return "Anthropic"
  case "local": return "本機記憶"
  case "export": return "Markdown 檔案"
  default: return raw
  }
}
extension Dictionary where Key == String, Value == Any {
  var status: String { str("status") }
  var author: String { status == "foreign" ? "外來 · " + str("author") : speaker(str("author")) }
  func uiAuthor(developer: Bool) -> String {
    !developer && status == "note" && mask && str("source") == "tool" && author == "MCP（來源未驗證）"
      ? "其他工具的建議（請先確認）" : author
  }
  var text: String { str("body") }
  var stamp: Double { (self["at"] as? NSNumber)?.doubleValue ?? 0 }
  var helper: Bool {
    status == "review" && str("source") == "owner" && str("visibility") == "local" && author == "Parley 助手"
  }
  var mask: Bool { str("visibility") == "local" || status == "foreign" }
  var related: [String] { self["refs"] as? [String] ?? [] }
  var replaced: [String] { self["supersedes"] as? [String] ?? [] }
  var roomKey: String { [str("project"), str("room"), str("topic")].joined(separator: "/") }
  var clock: String {
    let date = Date(timeIntervalSince1970: stamp / 1000)
    return date.formatted(.dateTime.hour().minute())
  }
}
extension Room {
  var roomKey: String { [project, id, topic ?? "main"].joined(separator: "/") }
}
struct Overview: Identifiable {
  let room: Room, events: [Object]
  var id: String { room.roomKey }
  var heads: [Object] { events.filter { ["current", "conflict"].contains($0.status) } }
  var dissent: [Object] { events.filter { $0.status == "dissent" } }
  var summary: String {
    if heads.count > 1 { return "\(heads.count) 個決定還要選" }
    return heads.first?.text ?? events.last?.text ?? "還沒有重點"
  }
  var date: String {
    guard let latest = events.max(by: { $0.stamp < $1.stamp }) else { return "" }
    let d = Date(timeIntervalSince1970: latest.stamp / 1000)
    return Calendar.current.isDateInToday(d) ? latest.clock : d.formatted(.dateTime.month().day())
  }
}
