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
  // Wide diffuse softbox, a cool occlusion band, then the tabletop's reflected light.
  static let pigments = [
    [0xFFFFFF, 0xF6F6F4, 0xD8DBE0, 0xA6ACB8, 0xD6D9DE],
    [0xE7EEF0, 0xCAD7DE, 0xA0B3BF, 0x748996, 0xB0BFC7],
    [0xE9EEE6, 0xCDD8CB, 0x9FAFA1, 0x74877D, 0xB2BDB2],
    [0xF5EBE2, 0xE6D3C3, 0xCCAC94, 0x9E7C68, 0xD4BBA7],
    [0xEEEAF0, 0xD5D0DC, 0xADA7BB, 0x827B93, 0xC2BCC9],
    [0x8B8D91, 0x606269, 0x393B41, 0x1F2026, 0x505158],
  ]
  var body: some View {
    GeometryReader { geo in
      let w = geo.size.width
      let c = Self.pigments[palette].map { Tones().pair($0, $0) }
      RadialGradient(
        stops: [
          .init(color: c[0], location: 0), .init(color: c[1], location: 0.33),
          .init(color: c[2], location: 0.62), .init(color: c[3], location: 0.84), .init(color: c[4], location: 1),
        ],
        center: UnitPoint(x: 0.35, y: 0.254), startRadius: 0, endRadius: w * 0.78
      )
      .overlay {
        RadialGradient(
          colors: [.white.opacity(0.19), .clear], center: UnitPoint(x: 0.16, y: 0.67), startRadius: 0,
          endRadius: w * 0.32)
      }
      .overlay {
        LinearGradient(
          stops: [
            .init(color: .clear, location: 0.65), .init(color: .black.opacity(0.085), location: 0.83),
            .init(color: .white.opacity(0.19), location: 0.95),
          ], startPoint: .top, endPoint: .bottom)
      }
    }
  }
}

struct Glance: Equatable {
  var lift = 0.0, openness = 1.0, angle = 0.0, scan = 0.0, glow = 0.0
  static func blink(_ cycle: Double, seed: Double) -> Double {
    4 * cycle + 3.5 + 0.5 * sin((cycle + seed) * 23.312)
  }
  static func at(_ time: Double, seed: Double, thinking: Bool) -> Self {
    let phase = time * 1.47 + seed
    if thinking {
      let beat = sin(time * 3.85 + seed)
      return Self(lift: beat * 1.75, openness: 0.83, scan: 0.048 * sin(time * 3.05 + seed), glow: 0.55 + 0.35 * beat)
    }
    let delta = time - blink(floor((time - 1) / 4), seed: seed)
    let eye = delta >= 0 && delta <= 0.12 ? 1 - 0.94 * sin(.pi * delta / 0.12) : 1
    let tilt = max(0, sin(time * 0.43 + seed))
    return Self(lift: 2 * sin(phase), openness: eye, angle: 3 * pow(tilt, 6) * sin(time * 0.93 + seed))
  }
}

private struct AccentPiece: View {
  let spec: AvatarSpec
  let w: CGFloat
  var alloy: Color { spec.palette == 5 ? .white.opacity(0.87) : .black.opacity(0.64) }
  var body: some View {
    switch spec.ornament {
    case 1:
      ZStack {
        Capsule().fill(alloy).frame(width: w * 0.076, height: max(w * 0.011, 0.65))
        HStack(spacing: w * 0.05) {
          ForEach(0..<2, id: \.self) { _ in
            Circle().strokeBorder(alloy, lineWidth: max(0.67, w * 0.011)).frame(width: w * 0.211, height: w * 0.211)
              .overlay(
                Circle().trim(from: 0.56, to: 0.77).stroke(.white.opacity(0.59), lineWidth: w * 0.005).padding(
                  w * 0.005))
          }
        }
      }
    case 2:
      let ring = Ellipse().stroke(Color(red: 0.83, green: 0.73, blue: 0.55), lineWidth: max(w * 0.022, 0.8))
        .frame(width: w * 0.445, height: w * 0.109)
      ring.background { ring.blur(radius: w * 0.028) }.rotationEffect(.degrees(-11)).offset(x: -w * 0.02, y: -w * 0.443)
    case 3:
      Path { p in
        p.move(to: CGPoint(x: 0.5 * w, y: 0))
        for i in 0..<4 {
          let q = CGFloat(i + 1) * CGFloat.pi / 2
          p.addQuadCurve(
            to: CGPoint(x: w * (0.5 + 0.5 * sin(q)), y: w * (0.5 - 0.5 * cos(q))),
            control: CGPoint(x: w * 0.5, y: w * 0.5))
        }
      }.fill(
        LinearGradient(
          colors: [Color(red: 0.97, green: 0.91, blue: 0.79), Color(red: 0.68, green: 0.52, blue: 0.33)],
          startPoint: .top, endPoint: .bottom)
      )
      .frame(width: w, height: w).scaleEffect(0.241).rotationEffect(.degrees(-9)).offset(x: w * 0.319, y: -w * 0.327)
    default: EmptyView()
    }
  }
}
struct Sculpture: View {
  let spec: AvatarSpec
  let size: CGFloat
  @Environment(\.colorScheme) private var scheme
  var pose = Glance()
  var gaze = CGSize.zero
  var y: CGFloat { spec.shape == 3 ? 0.59 : spec.shape == 4 ? 0.51 : 0.55 }
  var eyeInk: Color { spec.palette == 5 ? Color(white: 0.94) : Color(white: 0.119) }
  @ViewBuilder func eyes(_ w: CGFloat) -> some View {
    HStack(spacing: w * (spec.eyes == 3 ? 0.155 : spec.eyes == 2 ? 0.166 : 0.181)) {
      ForEach(0..<2, id: \.self) { i in
        if spec.eyes == 2 {
          Path { p in
            p.move(to: CGPoint(x: 0, y: w * 0.067))
            p.addQuadCurve(to: CGPoint(x: w * 0.095, y: w * 0.067), control: CGPoint(x: w * 0.046, y: w * -0.023))
          }.stroke(eyeInk, style: StrokeStyle(lineWidth: w * 0.037, lineCap: .round))
            .frame(width: w * 0.095, height: w * 0.09)
        } else {
          Capsule().fill(eyeInk)
            .frame(
              width: w * (spec.eyes == 3 ? 0.105 : 0.080),
              height: w * (spec.eyes == 3 ? 0.057 : i == 0 && spec.eyes == 0 ? 0.115 : 0.144)
            )
            .overlay {
              if spec.eyes != 3 && w >= 32 && spec.palette != 5 {
                Circle().fill(.white.opacity(0.38)).frame(width: w * 0.018).offset(x: -w * 0.010, y: -w * 0.030)
              }
            }
            .rotationEffect(.degrees(spec.eyes == 3 ? (i == 0 ? 12 : -12) : 0))
        }
      }
    }.scaleEffect(x: 1, y: pose.openness)
      .rotationEffect(.degrees(spec.eyes == 0 ? -8 : 0))
      .offset(x: w * pose.scan * (spec.ornament == 1 ? 0.52 : 1))
      .overlay { if spec.ornament == 1 { AccentPiece(spec: spec, w: w) } }
      .offset(x: gaze.width * w * 0.087, y: w * (y - 0.50 + 0.051 * gaze.height))
  }
  var body: some View {
    let w = size
    let clay = Clay(kind: spec.shape)
    ZStack {
      Ellipse().fill(.black.opacity(0.14)).frame(width: w * 0.74, height: w * 0.07)
        .blur(radius: w * 0.051).offset(y: w * 0.424)
      Ellipse().fill(.black.opacity(0.16)).frame(width: w * 0.49, height: w * 0.041)
        .blur(radius: w * 0.021).offset(y: w * 0.421)
      ZStack {
        if pose.glow > 0 {
          let light = scheme == .light
          let glowInk = ClayLight.pigments[spec.palette][light ? 3 : 1].paint
          clay.fill(glowInk.opacity((light ? 0.54 : 0.43) * pose.glow))
            .scaleEffect(1.105).blur(radius: w * 0.125)
        }
        ClayLight(palette: spec.palette)
          .overlay {
            clay.stroke(
              LinearGradient(
                colors: [.white.opacity(0.56), .clear, .black.opacity(0.37)], startPoint: .topLeading,
                endPoint: .bottomTrailing), lineWidth: w * 0.145
            )
            .blur(radius: w * 0.063)
          }
          .clipShape(clay)
          .overlay {
            clay.stroke(
              LinearGradient(
                colors: [.white.opacity(0.48), .black.opacity(0.045), .white.opacity(0.32)], startPoint: .topLeading,
                endPoint: .bottomTrailing), lineWidth: w * 0.016
            )
            .blur(radius: w * 0.009)
          }
        if spec.shape == 3 {
          ClayLight(palette: spec.palette).frame(width: w * 0.216, height: w * 0.216).clipShape(Circle())
            .shadow(color: .black.opacity(0.17), radius: w * 0.025, y: w * 0.013).offset(x: w * 0.078, y: -w * 0.376)
        }
        eyes(w)
      }.scaleEffect(spec.ornament == 2 ? 0.88 : 1).offset(y: spec.ornament == 2 ? w * 0.052 : 0)
        .overlay { if spec.ornament > 1 { AccentPiece(spec: spec, w: w) } }
        .rotationEffect(.degrees(pose.angle + gaze.width * 4))
        .offset(y: pose.lift)
    }.frame(width: w, height: w)
  }
}
extension Int { fileprivate var paint: Color { Tones().pair(self, self) } }

// Only visible stage / active seats receive a clock. Historical avatars and swatches stay still.
@MainActor private final class Rhythm: ObservableObject {
  @Published var beat = 0
  @Published var gaze = CGSize.zero
  let epoch = Date()
  let seed = Double.random(in: 0..<20)
  func look(_ point: CGPoint, _ size: CGFloat) {
    gaze = CGSize(width: min(1, max(-1, 2 * point.x / size - 1)), height: min(1, max(-1, 2 * point.y / size - 1)))
  }
}
private struct LivingClay: View {
  let spec: AvatarSpec, size: CGFloat, waiting: Bool, stage: Bool, arrived: Bool
  @StateObject private var rhythm = Rhythm()
  var moving: some View {
    TimelineView(.animation(minimumInterval: 1.0 / (stage || waiting ? 30 : 20))) { tick in
      let pose = Glance.at(tick.date.timeIntervalSince(rhythm.epoch), seed: rhythm.seed, thinking: waiting)
      Sculpture(spec: spec, size: size, pose: pose, gaze: rhythm.gaze)
    }
  }
  var body: some View {
    Group {
      if stage {
        moving.contentShape(Rectangle())
          .simultaneousGesture(
            DragGesture(minimumDistance: 3)
              .onChanged { value in rhythm.look(value.location, size) }
              .onEnded { _ in rhythm.gaze = .zero }
          )
          #if os(macOS)
            .onContinuousHover { phase in
              switch phase {
              case .active(let p): rhythm.look(p, size)
              case .ended: rhythm.gaze = .zero
              }
            }
          #endif
          .onTapGesture { rhythm.beat += 1 }
          .onChange(of: spec) { _, _ in rhythm.beat += 1 }
      } else if arrived {
        Sculpture(spec: spec, size: size).task {
          await Task.yield()
          if !Task.isCancelled { rhythm.beat += 1 }
        }
      } else {
        moving
      }
    }
    .phaseAnimator([0.0, 1.0, 0.0], trigger: rhythm.beat) { view, amount in
      view.scaleEffect(x: 1 + 0.035 * amount, y: 1 - 0.09 * amount, anchor: .bottom)
        .rotationEffect(.degrees(-4.0 * amount))
    } animation: { _ in
      .spring(response: 0.34, dampingFraction: 0.66)
    }
  }
}
struct Face: View {
  let member: Member
  var size: CGFloat = 32
  var waiting = false
  var idle = false
  var stage = false
  var arrived = false
  var sample: Glance?
  static let names = AvatarSpec.shapes
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.scenePhase) private var phase
  @Environment(\.portraits) private var pictures
  var body: some View {
    Group {
      if let key = member.look.picture, let data = pictures[key], let image = PortraitFile.picture(data) {
        Image(decorative: image, scale: 1).resizable().scaledToFill().frame(width: size, height: size).clipShape(
          Circle())
      } else if let sample {
        Sculpture(spec: member.look, size: size, pose: sample)
      } else if !reduce && phase == .active && (idle || stage || waiting || arrived) {
        LivingClay(spec: member.look, size: size, waiting: waiting, stage: stage, arrived: arrived)
      } else {
        Sculpture(spec: member.look, size: size)
      }
    }.accessibilityHidden(true)
  }
}

struct Studio: View {
  @AppStorage("developerMode") var developerMode = false
  @AppStorage("chat.autoRelay") private var relayEnabled = false
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @Environment(\.tones) var t
  let wide: Bool
  var foreground: Bool {
    !(ui.autoRelay != nil || ui.creation || ui.settings || (ui.memory && !wide) || ui.seats || ui.attaching
      || ui.report != nil
      || d.batch != nil || d.preview != nil || d.demo != nil || ui.importing || d.exporting)
  }
  var body: some View {
    Group {
      if let seat = d.member, let pocket = d.compartment {
        DirectLine(d: d, ui: ui, seat: seat, pocket: pocket).id(pocket.key)
          #if os(iOS) || PARLEY_MAC
            .navigationTitle(d.book.room.name).inlineBar()
          #endif
      } else {
        VStack(spacing: 0) {
          #if os(iOS) || PARLEY_MAC
            Picker("話題內容", selection: $ui.discussion) {
              Text("重點").tag(false)
              Text("討論").tag(true)
            }
            .pickerStyle(.segmented).labelsHidden().padding(14).disabled(d.sending)
          #else
            HStack(spacing: 2) {
              ForEach([false, true], id: \.self) { on in
                Text(on ? "討論" : "重點").font(TypeScale.small.weight(.medium)).frame(maxWidth: .infinity, minHeight: 32)
                  .paper(ui.discussion == on ? t.card : .clear, 8, raised: ui.discussion == on)
              }
            }.padding(3).paper(t.wash, 10, raised: false).padding(14)
          #endif
          if !ui.discussion {
            KeyPage(d: d, ui: ui)
          } else {
            Viewport(horizontal: true) {
              HStack(spacing: 12) {
                if developerMode && relayEnabled && !d.strict {
                  Button {
                    ui.autoRelay = RelayEngine()
                  } label: {
                    Label("接力討論", systemImage: "arrow.triangle.2.circlepath").minorAction(t)
                  }.disabled(d.loading || d.job != nil)
                    .sheet(item: $ui.autoRelay) { run in RelayPanel(d: d, run: run).typePage(t).fittedSheet(580) }
                }
                ForEach(d.team.members.filter { developerMode || $0.engine.basicLabel != nil }) { m in
                  Button(action: { ui.enter(d, d.book.room, m.id) }) {
                    HStack {
                      Face(member: m, size: 38, idle: foreground && d.team.members.prefix(3).contains(m))
                      Text(verbatim: m.name).font(TypeScale.small)
                    }.frame(minHeight: 44)
                  }.accessibilityLabel("跟" + m.name + "私聊，查看他的筆記")
                }
                if !developerMode { Button("加入夥伴") { ui.manage() } }
              }.buttonStyle(.plain).padding(.horizontal, 16)
            }.frame(height: 50).disabled(d.sending)
            if ui.speakerID != nil || !ui.filter.isEmpty {
              Button("正在篩選發言 · 顯示全部") { ui.resetFilter() }.buttonStyle(.plain).font(TypeScale.caption).foregroundStyle(
                t.action
              ).rowHit().padding(.horizontal)
            }
            ChatTimeline(d: d, ui: ui, wide: wide)
            LiveStrip(d: d, live: foreground)
            MessageBar(d: d, ui: ui).disabled(d.sending || d.loading)
          }
        }.frame(maxWidth: 740, maxHeight: .infinity).frame(maxWidth: .infinity).background(t.paperTone)
          #if os(iOS) || PARLEY_MAC
            .navigationTitle(d.book.room.name).inlineBar()
              #if os(macOS)
                .navigationSubtitle(d.book.room.title)
              #endif
            .toolbar {
              ToolbarItemGroup(placement: .primaryAction) {
                if developerMode || ui.discussion {
                  Button(action: { ui.seats.toggle() }, label: { SeatBadge(d: d, live: foreground) })
                  .popover(isPresented: $ui.seats) {
                    SeatPicker(d: d, ui: ui).frame(idealWidth: 340, idealHeight: 440).typePage(t)
                      #if os(iOS)
                        .presentationCompactAdaptation(.popover)
                      #endif
                  }
                }
                if developerMode {
                  Button(
                    action: { ui.memory.toggle() },
                    label: { Label("記憶與裁決，\(d.here.dissent.count) 則異議", systemImage: "sidebar.trailing") }
                  ).keyboardShortcut("i", modifiers: [.command, .option]).help("記憶與裁決")
                }
                if !wide { Button("設定", systemImage: "gearshape") { ui.settings = true } }
              }
            }
            .inspector(isPresented: $ui.memory) {
              MemoryPane(d: d, ui: ui, side: wide).inspectorColumnWidth(min: 270, ideal: 310, max: 450)
            }
          #endif
      }
    }
  }
}
struct LiveStrip: View {
  @ObservedObject var d: Desk
  let live: Bool
  @Environment(\.tones) var t
  var body: some View {
    if !d.progress.isEmpty {
      let pending = d.team.members.filter { d.progress.contains($0.name) }
      VStack(spacing: 0) {
        HStack {
          Text("回覆中 · \(pending.count) 席").font(TypeScale.small.bold()).accessibilityAddTraits(.isHeader)
          Spacer()
          Button {
            d.halt()
          } label: {
            Label("停止", systemImage: "stop.fill").font(TypeScale.small.weight(.medium)).frame(minHeight: 44)
              .contentShape(Rectangle())
          }.buttonStyle(.plain)
        }
        Viewport {
          VStack(alignment: .leading, spacing: 12) {
            ForEach(pending) { member in
              HStack(alignment: .top, spacing: 10) {
                Face(member: member, size: 32, waiting: live && pending.prefix(3).contains(member))
                VStack(alignment: .leading, spacing: 3) {
                  Text(verbatim: member.name + " · " + (member.engine.basicLabel ?? member.engine.label)).font(
                    TypeScale.caption
                  ).foregroundStyle(
                    t.quiet)
                  if let partial = d.fragments[member.id] {
                    let excerpt = partial.suffix(128)
                    Text(verbatim: (excerpt.startIndex == partial.startIndex ? "" : "…") + excerpt).font(TypeScale.body)
                      .lineSpacing(4)
                  } else {
                    Text("整理中…").font(TypeScale.small).foregroundStyle(t.quiet)
                  }
                }
              }.frame(maxWidth: .infinity, alignment: .leading)
            }
          }
        }.frame(maxHeight: pending.count == 1 ? 92 : pending.count == 2 ? 152 : 196)
      }.padding(.horizontal, 14).padding(.bottom, 10).paper(t.card).padding(.horizontal, 12)
    }
  }
}
struct SeatBadge: View {
  @AppStorage("developerMode") var developerMode = false
  @ObservedObject var d: Desk
  var live: Bool = false
  var body: some View {
    HStack(spacing: 4) {
      HStack(spacing: -6) {
        ForEach(d.team.members.filter { developerMode || $0.engine.basicLabel != nil }.prefix(3)) {
          Face(member: $0, size: 23, idle: live && d.progress.isEmpty)
        }
      }
      Text(developerMode ? "\(d.team.members.count) 席" : "夥伴").font(TypeScale.caption.bold())
      Image(systemName: "chevron.down").font(TypeScale.compact)
    }.accessibilityLabel(developerMode ? "\(d.team.members.count) 席，管理與篩選發言" : "管理夥伴，搜尋發言")
  }
}
struct GroupIndex: View {
  @AppStorage("developerMode") var developerMode = false
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var body: some View {
    #if os(iOS) || PARLEY_MAC
      ScrollView {
        if developerMode {
          Button("決策總覽", systemImage: "checkmark.seal") { ui.tab = 1 }.rowHit()
          Button("收件匣", systemImage: "tray") { ui.tab = 2 }.rowHit()
        }
        RoomIndex(d: d, ui: ui)
      }.buttonStyle(.plain).frost(t.side).navigationTitle("話題")
        .searchable(text: $ui.search, prompt: "找話題或決定")
        .toolbar {
          Button("新話題", systemImage: "square.and.pencil") { ui.startRoom(d) }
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
      HStack {
        Text(verbatim: item.room.title).lineLimit(1)
        Spacer()
        Text(item.date)
      }.font(TypeScale.caption).foregroundStyle(t.quiet)
      Text(verbatim: item.room.name).font(TypeScale.body.bold()).lineLimit(2)
      Text(verbatim: item.events.isEmpty ? "從這裡開始記下第一個決定" : item.summary).font(TypeScale.small).lineLimit(2)
      if !item.dissent.isEmpty {
        Text(verbatim: "\(item.dissent.count) 則不同意見 " + (item.dissentCue ?? "")).font(TypeScale.caption).lineLimit(2)
          .foregroundStyle(t.quiet)
      }
    }.rowHit().padding(11).paper(item.id == d.book.room.roomKey && d.line == nil ? t.card : .clear, 12)
  }
}
struct SeatPicker: View {
  @AppStorage("developerMode") var developerMode = false
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @Environment(\.tones) var t
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      SheetTitle(name: developerMode ? "入席與發言" : "夥伴與討論") { ui.seats = false }
      #if os(iOS) || PARLEY_MAC
        TextField("搜尋發言與原句", text: $ui.filter).textFieldStyle(.roundedBorder).padding(.horizontal)
      #else
        Label("搜尋發言與原句", systemImage: "magnifyingglass").foregroundStyle(t.quiet).padding(.horizontal)
      #endif
      Viewport {
        VStack(spacing: 4) {
          Button(action: ui.resetFilter) {
            Label("顯示全部", systemImage: "text.bubble").rowHit()
          }
          ForEach(d.team.members.filter { developerMode || $0.engine.basicLabel != nil }) { m in
            Divider()
            HStack {
              Button {
                if !developerMode {
                  ui.enter(d, d.book.room, m.id)
                  return
                }
                ui.filter = ""
                ui.speakerID = m.id
                ui.seats = false
              } label: {
                HStack {
                  Face(member: m, size: 36)
                  VStack(alignment: .leading, spacing: 4) {
                    Text(m.name + (d.team.leader == m.id ? " · 主控" : "")).font(TypeScale.small.bold())
                    Text(
                      !developerMode
                        ? (m.engine.basicLabel ?? "")
                        : m.engine == .agy
                          ? m.engine.routeLabel
                          : m.engine.label + " · "
                            + (d.progress.contains(m.name) ? "等待中" : m.engine == .mock ? "本機就緒" : "核對時確認")
                    ).font(TypeScale.caption).foregroundStyle(t.quiet)
                  }.rowHit()
                }
              }.accessibilityHint(developerMode ? "只看這席的發言" : "跟這位夥伴私聊")
              #if os(iOS) || PARLEY_MAC
                Menu {
                  Button("編輯夥伴") { ui.manage(m) }
                  Button(d.team.leader == m.id ? "取消主控" : "設為主控") {
                    var team = d.team
                    team.leader = team.leader == m.id ? nil : m.id
                    d.attempt { try d.replaceTeam(team) }
                  }
                  Button("移除夥伴…", role: .destructive) {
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
      Button(action: { ui.manage() }) {
        Label(developerMode ? "增減席位" : "管理夥伴", systemImage: "person.badge.plus").rowHit()
      }.foregroundStyle(t.action).disabled(d.sending).padding(.horizontal)
    }.buttonStyle(.plain).font(TypeScale.small).padding(.bottom, 10)
  }
}
struct ChatTimeline: View {
  @AppStorage("developerMode") var developerMode = false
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
        && (ui.filter.isEmpty
          || ($0.text + $0.uiAuthor(developer: developerMode)).localizedCaseInsensitiveContains(ui.filter))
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
      VStack(alignment: .leading, spacing: wide ? 21 : 20) {
        if rows.isEmpty {
          if !ui.filter.isEmpty || ui.speakerID != nil {
            Blank(symbol: "magnifyingglass", title: "沒有相符訊息", detail: "改用另一個關鍵字。")
          } else if !developerMode {
            Blank(symbol: "bubble.left.and.bubble.right", title: "聊聊這個話題", detail: "直接寫下問題，或點頭像私聊。")
          } else {
            if ui.canTryPair(d) {
              VStack(spacing: 12) {
                HStack(spacing: -5) { ForEach(d.team.members.prefix(2)) { Face(member: $0, size: 58) } }
                Text("兩個角度，看同一題").font(TypeScale.key)
                Text("先填入可修改的範例問題。\n按 ↑ 試聊，全程在這台裝置。").font(TypeScale.small).foregroundStyle(t.quiet)
                MainAction("用兩席模擬試一次") { ui.tryPair(d) }.frame(maxWidth: 320)
              }.multilineTextAlignment(.center).frame(maxWidth: .infinity)
            } else {
              Blank(
                symbol: "person.3", title: d.waking ? "從這一題開始" : "這輪想請誰看？",
                detail: d.waking ? "修改問題後，按 ↑ 開始。" : "輸入 @ 或用下方選單點名。\n未點名時，若有主持人會由他回覆。")
            }
            VStack(spacing: 4) {
              if d.input.isEmpty || !d.waking {
                Button(action: { ui.firstDecision(d) }, label: { Text("寫下第一個決定").frame(minHeight: 44) })
              }
              Button(action: d.sample) { Text("試看三句範例").frame(minHeight: 44) }
            }.buttonStyle(.plain).foregroundStyle(t.action).frame(maxWidth: .infinity)
          }
        }
        ForEach(rows, id: \.eventID) { row in
          Bubble(d: d, ui: ui, row: row, wide: wide, newest: rows.last?.eventID == row.eventID)
            .background(d.focus == row.eventID ? t.wash : .clear, in: RoundedRectangle(cornerRadius: 14))
            #if os(iOS) || PARLEY_MAC
              .accessibilityElement(children: .contain).accessibilityFocused($focused, equals: row.eventID)
            #endif
            .id(row.eventID)
        }
      }.padding(.horizontal, wide ? 24 : 15).padding(.vertical, 13).frame(maxWidth: .infinity, alignment: .leading)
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
  @AppStorage("developerMode") var developerMode = false
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let row: Object, wide: Bool
  var newest: Bool
  var report: Receipt? { d.register.reports[row.eventID] }
  var own: Bool { (row.str("source") == "owner" || row.str("source") == "link") && row.status != "foreign" }
  var replyLabel: some View {
    HStack(spacing: 5) {
      Image(systemName: "arrow.turn.up.right")
      Text(developerMode ? "請其他席位回應" : "請另一位反駁")
    }.font(TypeScale.caption.weight(.medium)).foregroundStyle(t.quiet)
      .padding(.horizontal, 11).padding(.vertical, 6).paper(t.wash, 18, raised: false)
      .frame(minHeight: 44).contentShape(Rectangle())
  }
  @ViewBuilder var response: some View {
    let candidates = d.others(row.eventID).filter { developerMode || $0.engine.basicLabel != nil }
    if !candidates.isEmpty {
      Menu {
        ForEach(candidates) { seat in
          Button("請" + seat.name + "回應（先核對）") { d.relay(.respond(row.eventID, [seat.id])) }
        }
        if candidates.count > 1 {
          Button("其餘全員（先核對）") { d.relay(.respond(row.eventID, candidates.map(\.id))) }
        }
      } label: {
        replyLabel
      }
      .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize(horizontal: false, vertical: true)
      .disabled(d.sending)
    }
  }
  @ViewBuilder var commands: some View {
    if developerMode {
      if let report, report.protected != true, !privateLink(row.text) {
        if report.forwarded == nil { response }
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
    }
    if !developerMode, report != nil,
      let ask = d.rows.first(where: { $0.eventID == row.str("parent") && $0.status == "ask" })
    {
      Button("看原話") { ui.locate(d, ask.eventID) }
    }
    if row.status == "bookmark", let url = web(row.text) { Button("開啟連結…") { ui.link = url } }
    Button("刪除原文…", role: .destructive) { ui.deleting = row.eventID }
  }
  var dots: some View { Image(systemName: "ellipsis").font(TypeScale.caption).foregroundStyle(t.quiet).iconHit("更多動作") }
  @ViewBuilder var more: some View {
    #if os(iOS) || PARLEY_MAC
      Menu(content: { commands }, label: { dots }).disabled(d.sending).fixedSize()
    #else
      dots
    #endif
  }

  @ViewBuilder func source(_ r: Receipt) -> some View {
    let kind = r.leader ? "current" : r.member.duty.contains("風險") ? "dissent" : "history"
    let id = r.quotes.first(where: { r.statuses?[$0] == kind }) ?? r.quotes.first
    if let change = d.changedDecision(for: row.eventID) {
      VStack(alignment: .leading, spacing: 2) {
        cue(change.old, "history", "當時帶入 · 已取代")
        cue(change.now, "current", "現行拍板")
      }
    } else if let id, let row = d.rows.first(where: { $0.eventID == id && $0.roomKey == d.book.room.roomKey }),
      !row.mask, row.str("visibility") == "share", !privateLink(row.text)
    {
      let state = r.statuses?[id] ?? ""
      cue(row, state, "帶入時 · " + (labels[state] ?? "原句"))
    }
  }
  func cue(_ row: Object, _ state: String, _ label: String) -> some View {
    Button(action: { d.jump(row.eventID) }) {
      HStack(spacing: 7) {
        Capsule().fill(t.spot(state)).frame(width: 1.5, height: 29)
        VStack(alignment: .leading, spacing: 2) {
          Text(label).font(TypeScale.micro.weight(.medium))
          Text(verbatim: row.text).font(TypeScale.caption).lineLimit(1)
        }
        Image(systemName: "arrow.up.left").font(TypeScale.compact)
      }.foregroundStyle(t.quiet).frame(minHeight: 44).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityHint("跳到決定或引文的原句")
  }
  @ViewBuilder func forwarded(_ ids: [String]) -> some View {
    ForEach(ids, id: \.self) { id in
      let original = d.rows.first { $0.eventID == id }
      Button(action: { d.jump(id) }) {
        HStack(spacing: 10) {
          Capsule().fill(t.marker).frame(width: 1.5)
          VStack(alignment: .leading, spacing: 3) {
            let name = original?.uiAuthor(developer: developerMode) ?? "已移除的發言"
            Label("回應 " + name, systemImage: "arrowshape.turn.up.left").font(TypeScale.compact.weight(.medium))
            if let original { Text(verbatim: original.text).font(TypeScale.caption).lineLimit(2) }
          }.foregroundStyle(t.quiet)
          Spacer(minLength: 0)
        }.padding(.vertical, 7).padding(.horizontal, 11).rowHit().paper(t.wash, 10, raised: false)
          .fixedSize(horizontal: false, vertical: true)
      }.buttonStyle(.plain).disabled(original == nil)
    }
  }
  @Environment(\.dynamicTypeSize) private var textSize
  @ViewBuilder func relayButton(_ suggestions: [Member]) -> some View {
    if !suggestions.isEmpty {
      let layout =
        textSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
      layout {
        VStack(alignment: .leading, spacing: 4) {
          Text("主持建議下一棒").font(TypeScale.caption).foregroundStyle(t.quiet)
          Text(verbatim: suggestions.map(\.name).joined(separator: "、")).font(TypeScale.small.weight(.medium))
            .fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
        Button(action: { d.relay(.recommendation(row.eventID)) }) {
          Text("核對並點名").miniPrimary(t)
        }.fixedSize(horizontal: !textSize.isAccessibilitySize, vertical: true)
          .buttonStyle(.plain).disabled(d.sending).accessibilityHint("核對原話、收件席位與費用後才派送")
      }.padding(.horizontal, 14).padding(.vertical, 10).paper(t.card, 16).padding(.top, 4)
    }
  }
  var topic: String {
    if !developerMode { return report == nil ? labels[row.status] ?? "" : "" }
    if let report {
      if report.leader { return "主持觀點" }
      if report.member.duty.contains("風險") { return "風險檢視" }
      if report.member.duty.contains("可用性") { return "體驗觀點" }
      return "席位觀點"
    }
    if row.status == "dissent" { return "反對理由" }
    if row.status == "current" { return "現行拍板" }
    return labels[row.status] ?? "觀點"
  }
  var inlineNames: Bool {
    guard let names = d.register.mentions[row.eventID], !textSize.isAccessibilitySize else { return false }
    let chars = names.joined().count
    return wide ? chars <= 18 : (names.count == 1 && chars <= 6)
  }
  @ViewBuilder var contact: some View {
    if let names = d.register.mentions[row.eventID] {
      Text(verbatim: names.map { "@" + $0 }.joined(separator: "  ")).font(TypeScale.caption.weight(.medium))
        .foregroundStyle(t.quiet)
    }
  }
  var identity: some View {
    let suffix = row.mask && own && row.status != "ask" ? " · 本機" : ""
    return HStack(spacing: 7) {
      if ["dissent", "conflict", "current"].contains(row.status) { StatusPoint(status: row.status) }
      Text(verbatim: row.uiAuthor(developer: developerMode) + suffix).font(TypeScale.small.weight(.semibold)).fixedSize(
        horizontal: false, vertical: true)
    }
  }
  @ViewBuilder var roleInfo: some View {
    if let r = report {
      Text(developerMode ? r.badge : r.member.engine.basicLabel ?? (r.mock ? "試用模式" : "夥伴"))
        .font(TypeScale.micro.weight(.medium)).foregroundStyle(t.quiet)
        .padding(.horizontal, 6).padding(.vertical, 3).background(t.wash, in: RoundedRectangle(cornerRadius: 5))
    }
    if !topic.isEmpty && !(own && ["note", "ask"].contains(row.status)) {
      Text(topic).foregroundStyle(t.quiet).font(TypeScale.compact)
    }
    if inlineNames { contact }
  }
  var byline: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 7) {
        identity
        roleInfo
      }.fixedSize()
      VStack(alignment: .leading, spacing: 4) {
        identity
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 7) { roleInfo }.fixedSize()
          VStack(alignment: .leading, spacing: 3) { roleInfo }
        }
      }
    }
  }
  @ViewBuilder var header: some View {
    let layout =
      textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 7))
    layout {
      byline.frame(maxWidth: .infinity, alignment: .leading)
      HStack(spacing: 5) {
        Text(row.clock).font(TypeScale.compact).foregroundStyle(t.quiet).fixedSize()
        more
      }
    }.padding(.top, own || textSize.isAccessibilitySize ? 0 : -9)
  }
  func audit(_ r: Receipt) -> some View {
    let count = r.quotes.count + (r.forwarded?.count ?? 0)
    return Button(action: { ui.report = row.eventID }) {
      HStack(spacing: 4) {
        Text(String(format: "%.1fs", Double(r.elapsed) / 1000) + " · \(count) 條引文")
        Image(systemName: "arrow.up.right")
      }.font(TypeScale.compact).foregroundStyle(t.quiet).frame(minHeight: 44).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityLabel(seconds(r.elapsed) + "，\(count) 條引文，查看核准與請求紀錄")
  }
  func blind(_ pair: ReadingPair) -> some View {
    Button(action: { ui.reading = pair }) {
      Label("隱去署名盲讀", systemImage: "eye.slash").minorAction(t)
    }.buttonStyle(.plain).accessibilityHint("只在本機看兩則原文，不會送出或建立決定")
  }
  @ViewBuilder func foot(_ r: Receipt) -> some View {
    let layout =
      textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: wide ? 20 : 12))
    layout {
      audit(r).fixedSize(horizontal: !textSize.isAccessibilitySize, vertical: true)
      if r.forwarded == nil {
        source(r)
      } else {
        #if os(iOS) || PARLEY_MAC
          response
        #else
          if !d.others(row.eventID).isEmpty { replyLabel }
        #endif
      }
    }
    if r.leader { relayButton(d.proposed(row.eventID)) }
  }
  var body: some View {
    HStack(alignment: .top, spacing: wide ? 14 : 10) {
      if !own {
        let age = Date().timeIntervalSince1970 - row.stamp / 1000
        let portrait = Face(
          member: report?.member ?? Member(name: row.uiAuthor(developer: developerMode), duty: "", mark: 5),
          size: wide ? 44 : 36,
          arrived: newest && report != nil && (0..<1.5).contains(age)
        )
        .padding(.top, wide ? -7 : -4)
        if let m = report?.member, d.team.members.contains(m), developerMode || m.engine.basicLabel != nil {
          Button(action: { ui.enter(d, d.book.room, m.id) }) { portrait.frame(minWidth: 44, minHeight: 44) }
            .buttonStyle(.plain).accessibilityLabel("跟" + m.name + "私聊")
        } else {
          portrait
        }
      }
      VStack(alignment: .leading, spacing: wide ? 2 : 3) {
        header
        if !inlineNames { contact }
        if let ids = report?.forwarded { forwarded(ids).padding(.bottom, wide ? 3 : 1) }
        if let report, report.protected == true {
          let pocket = try? d.register.pocket(row.roomKey, report.member.id)
          Label("用了他的筆記 · 只在這裡看", systemImage: "lock").font(TypeScale.caption).foregroundStyle(t.quiet)
          Text(verbatim: pocket?.posts.first { $0.id == row.eventID }?.text ?? "原文已移除").font(TypeScale.body)
            .lineSpacing(5)
        } else {
          Text(verbatim: row.text).font(TypeScale.body).lineSpacing(5)
            .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
        ForEach(row.replaced + row.related, id: \.self) { key in
          Quotation(
            title: row.status == "dissent" ? "反對" : row.replaced.contains(key) ? "取代" : "引用",
            target: d.rows.first { $0.eventID == key }
          ) { d.jump(key) }
        }
        if !developerMode {
          if d.eligible(row) { MarkIdea(d: d, row: row) }
          if report != nil {
            #if os(iOS) || PARLEY_MAC
              response
            #else
              if !d.others(row.eventID).isEmpty { replyLabel }
            #endif
          }
        }
        if developerMode, let pair = d.comparison(row) {
          Quotation(title: "同題最近另一答 · \(pair.role)", target: pair.peer) { d.jump(pair.peer.eventID) }
          if report == nil && d.register.reports[pair.peer.eventID] == nil {
            blind(ReadingPair(room: row.roomKey, source: row.eventID, peer: pair.peer.eventID))
          }
        }
        if developerMode, let r = report {
          foot(r)
          if let pair = ui.pair(row, in: d) { blind(pair) }
          if let text = ui.received(r, at: row, in: d), let batch = ui.totals[r.batch] {
            let (received, total) = (batch.ids.count, batch.expected)
            Text(verbatim: text).font(TypeScale.caption).foregroundStyle(t.quiet).padding(.bottom, 4)
              .accessibilityLabel("本批共 \(total) 份回覆，已收到 \(received) 份\(received == total ? "" : "，其餘結果不明")")
          }
        }
      }
    }
    .padding(.horizontal, own ? 16 : 0).padding(.bottom, own ? 12 : 0)
    .paper(own ? t.card : .clear, 18)
    .padding(.leading, own ? (wide ? 58 : 26) : 0)
    #if os(iOS) || PARLEY_MAC
      .contextMenu { if !d.sending { commands } }
    #endif
  }
}
func seconds(_ ms: Int) -> String { String(format: "%.1f 秒", Double(ms) / 1000) }
extension Receipt {
  var badge: String { (mock && member.engine != .mock && !member.engine.bridge ? "模擬 · " : "") + member.engine.label }
}
struct MessageBar: View {
  @AppStorage("developerMode") var developerMode = false
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @Environment(\.tones) var t
  @FocusState private var typing: Bool

  var wideReview: Bool {
    #if PARLEY_MAC
      return true
    #else
      return d.codeReview != nil
    #endif
  }
  var addressed: [Member]? {
    guard d.waking, !privateLink(d.input), let ids = try? d.team.addressed(d.input).ids else { return nil }
    let to = d.mentions + ids.filter { !d.mentions.contains($0) }
    let seats = try? d.team.recipients(to)
    return d.codeReview != nil && (to.isEmpty || seats?.contains { $0.engine.gateway || $0.engine.separate } == true)
      ? nil : seats
  }
  static func channel(_ seats: [Member]?) -> String {
    guard let seats, !seats.isEmpty else { return "對象與通道請在核對時確認" }
    if seats.allSatisfy({ $0.engine == .mock }) { return "本機模擬" }
    if seats.contains(where: { [.agy, .codex].contains($0.engine) }) { return "含停用工具，請先改選席位" }
    if seats.contains(where: { $0.engine.bridge }) {
      return seats.allSatisfy({ $0.engine.bridge }) ? "私人橋接 · 只送純文字到 Mac 模擬" : "橋接模擬席請另外點名"
    }
    let routes = Set(
      seats.map { $0.engine.personal != nil ? "API 直連" : $0.engine.gateway ? "API 閘道" : $0.engine.cli ? "CLI" : "模擬" })
    return routes.sorted().joined(separator: "＋") + " · 外部通道"
  }
  var ordinary: [Member] { d.team.members.filter { $0.engine.basicLabel != nil } }
  var trial: Member? {
    guard !d.waking, d.mentions.isEmpty, !d.background, d.kind == "note", !d.local, !d.work, d.old.isEmpty,
      d.replyIDs.isEmpty, d.codeReview == nil
    else { return nil }
    return ordinary.first { $0.engine == .mock }
  }
  var simpleChoice: String {
    let recipients = addressed ?? [trial].compactMap { $0 }
    if recipients.isEmpty { return "選一位夥伴" }
    return recipients.map { $0.name + " · " + ($0.engine.basicLabel ?? "請改選夥伴") }.joined(separator: "、")
  }
  func send() {
    if !developerMode {
      guard d.kind == "note", d.old.isEmpty, !d.local, !d.work, d.codeReview == nil, d.replyIDs.isEmpty, !d.background
      else {
        d.message = "請先開啟開發者模式，完成原來的草稿。"
        return
      }
      guard !privateLink(d.input) else {
        d.message = "含有私人連結，沒有送出。可以到重點記下來。"
        return
      }
      if let trial { d.address(trial) }
      guard d.waking else {
        d.message = "請選一位夥伴。不連 AI 也可以先記下重點。"
        return
      }
    }
    typing = false
    d.startChat(ui)
  }
  var mode: String {
    if d.waking {
      guard let seats = addressed else { return "確認點名" }
      if seats.count == 1 { return seats[0].name + (seats[0].id == d.team.leader ? " 主持" : "") }
      return (seats.count == d.team.members.count ? "點名：全員 " : "點名：") + "\(seats.count) 席"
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
  func clearQuote(_ label: String) -> some View {
    Button(action: { (d.old, d.replyIDs) = ([], []) }, label: { Image(systemName: "xmark").iconHit(label) })
  }
  var revising: Object? {
    let heads = d.here.heads
    guard d.kind == "decision", d.line == nil, !d.local, !d.waking, d.replyIDs.isEmpty, let old = heads.first,
      old.status == "current", heads.count == 1, !old.eventID.isEmpty, d.old == [old.eventID],
      d.rows.filter({ $0.eventID == old.eventID }).count == 1,
      old.roomKey == d.book.room.roomKey, old.str("visibility") == "share", old.str("kind") == "decision",
      old.str("source") == "owner", !old.text.isEmpty, !privateLink(old.text), !privateLink(d.input)
    else { return nil }
    return old
  }
  func choose(_ seat: Member?) {
    if developerMode || !d.mentions.contains(seat?.id ?? "") { d.address(seat) }
    typing = true
  }
  var suggestions: some View {
    Viewport {
      VStack(alignment: .leading, spacing: 0) {
        if developerMode && d.input.hasSuffix("@") && !d.team.members.isEmpty {
          Button(action: { choose(nil) }) { Label("全員 \(d.team.members.count) 席", systemImage: "person.3").rowHit() }
        }
        ForEach(d.candidates.filter { developerMode || $0.engine.basicLabel != nil }) { m in
          Button(action: { choose(m) }) {
            HStack {
              Face(member: m, size: 29)
              Text(m.name).bold()
              Spacer()
              Text(developerMode ? m.engine.routeLabel : m.engine.basicLabel ?? "").foregroundStyle(t.quiet)
            }.rowHit()
          }.accessibilityAddTraits(d.mentions.contains(m.id) ? .isSelected : [])
        }
        if d.candidates.isEmpty { Text("找不到這位夥伴").rowHit() }
      }.font(TypeScale.small).buttonStyle(.plain)
    }.padding(.horizontal, 12).frame(maxWidth: 340).frame(
      height: CGFloat(max(1, min(4, d.candidates.count + (d.input.hasSuffix("@") ? 1 : 0)))) * 44
    )
    .paper(t.card, 16)
  }
  var body: some View {
    VStack(spacing: 0) {
      if d.completing {
        suggestions.padding(.horizontal, 12).padding(.bottom, 6).frame(maxWidth: .infinity, alignment: .leading)
      }
      VStack(alignment: .leading, spacing: 4) {
        if developerMode {
          if let reason {
            HStack {
              VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "依據反對理由 · " + reason.text).font(TypeScale.caption.bold()).lineLimit(2)
                if let head = d.here.heads.first(where: { $0.status == "current" && $0.mask == d.local }) {
                  let ids = [head.eventID]
                  Toggle("取代「" + head.text + "」", isOn: Binding(get: { d.old == ids }, set: { d.old = $0 ? ids : [] }))
                    .font(TypeScale.caption).toggleStyle(.switch)
                }
                if d.old.isEmpty { Text("另立新案，不取代原有決定").font(TypeScale.caption) }
              }
              Spacer()
              clearQuote("取消依據")
            }.buttonStyle(.plain)
          } else if d.old.count > 1 {
            HStack {
              Button("裁決同範圍 \(d.old.count) 項 · 檢視原句") { ui.attaching = true }.rowHit()
              Button(action: { d.old = [] }, label: { Image(systemName: "xmark").iconHit("取消裁決") })
            }.buttonStyle(.plain).font(TypeScale.caption.bold()).foregroundStyle(t.action)
          } else if let id = d.old.first ?? d.replyIDs.first {
            let old = revising
            HStack {
              if let old {
                Quotation(title: "現行決定 ·", target: old) { d.jump(id) }
              } else {
                let quote = d.rows.first { $0.eventID == id }?.text ?? "原句已移除"
                Text(verbatim: d.old.isEmpty ? "引用 · " + quote : "更新決定 · 請先核對原句").lineLimit(2)
                Spacer()
              }
              clearQuote(d.old.isEmpty ? "取消引用" : "取消取代，保留草稿")
            }.buttonStyle(.plain).font(TypeScale.caption.bold()).foregroundStyle(t.action)
            if old != nil { Text("新決定草稿 · 按 ↑ 收錄後才生效").font(TypeScale.caption.bold()).foregroundStyle(t.quiet) }
          }
          #if os(macOS)
            if wideReview, let code = d.codeReview {
              HStack {
                Button(action: { ui.openPatch = true }) {
                  Label(
                    "本輪 Git · \(code.summary?.files.count ?? 0) 檔 · " + String(code.hash.prefix(8)),
                    systemImage: "doc.text.magnifyingglass"
                  ).font(TypeScale.caption).rowHit()
                }
                Button(action: { d.codeReview = nil }, label: { Image(systemName: "xmark").iconHit("移除 Git 摘錄") })
              }.buttonStyle(.plain)
            }
          #endif
          if d.waking { Text(Self.channel(addressed)).font(TypeScale.caption).foregroundStyle(t.quiet) }
        }
        let hint = !developerMode ? "想問什麼？" : d.old.isEmpty ? "寫下觀點，或輸入 @ 點名席位…" : "寫下新的決定…"
        #if os(iOS) || PARLEY_MAC
          TextField(
            hint, text: Binding(get: { d.input }, set: { d.typed($0) }), prompt: Text(hint).foregroundColor(t.quiet),
            axis: .vertical
          ).lineLimit(1...4)
            .focused($typing).textFieldStyle(.plain)
            .onChange(of: ui.edit) { _, _ in typing = true }
        #else
          Text(verbatim: d.input.isEmpty ? hint : d.input).foregroundStyle(d.input.isEmpty ? t.quiet : t.ink)
        #endif
        HStack(spacing: 1) {
          #if os(iOS) || PARLEY_MAC
            Menu {
              if !developerMode {
                ForEach(ordinary) { m in Button(m.name + " · " + (m.engine.basicLabel ?? "")) { choose(m) } }
                Button("連接 AI") {
                  ui.connect = true
                  ui.settings = true
                }
              } else {
                if !d.team.members.isEmpty && !d.local && !d.work && d.old.isEmpty && d.kind == "note" {
                  Section("點名") {
                    Button("全員 \(d.team.members.count) 席") { d.address(nil) }
                    ForEach(d.team.members) { m in
                      Button(action: { d.address(m) }) {
                        Label(
                          m.name + " · " + m.engine.routeLabel,
                          systemImage: d.mentions.contains(m.id) ? "checkmark.circle.fill" : "circle")
                      }
                    }
                  }
                }
                Button("Gemini App／網頁（手動）", systemImage: "quote.bubble") { ui.manual = d.geminiKey }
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
                Toggle("只留本機", isOn: $d.local).disabled(
                  d.kind == "bookmark" || reason != nil || !d.old.isEmpty || d.wake)
                Toggle("工作證據模式", isOn: $d.work).disabled(d.wake)
                Button("本機記憶預覽") { d.prepare("local", refs: d.replyIDs, work: d.work) }
                ForEach(["openai", "anthropic"], id: \.self) { name in
                  Button("單獨預覽給 " + speaker(name)) { d.prepare(name, refs: d.replyIDs, work: d.work) }.disabled(
                    d.local || d.waking || privateLink(d.input))
                }
                Button("清空草稿", role: .destructive) { d.reset() }
              }
            } label: {
              selector
            }.fixedSize(horizontal: false, vertical: true).sheet(isPresented: present($ui.manual)) {
              if let manual = ui.manual { DotPanel(d: d, key: manual).id(manual).typePage(t).fittedSheet(500) }
            }
          #else
            selector
          #endif
          if developerMode {
            let ticket = d.ticket
            PasteTarget { [weak d] text in d?.receive(text, with: ticket) }
            Button(action: { ui.attaching = true }, label: { Image(systemName: "paperclip").iconHit("附加原句") }).disabled(
              !d.old.isEmpty || reason != nil)
            #if os(macOS)
              if wideReview && d.codeReview == nil {
                Button(action: { ui.openPatch = true }) {
                  Label("Git", systemImage: "point.3.connected.trianglepath.dotted").font(TypeScale.caption).frame(
                    minWidth: 52, minHeight: 44
                  ).contentShape(Rectangle())
                }.help("預覽本機 Git 變更").disabled(d.local || d.work || d.kind != "note" || !d.old.isEmpty)
              }
            #endif
          }
          Spacer(minLength: 0)
          Button(action: send) {
            Image(systemName: "arrow.up").font(.title3.bold()).foregroundStyle(blocked ? t.quiet : t.onAction)
              .frame(width: 38, height: 38).background(blocked ? t.wash : t.action, in: Circle()).iconHit(
                (!developerMode || d.waking) ? (d.strict ? "先核對" : "送出") : "記下來")
          }.disabled(blocked)
        }.buttonStyle(.plain)
      }.font(TypeScale.small).padding(.horizontal, 13).padding(.top, 12).padding(.bottom, 6).paper(t.card, 19)
        .padding(.horizontal, 12).padding(.vertical, 10)
    }.frost(t.canvas)
  }
  var selector: some View {
    HStack(spacing: 4) {
      Text(privateLink(d.input) ? "私人網址" : developerMode ? mode : simpleChoice).lineLimit(2)
      Image(systemName: "chevron.down")
    }.font(TypeScale.caption.bold()).foregroundStyle(t.action).padding(.horizontal, 11).padding(.vertical, 7).paper(
      t.wash, 18, raised: false
    ).frame(minHeight: 44)
  }
}

@MainActor final class PocketEditor: ObservableObject {
  @Published var dotOpen = false
  @Published var opened: String?
  @Published var selected: String?
  @Published var copied = false
  @Published var removing: String?
  @Published var text = ""
  @Published var error = ""
  func apply(clear: Bool = false, _ operation: () throws -> Void) {
    do {
      try operation()
      if clear { text = "" }
      error = ""
    } catch { self.error = error.localizedDescription }
  }
}
struct DirectLine: View {
  @AppStorage("developerMode") var developerMode = false
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let seat: Member, pocket: Pocket
  @Environment(\.tones) var t
  @StateObject private var editor = PocketEditor()
  var header: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 10) {
        Face(member: seat, size: 48, waiting: d.sending, idle: !ui.pocketOpen && d.batch == nil && !d.sending)
        VStack(alignment: .leading, spacing: 4) {
          Text(verbatim: seat.name).font(TypeScale.key)
          let subtitle = developerMode ? "1:1 專線 · " + seat.engine.routeLabel : "私聊 · " + (seat.engine.basicLabel ?? "")
          Text(subtitle).font(TypeScale.caption).foregroundStyle(t.quiet)
        }.frame(maxWidth: .infinity, alignment: .leading)
        Button(action: { ui.pocketOpen = true }) {
          Label("他的筆記 \(pocket.notes.count)", systemImage: "tray").miniPrimary(t)
        }
      }
      HStack {
        Button(
          action: { ui.visit(d, d.book.room, chat: true) },
          label: { Label("回到討論", systemImage: "arrow.turn.up.left").frame(minHeight: 44) })
        Spacer()
        if developerMode {
          Button(
            action: { editor.dotOpen = true },
            label: { Label("Dot 交接", systemImage: "tray.and.arrow.down").frame(minHeight: 44) }
          ).sheet(isPresented: $editor.dotOpen) {
            DotPanel(d: d, key: pocket.key).typePage(t).fittedSheet(500)
          }
        }
      }.font(TypeScale.caption.weight(.medium)).disabled(d.sending)
    }.padding(.horizontal, 16).padding(.top, 10)
  }
  func copy() { editor.copied = copyHere(d.handoff) }
  var shared: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label("共享記憶 · 唯讀", systemImage: "link").font(TypeScale.small.weight(.semibold))
      if d.sharedBrain.isEmpty { Text("目前還沒有共享拍板或異議。").font(TypeScale.small).foregroundStyle(t.quiet) }
      ForEach(d.sharedBrain, id: \.eventID) { row in
        HStack(alignment: .firstTextBaseline, spacing: 7) {
          StatusPoint(status: row.status)
          Text(labels[row.status] ?? "決定").font(TypeScale.caption).foregroundStyle(t.quiet)
          Text(verbatim: row.text).font(TypeScale.small)
        }
      }
      Button(action: copy) { Label(editor.copied ? "已複製共享摘要" : "複製交接短文", systemImage: "doc.on.doc").minorAction(t) }
      Text("只複製共享拍板與異議摘要，不含專線和筆記。").font(TypeScale.caption).foregroundStyle(t.quiet)
    }.padding(15).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
  }
  @ViewBuilder func post(_ p: PrivatePost) -> some View {
    let receipt = p.receipt
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Text(receipt?.member.name ?? "我").font(TypeScale.small.weight(.semibold))
        if let receipt {
          Text(developerMode ? receipt.badge : receipt.member.engine.basicLabel ?? "夥伴").font(TypeScale.micro)
            .foregroundStyle(t.quiet)
        }
        Spacer()
        if p.fromRoom {
          Text("討論中的私人回覆").font(TypeScale.caption).foregroundStyle(t.quiet)
        } else {
          Button(
            action: { editor.removing = p.id },
            label: { Image(systemName: "xmark").foregroundStyle(t.quiet).font(TypeScale.caption).iconHit("移除這句") }
          )
          .disabled(d.sending)
        }
      }
      Text(verbatim: p.text).font(TypeScale.body).lineSpacing(5)
      if developerMode, let receipt {
        Text("約 \(receipt.estimates) tokens · \(receipt.noteCount ?? 0) 則私有筆記").font(TypeScale.caption).foregroundStyle(
          t.quiet)
        #if os(iOS) || PARLEY_MAC
          DisclosureGroup("查看核准紀錄") {
            Text(verbatim: receipt.target + "\n" + receipt.request + "\nSHA-256 " + receipt.digest).textSelection(
              .enabled)
          }.font(TypeScale.caption)
        #endif
      }
    }.padding(.horizontal, 14).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading).paper(
      receipt == nil ? t.card : .clear, 15)
  }
  var compose: some View {
    HStack(alignment: .bottom, spacing: 10) {
      #if os(iOS) || PARLEY_MAC
        TextField(
          "只問這位夥伴…",
          text: Binding(
            get: { d.compartment?.key == pocket.key ? d.privateInput : "" },
            set: { new in if d.compartment?.key == pocket.key { d.privateInput = new } }), axis: .vertical
        )
        .textFieldStyle(.plain).lineLimit(1...6).padding(.vertical, 12)
      #else
        Text(d.privateInput.isEmpty ? "只問這位夥伴…" : d.privateInput).foregroundStyle(t.quiet).padding(.vertical, 12)
      #endif
      Spacer(minLength: 1)
      Button(
        action: { if d.compartment?.key == pocket.key { d.startChat(ui) } },
        label: {
          Image(systemName: "arrow.up").frame(minWidth: 16).miniPrimary(t).accessibilityLabel(d.strict ? "先核對" : "送出")
        })
    }.padding(11).paper(t.card).padding(.horizontal, 14).padding(.vertical, 10).frost(t.canvas).disabled(d.sending)
  }
  var body: some View {
    VStack(spacing: 0) {
      ScrollViewReader { anchor in
        Viewport {
          VStack(alignment: .leading, spacing: 16) {
            header
            VStack(alignment: .leading, spacing: 16) {
              if developerMode { shared }
              Text("私聊和筆記只給這位夥伴看。").font(TypeScale.caption).foregroundStyle(t.quiet)
              ForEach(pocket.posts) { item in post(item).id(item.id) }
            }.padding(.horizontal, 16)
          }.padding(.bottom, 12)
        }.onChange(of: pocket.posts.last?.id) { _, key in if let key { anchor.scrollTo(key, anchor: .bottom) } }
      }
      LiveStrip(d: d, live: !ui.pocketOpen && d.batch == nil && !ui.settings)
      if developerMode {
        Text(MessageBar.channel(d.member == seat && d.compartment?.key == pocket.key ? [seat] : nil))
          .font(TypeScale.caption).foregroundStyle(t.quiet)
      }
      compose
    }.frame(maxWidth: 740).frame(maxWidth: .infinity).background(t.canvas).buttonStyle(.plain)
      .alert("刪除此句和由它摘出的筆記？", isPresented: present($editor.removing), presenting: editor.removing) { id in
        Button("取消", role: .cancel) {}
        Button("刪除", role: .destructive) {
          d.attempt {
            try d.changePocket(pocket.key) { p in
              if p.posts.contains(where: { $0.id == id && !$0.fromRoom }) { p.forget(id) }
            }
          }
        }
      }
  }
}

struct PocketPanel: View {
  @AppStorage("developerMode") var developerMode = false
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let seat: Member, key: String
  @StateObject var editor = PocketEditor()
  @Environment(\.tones) var t
  func context(_ item: NoteTrace) -> String {
    let provider =
      !developerMode
      ? item.engine.basicLabel ?? "其他夥伴" : (item.mock && item.engine != .mock ? "模擬 · " : "") + item.engine.label
    return (item.direct ? "私聊" : "討論") + " · " + provider
  }
  @ViewBuilder func links(_ items: [NoteTrace]) -> some View {
    ForEach(items) { item in
      Button {
        editor.selected = item.id
      } label: {
        HStack(alignment: .center, spacing: 10) {
          VStack(alignment: .leading, spacing: 4) {
            Text(context(item)).foregroundStyle(t.ink).font(TypeScale.small)
            Text(item.date.formatted(date: .numeric, time: .shortened) + " · " + item.id.prefix(6))
          }
          Spacer(minLength: 0)
          Image(systemName: "chevron.forward").accessibilityHidden(true)
        }.frame(minHeight: 44).contentShape(Rectangle())
      }.accessibilityHint("查看這次核對的提問和他的回覆")
    }
  }
  @ViewBuilder func references(_ note: PrivateNote) -> some View {
    let items = d.history(key, noteID: note.id)
    if !items.isEmpty {
      let label = Text("曾附於 \(items.count) 次核對")
      VStack(alignment: .leading, spacing: 6) {
        #if os(iOS) || PARLEY_MAC
          let expanded = Binding(get: { editor.opened == note.id }, set: { editor.opened = $0 ? note.id : nil })
          DisclosureGroup(isExpanded: expanded) {
            links(items)
          } label: {
            label.frame(minHeight: 44)
          }.tint(t.quiet)
        #else
          HStack {
            Image(systemName: editor.opened == note.id ? "chevron.down" : "chevron.forward")
            label
          }.frame(minHeight: 44)
          if editor.opened == note.id { links(items) }
        #endif
      }.font(TypeScale.caption).foregroundStyle(t.quiet)
    }
  }
  @ViewBuilder func card(_ note: PrivateNote, _ included: Bool) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Label(note.kept ? "長期筆記" : "待確認筆記", systemImage: note.kept ? "bookmark" : "pencil.line").font(
          TypeScale.caption.weight(.semibold))
        Spacer()
        Text(included ? "下次核對" : "只留本機").font(TypeScale.caption).foregroundStyle(t.quiet)
      }
      Text(verbatim: note.text).font(TypeScale.body).lineSpacing(5)
      references(note)
      let revise = { (keep: Bool) in editor.apply { try d.reviseNote(key, id: note.id, keep: keep) } }
      HStack(spacing: 10) {
        if !note.kept { Button(action: { revise(true) }) { Text("保留為長期筆記").miniPrimary(t) } }
        Button(action: { revise(false) }) { Text(note.kept ? "移除筆記" : "捨棄").minorAction(t) }
      }
    }.padding(14).paper(t.card)
  }
  var body: some View {
    if let opened = editor.opened, let selected = editor.selected,
      let trace = d.history(key, noteID: opened).first(where: { $0.id == selected }),
      let record = d.reviewed(key, noteID: opened, batch: selected)
    {
      VStack(spacing: 0) {
        SheetTitle(name: "當次核對", caption: "回筆記") { editor.selected = nil }
        Viewport {
          VStack(alignment: .leading, spacing: 18) {
            Text(context(trace)).font(TypeScale.key)
            Text(trace.date.formatted(date: .abbreviated, time: .standard)).font(TypeScale.caption).foregroundStyle(
              t.quiet)
            readback("當時的提問", record.question)
            readback("他的回覆", record.response ?? "本機沒有保留這次回覆。")
            Text("當時已確認附上這則筆記，不代表模型已採納。").font(TypeScale.small).foregroundStyle(t.quiet)
            if developerMode {
              Text(verbatim: "批次 " + trace.id).font(TypeScale.caption.monospaced()).foregroundStyle(t.quiet)
            }
          }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
        }
      }.background(t.canvas)
    } else {
      notes
    }
  }
  func readback(_ title: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 7) {
      Text(title).font(TypeScale.caption).foregroundStyle(t.quiet)
      Text(verbatim: value).font(TypeScale.body).lineSpacing(5)
    }.padding(14).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
  }
  var notes: some View {
    VStack(spacing: 0) {
      SheetTitle(name: "他的筆記", caption: "完成") { ui.pocketOpen = false }
      Viewport {
        if let pocket = d.compartment, pocket.key == key,
          let slice = try? PocketSlice(pocket, omit: pocket.engineChanged == true)
        {
          VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
              Face(member: seat, size: 46)
              VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: seat.name).font(TypeScale.key)
                if developerMode {
                  Text("本席約 \(slice.tokens) / 600 tokens · 折疊 \(slice.folded.count) 則").font(TypeScale.caption)
                    .foregroundStyle(t.quiet)
                }
              }
            }
            if pocket.engineChanged == true { Text("換了 AI，預設不帶入筆記。送出前可以重新選擇。").font(TypeScale.caption) }
            Text("回覆摘成短句後，先由你決定要不要保留。私人連結只留在這裡。").font(TypeScale.small).lineSpacing(4)
              .foregroundStyle(t.quiet)
            HStack {
              #if os(iOS) || PARLEY_MAC
                TextField("手動新增私有筆記", text: $editor.text, axis: .vertical).lineLimit(1...5).textFieldStyle(.plain)
              #else
                Text("手動新增私有筆記").foregroundStyle(t.quiet)
              #endif
              Spacer(minLength: 1)
              Button(action: { editor.apply(clear: true) { try d.keepNote(key, text: editor.text) } }) {
                Text("新增").minorAction(t)
              }
            }.padding(10).paper(t.card)
            if !editor.error.isEmpty { Text(editor.error).font(TypeScale.caption) }
            ForEach(pocket.notes.reversed()) { note in card(note, slice.notes.contains(note)) }
            if pocket.notes.isEmpty { Text("還沒有筆記。問一個問題，或直接記下工作重點。").foregroundStyle(t.quiet) }
          }.padding(18)
        }
      }
    }.background(t.canvas).buttonStyle(.plain)
  }
}

struct DotPanel: View {
  @ObservedObject var d: Desk
  let key: String
  @StateObject var editor = PocketEditor()
  @Environment(\.tones) var t
  @Environment(\.dismiss) var dismiss
  var gemini: Bool { key == d.geminiKey }
  var noun: String { gemini ? "回覆" : "交接" }
  var input: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let draft = d.dotDraft, draft.key == key {
        Text(gemini ? "只加入本議室的本機回覆串" : "核對後只加入這條專線").font(TypeScale.small.bold())
        Text(verbatim: draft.text).font(TypeScale.body).lineSpacing(5)
        Text("有效至 " + draft.until.formatted(date: .omitted, time: .standard)).font(TypeScale.caption).foregroundStyle(
          t.quiet)
        HStack {
          Button(action: d.cancelDot) { Text("返回修改").minorAction(t) }
          Spacer()
          Button(action: { editor.apply(clear: true) { try d.confirmDot(draft, raw: editor.text) } }) {
            Text("確認加入本機").miniPrimary(t)
          }
        }
      } else {
        #if os(iOS) || PARLEY_MAC
          TextField("輸入或貼上一句話", text: $editor.text, axis: .vertical)
            .textFieldStyle(.plain).lineLimit(2...5).autocorrectionDisabled().onChange(of: editor.text) {
              d.cancelDot()
            }
        #else
          Text(verbatim: editor.text.isEmpty ? "輸入或貼上一句話" : editor.text).foregroundStyle(
            editor.text.isEmpty ? t.quiet : t.ink)
        #endif
        Text("限一行、最多 120 字，不含連結或點名。").font(TypeScale.caption).foregroundStyle(t.quiet)
        Button(action: { editor.apply { try d.previewDot(key, raw: editor.text) } }) {
          Text("預覽" + noun).miniPrimary(t)
        }.disabled(editor.text.isEmpty)
        if !gemini {
          DisclosureGroup("進階：JSON 範例") {
            Text(verbatim: #"{"v":1,"kind":"handoff","note":"下一步"}"#).font(TypeScale.caption.monospaced())
          }.font(TypeScale.small).foregroundStyle(t.quiet).tint(t.quiet)
        }
      }
    }.padding(15).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
  }
  var body: some View {
    VStack(spacing: 0) {
      SheetTitle(name: gemini ? "Gemini App／網頁（手動）" : "本機交接") { dismiss() }
      Viewport {
        if d.manualScope(key) {
          VStack(alignment: .leading, spacing: 16) {
            Text(verbatim: d.book.room.label).font(TypeScale.caption).foregroundStyle(t.quiet)
            if let seat = d.member {
              HStack {
                Face(member: seat, size: 44)
                Text(verbatim: seat.name).font(TypeScale.key)
              }
            }
            Text(gemini ? "手動回覆 · 未驗證來源" : "手動加入的 Dot 交接 · 未驗證來源").font(TypeScale.small.bold())
            Text(
              gemini
                ? "從 Gemini 複製一句回覆，不貼分享連結或個資。只存於本機這間議室，不可點名、不匯出、不傳給模型。未連接 Google 帳號或 AGY。"
                : "未連接 Dot。交接只存於本機，限此專線查看，不會加入對話、筆記或傳給模型。請勿貼上密碼或個資。"
            )
            .font(TypeScale.small).foregroundStyle(t.quiet).lineSpacing(4)
            input
            if !editor.error.isEmpty { Text(editor.error).font(TypeScale.small) }
            if d.dotDraft == nil {
              let notes = d.dotNotes(key)
              if !notes.isEmpty { Text("已存於本機 · \(notes.count) 則").font(TypeScale.small.bold()) }
              ForEach(Array(notes.enumerated()), id: \.element.id) { index, item in
                VStack(alignment: .leading, spacing: 8) {
                  if gemini { Text("Gemini（手動）· 未驗證").font(TypeScale.caption.bold()).foregroundStyle(t.quiet) }
                  Text(verbatim: item.text).lineSpacing(5)
                  Button(action: { editor.removing = item.id.uuidString }) { Text("刪除" + noun).minorAction(t) }
                    .accessibilityLabel("刪除第 \(index + 1) 則\(noun)，共 \(notes.count) 則")
                }.padding(14).frame(maxWidth: .infinity, alignment: .leading).paper(t.card)
              }
            }
          }.padding(18)
        }
      }
    }.background(t.canvas).buttonStyle(.plain).onDisappear { if d.dotDraft?.key == key { d.cancelDot() } }
      .alert("刪除這則本機\(noun)？", isPresented: present($editor.removing), presenting: editor.removing) { value in
        Button("取消", role: .cancel) {}
        Button("刪除", role: .destructive) {
          if let id = UUID(uuidString: value) { editor.apply { try d.deleteDot(key, id: id, confirmed: true) } }
        }
      }
  }
}

#if os(macOS)
  import CryptoKit

  // This capability is short-lived, local and scoped. Not a device or vendor credential.
  @MainActor final class MCPGrant {
    typealias Handler = @MainActor (String, String, String, Object) throws -> Object
    private static var listeners = [String: (Data) -> Data?]()
    private let port: CFMessagePort, name: String
    private let deadline: ContinuousClock.Instant
    var onExpiry: (() -> Void)?
    private var seen = Set<Data>()
    let room: String, recall: Bool, propose: Bool, until: Date, code: String

    init(room: String, recall: Bool, propose: Bool, seconds: Double = 600, handler: @escaping Handler) throws {
      guard seconds > 0, seconds <= 600 else { throw Trouble(code: "hidden") }
      deadline = .now.advanced(by: .seconds(seconds))
      until = .now.addingTimeInterval(seconds)
      let secret = SymmetricKey(size: .bits256)
      code = secret.withUnsafeBytes { Data($0).base64EncodedString() }
      name = "dev.parley.mcp." + SHA256.hash(data: Data(code.utf8)).map { String(format: "%02x", $0) }.joined()
      self.room = room
      self.recall = recall
      self.propose = propose
      var context = CFMessagePortContext()
      guard !room.isEmpty, recall || propose,
        let created = CFMessagePortCreateLocal(
          nil, name as CFString,
          { port, _, data, _ in
            MainActor.assumeIsolated {
              guard let port, let name = CFMessagePortGetName(port), let data,
                let reply = MCPGrant.listeners[name as String]?(data as Data)
              else { return nil }
              return Unmanaged.passRetained(reply as CFData)
            }
          }, &context, nil)
      else { throw Trouble(code: "hidden") }
      port = created
      Self.listeners[name] = { [weak self] data in
        guard let self, ContinuousClock.now < self.deadline, Date.now < self.until,
          data.count <= 32768, self.seen.count < 512,
          let clear = try? AES.GCM.open(.init(combined: data), using: secret, authenticating: Data("request".utf8)),
          self.seen.insert(data.prefix(12)).inserted,
          let fields = try? JSONDecoder().decode([String: [String: String]].self, from: clear),
          fields.count == 1, let (tool, args) = fields.first
        else { return nil }
        let result: Object
        if tool == "tools/list" && args.isEmpty {
          result = ["recall": recall, "propose": propose]
        } else {
          guard (recall && tool == "recall_decisions") || (propose && tool == "propose_memory"),
            let value = try? handler(self.name, room, tool, args)
          else { return nil }
          result = value
        }
        guard Date.now < self.until, ContinuousClock.now < self.deadline, JSONSerialization.isValidJSONObject(result),
          let json = try? JSONSerialization.data(withJSONObject: result), json.count <= 65536
        else { return nil }
        return try? AES.GCM.seal(json, using: secret, authenticating: data.prefix(12)).combined
      }
      CFMessagePortSetDispatchQueue(created, .main)
      Task { [weak self, name] in
        try? await Task.sleep(for: .seconds(seconds))
        Self.listeners[name] = nil
        self?.revoke()
        self?.onExpiry?()
      }
    }
    func revoke() {
      Self.listeners[name] = nil
      CFMessagePortInvalidate(port)
    }
  }
#endif
