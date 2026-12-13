import UIKit
import UniformTypeIdentifiers

final class ShareController: UIViewController {
  private var started = false
  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    guard !started else { return }
    started = true
    guard let item = extensionContext?.inputItems.first as? NSExtensionItem,
      let provider = item.attachments?.first,
      let type = [UTType.url, .plainText].first(where: {
        provider.hasItemConformingToTypeIdentifier($0.identifier)
      })
    else {
      extensionContext?.cancelRequest(withError: CocoaError(.fileReadUnsupportedScheme))
      return
    }
    provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { [weak self] value, _ in
      let text =
        (value as? URL)?.absoluteString ?? (value as? String)
        ?? (value as? Data).flatMap { String(data: $0, encoding: .utf8) }
      DispatchQueue.main.async {
        guard let ctx = self?.extensionContext else { return }
        do {
          guard let text, !text.isEmpty, text.utf8.count <= 65536,
            let folder = FileManager.default.containerURL(
              forSecurityApplicationGroupIdentifier: "group.dev.parley.app")
          else { throw CocoaError(.fileReadCorruptFile) }
          try Data(text.utf8).write(
            to: folder.appending(path: "\(UUID().uuidString).parleyin"),
            options: [.atomic, .completeFileProtection])
          ctx.completeRequest(returningItems: nil)
        } catch { ctx.cancelRequest(withError: error) }
      }
    }
  }
}
