import SwiftUI

#if os(iOS)
  import UIKit
  // A real paste control, never an unsolicited UIPasteboard read.
  struct PasteTarget: UIViewRepresentable {
    let receive: (String) -> Void
    final class Target: UIView {
      var receive: ((String) -> Void)?
      override func paste(itemProviders: [NSItemProvider]) {
        guard let provider = itemProviders.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else { return }
        let original = receive
        provider.loadObject(ofClass: NSString.self) { value, _ in
          guard let text = value as? String else { return }
          DispatchQueue.main.async { original?(text) }
        }
      }
    }
    func makeUIView(context: Context) -> Target {
      let v = Target()
      v.pasteConfiguration = UIPasteConfiguration(forAccepting: NSString.self)
      let config = UIPasteControl.Configuration()
      config.displayMode = .iconOnly
      config.baseBackgroundColor = .clear
      config.baseForegroundColor = .label
      let control = UIPasteControl(configuration: config)
      control.accessibilityLabel = "貼上文字"
      control.target = v
      control.frame = v.bounds
      control.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      v.addSubview(control)
      return v
    }
    func updateUIView(_ uiView: Target, context: Context) { uiView.receive = receive }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Target, context: Context) -> CGSize? {
      CGSize(width: 44, height: 44)
    }
  }
#elseif PARLEY_MAC
  struct PasteTarget: View {
    let receive: (String) -> Void
    var body: some View {
      Button {
        if let s = NSPasteboard.general.string(forType: .string) { receive(s) }
      } label: {
        Image(systemName: "doc.on.clipboard").iconHit("貼上文字")
      }.buttonStyle(.plain)
    }
  }
#else
  struct PasteTarget: View {
    let receive: (String) -> Void
    var body: some View { Image(systemName: "doc.on.clipboard").iconHit("貼上文字") }
  }
#endif
