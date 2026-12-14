import SwiftUI

struct Quotation: View {
  @Environment(\.tones) var t
  let title: String, target: Object?, action: () -> Void
  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        Capsule().fill(t.marker).frame(width: 1.5).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text(title == "取代" ? "取代先前決定" : title == "反對" ? "反對這句" : "\(title) \(target?.author ?? "")").font(
            TypeScale.caption.bold()
          )
          .foregroundStyle(t.action)
          Text(verbatim: target?.text ?? "這句已刪除或尚未匯入").lineLimit(2).font(TypeScale.small).foregroundStyle(t.ink)
        }
        Spacer(minLength: 0)
        if target != nil { Image(systemName: "arrow.up.left").font(TypeScale.caption.bold()).foregroundStyle(t.action) }
      }.padding(.horizontal, 10).padding(.vertical, 7).rowHit().paper(t.wash, 11, raised: false).fixedSize(
        horizontal: false, vertical: true)
    }.buttonStyle(.plain).disabled(target == nil).accessibilityHint(target == nil ? "原句不存在" : "跳到原句")
  }
}

extension Desk {
  // A matching answer is another point of view, not a challenge or a vote.
  func comparison(_ row: Object) -> (role: String, peer: Object, mine: String, topic: String)? {
    guard line == nil, book.room.roomKey == row.roomKey, row.status == "answer", row.mask, row.str("source") == "model"
    else { return nil }
    let asks = rows.filter {
      $0.roomKey == row.roomKey && $0.status == "ask" && $0.mask && $0.str("source") == "owner"
        && $0.text.hasPrefix("助手：")
    }
    guard let mine = asks.first(where: { $0.eventID == row.str("parent") }),
      mine.related.allSatisfy({ id in rows.contains { $0.eventID == id && $0.roomKey == row.roomKey } })
    else { return nil }
    let topic = mine.text.drop { !$0.isNewline }
    guard topic.hasPrefix("\n請獨立審查這個問題：") else { return nil }
    var titles = [String: String]()
    for ask in asks where ask.related == mine.related && ask.text.drop(while: { !$0.isNewline }) == topic {
      titles[ask.eventID] = String(ask.text.prefix { !$0.isNewline })
    }
    for answer in rows.reversed() where answer.roomKey == row.roomKey && answer.status == "answer" && answer.mask {
      guard let title = titles[answer.str("parent")], answer.str("source") == "model" else { continue }
      if let mine = titles[row.str("parent")], answer.author != row.author || title != mine {
        return (title, answer, mine, String(topic.dropFirst("\n請獨立審查這個問題：".count)))
      }
    }
    return nil
  }
}

// An opening retains local IDs, a random order and (for groups) a weak readback, not the answers.
@MainActor final class ReadingPair: ObservableObject, Identifiable {
  let room: String, source: String, peer: String, reverse: Bool
  @Published var shown = false
  init(room: String, source: String, peer: String, reverse: Bool = .random()) {
    (self.room, self.source, self.peer, self.reverse) = (room, source, peer, reverse)
  }
  typealias Value = (question: String, replies: [(by: String, text: String)])
  var title = "同題盲讀"
  var checked: ((Desk) -> Value?)?
  func resolve(_ d: Desk) -> Value? {
    if let checked {
      guard let read = checked(d) else { return nil }
      return (read.question, reverse ? read.replies.reversed() : read.replies)
    }
    guard d.book.room.roomKey == room, d.register.reports[source] == nil, d.register.reports[peer] == nil,
      let row = d.rows.first(where: { $0.eventID == source }),
      let pair = d.comparison(row), pair.peer.eventID == peer
    else { return nil }
    let a = (row.author + " · " + pair.mine, row.text)
    let b = (pair.peer.author + " · " + pair.role, pair.peer.text)
    return (pair.topic, reverse ? [b, a] : [a, b])
  }
}

struct ReadingPanel: View {
  @ObservedObject var d: Desk
  @ObservedObject var pair: ReadingPair
  @AccessibilityFocusState(for: .voiceOver) private var revealed: Bool
  @Environment(\.tones) var t
  @Environment(\.dismiss) var dismiss
  var body: some View {
    VStack(spacing: 0) {
      SheetTitle(name: pair.title) { dismiss() }
      Viewport {
        if let reading = pair.resolve(d) {
          VStack(alignment: .leading, spacing: 17) {
            Text(verbatim: reading.question).font(TypeScale.key).accessibilityAddTraits(.isHeader)
            Text(pair.shown ? "署名已揭曉。順序不變，不會自動拍板。" : "只隱去署名。原文可能自述身分；本次順序隨機，揭曉時不換位。")
              .font(TypeScale.small).foregroundStyle(t.quiet).lineSpacing(3)
              // Headless ImageRenderer drops this text if asked for a live VoiceOver focus target.
              #if os(iOS) || PARLEY_MAC
                .accessibilityFocused($revealed)
              #endif
            ForEach(0..<2, id: \.self) { i in
              let item = reading.replies[i]
              VStack(alignment: .leading, spacing: 9) {
                Text(verbatim: (i == 0 ? "回答 A" : "回答 B") + (pair.shown ? " · " + item.by : ""))
                  .font(TypeScale.small.bold()).accessibilityAddTraits(.isHeader)
                Text(verbatim: item.text).lineSpacing(5)
              }.padding(16).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
            }
            if !pair.shown { MainAction("揭曉兩位作者") { pair.shown = true } }
          }.padding(18)
        } else {
          Blank(symbol: "text.magnifyingglass", title: "這組回答已無法對讀", detail: "原句或配對已變更。請回議室重新查看。")
        }
      }.id(pair.shown).onChange(of: pair.shown) { _, shown in revealed = shown }
    }.background(t.canvas)
  }
}

struct DemoTimeline: View {
  @Environment(\.tones) var t
  @AccessibilityFocusState private var focused: String?
  let example: Walkthrough
  var found: Bool
  let reveal: () -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Label("只在本機試看，不會加入議室", systemImage: "lock").font(TypeScale.caption).foregroundStyle(t.quiet)
      Text("B 當時反對的是哪一天？").font(TypeScale.key).accessibilityAddTraits(.isHeader)
      ForEach(example.rows.reversed(), id: \.eventID) { row in
        let source = row.eventID == example.original
        let marked = source && found
        VStack(alignment: .leading, spacing: 7) {
          HStack {
            Text(row.author).font(TypeScale.small.bold()).foregroundStyle(row.status == "dissent" ? t.quiet : t.ink)
            Spacer()
            Text(labels[row.status] ?? "").font(TypeScale.caption.bold()).foregroundStyle(
              ["current", "dissent"].contains(row.status) ? t.ink : t.quiet)
          }
          if !source {
            Quotation(
              title: row.status == "dissent" ? "反駁" : "取代",
              target: example.rows.first { $0.eventID == example.original }, action: reveal)
          }
          Text(row.text).font(row.status == "current" ? TypeScale.key : TypeScale.body)
          if marked {
            Label("這才是當時反對的原句。", systemImage: "arrow.turn.up.left")
              .font(TypeScale.caption.bold()).foregroundStyle(t.action)
          }
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).paper(marked ? t.wash : t.card)
          .overlay(RoundedRectangle(cornerRadius: 18).stroke(marked ? t.action : Color.clear, lineWidth: 2))
          #if os(iOS)
            .accessibilityElement(children: .contain).accessibilityFocused($focused, equals: row.eventID).id(
              row.eventID)
          #endif
      }
      MainAction(found ? "再次定位原句" : "找出 B 反對的原句", action: reveal)
    }.padding(16)
      .onChange(of: found) { _, value in if value { focused = example.original } }
  }
}

#if os(iOS) || PARLEY_MAC
  struct DemoPanel: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.tones) var t
    @Environment(\.accessibilityReduceMotion) var reduce
    @ObservedObject var example: Walkthrough
    var body: some View {
      NavigationStack {
        ScrollViewReader { proxy in
          ScrollView {
            DemoTimeline(example: example, found: example.found) {
              example.found = true
              withAnimation(reduce ? nil : .easeInOut(duration: 0.25)) {
                proxy.scrollTo(example.original, anchor: .center)
              }
            }
          }.background(t.canvas)
        }.navigationTitle("三句範例").inlineBar()
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
      }
    }
  }
#endif
