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
        ScrollView { Text(verbatim: text).frame(maxWidth: .infinity, alignment: .leading) }.padding().background(
          .thinMaterial, in: RoundedRectangle(cornerRadius: 14))
        Label("只留本機，不讀取網頁或交給模型。", systemImage: "lock").font(.footnote)
      } else {
        ProgressView("讀取你分享的內容…")
      }
      HStack {
        if !done { Button("取消", action: cancel).frame(minHeight: 44) }
        Spacer()
        if done || (text != nil && error == nil) {
          Button(done ? "完成" : "加入收件匣", action: confirm).buttonStyle(.borderedProminent).controlSize(.large)
        }
      }
    }.padding(24)
  }
}
