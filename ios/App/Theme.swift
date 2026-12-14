import SwiftUI

let labels = [
  "current": "現行決定", "history": "已取代", "conflict": "尚待裁決", "dissent": "異議", "foreign": "外來紀錄",
  "decision": "決定", "note": "筆記", "work": "工作證據", "review": "互審", "ask": "提問", "answer": "回覆", "pin": "置頂",
  "bookmark": "私人書籤", "reference": "原句", "explicit": "指定原句", "recent": "近期問答",
]

enum TypeScale {
  #if os(iOS) || PARLEY_MAC
    static let title = Font.title2.bold(), key = Font.title3.bold(), body = Font.body
    static let small = Font.subheadline, caption = Font.footnote, compact = Font.caption
  #else
    // Fixed approximations for the macOS renderer, not native iOS Dynamic Type measurements.
    static let previewLarge = CommandLine.arguments.contains("--reading")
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
  var canvas: Color { pair(0xF3F3F6, 0x191A1C) }
  var paperTone: Color { pair(0xFEFDFB, 0x1C1C1E) }
  var card: Color { pair(0xFFFFFF, 0x242529) }
  var ink: Color { pair(0x20212B, 0xF3F6FF) }
  var quiet: Color { pair(0x565968, 0xC0C2CF) }
  var action: Color { pair(0x204BC7, 0xAFC7FF) }
  var onAction: Color { pair(0xFFFFFF, 0x102450) }
  var verdict: Color { pair(0x007354, 0x7DE4BB) }
  var concern: Color { pair(0xA2402C, 0xFFB09B) }
  var partner: Color { pair(0x6643A8, 0xD5B9FF) }
  var rival: Color { pair(0x93401F, 0xFFC1A3) }
  var wash: Color { pair(0xE9EFFF, 0x293452) }
  func speaker(_ row: Object) -> (String, Color) {
    if row.str("status") == "foreign" { return ("doc.text", quiet) }
    switch row.str("author").lowercased() {
    case "openai": return ("circle.hexagongrid", action)
    case "anthropic": return ("triangle", rival)
    case "我": return ("person.fill", ink)
    default: return ("person.crop.circle", partner)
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
extension View {
  func paper(_ color: Color, _ radius: CGFloat = 18) -> some View {
    background(color, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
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
    self.title = title
    self.disabled = disabled
    self.action = action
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
    if heads.count > 1 { return "\(heads.count) 項決定待裁決" }
    return heads.first?.text ?? events.last?.text ?? "還沒有討論"
  }
  var date: String {
    guard let latest = events.max(by: { $0.stamp < $1.stamp }) else { return "" }
    let d = Date(timeIntervalSince1970: latest.stamp / 1000)
    return Calendar.current.isDateInToday(d) ? latest.clock : d.formatted(.dateTime.month().day())
  }
}
