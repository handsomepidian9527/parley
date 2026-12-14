import SwiftUI
import UniformTypeIdentifiers

final class ShareController: UIViewController {
  private var text: String?
  private let host = UIHostingController(rootView: SharePanel())
  override func viewDidLoad() {
    super.viewDidLoad()
    addChild(host)
    view.addSubview(host.view)
    host.view.frame = view.bounds
    host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    host.didMove(toParent: self)
    show()
    guard let item = extensionContext?.inputItems.first as? NSExtensionItem,
      let provider = item.attachments?.first,
      let type = [UTType.url, .plainText].first(where: { provider.hasItemConformingToTypeIdentifier($0.identifier) })
    else {
      show("只支援一段文字或一個網址。")
      return
    }
    provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { [weak self] value, _ in
      let text =
        (value as? URL)?.absoluteString ?? (value as? String)
        ?? (value as? Data).flatMap { String(data: $0, encoding: .utf8) }
      DispatchQueue.main.async {
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, text.utf8.count <= 65536 else {
          self?.show("無法讀取或內容超過 64 KiB，請改分享較短的文字。")
          return
        }
        self?.text = text
        self?.show()
      }
    }
  }
  private func show(_ error: String? = nil, done: Bool = false) {
    host.rootView = SharePanel(
      text: text, error: error, done: done,
      cancel: { [weak self] in
        self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
      },
      confirm: { [weak self] in
        if done { self?.extensionContext?.completeRequest(returningItems: nil) } else { self?.save() }
      })
  }
  private func save() {
    guard let text,
      let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.dev.parley.app")
    else {
      show("無法使用共用收件匣，未儲存。")
      return
    }
    do {
      try Data(text.utf8).write(
        to: folder.appending(path: "\(UUID().uuidString).parleyin"), options: [.atomic, .completeFileProtection])
      self.text = nil
      show(done: true)
    } catch { show("未能儲存，請確認裝置已解鎖。") }
  }
}
struct SharePanel: View {
  @Environment(\.colorScheme) private var scheme
  var dark: Bool { scheme == .dark }
  func paint(_ value: Int) -> Color {
    Color(.sRGB, red: Double(value >> 16) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
  }
  var ink: Color { paint(dark ? 0xF4F4F6 : 0x141417) }
  var primary: Color { paint(dark ? 0xF4F4F6 : 0x18181B) }
  var card: Color { paint(dark ? 0x18181B : 0xFFFFFF) }
  var canvas: Color { paint(dark ? 0x101012 : 0xF9F9F7) }
  var text: String?
  var error: String?
  var done = false
  var cancel: () -> Void = {}
  var confirm: () -> Void = {}
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Label("Parley", systemImage: done ? "checkmark.circle.fill" : "tray").font(.headline)
      if done {
        Text("已加入收件匣").font(.title2.bold())
        Text("回到 Parley 選擇房間，再決定是否收錄。")
      } else if let error {
        Text(error)
      } else if let text {
        Text("先存到收件匣").font(.title2.bold())
        ScrollView { Text(verbatim: text).lineSpacing(5).frame(maxWidth: .infinity, alignment: .leading) }
          .padding().background {
            let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
            shape.fill(card).overlay(
              shape.strokeBorder(dark ? .white.opacity(0.10) : .black.opacity(0.08), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(dark ? 0 : 0.04), radius: 12, y: 4)
            .shadow(color: .black.opacity(dark ? 0 : 0.03), radius: 2, y: 1)
          }
        Label("只留本機，不讀取網頁或交給模型。", systemImage: "lock").font(.footnote)
      } else {
        ProgressView("讀取你分享的內容…")
      }
      HStack {
        if !done { Button("取消", action: cancel).frame(minHeight: 44) }
        Spacer()
        if done || (text != nil && error == nil) {
          Button(action: confirm) {
            Text(done ? "完成" : "加入收件匣").font(.body.weight(.semibold)).foregroundStyle(dark ? canvas : .white)
              .padding(.horizontal, 16).frame(minHeight: 44).background(primary, in: RoundedRectangle(cornerRadius: 14))
          }.buttonStyle(.plain)
        }
      }
    }.padding(24).tint(primary).foregroundStyle(ink).frame(maxWidth: .infinity, maxHeight: .infinity).background(canvas)
  }
}
