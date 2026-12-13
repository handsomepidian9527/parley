import SwiftUI

struct Board: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var body: some View {
    let heads = d.here.heads
    let issues = d.here.dissent.reversed()
    let conflict = heads.count > 1
    let color = conflict ? t.concern : t.verdict
    if !heads.isEmpty || !issues.isEmpty {
      VStack(alignment: .leading, spacing: 4) {
        HStack(alignment: .top, spacing: 8) {
          Button {
            if let head = heads.last { d.jump(head.eventID) } else { ui.expanded.toggle() }
          } label: {
            VStack(alignment: .leading, spacing: 6) {
              Label(
                conflict ? "尚待裁決 · \(heads.count) 項" : heads.isEmpty ? "尚無決定" : "現行決定",
                systemImage: conflict ? "arrow.triangle.branch" : "checkmark.seal.fill"
              )
              .font(TypeScale.caption.bold()).foregroundStyle(color)
              if let head = heads.last {
                Text(verbatim: conflict ? "查看並列決定，分範圍裁決" : head.text).font(TypeScale.key).lineLimit(2)
              }
            }.rowHit()
          }.buttonStyle(.plain).accessibilityHint("定位決定原文")
          Button {
            ui.expanded.toggle()
          } label: {
            Image(systemName: ui.expanded ? "chevron.up" : "chevron.down").foregroundStyle(t.quiet).iconHit(
              ui.expanded ? "收合摘要" : "展開所有決定與異議")
          }.buttonStyle(.plain)
        }.padding(.top, 12)
        if let head = heads.last, !conflict {
          if let prior = head.replaced.first {
            let before = d.rows.first { $0.eventID == prior }
            Button {
              d.jump(prior)
            } label: {
              HStack(spacing: 7) {
                Image(systemName: "arrow.turn.down.right")
                Text(verbatim: "取代「\(before?.text ?? "原句已移除")」").lineLimit(1)
                Spacer(minLength: 0)
              }.font(TypeScale.caption).foregroundStyle(t.quiet).rowHit()
            }.buttonStyle(.plain).disabled(before == nil)
          }
        }
        if let first = issues.first {
          Divider()
          Button {
            d.jump(first.eventID)
          } label: {
            HStack(spacing: 7) {
              Image(systemName: "bubble.left.fill").foregroundStyle(t.concern)
              VStack(alignment: .leading, spacing: 3) {
                let original = d.rows.first { $0.eventID == first.related.first }
                let against = original.map { "反對「" + $0.text + "」" } ?? "有異議 · 原句已移除"
                Text(verbatim: first.author + " " + against).lineLimit(2).font(TypeScale.caption.bold())
                  .foregroundStyle(t.concern)
                Text(verbatim: first.text).lineLimit(2).font(TypeScale.small)
              }
              Spacer(minLength: 0)
              if issues.count > 1 { Text("+\(issues.count-1)").font(TypeScale.caption.bold()) }
              Image(systemName: "chevron.right").font(TypeScale.caption)
            }.rowHit()
          }.buttonStyle(.plain).accessibilityHint("定位這則異議")
        }
        if ui.expanded {
          Divider()
          ForEach(heads + Array(issues), id: \.eventID) { row in
            Button {
              ui.expanded = false
              d.jump(row.eventID)
            } label: {
              Text("\(row.mask ? "本機 · ":"")\(row.author)：\(row.text)").font(TypeScale.small).rowHit()
            }.buttonStyle(.plain)
          }
        }
      }.padding(.horizontal, 16).padding(.bottom, 5).paper(t.card, 20)
        .padding(.horizontal, 16).padding(.vertical, 8)
    }
  }
}

struct Quotation: View {
  @Environment(\.tones) var t
  let title: String, target: Object?, action: () -> Void
  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        Capsule().fill(t.action).frame(width: 3).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text(title == "取代" ? "取代先前決定" : "\(title) \(target?.author ?? "")").font(TypeScale.caption.bold())
            .foregroundStyle(t.action)
          Text(verbatim: target?.text ?? "這句已刪除或尚未匯入").lineLimit(2).font(TypeScale.small).foregroundStyle(t.ink)
        }
        Spacer(minLength: 0)
        if target != nil { Image(systemName: "arrow.up.left").font(TypeScale.caption.bold()).foregroundStyle(t.action) }
      }.padding(.horizontal, 10).padding(.vertical, 8).rowHit().paper(t.wash, 11).fixedSize(
        horizontal: false, vertical: true)
    }.buttonStyle(.plain).disabled(target == nil).accessibilityHint(target == nil ? "原句不存在" : "跳到原句")
  }
}

struct Entry: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let row: Object
  var marked = false
  var own: Bool {
    !row.helper && row.str("source") == "owner"
      && !["current", "conflict", "history", "foreign", "dissent"].contains(row.status)
  }
  var links: [String] {
    if row.status == "ask", !row.mask,
      d.rows.contains(where: { $0.str("parent") == row.eventID && $0.status == "answer" })
    {
      return []
    }
    var ids = row.replaced + row.related
    if row.status == "answer", !row.str("parent").isEmpty {
      let ask = d.rows.first { $0.eventID == row.str("parent") }
      ids += (ask?.mask == false && ask?.related.isEmpty == false ? ask?.related : nil) ?? [row.str("parent")]
    }
    return ids.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
  }
  // A matching answer is another point of view, not a challenge or a vote.
  var comparison: (String, Object)? {
    guard row.status == "answer", row.mask, row.str("source") == "model" else { return nil }
    let asks = d.rows.filter {
      $0.roomKey == row.roomKey && $0.status == "ask" && $0.mask && $0.str("source") == "owner"
        && $0.text.hasPrefix("助手：")
    }
    guard let mine = asks.first(where: { $0.eventID == row.str("parent") }),
      mine.related.allSatisfy({ id in d.rows.contains { $0.eventID == id && $0.roomKey == row.roomKey } })
    else { return nil }
    let topic = mine.text.drop { !$0.isNewline }
    guard topic.hasPrefix("\n請獨立審查這個問題：") else { return nil }
    var titles = [String: String]()
    for ask in asks where ask.related == mine.related && ask.text.drop(while: { !$0.isNewline }) == topic {
      titles[ask.eventID] = String(ask.text.prefix { !$0.isNewline })
    }
    for answer in d.rows.reversed() where answer.roomKey == row.roomKey && answer.status == "answer" && answer.mask {
      guard let title = titles[answer.str("parent")], answer.str("source") == "model" else { continue }
      if answer.author != row.author || title != titles[row.str("parent")] { return (title, answer) }
    }
    return nil
  }
  var tag: String {
    if row.status == "answer"
      && links.contains(where: { id in d.rows.contains { $0.eventID == id && $0.status == "answer" } })
    {
      return "挑戰"
    }
    return row.helper ? "本房角色" : labels[row.status] ?? "紀錄"
  }
  @ViewBuilder var more: some View {
    if !row.mask && !privateLink(row.text) { Button("引用這句提問") { ui.reply(d, row, "note") } }
    if row.str("kind") == "decision" && row.status != "foreign" {
      Button("提出異議") { ui.reply(d, row, "dissent") }
    }
    Button("刪除原文", role: .destructive) { ui.deleting = row.eventID }.disabled(d.sending)
  }
  var header: some View {
    let (symbol, color) = t.speaker(row)
    return HStack(spacing: 7) {
      if !own {
        Image(systemName: symbol).font(TypeScale.small.bold()).foregroundStyle(color).accessibilityHidden(true)
      }
      Text(row.author).font(TypeScale.small.weight(.semibold)).foregroundStyle(color).layoutPriority(row.mask ? 1 : 0)
      Text(tag).font(TypeScale.caption.bold())
        .foregroundStyle(
          ["dissent", "conflict"].contains(row.status) ? t.concern : row.status == "current" ? t.verdict : t.quiet)
      Spacer(minLength: 0)
      Text(row.clock).font(TypeScale.compact).foregroundStyle(t.quiet)
      #if os(iOS)
        Menu {
          more
        } label: {
          dots
        }.accessibilityLabel("\(row.author)這句的其他動作")
      #else
        dots
      #endif
    }
  }
  var dots: some View { Image(systemName: "ellipsis").foregroundStyle(t.quiet).iconHit("更多動作") }
  func action(_ title: String, _ tap: @escaping () -> Void) -> some View {
    Button(action: tap) { Text(title).iconHit(title) }.buttonStyle(.plain)
  }
  @ViewBuilder var actions: some View {
    if row.helper {
      let ready = d.kind == "note" && !d.local && !d.work && d.old.isEmpty && !privateLink(d.input)
      Text(ready ? "輸入問題，可選一句引文。逐次核對，不帶其他問答。" : "請用普通筆記。私人、連結或工作草稿不派送。")
        .font(TypeScale.caption).foregroundStyle(t.quiet)
      HStack {
        ForEach(["openai", "anthropic"], id: \.self) { to in
          action("預覽給 \(speaker(to))") { d.prepare(to, helper: row.eventID) }
            .font(TypeScale.caption.bold()).foregroundStyle(t.action)
        }
      }.disabled(!ready || d.input.isEmpty || d.loading || d.sending)
    } else if ["current", "conflict"].contains(row.status) {
      HStack(spacing: 20) {
        action(row.status == "conflict" ? "同範圍裁決" : "更新決定") { ui.reply(d, row, "decision") }
        action("提異議") { ui.reply(d, row, "dissent") }
      }.font(TypeScale.small.bold()).foregroundStyle(t.action)
    } else if row.status == "answer" && !row.mask && !privateLink(row.text) {
      let other = row.str("author") == "openai" ? "anthropic" : "openai"
      Button {
        d.prepare(other, refs: [row.eventID], question: "請挑戰這個回答，保留原先反對的理由。")
      } label: {
        Label("請 \(speaker(other)) 挑戰 · 先預覽", systemImage: "arrow.triangle.2.circlepath").font(TypeScale.caption.bold())
          .frame(minHeight: 44).contentShape(Rectangle()).foregroundStyle(t.action)
      }.buttonStyle(.plain).disabled(d.loading || d.sending)
    } else if row.str("kind") == "bookmark", let url = web(row.text) {
      action("開啟 \(url.host(percentEncoded:true) ?? "")") { ui.link = url }.font(TypeScale.small.bold())
        .foregroundStyle(t.action)
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      header
      ForEach(links, id: \.self) { id in
        Quotation(
          title: row.replaced.contains(id) ? "取代" : row.status == "dissent" ? "反駁" : "回應",
          target: d.rows.first { $0.eventID == id }
        ) {
          d.jump(id)
        }
      }
      Text(verbatim: row.text).font(["current", "conflict"].contains(row.status) ? TypeScale.key : TypeScale.body)
        .foregroundStyle(row.status == "history" ? t.quiet : t.ink).lineSpacing(3).textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true).padding(.bottom, 6)
      if let (role, peer) = comparison {
        let label = role.count > 22 ? String(role.prefix(22)) + "…" : role
        Quotation(title: "同題最近另一答 · \(label) ·", target: peer) { d.jump(peer.eventID) }
      }
      if row.mask && !row.helper {
        Label(["ask", "answer"].contains(row.status) ? "紀錄不再轉送" : "只留本機", systemImage: "lock.fill").font(
          TypeScale.caption
        ).foregroundStyle(t.quiet)
      }
      actions
    }.padding(.horizontal, 15).padding(.bottom, 6).paper(own ? t.wash : t.card)
      .overlay(RoundedRectangle(cornerRadius: 18).stroke(marked ? t.action : Color.clear, lineWidth: 3))
      .padding(.leading, own ? 40 : 0).padding(.trailing, own ? 0 : row.status == "note" ? 22 : 0)
      .contextMenu { more }
  }
}

// The same two speech turns as the original icon, without repeating the app tile.
struct Counterpoint: Shape {
  func path(in r: CGRect) -> Path {
    let scale = min(r.width, r.height) / 1024
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: r.minX + scale * x, y: r.minY + scale * y)
    }
    var p = Path()
    p.move(to: point(181, 558))
    p.addCurve(to: point(745, 273), control1: point(138, 231), control2: point(503, 53))
    p.addCurve(to: point(592, 430), control1: point(707, 366), control2: point(661, 405))
    p.addLine(to: point(404, 502))
    p.addCurve(to: point(186, 738), control1: point(310, 539), control2: point(262, 678))
    p.addQuadCurve(to: point(174, 719), control: point(164, 751))
    p.addQuadCurve(to: point(181, 558), control: point(194, 629))
    p.closeSubpath()
    return p
  }
}
struct EmptyRoom: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var body: some View {
    VStack(spacing: 12) {
      ZStack {
        Counterpoint().fill(t.action)
        Counterpoint().fill(t.verdict).rotationEffect(.degrees(180))
      }.frame(width: 68, height: 68).accessibilityHidden(true)
      Text("第一句，想留下什麼？").font(TypeScale.title).accessibilityAddTraits(.isHeader)
      Text("先寫下想法，按「收錄」才會儲存。\n不會自動傳給模型。")
        .font(TypeScale.small).foregroundStyle(t.quiet).multilineTextAlignment(.center).lineSpacing(4)
      MainAction(ui.canBegin(d) ? "寫下第一個決定" : "繼續輸入", disabled: d.loading || d.sending) {
        ui.firstDecision(d)
      }.padding(.top, 14)
      Button(action: d.sample) {
        Label("試看三句範例", systemImage: "play.circle").font(TypeScale.body.bold())
          .foregroundStyle(t.action).frame(minHeight: 44).contentShape(Rectangle())
      }.buttonStyle(.plain).disabled(d.loading || d.sending)
      Text("範例只在本機顯示，不會加入房間。").font(TypeScale.caption).foregroundStyle(t.quiet)
        .multilineTextAlignment(.center)
    }.padding(.horizontal, 16)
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
      Label("只在本機試看，不會加入房間", systemImage: "lock").font(TypeScale.caption).foregroundStyle(t.quiet)
      Text("B 當時反對的是哪一天？").font(TypeScale.key).accessibilityAddTraits(.isHeader)
      ForEach(example.rows.reversed(), id: \.eventID) { row in
        let source = row.eventID == example.original
        let marked = source && found
        VStack(alignment: .leading, spacing: 7) {
          HStack {
            Text(row.author).font(TypeScale.small.bold()).foregroundStyle(row.status == "dissent" ? t.partner : t.ink)
            Spacer()
            Text(labels[row.status] ?? "").font(TypeScale.caption.bold()).foregroundStyle(
              row.status == "current" ? t.verdict : row.status == "dissent" ? t.concern : t.quiet)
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

#if os(iOS)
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
        }.navigationTitle("三句範例").navigationBarTitleDisplayMode(.inline)
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
      }
    }
  }
  struct CanvasRoom: View {
    @Environment(\.tones) var t
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.dynamicTypeSize) var type
    @AccessibilityFocusState private var focused: String?
    @ObservedObject var d: Desk
    @ObservedObject var ui: HomeState
    var body: some View {
      GeometryReader { geo in
        let inline = type.isAccessibilitySize || geo.size.height < 520 || ui.expanded
        let matches = d.rows.reversed().filter {
          ui.filter.isEmpty || ($0.text + $0.author).localizedCaseInsensitiveContains(ui.filter)
        }
        ScrollViewReader { proxy in
          VStack(spacing: 0) {
            if !inline { Board(d: d, ui: ui) }
            ScrollView {
              if inline { Board(d: d, ui: ui) }
              LazyVStack(alignment: .leading, spacing: 12) {
                if d.rows.isEmpty {
                  EmptyRoom(d: d, ui: ui).padding(.top, 36)
                } else if matches.isEmpty {
                  Blank(symbol: "magnifyingglass", title: "沒找到原句", detail: "清除搜尋，或改用作者名稱。")
                }
                ForEach(matches, id: \.eventID) { row in
                  Entry(d: d, ui: ui, row: row, marked: d.focus == row.eventID).accessibilityElement(children: .contain)
                    .accessibilityFocused($focused, equals: row.eventID).id(row.eventID)
                }
              }.padding(.horizontal, 16).padding(.vertical, 8)
            }.scrollDismissesKeyboard(.interactively)
              .searchable(text: $ui.filter, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "找原句或作者")
          }.safeAreaInset(edge: .bottom, spacing: 0) { Composer(d: d, ui: ui) }
            // One place to clear a stale filter before any source or result jump.
            .task(id: d.jumpID) {
              guard let target = d.focus else { return }
              let request = d.jumpID
              ui.filter = ""
              focused = nil
              try? await Task.sleep(for: .milliseconds(120))
              guard !Task.isCancelled, d.jumpID == request else { return }
              withAnimation(reduce ? nil : .easeInOut(duration: 0.23)) { proxy.scrollTo(target, anchor: .center) }
              try? await Task.sleep(for: .milliseconds(reduce ? 30 : 270))
              guard !Task.isCancelled, d.jumpID == request else { return }
              focused = target
              try? await Task.sleep(for: .seconds(1.8))
              if !Task.isCancelled && d.jumpID == request { d.focus = nil }
            }.sensoryFeedback(.selection, trigger: d.jumpID)
        }.background(t.canvas)
      }
    }
  }
#endif
