import SwiftUI

// ImageRenderer cannot paint AppKit's scroll host. Render the same content at a bounded static offset.
struct Viewport<Content: View>: View {
  var horizontal = false
  var bottom = false
  @ViewBuilder var content: () -> Content
  var body: some View {
    #if os(iOS) || PARLEY_MAC
      ScrollView(horizontal ? .horizontal : .vertical, showsIndicators: !horizontal, content: content)
    #else
      GeometryReader { geo in
        content().fixedSize(horizontal: horizontal, vertical: !horizontal)
          .frame(
            width: geo.size.width, height: geo.size.height,
            alignment: horizontal ? .leading : bottom ? .bottomLeading : .topLeading
          ).clipped()
      }
    #endif
  }
}

struct Face: View {
  let member: Member
  var size: CGFloat = 32
  static let names = ["夜梟", "赤狐", "芽芽", "金蝶", "月兔", "潮鯨"]
  // Cut paper silhouettes, with a crease swept across the left cheek.
  private static let outlines: [[Int]] = [
    [8, 6, 36, 19, 63, 19, 92, 6, 89, 47, 96, 65, 79, 88, 50, 97, 21, 88, 4, 65, 11, 47],
    [5, 10, 32, 24, 50, 21, 70, 25, 93, 3, 88, 47, 99, 61, 80, 73, 50, 97, 21, 73, 1, 61, 12, 47],
    [
      18, 44, 42, 31, 13, 26, 7, 8, 38, 8, 50, 24, 68, 4, 92, 3, 84, 24, 56, 32, 84, 44, 95, 67, 81, 89, 53, 96, 25, 92,
      6, 69,
    ],
    [3, 14, 27, 17, 50, 38, 72, 16, 97, 8, 96, 42, 82, 57, 92, 77, 75, 95, 50, 80, 22, 96, 8, 77, 17, 58, 4, 43],
    [
      13, 70, 16, 55, 25, 46, 17, 8, 31, 3, 46, 43, 55, 42, 68, 4, 82, 9, 74, 47, 89, 61, 85, 82, 65, 96, 32, 94, 16,
      83,
    ],
    [2, 59, 9, 34, 30, 19, 54, 23, 75, 49, 75, 21, 99, 13, 93, 40, 97, 57, 85, 55, 77, 78, 48, 94, 20, 88, 5, 74],
  ]
  var body: some View {
    let i = (0..<6).contains(member.mark) ? member.mark : 5
    let base = [0x3C5FDC, 0xDB5135, 0x08866A, 0xCD740D, 0x8450CF, 0x147895][i]
    let color = Tones().pair(base, base)
    Canvas { g, s in
      g.scaleBy(x: s.width / 100, y: s.height / 100)
      func shape(_ points: [Int]) -> Path {
        var p = Path()
        p.addLines(stride(from: 0, to: points.count, by: 2).map { CGPoint(x: points[$0], y: points[$0 + 1]) })
        p.closeSubpath()
        return p
      }
      let outline = shape(Self.outlines[i])
      g.stroke(outline, with: .color(.white.opacity(0.8)), style: StrokeStyle(lineWidth: 6, lineJoin: .round))
      g.clip(to: outline)
      g.fill(outline, with: .color(color))
      g.fill(shape([0, 0, 100, 0, 0, 78]), with: .color(.white.opacity(0.23)))
      g.fill(shape([100, 20, 100, 100, 28, 100]), with: .color(.black.opacity(0.13)))
      let y = [53, 52, 63, 55, 65, 57][i]
      func oval(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ fill: Color) {
        g.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(fill))
      }
      let paper = Color(red: 1, green: 0.95, blue: 0.81)
      if i == 0 {
        for x in [14, 50] { oval(x, y - 17, 36, 37, paper) }
      } else if i == 1 {
        g.fill(shape([10, 33, 50, 51, 90, 33, 80, 63, 50, 83, 20, 63]), with: .color(paper))
      } else {
        oval(i == 5 ? 9 : 18, y - 18, 64, 41, paper)
      }
      let ink = Color(red: 0.12, green: 0.13, blue: 0.26)
      for x in [28, 60] { oval(x - (i == 5 ? 9 : 0), y - 8, 11, 16, ink) }
      if i == 0 {
        g.fill(shape([42, 66, 57, 66, 50, 78]), with: .color(.yellow))
      } else if i == 1 {
        oval(44, 63, 12, 9, ink)
      } else {
        oval(i == 5 ? 37 : 46, y + 7, 8, 5, color)
      }
    }.frame(width: size, height: size).accessibilityHidden(true)
  }
}

struct Studio: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @Environment(\.tones) var t
  let wide: Bool
  var body: some View {
    VStack(spacing: 0) {
      if ui.speakerID != nil || !ui.filter.isEmpty {
        Button("正在篩選發言 · 顯示全部") { ui.resetFilter() }.buttonStyle(.plain).font(TypeScale.caption).foregroundStyle(
          t.action
        ).rowHit().padding(.horizontal)
      }
      ChatTimeline(d: d, ui: ui, wide: wide)
      if !d.progress.isEmpty {
        Text("等待回覆 · " + d.progress.joined(separator: "、")).font(TypeScale.caption).foregroundStyle(t.quiet)
      }
      MessageBar(d: d, ui: ui).disabled(d.sending || d.loading)
    }.frame(maxWidth: 760, maxHeight: .infinity).frame(maxWidth: .infinity).background(t.paperTone)
      #if os(iOS) || PARLEY_MAC
        .navigationTitle(d.book.room.name).inlineBar()
          #if os(macOS)
            .navigationSubtitle(d.book.room.title)
          #endif
        .toolbar {
          ToolbarItemGroup(placement: .primaryAction) {
            Button {
              ui.seats.toggle()
            } label: {
              SeatBadge(d: d)
            }
            .popover(isPresented: $ui.seats) {
              SeatPicker(d: d, ui: ui).frame(idealWidth: 340, idealHeight: 440).typePage(t)
                #if os(iOS)
                  .presentationCompactAdaptation(.popover)
                #endif
            }
            Button {
              ui.memory.toggle()
            } label: {
              Label("記憶與裁決，\(d.here.dissent.count) 則異議", systemImage: "sidebar.trailing")
            }.keyboardShortcut("i", modifiers: [.command, .option]).help("記憶與裁決")
            if !wide { Button("設定", systemImage: "gearshape") { ui.settings = true } }
          }
        }
        .inspector(isPresented: $ui.memory) {
          MemoryPane(d: d, ui: ui, side: wide).inspectorColumnWidth(min: 270, ideal: 310, max: 450)
        }
      #endif
  }
}
struct SeatBadge: View {
  @ObservedObject var d: Desk
  var body: some View {
    HStack(spacing: 4) {
      HStack(spacing: -6) { ForEach(d.team.members.prefix(3)) { Face(member: $0, size: 23) } }
      Text("\(d.team.members.count) 席").font(TypeScale.caption.bold())
      Image(systemName: "chevron.down").font(TypeScale.compact)
    }.accessibilityLabel("\(d.team.members.count) 席，管理與篩選發言")
  }
}
struct GroupIndex: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var body: some View {
    #if os(iOS) || PARLEY_MAC
      List {
        Button("決策總覽", systemImage: "checkmark.seal") { ui.tab = 1 }
        Button("收件匣", systemImage: "tray") { ui.tab = 2 }.badge(d.inbox.count)
        Section("議室") {
          ForEach(
            d.overview.filter {
              ui.search.isEmpty || ($0.room.label + $0.summary).localizedCaseInsensitiveContains(ui.search)
            }
          ) { item in
            Button {
              ui.visit(d, item.room)
            } label: {
              IndexLine(d: d, item: item)
            }
            .buttonStyle(.plain)
          }
        }
      }.listStyle(.sidebar).navigationTitle("議室").searchable(text: $ui.search, prompt: "專案或拍板")
        .toolbar {
          Button("開新議室", systemImage: "square.and.pencil") { ui.startRoom(d) }
          Button("設定", systemImage: "gearshape") { ui.settings = true }
        }
    #else
      EmptyView()
    #endif
  }
}
struct IndexLine: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  let item: Overview
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(verbatim: item.room.title).font(TypeScale.caption).foregroundStyle(t.quiet)
      Text(verbatim: item.room.name).font(TypeScale.body.bold()).lineLimit(2)
      Text(verbatim: item.summary).font(TypeScale.caption).foregroundStyle(t.quiet).lineLimit(2)
    }.rowHit().padding(9).paper(item.id == d.book.room.roomKey ? t.wash : .clear, 10)
  }
}
struct SeatPicker: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @Environment(\.tones) var t
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      SheetTitle(name: "入席與發言") { ui.seats = false }
      #if os(iOS) || PARLEY_MAC
        TextField("搜尋發言與原句", text: $ui.filter).textFieldStyle(.roundedBorder).padding(.horizontal)
      #else
        Label("搜尋發言與原句", systemImage: "magnifyingglass").foregroundStyle(t.quiet).padding(.horizontal)
      #endif
      Viewport {
        VStack(spacing: 4) {
          Button {
            ui.resetFilter()
          } label: {
            Label("顯示全部", systemImage: "text.bubble").rowHit()
          }
          ForEach(d.team.members) { m in
            Divider()
            HStack {
              Button {
                ui.filter = ""
                ui.speakerID = m.id
                ui.seats = false
              } label: {
                HStack {
                  Face(member: m, size: 36)
                  VStack(alignment: .leading, spacing: 4) {
                    Text(m.name + (d.team.leader == m.id ? " · 主持" : "")).font(TypeScale.small.bold())
                    Text(
                      m.engine.label + " · "
                        + (d.progress.contains(m.name) ? "等待中" : m.engine == .mock ? "本機就緒" : "核對時確認")
                    ).font(TypeScale.caption).foregroundStyle(t.quiet)
                  }.rowHit()
                }
              }.accessibilityHint("只看這席的發言")
              #if os(iOS) || PARLEY_MAC
                Menu {
                  Button("編輯肖像、任務與引擎") { ui.manage(m) }
                  Button(d.team.leader == m.id ? "取消主持" : "設為主持人") {
                    var team = d.team
                    team.leader = team.leader == m.id ? nil : m.id
                    d.attempt { try d.replaceTeam(team) }
                  }
                  Button("移除席位…", role: .destructive) {
                    ui.seats = false
                    ui.removing = m.id
                  }
                } label: {
                  Image(systemName: "ellipsis").iconHit("編輯 " + m.name)
                }.disabled(d.sending)
              #else
                Image(systemName: "ellipsis").iconHit("編輯")
              #endif
            }
          }
        }.padding(.horizontal, 16)
      }
      Button {
        ui.manage()
      } label: {
        Label("增減席位", systemImage: "person.badge.plus").foregroundStyle(t.action).rowHit()
      }.disabled(d.sending).padding(.horizontal)
    }.buttonStyle(.plain).font(TypeScale.small).padding(.bottom, 10)
  }
}
struct ChatTimeline: View {
  @Environment(\.tones) var t
  @Environment(\.accessibilityReduceMotion) var reduce
  @AccessibilityFocusState private var focused: String?
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let wide: Bool
  var body: some View {
    let migrated = Set(d.team.members.map(\.id))
    let rows = d.rows.filter {
      (ui.speakerID == nil || d.register.reports[$0.eventID]?.member.id == ui.speakerID)
        && (!$0.helper || (!migrated.contains($0.eventID) && !ui.filter.isEmpty))
        && (ui.filter.isEmpty || ($0.text + $0.author).localizedCaseInsensitiveContains(ui.filter))
    }
    #if os(iOS) || PARLEY_MAC
      ScrollViewReader { proxy in
        stream(rows)
          .scrollDismissesKeyboard(.interactively)
          .onAppear { if d.focus == nil, let id = rows.last?.eventID { proxy.scrollTo(id, anchor: .bottom) } }
          .task(id: d.jumpID) { await focus(proxy) }
      }.id(d.book.room.roomKey)
    #else
      stream(rows)
    #endif
  }
  func stream(_ rows: [Object]) -> some View {
    Viewport(bottom: true) {
      VStack(alignment: .leading, spacing: 11) {
        if rows.isEmpty {
          if !ui.filter.isEmpty || ui.speakerID != nil {
            Blank(symbol: "magnifyingglass", title: "沒有相符訊息", detail: "改用另一個關鍵字。")
          } else {
            Blank(symbol: "person.3", title: "這輪想請誰看？", detail: "輸入 @ 或從下方選單點名，按 ↑ 先核對。\n模擬席位只在本機報到，不呼叫模型。")
            Button("寫下第一個決定") { ui.firstDecision(d) }.foregroundStyle(t.action).rowHit().buttonStyle(.plain)
            Button("試看三句範例", action: d.sample).buttonStyle(.plain).foregroundStyle(t.action)
          }
        }
        ForEach(rows, id: \.eventID) { row in
          Bubble(d: d, ui: ui, row: row, wide: wide)
            .background(d.focus == row.eventID ? t.wash : .clear, in: RoundedRectangle(cornerRadius: 14))
            #if os(iOS) || PARLEY_MAC
              .accessibilityElement(children: .contain).accessibilityFocused($focused, equals: row.eventID)
            #endif
            .id(row.eventID)
        }
      }.padding(.horizontal, wide ? 24 : 15).padding(.vertical, 18).frame(maxWidth: .infinity, alignment: .leading)
    }
  }
  func focus(_ proxy: ScrollViewProxy) async {
    guard let key = d.focus else { return }
    ui.resetFilter()
    focused = nil
    try? await Task.sleep(for: .milliseconds(110))
    guard !Task.isCancelled else { return }
    withAnimation(reduce ? nil : .easeOut(duration: 0.23)) { proxy.scrollTo(key, anchor: .center) }
    try? await Task.sleep(for: .milliseconds(250))
    guard !Task.isCancelled else { return }
    focused = key
    try? await Task.sleep(for: .seconds(2))
    if !Task.isCancelled { d.focus = nil }
  }
}
struct Bubble: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let row: Object, wide: Bool
  var report: Receipt? { d.register.reports[row.eventID] }
  var own: Bool { (row.str("source") == "owner" || row.str("source") == "link") && row.status != "foreign" }
  @ViewBuilder var commands: some View {
    if let receipt = report, !privateLink(row.text) {
      Button("引用追問 · 複製到待核對草稿") { ui.quote(d, row) }
      if receipt.leader && d.team.leader == receipt.member.id {
        Button("依主持人提案選擇席位…") {
          guard ui.canBegin(d), !d.local, !d.wake, !d.work else {
            d.message = "請先完成目前草稿。"
            return
          }
          ui.quote(d, row)
          d.mentions = d.team.members.filter { $0.id != receipt.member.id }.map(\.id)
        }
      }
      Button("採用為決定草稿") { ui.quote(d, row, decision: true) }
      Button("標記為異議草稿，選擇反對原句…") { ui.quote(d, row, dissent: true) }
    } else if !row.mask {
      Button("引用追問") { ui.reply(d, row, "note") }
    }
    if row.str("kind") == "decision" && row.status != "foreign" {
      if ["current", "conflict"].contains(row.status) {
        Button(row.status == "conflict" ? "只更新這一項" : "更新決定") { ui.reply(d, row, "decision") }
      }
      Button("標記異議") { ui.reply(d, row, "dissent") }
    }
    if row.status == "bookmark", let url = web(row.text) { Button("開啟連結…") { ui.link = url } }
    Button("刪除原文…", role: .destructive) { ui.deleting = row.eventID }
  }
  @ViewBuilder var more: some View {
    #if os(iOS) || PARLEY_MAC
      Menu {
        commands
      } label: {
        Image(systemName: "ellipsis").font(TypeScale.caption).foregroundStyle(t.quiet).iconHit("更多動作")
      }
      .disabled(d.sending).fixedSize()
    #else
      Image(systemName: "ellipsis").font(TypeScale.caption).foregroundStyle(t.quiet).iconHit("更多動作")
    #endif
  }

  @ViewBuilder func source(_ r: Receipt) -> some View {
    let kind = r.leader ? "current" : r.member.duty.contains("風險") ? "dissent" : "history"
    let id = r.quotes.first(where: { r.statuses?[$0] == kind }) ?? r.quotes.first
    if let id, let row = d.rows.first(where: { $0.eventID == id }) {
      let state = r.statuses?[id] ?? ""
      Button {
        d.jump(id)
      } label: {
        HStack(spacing: 7) {
          Capsule().fill(state == "dissent" ? t.concern : state == "current" ? t.verdict : t.quiet).frame(
            width: 2, height: 29)
          VStack(alignment: .leading, spacing: 2) {
            Text("帶入 · " + (labels[state] ?? "原句")).font(TypeScale.compact.bold())
            Text(verbatim: row.text).font(TypeScale.caption).lineLimit(1)
          }
          Image(systemName: "arrow.up.left").font(TypeScale.compact)
        }.foregroundStyle(t.quiet).frame(minHeight: 44).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityHint("回到本次核對時的原句")
    }
  }
  var topic: (String, Color) {
    if let report {
      if report.leader { return ("主持觀點", t.action) }
      if report.member.duty.contains("風險") { return ("風險檢視", t.concern) }
      if report.member.duty.contains("可用性") { return ("體驗觀點", t.partner) }
      return ("席位觀點", t.action)
    }
    if row.status == "dissent" { return ("反對理由", t.concern) }
    if row.status == "current" { return ("現行拍板", t.verdict) }
    return (labels[row.status] ?? "觀點", t.quiet)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: wide ? 4 : 7) {
      HStack(alignment: .center, spacing: 10) {
        if !own { Face(member: report?.member ?? Member(name: row.author, duty: "", mark: 5), size: wide ? 40 : 34) }
        VStack(alignment: .leading, spacing: 3) {
          Text(
            verbatim: row.author + (own && ["note", "ask"].contains(row.status) ? "" : "  ·  " + topic.0)
              + (row.mask && own && row.status != "ask" ? " · 本機" : "")
          ).font(TypeScale.small.bold()).foregroundStyle(
            topic.1)
          if let report {
            Text((report.mock && report.member.engine != .mock ? "模擬 · " : "") + report.member.engine.label).font(
              TypeScale.caption
            ).foregroundStyle(t.quiet)
          }
        }
        Spacer(minLength: 1)
        Text(row.clock).font(TypeScale.compact).foregroundStyle(t.quiet)
        more
      }
      if let names = d.register.mentions[row.eventID] {
        Text(verbatim: names.map { "@" + $0 }.joined(separator: "  ")).font(TypeScale.caption.bold()).foregroundStyle(
          t.action)
      }
      Text(verbatim: row.text).font(TypeScale.body).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
      ForEach(row.replaced + row.related, id: \.self) { key in
        Quotation(
          title: row.status == "dissent" ? "反對" : row.replaced.contains(key) ? "取代" : "引用",
          target: d.rows.first { $0.eventID == key }
        ) { d.jump(key) }
      }
      if let comparison = Entry(d: d, ui: ui, row: row).comparison {
        Quotation(title: "同題最近另一答 · \(comparison.0)", target: comparison.1) { d.jump(comparison.1.eventID) }
      }
      if let r = report {
        HStack(spacing: 10) {
          Button {
            ui.report = row.eventID
          } label: {
            Label(seconds(r.elapsed) + " · 引文與核准", systemImage: "text.quote").font(TypeScale.caption.bold())
              .foregroundStyle(t.action)
              .padding(.horizontal, 10).padding(.vertical, 6).paper(t.wash, 9).frame(minHeight: 44).contentShape(
                Rectangle())
          }.buttonStyle(.plain)
          source(r)
        }
      }
    }
    .padding(.horizontal, own ? 15 : 0).padding(.vertical, own ? (wide ? 6 : 10) : 0)
    .paper(own ? t.wash.opacity(0.7) : .clear, 16)
    .overlay(alignment: .leading) {
      if ["dissent", "current"].contains(row.status) {
        Capsule().fill(topic.1).frame(width: 3).offset(x: own ? 0 : -9)
      }
    }
    .padding(.leading, own ? 25 : 0).padding(.trailing, own ? 0 : 4)
    #if os(iOS) || PARLEY_MAC
      .contextMenu { if !d.sending { commands } }
    #endif
  }
}
func seconds(_ ms: Int) -> String { String(format: "%.1f 秒", Double(ms) / 1000) }
struct MessageBar: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @Environment(\.tones) var t
  @FocusState private var typing: Bool

  var mode: String {
    if d.waking {
      if d.typedRecipients { return "確認點名" }
      if d.mentions.isEmpty, let host = d.team.members.first(where: { $0.id == d.team.leader }) {
        return host.name + " 主持"
      }
      if d.mentions.count == 1 { return d.team.members.first(where: { $0.id == d.mentions.first })?.name ?? "單一席位" }
      if d.mentions.count == d.team.members.count && !d.mentions.isEmpty { return "點名：全員 \(d.mentions.count) 席" }
      return d.mentions.isEmpty ? "點名席位" : "點名：\(d.mentions.count) 席"
    }
    if d.local && d.kind == "note" { return "僅記本機" }
    return (d.local ? "本機 · " : "") + (d.kind == "note" ? "記錄觀點" : labels[d.kind] ?? "本機")
  }
  var reason: Object? {
    d.kind == "decision" ? d.rows.first { $0.status == "dissent" && d.replyIDs.contains($0.eventID) } : nil
  }
  var blocked: Bool {
    (d.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && d.mentions.isEmpty)
      || (d.kind == "dissent" && d.replyIDs.isEmpty)
  }
  var suggestions: some View {
    Viewport {
      VStack(alignment: .leading, spacing: 0) {
        if d.input.hasSuffix("@") && !d.team.members.isEmpty {
          Button {
            d.address(nil)
            typing = true
          } label: {
            Label("全員 \(d.team.members.count) 席", systemImage: "person.3").rowHit()
          }
        }
        ForEach(d.candidates) { m in
          Button {
            d.address(m)
            typing = true
          } label: {
            HStack {
              Face(member: m, size: 29)
              Text(m.name).bold()
              Spacer()
              Text(m.engine.label).foregroundStyle(t.quiet)
            }.rowHit()
          }.accessibilityAddTraits(d.mentions.contains(m.id) ? .isSelected : [])
        }
        if d.candidates.isEmpty { Text("找不到這個席位").rowHit() }
      }.font(TypeScale.small).buttonStyle(.plain)
    }.padding(.horizontal, 12).frame(maxWidth: 340).frame(
      height: CGFloat(max(1, min(4, d.candidates.count + (d.input.hasSuffix("@") ? 1 : 0)))) * 44
    )
    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    .overlay(RoundedRectangle(cornerRadius: 16).stroke(t.quiet.opacity(0.25)))
  }
  var body: some View {
    VStack(spacing: 0) {
      if d.completing {
        suggestions.padding(.horizontal, 12).padding(.bottom, 6).frame(maxWidth: .infinity, alignment: .leading)
      }
      VStack(alignment: .leading, spacing: 4) {
        if let reason {
          HStack {
            VStack(alignment: .leading, spacing: 4) {
              Text(verbatim: "依據反對理由 · " + reason.text).font(TypeScale.caption.bold()).lineLimit(2)
              if let head = d.here.heads.first(where: { $0.status == "current" && $0.mask == d.local }) {
                Toggle(
                  "取代「" + head.text + "」",
                  isOn: Binding(get: { d.old == [head.eventID] }, set: { d.old = $0 ? [head.eventID] : [] })
                )
                .font(TypeScale.caption).toggleStyle(.switch)
              }
              if d.old.isEmpty { Text("另立新案，不取代原有決定").font(TypeScale.caption) }
            }
            Spacer()
            Button {
              d.old = []
              d.replyIDs = []
            } label: {
              Image(systemName: "xmark").iconHit("取消依據")
            }
          }.buttonStyle(.plain)
        } else if d.old.count > 1 {
          HStack {
            Button("裁決同範圍 \(d.old.count) 項 · 檢視原句") { ui.attaching = true }.rowHit()
            Button {
              d.old = []
            } label: {
              Image(systemName: "xmark").iconHit("取消裁決")
            }
          }.buttonStyle(.plain).font(TypeScale.caption.bold()).foregroundStyle(t.action)
        } else if let id = d.old.first ?? d.replyIDs.first {
          HStack {
            Text((d.old.isEmpty ? "引用 · " : "取代 · ") + (d.rows.first { $0.eventID == id }?.text ?? "原句已移除")).lineLimit(
              2)
            Spacer()
            Button {
              d.old = []
              d.replyIDs = []
            } label: {
              Image(systemName: "xmark").iconHit("取消引用")
            }
          }.font(TypeScale.caption.bold()).foregroundStyle(t.action)
        }
        let hint = "寫下觀點，或輸入 @ 點名席位…"
        #if os(iOS) || PARLEY_MAC
          TextField(hint, text: Binding(get: { d.input }, set: { d.typed($0) }), axis: .vertical).lineLimit(1...4)
            .focused($typing).textFieldStyle(.plain)
            .onChange(of: ui.edit) { _, _ in typing = true }
        #else
          Text(verbatim: d.input.isEmpty ? hint : d.input).foregroundStyle(d.input.isEmpty ? t.quiet : t.ink)
        #endif
        HStack(spacing: 1) {
          #if os(iOS) || PARLEY_MAC
            Menu {
              if !d.team.members.isEmpty && !d.local && !d.work && d.old.isEmpty && d.kind == "note" {
                Section("點名") {
                  Button("全員 \(d.team.members.count) 席") { d.address(nil) }
                  ForEach(d.team.members) { m in
                    Button {
                      d.address(m)
                    } label: {
                      Label(
                        m.name + " · " + m.engine.label,
                        systemImage: d.mentions.contains(m.id) ? "checkmark.circle.fill" : "circle")
                    }
                  }
                }
              }
              ForEach(["note", "decision", "dissent", "wake", "pin", "work", "bookmark"], id: \.self) { k in
                Button(
                  ["note": "僅記錄背景", "decision": "拍板為決定", "dissent": "標記為異議", "wake": "點名席位"][k] ?? labels[k] ?? ""
                ) {
                  d.kind = k == "wake" ? "note" : k
                  d.wake = k == "wake"
                  d.background = k == "note"
                  if !d.wake { d.mentions = [] }
                  if k == "dissent" && d.replyIDs.isEmpty { ui.attaching = true }
                }.disabled(reason != nil || !d.old.isEmpty || (k == "wake" && (d.local || d.work)))
              }
              Toggle("只留本機", isOn: $d.local).disabled(d.kind == "bookmark" || reason != nil || !d.old.isEmpty || d.wake)
              Toggle("工作證據模式", isOn: $d.work).disabled(d.wake)
              Button("本機記憶預覽") { d.prepare("local", refs: d.replyIDs, work: d.work) }
              ForEach(["openai", "anthropic"], id: \.self) { name in
                Button("單獨預覽給 " + speaker(name)) { d.prepare(name, refs: d.replyIDs, work: d.work) }.disabled(
                  d.local || d.waking || privateLink(d.input))
              }
              Button("清空草稿", role: .destructive) { d.reset() }
            } label: {
              selector
            }.fixedSize(horizontal: false, vertical: true)
          #else
            selector
          #endif
          let ticket = d.ticket
          PasteTarget { [weak d] text in d?.receive(text, with: ticket) }
          Button {
            ui.attaching = true
          } label: {
            Image(systemName: "paperclip").iconHit("附加原句")
          }.disabled(!d.old.isEmpty || reason != nil)
          Spacer(minLength: 0)
          Button {
            typing = false
            d.submit()
          } label: {
            Image(systemName: "arrow.up").font(.title3.bold()).foregroundStyle(blocked ? t.quiet : t.onAction)
              .frame(width: 38, height: 38).background(blocked ? t.wash : t.action, in: Circle()).iconHit(
                d.waking ? "先核對" : "收錄")
          }.disabled(blocked)
        }.buttonStyle(.plain)
      }.font(TypeScale.small).padding(.horizontal, 13).padding(.top, 12).padding(.bottom, 6).paper(t.card, 19)
        .overlay(RoundedRectangle(cornerRadius: 19).stroke(t.quiet.opacity(0.25)))
        .padding(.horizontal, 12).padding(.bottom, 10)
    }
  }
  var selector: some View {
    HStack(spacing: 4) {
      Text(privateLink(d.input) ? "私人網址" : mode).lineLimit(2)
      Image(systemName: "chevron.down")
    }.font(TypeScale.caption.bold()).foregroundStyle(t.action).padding(.horizontal, 11).padding(.vertical, 7).paper(
      t.wash, 18
    ).frame(minHeight: 44)
  }
}
