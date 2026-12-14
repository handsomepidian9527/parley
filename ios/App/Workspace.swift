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

private struct PortraitBank: EnvironmentKey {
  static let defaultValue = [String: Data]()
}
extension EnvironmentValues {
  var portraits: [String: Data] {
    get { self[PortraitBank.self] }
    set { self[PortraitBank.self] = newValue }
  }
}
struct Clay: Shape {
  let kind: Int
  func path(in rect: CGRect) -> Path {
    var p = Path()
    func start(_ x: CGFloat, _ y: CGFloat) { p.move(to: CGPoint(x: x, y: y)) }
    func bend(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) {
      p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
    }
    switch kind {
    case 0:
      start(44, 9)
      bend(93, 59, 71, 6, 92, 35)
      bend(52, 91, 95, 82, 75, 92)
      bend(7, 58, 21, 91, 4, 80)
      bend(44, 9, 9, 33, 24, 11)
    case 1:
      start(55, 3)
      bend(61, 7, 58, 2, 60, 4)
      bend(88, 57, 66, 28, 88, 35)
      bend(50, 92, 90, 78, 73, 93)
      bend(11, 58, 26, 92, 9, 79)
      bend(55, 3, 13, 34, 39, 23)
    case 2:
      p.addRoundedRect(
        in: CGRect(x: 7, y: 10, width: 86, height: 80), cornerSize: CGSize(width: 30, height: 30), style: .continuous)
    case 3: p.addEllipse(in: CGRect(x: 13, y: 18, width: 74, height: 74))
    case 4:
      start(4, 55)
      bend(32, 21, 3, 36, 14, 20)
      bend(58, 23, 43, 21, 48, 28)
      bend(96, 47, 77, 11, 95, 25)
      bend(68, 82, 98, 67, 86, 84)
      bend(41, 81, 56, 81, 49, 75)
      bend(4, 55, 20, 95, 4, 79)
    default:
      start(42, 6)
      bend(61, 7, 48, 3, 55, 3)
      bend(92, 39, 74, 15, 85, 28)
      bend(90, 65, 98, 48, 96, 56)
      bend(59, 90, 81, 75, 69, 85)
      bend(36, 88, 52, 94, 44, 93)
      bend(7, 57, 22, 78, 13, 67)
      bend(10, 34, 4, 49, 4, 42)
      bend(42, 6, 19, 22, 33, 11)
    }
    p.closeSubpath()
    return p.applying(
      CGAffineTransform(a: rect.width / 100, b: 0, c: 0, d: rect.height / 100, tx: rect.minX, ty: rect.minY))
  }
}
struct ClayLight: View {
  let palette: Int
  static let pigments = [
    [0xFFFDF7, 0xEDE9E6, 0xB4B4CA, 0x777D98, 0xDCD5E3],
    [0xECF8FF, 0xA5D6FF, 0x568AE8, 0x304EAB, 0x7399D6],
    [0xEAFFF1, 0x8EE6C7, 0x35AB9C, 0x146879, 0x79DCE1],
    [0xFFF7DC, 0xFFCCA1, 0xEC8264, 0xAE454B, 0xFFC193],
    [0xFFF4FF, 0xDBC7FF, 0xA286E6, 0x5E4AAB, 0xBEADFC],
    [0xD5E0F6, 0x9DA9BD, 0x626D8F, 0x2A314B, 0x898FAF],
  ]
  var body: some View {
    GeometryReader { geo in
      let w = geo.size.width
      let c = Self.pigments[palette].map { Tones().pair($0, $0) }
      RadialGradient(
        stops: [
          .init(color: c[0], location: 0), .init(color: c[1], location: 0.38),
          .init(color: c[2], location: 0.68), .init(color: c[3], location: 0.87), .init(color: c[4], location: 1),
        ],
        center: UnitPoint(x: 0.31, y: 0.24), startRadius: 0, endRadius: w * 0.83)
    }
  }
}
struct Sculpture: View {
  let spec: AvatarSpec
  let size: CGFloat
  var body: some View {
    let w = size
    let contour = Clay(kind: spec.shape)
    let y: CGFloat = spec.shape == 3 ? 0.59 : spec.shape == 4 ? 0.51 : 0.55
    ZStack {
      Ellipse().fill(.black.opacity(0.21)).frame(width: w * 0.60, height: w * 0.069).blur(radius: w * 0.036).offset(
        y: w * 0.403)
      ClayLight(palette: spec.palette)
        .overlay {
          RadialGradient(
            colors: [.white.opacity(0.24), .clear], center: UnitPoint(x: 0.68, y: 0.95), startRadius: 0,
            endRadius: w * 0.26)
        }
        .overlay {
          Ellipse().fill(.white.opacity(0.68)).frame(width: w * 0.20, height: w * 0.072).blur(radius: w * 0.023)
            .rotationEffect(.degrees(-31)).offset(
              x: w * -0.181, y: w * (spec.shape == 1 || spec.shape == 3 ? -0.155 : -0.197))
        }
        .clipShape(contour)
        .overlay(contour.strokeBorderEffect(w))
      if spec.shape == 3 {
        ClayLight(palette: spec.palette).frame(width: w * 0.216, height: w * 0.216).clipShape(Circle())
          .shadow(color: .black.opacity(0.20), radius: w * 0.016, y: w * 0.013).offset(x: w * 0.078, y: w * -0.376)
      }
      HStack(spacing: w * 0.155) {
        ForEach(0..<2, id: \.self) { i in
          let ink = Color(red: 0.072, green: 0.09, blue: 0.145)
          if spec.eyes == 2 {
            Path { p in
              p.move(to: CGPoint(x: 0, y: w * 0.07))
              p.addQuadCurve(to: CGPoint(x: w * 0.095, y: w * 0.07), control: CGPoint(x: w * 0.046, y: w * -0.026))
            }.stroke(ink, style: StrokeStyle(lineWidth: w * 0.041, lineCap: .round))
              .frame(width: w * 0.095, height: w * 0.09)
          } else {
            Capsule().fill(LinearGradient(colors: [ink.opacity(0.89), .black], startPoint: .top, endPoint: .bottom))
              .frame(
                width: w * (spec.eyes == 3 ? 0.105 : 0.080),
                height: w * (spec.eyes == 3 ? 0.057 : i == 0 && spec.eyes == 0 ? 0.115 : 0.144)
              )
              .overlay {
                if spec.eyes != 3 && w >= 32 {
                  Circle().fill(.white.opacity(0.68)).frame(width: w * 0.024).offset(x: w * -0.012, y: w * -0.028)
                }
              }
              .rotationEffect(.degrees(spec.eyes == 3 ? (i == 0 ? 12 : -12) : 0))
          }
        }
      }.rotationEffect(.degrees(spec.eyes == 0 ? -9 : 0)).offset(y: w * (y - 0.50))
    }.frame(width: w, height: w)
  }
}
extension Clay {
  func strokeBorderEffect(_ size: CGFloat) -> some View {
    stroke(
      LinearGradient(
        colors: [.white.opacity(0.60), .clear, .black.opacity(0.24)], startPoint: .topLeading, endPoint: .bottomTrailing
      ),
      lineWidth: size * 0.046
    ).blur(radius: size * 0.022).clipShape(self)
  }
}
struct Face: View {
  let member: Member
  var size: CGFloat = 32
  var waiting = false
  static let names = AvatarSpec.shapes
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.portraits) private var pictures
  @ViewBuilder var portrait: some View {
    if let key = member.look.picture, let data = pictures[key], let image = PortraitFile.picture(data) {
      Image(decorative: image, scale: 1).resizable().scaledToFill().frame(width: size, height: size).clipShape(Circle())
    } else {
      Sculpture(spec: member.look, size: size)
    }
  }
  var body: some View {
    Group {
      if waiting && !reduce {
        TimelineView(.animation(minimumInterval: 1.0 / 24)) { tick in
          let wave = CGFloat(sin(tick.date.timeIntervalSinceReferenceDate * 3.4))
          portrait.scaleEffect(1 + wave * 0.037).offset(y: wave * size * 0.057)
        }
      } else {
        portrait
      }
    }.accessibilityHidden(true)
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
        HStack {
          ForEach(d.team.members.filter { d.progress.contains($0.name) }.prefix(3)) { member in
            Face(member: member, size: 26, waiting: true)
          }
          Text("等待回覆 · " + d.progress.joined(separator: "、")).font(TypeScale.caption).foregroundStyle(t.quiet)
        }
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
      HStack(spacing: -6) {
        ForEach(d.team.members.prefix(3)) { Face(member: $0, size: 23, waiting: d.progress.contains($0.name)) }
      }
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
                  Face(member: m, size: 36, waiting: d.progress.contains(m.name))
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
  @ViewBuilder var response: some View {
    let candidates = d.others(row.eventID)
    if !candidates.isEmpty {
      Menu("請其他席位回應") {
        ForEach(candidates) { seat in
          Button("請" + seat.name + "回應（先核對）") { d.relay(.respond(row.eventID, [seat.id])) }
        }
        if candidates.count > 1 {
          Button("其餘全員（先核對）") { d.relay(.respond(row.eventID, candidates.map(\.id))) }
        }
      }
    }
  }
  @ViewBuilder var commands: some View {
    if report != nil, !privateLink(row.text) {
      if report?.forwarded == nil { response }
      Button("引用追問 · 複製到待核對草稿") { ui.quote(d, row) }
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
  @ViewBuilder func forwarded(_ ids: [String]) -> some View {
    ForEach(ids, id: \.self) { id in
      let original = d.rows.first { $0.eventID == id }
      Button {
        d.jump(id)
      } label: {
        VStack(alignment: .leading, spacing: 3) {
          Label("回應 " + (original?.author ?? "已移除的發言"), systemImage: "arrowshape.turn.up.left")
            .foregroundStyle(t.action).font(TypeScale.caption.bold())
          if let original { Text(verbatim: original.text).font(TypeScale.small).lineLimit(2).foregroundStyle(t.quiet) }
        }.padding(.leading, 10).rowHit().overlay(alignment: .leading) { Capsule().fill(t.action).frame(width: 3) }
      }.buttonStyle(.plain).disabled(original == nil)
    }
  }
  @ViewBuilder func relayButton(_ suggestions: [Member]) -> some View {
    if !suggestions.isEmpty {
      let names = suggestions.map { "@" + $0.name }.joined(separator: "、")
      Button {
        d.relay(.recommendation(row.eventID))
      } label: {
        Label("依主持建議點名：" + names + "（先核對）", systemImage: "arrow.turn.down.right")
          .font(TypeScale.small.bold()).foregroundStyle(t.action).fixedSize(horizontal: false, vertical: true).rowHit()
      }.buttonStyle(.plain).disabled(d.sending)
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
      if let ids = report?.forwarded { forwarded(ids) }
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
          if r.forwarded == nil {
            source(r)
          } else {
            #if os(iOS) || PARLEY_MAC
              response.font(TypeScale.caption.bold()).foregroundStyle(t.action).frame(
                minHeight: 44)
            #else
              Label("請其他席位回應", systemImage: "arrow.turn.up.right").font(TypeScale.caption.bold()).foregroundStyle(
                t.action)
            #endif
          }
        }
        if r.leader { relayButton(d.proposed(row.eventID)) }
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
