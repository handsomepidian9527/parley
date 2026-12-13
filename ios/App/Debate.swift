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
            ui.filter = ""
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
              ui.filter = ""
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
            ui.filter = ""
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
              ui.filter = ""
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
    row.str("source") == "owner" && !["current", "conflict", "history", "foreign", "dissent"].contains(row.status)
  }
  var links: [String] {
    if row.status == "ask", d.rows.contains(where: { $0.str("parent") == row.eventID && $0.status == "answer" }) {
      return []
    }
    var ids = row.replaced + row.related
    if row.status == "answer", !row.str("parent").isEmpty {
      let ask = d.rows.first { $0.eventID == row.str("parent") }
      ids += (ask?.related.isEmpty == false ? ask?.related : nil) ?? [row.str("parent")]
    }
    return ids.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
  }
  var tag: String {
    if row.status == "answer"
      && links.contains(where: { id in d.rows.contains { $0.eventID == id && $0.status == "answer" } })
    {
      return "挑戰"
    }
    return labels[row.status] ?? "紀錄"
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
      Text(row.author).font(TypeScale.small.weight(.semibold)).foregroundStyle(color)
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
  @ViewBuilder var actions: some View {
    if ["current", "conflict"].contains(row.status) {
      HStack(spacing: 20) {
        Button {
          ui.reply(d, row, "decision")
        } label: {
          Text(row.status == "conflict" ? "同範圍裁決" : "更新決定").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        Button {
          ui.reply(d, row, "dissent")
        } label: {
          Text("提異議").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
      }.font(TypeScale.small.bold()).foregroundStyle(t.action).buttonStyle(.plain)
    } else if row.status == "answer" && !row.mask && !privateLink(row.text) {
      let other = row.str("author") == "openai" ? "anthropic" : "openai"
      Button {
        d.prepare(other, refs: [row.eventID], question: "請挑戰這個回答，保留原先反對的理由。")
      } label: {
        Label("請 \(speaker(other)) 挑戰 · 先預覽", systemImage: "arrow.triangle.2.circlepath").font(TypeScale.caption.bold())
          .frame(minHeight: 44).contentShape(Rectangle()).foregroundStyle(t.action)
      }.buttonStyle(.plain).disabled(d.loading || d.sending)
    } else if row.str("kind") == "bookmark", let url = web(row.text) {
      Button {
        ui.link = url
      } label: {
        Text("開啟 \(url.host(percentEncoded:true) ?? "")").frame(minHeight: 44).contentShape(Rectangle())
      }.font(TypeScale.small.bold()).foregroundStyle(t.action).buttonStyle(.plain)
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
          ui.filter = ""
          d.jump(id)
        }
      }
      Text(verbatim: row.text).font(["current", "conflict"].contains(row.status) ? TypeScale.key : TypeScale.body)
        .foregroundStyle(row.status == "history" ? t.quiet : t.ink).lineSpacing(3).textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true).padding(.bottom, 6)
      if row.mask { Label("只留本機", systemImage: "lock.fill").font(TypeScale.caption).foregroundStyle(t.quiet) }
      actions
    }.padding(.horizontal, 15).padding(.bottom, 6).paper(own ? t.wash : t.card)
      .overlay(RoundedRectangle(cornerRadius: 18).stroke(marked ? t.action : Color.clear, lineWidth: 3))
      .padding(.leading, own ? 40 : 0).padding(.trailing, own ? 0 : row.status == "note" ? 22 : 0)
      .contextMenu { more }
  }
}

struct EmptyRoom: View {
  @ObservedObject var d: Desk
  var body: some View {
    VStack(spacing: 12) {
      Blank(symbol: "bubble.left.and.bubble.right", title: "第一句，想留下什麼？", detail: "先記下一句決定，再聽聽不同意見。\n收錄不會把內容送給模型。")
      MainAction("用三句範例試試", disabled: !d.input.isEmpty, action: d.sample)
      Text("範例會加入這間房，可逐句刪除。").font(TypeScale.caption).multilineTextAlignment(.center)
    }.padding(.horizontal, 20)
  }
}

#if os(iOS)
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
                  EmptyRoom(d: d).padding(.top, 36)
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
