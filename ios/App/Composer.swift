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

struct Composer: View {
  @Environment(\.tones) var t
  @Environment(\.accessibilityReduceTransparency) var opaque
  @Environment(\.dynamicTypeSize) var font
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  #if os(iOS)
    @FocusState private var typing: Bool
  #endif
  var waiting: Bool { d.loading || d.sending }
  var bookmark: Bool { d.kind == "bookmark" || privateLink(d.input) }
  var blocked: Bool { d.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || waiting }
  var target: String? { d.old.first ?? d.replyIDs.first }
  var kind: String { bookmark ? "私人書籤" : labels[d.kind] ?? "筆記" }
  var hint: String { d.local || bookmark ? "只留本機" : "寫下\(kind)或提問" }
  var plus: some View { Image(systemName: "plus.circle").font(.title3).foregroundStyle(t.action).iconHit("類別與隱私") }
  @ViewBuilder var add: some View {
    #if os(iOS)
      Menu {
        Picker("類別", selection: $d.kind) {
          ForEach(["note", "decision", "dissent", "pin", "work", "bookmark"], id: \.self) { k in
            Text(labels[k] ?? k).tag(k)
          }
        }.disabled(!d.old.isEmpty)
        Toggle("工作證據模式", isOn: $d.work)
        Toggle("只留本機", isOn: $d.local).disabled(!d.old.isEmpty || bookmark)
        if !d.input.isEmpty { Button("清空草稿", role: .destructive) { d.reset() } }
      } label: {
        plus
      }.accessibilityLabel("類別、工作證據與本機設定")
    #else
      plus
    #endif
  }
  var field: some View {
    Group {
      #if os(iOS)
        TextField(hint, text: $d.input, axis: .vertical).lineLimit(1...4).focused($typing)
          .onChange(of: ui.edit) { _, _ in typing = true }
      #else
        Text(verbatim: d.input.isEmpty ? hint : d.input).foregroundStyle(d.input.isEmpty ? t.quiet : t.ink).lineLimit(4)
      #endif
    }.font(TypeScale.small).padding(.horizontal, 12).padding(.vertical, 9)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).paper(t.card, 18).accessibilityLabel(
        "輸入\(kind)或問題")
  }
  var save: some View {
    let disabled = blocked || (d.kind == "dissent" && d.replyIDs.isEmpty) || (bookmark && !d.old.isEmpty)
    return Button(action: d.save) {
      VStack(spacing: 2) {
        Image(systemName: "checkmark.circle.fill").font(.system(size: 18, weight: .semibold))
        Text("收錄").font(TypeScale.compact.bold())
      }.foregroundStyle(disabled ? t.quiet : t.verdict).iconHit("收錄本機")
        .paper(t.card, 13)
    }.buttonStyle(.plain).disabled(disabled).accessibilityLabel("收錄本機，不外送")
  }
  var prompt: some View {
    VStack(spacing: 2) {
      Image(systemName: "sparkles").font(.system(size: 18, weight: .semibold))
      Text("預覽").font(TypeScale.compact.bold())
    }.foregroundStyle(blocked ? t.quiet : t.action).iconHit("問模型，先預覽").paper(t.card, 13)
  }
  @ViewBuilder var ask: some View {
    #if os(iOS)
      Menu {
        ForEach(["local", "openai", "anthropic"], id: \.self) { to in
          Button("預覽\(to=="local" ? "":"給 ")\(speaker(to))") {
            typing = false
            d.prepare(to, refs: d.replyIDs, work: d.work)
          }.disabled(to != "local" && (d.local || bookmark))
        }
      } label: {
        prompt
      }.accessibilityLabel("預覽本機記憶或詢問模型").disabled(blocked)
    #else
      prompt
    #endif
  }
  var paste: some View {
    let ticket = d.ticket
    return PasteTarget { [weak d] text in
      d?.receive(text, with: ticket)
    }.frame(width: 44, height: 44)
  }
  var body: some View {
    VStack(spacing: 6) {
      if waiting {
        HStack {
          ProgressView()
          Text(d.loading ? "核對原句中，尚未送出" : "等待回覆中")
        }.font(TypeScale.caption)
      } else if let id = target {
        let targetText = d.rows.first { $0.eventID == id }?.text ?? "原句已移除"
        let reason = d.old.isEmpty ? (d.kind == "dissent" ? "提出異議" : "引用") : "更新 \(d.old.count) 項決定"
        HStack {
          Text(verbatim: "\(reason) · \(targetText)").font(TypeScale.caption.bold()).lineLimit(2).foregroundStyle(
            t.action)
          Spacer()
          Button {
            d.kind = "note"
            d.replyIDs = []
            d.old = []
          } label: {
            Image(systemName: "xmark").iconHit("取消引用，保留文字")
          }
        }.padding(.leading, 10).paper(t.wash, 12)
      }
      if d.kind == "dissent" && d.replyIDs.isEmpty {
        Text("請先從一項決定點「提異議」。").font(TypeScale.caption)
      }
      if d.local || bookmark || d.work || d.kind != "note" {
        Text(
          [kind, (d.local || bookmark) ? "只留本機" : "", d.work ? "工作證據模式" : ""].filter { !$0.isEmpty }.joined(
            separator: " · ")
        )
        .font(TypeScale.caption).foregroundStyle(t.quiet).frame(maxWidth: .infinity, alignment: .leading)
      }
      if font.isAccessibilitySize {
        field
        HStack {
          add
          paste
          Spacer()
          save
          ask
        }
      } else {
        HStack(spacing: 4) {
          add
          paste
          field.frame(minWidth: 72)
          save
          ask
        }
      }
    }.padding(.horizontal, 8).padding(.vertical, 8)
      .background { if opaque { t.canvas } else { RoundedRectangle(cornerRadius: 24).fill(.regularMaterial) } }
      .overlay(RoundedRectangle(cornerRadius: 24).stroke(t.quiet.opacity(0.20), lineWidth: 0.6))
      .padding(.horizontal, 8).padding(.vertical, 6)
  }
}
