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
  @Environment(\.tones) var t
  var member: Member
  var size: CGFloat = 30
  var body: some View {
    let i = (0...5).contains(member.mark) ? member.mark : 5
    let color = [t.action, t.partner, t.verdict, t.concern, t.rival, t.ink][i]
    ZStack {
      Circle().fill(t.card)
      Circle().fill(color.opacity(0.13))
      Image(
        systemName: [
          "chevron.left.forwardslash.chevron.right", "paintbrush.pointed.fill", "point.3.connected.trianglepath.dotted",
          "hourglass", "checkmark.seal", "person.fill",
        ][i]
      )
      .font(.system(size: size * 0.45, weight: .semibold)).foregroundStyle(color)
    }.frame(width: size, height: size).overlay(Circle().stroke(t.card, lineWidth: 1.5)).accessibilityHidden(true)
  }
}
struct Rail<Content: View>: View {
  @ViewBuilder var content: () -> Content
  var body: some View {
    Viewport(horizontal: true) { HStack(spacing: 7, content: content).padding(.horizontal, 12) }
      .frame(height: 46)
  }
}
struct Studio: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let wide: Bool
  var body: some View {
    GeometryReader { geo in
      HStack(spacing: 0) {
        if wide && ui.sidebar {
          GroupIndex(d: d, ui: ui).frame(width: geo.size.width > 1100 ? 238 : 210)
          Divider()
        }
        VStack(spacing: 0) {
          RoomHeader(d: d, ui: ui, wide: wide)
          Divider()
          ChatTimeline(d: d, ui: ui, wide: wide)
          if !d.progress.isEmpty {
            Text("等待回覆 · " + d.progress.joined(separator: "、")).font(TypeScale.caption).foregroundStyle(t.quiet)
          }
          MessageBar(d: d, ui: ui).disabled(d.sending || d.loading)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(t.card)
        if wide && ui.panel {
          Divider()
          MemoryPane(d: d, ui: ui, side: true).frame(width: geo.size.width > 1100 ? 305 : 237)
        }
      }.background(t.canvas)
    }
  }
}
struct GroupIndex: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var body: some View {
    VStack(spacing: 10) {
      HStack {
        ZStack {
          Counterpoint().fill(t.action)
          Counterpoint().fill(t.verdict).rotationEffect(.degrees(180))
        }.frame(width: 29, height: 29)
        Text("Parley").font(TypeScale.title)
        Spacer()
        Button {
          ui.startRoom(d)
        } label: {
          Image(systemName: "square.and.pencil").iconHit("新建群聊")
        }
      }.padding(.leading, 15)
      ForEach(["群聊與專案", "決策總覽", "收件匣"], id: \.self) { title in
        let tab = title == "群聊與專案" ? 0 : title == "決策總覽" ? 1 : 2
        Button {
          ui.tab = tab
        } label: {
          Label(title, systemImage: ["bubble.left.and.bubble.right", "checkmark.seal", "tray"][tab]).font(
            TypeScale.small.bold()
          )
          .foregroundStyle(ui.tab == tab ? t.action : t.quiet).rowHit().padding(.horizontal, 12).paper(
            ui.tab == tab ? t.wash : .clear, 12)
        }.padding(.horizontal, 10)
      }
      Divider()
      if ui.tab == 0 {
        VStack(alignment: .leading) {
          #if os(iOS) || PARLEY_MAC
            TextField("找群聊與決定", text: $ui.search).textFieldStyle(.roundedBorder).padding(.horizontal, 12)
          #else
            Label("找群聊與決定", systemImage: "magnifyingglass").font(TypeScale.caption).foregroundStyle(t.quiet).padding(12)
          #endif
          Viewport {
            VStack(alignment: .leading, spacing: 10) {
              ForEach(
                d.overview.filter {
                  ui.search.isEmpty || ($0.room.label + $0.summary).localizedCaseInsensitiveContains(ui.search)
                }
              ) { item in
                Button {
                  ui.visit(d, item.room)
                } label: {
                  VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: item.room.title).font(TypeScale.caption).foregroundStyle(t.quiet)
                    Text(verbatim: item.room.name).font(TypeScale.body.bold()).lineLimit(2)
                    Text(verbatim: item.summary).font(TypeScale.caption).foregroundStyle(t.quiet).lineLimit(2)
                  }.rowHit().padding(11).paper(item.id == d.book.room.roomKey ? t.card : .clear, 13)
                }
              }
            }.padding(.horizontal, 10)
          }
        }
      } else if ui.tab == 1 {
        Viewport { Decisions(d: d, ui: ui) }
      } else {
        #if os(iOS) || PARLEY_MAC
          Inbox(d: d, ui: ui)
        #endif
      }
      Spacer(minLength: 0)
      Button {
        ui.startRoom(d)
      } label: {
        Label("新建群聊", systemImage: "plus").rowHit().foregroundStyle(t.action)
      }.padding(.horizontal, 18)
    }.padding(.vertical, 12).buttonStyle(.plain)
  }
}
struct RoomHeader: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let wide: Bool
  var body: some View {
    HStack(spacing: 0) {
      Button {
        if wide { ui.sidebar.toggle() } else { ui.path = [] }
      } label: {
        Image(systemName: wide ? "sidebar.left" : "chevron.left").iconHit("群聊與專案")
      }
      ViewThatFits(in: .horizontal) {
        HStack(spacing: wide ? -10 : -9) {
          ForEach(d.team.members.prefix(3)) { Face(member: $0, size: wide ? 31 : 21) }
        }.fixedSize().padding(.trailing, wide ? 10 : 5)
        Color.clear.frame(width: 0, height: 0)
      }.layoutPriority(-1)
      VStack(alignment: .leading, spacing: 3) {
        Text(verbatim: d.book.room.name).font(TypeScale.body.bold()).lineLimit(1)
        Text(verbatim: d.book.room.title).font(TypeScale.compact).foregroundStyle(t.quiet).padding(.horizontal, 7)
          .padding(.vertical, 2).paper(t.canvas, 7).lineLimit(1)
      }
      Spacer(minLength: 2)
      Button {
        if wide { ui.panel.toggle() } else { ui.memory = true }
      } label: {
        HStack(spacing: 3) {
          Image(systemName: "sparkles")
          ViewThatFits(in: .horizontal) {
            Text("共享記憶").fixedSize()
            Text("記憶").fixedSize()
          }
          if !d.here.dissent.isEmpty {
            Text("\(d.here.dissent.count)").font(TypeScale.compact.bold()).foregroundStyle(t.concern)
          }
        }.font(TypeScale.caption.bold()).foregroundStyle(t.action).padding(.horizontal, 9).padding(.vertical, 7).paper(
          t.wash, 18
        ).iconHit("共享記憶，\(d.here.dissent.count) 則異議")
      }
      Button {
        ui.editingID = nil
        ui.editing = true
        ui.creation = true
      } label: {
        ViewThatFits(in: .horizontal) {
          if wide {
            Label("添加成員", systemImage: "person.badge.plus").font(TypeScale.caption.bold()).fixedSize().padding(
              .horizontal, 9)
          }
          Image(systemName: "person.badge.plus")
        }.iconHit("添加成員")
      }.disabled(d.sending)
      Button {
        ui.settings = true
      } label: {
        Image(systemName: "gearshape").iconHit("設定")
      }
    }.buttonStyle(.plain).padding(.vertical, 8).padding(.horizontal, 4)
    HStack(spacing: 0) {
      Button {
        ui.finding.toggle()
        ui.filter = ""
      } label: {
        Image(systemName: "line.3.horizontal.decrease.circle").iconHit("篩選訊息")
      }.buttonStyle(.plain)
      Rail {
        if d.team.members.isEmpty {
          Button("＋ 添加成員") {
            ui.editing = true
            ui.creation = true
          }
        }
        ForEach(d.team.members) { m in
          #if os(iOS) || PARLEY_MAC
            Menu {
              Button("檢視或編輯任務") {
                ui.editingID = m.id
                ui.editing = true
                ui.creation = true
              }
              Button(d.team.leader == m.id ? "取消領隊" : "設為領隊") {
                var team = d.team
                team.leader = team.leader == m.id ? nil : m.id
                d.attempt { try d.replaceTeam(team) }
              }
              Button("移除成員…", role: .destructive) { ui.removing = m.id }
            } label: {
              chip(m)
            }.buttonStyle(.plain).fixedSize().disabled(d.sending)
          #else
            chip(m)
          #endif
        }
      }
    }.padding(.bottom, 3)
    if ui.finding { TextField("找人名或原文", text: $ui.filter).textFieldStyle(.roundedBorder).padding(10) }
  }
  func chip(_ m: Member) -> some View {
    HStack(spacing: 6) {
      Face(member: m, size: 23)
      Text(verbatim: m.name).font(TypeScale.caption.bold())
      if m.id == d.team.leader { Image(systemName: "crown.fill").font(TypeScale.compact).foregroundStyle(t.verdict) }
      Circle().fill(d.progress.contains(m.name) ? t.concern : m.engine == .mock ? t.verdict : t.quiet).frame(
        width: 6, height: 6)
      Image(systemName: "ellipsis").font(TypeScale.caption).foregroundStyle(t.quiet)
    }.padding(.leading, 5).padding(.trailing, 10).padding(.vertical, 5).paper(t.canvas, 18).frame(minHeight: 44)
      .accessibilityLabel(
        m.name + (m.id == d.team.leader ? "，領隊，" : "，") + m.engine.label + "，"
          + (d.progress.contains(m.name) ? "等待中" : m.engine == .mock ? "本機就緒" : "核對時檢查連線"))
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
      (!$0.helper || (!migrated.contains($0.eventID) && !ui.filter.isEmpty))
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
      VStack(alignment: .leading, spacing: wide ? 25 : 18) {
        if rows.isEmpty {
          if !ui.filter.isEmpty {
            Blank(symbol: "magnifyingglass", title: "沒有相符訊息", detail: "改用另一個關鍵字。")
          } else {
            Blank(symbol: "person.3", title: "這輪想請誰看？", detail: "點 @ 所有人，再按 ↑ 先看完整內容。\n模擬成員只在本機報到，不呼叫模型。")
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
    ui.filter = ""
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
        Button("依領隊提案選擇成員…") {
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
  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      if own {
        Spacer(minLength: 34)
        more
      } else {
        Face(member: report?.member ?? Member(name: row.author, duty: "", mark: 5), size: wide ? 37 : 32)
      }
      VStack(alignment: own ? .trailing : .leading, spacing: 6) {
        if !own {
          HStack(spacing: 7) {
            Text(verbatim: row.author).font(TypeScale.small.bold())
            if let report {
              Text((report.mock && report.member.engine != .mock ? "模擬 · " : "") + report.member.engine.label)
                .font(TypeScale.compact.bold()).foregroundStyle(t.verdict).padding(.horizontal, 7).padding(.vertical, 3)
                .paper(t.verdict.opacity(0.10), 7)
            }
          }
          HStack(spacing: 10) {
            Text(row.clock)
            if let report {
              Text("工作了 " + seconds(report.elapsed))
              Button {
                ui.report = row.eventID
              } label: {
                Text("查看過程 ↗").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
              }.buttonStyle(.plain).foregroundStyle(t.action)
            }
          }.font(TypeScale.caption).foregroundStyle(t.quiet)
        }
        ForEach(row.replaced + row.related, id: \.self) { id in
          Quotation(
            title: row.status == "dissent" ? "反對" : row.replaced.contains(id) ? "取代" : "引用",
            target: d.rows.first { $0.eventID == id }
          ) { d.jump(id) }
        }
        if let comparison = Entry(d: d, ui: ui, row: row).comparison {
          Quotation(title: "同題最近另一答 · \(comparison.0)", target: comparison.1) { d.jump(comparison.1.eventID) }
        }
        if ["history", "current", "conflict", "dissent", "bookmark", "pin", "work", "foreign"].contains(row.status) {
          Text((labels[row.status] ?? row.status) + (row.mask ? " · 本機" : "")).font(TypeScale.caption.bold())
            .foregroundStyle(row.status == "dissent" ? t.concern : t.verdict)
        }
        VStack(alignment: .leading, spacing: 6) {
          if let names = d.register.mentions[row.eventID] {
            Text(
              verbatim: (names.count == d.team.members.count && Set(names) == Set(d.team.members.map(\.name))
                ? "@所有人" : names.map { "@" + $0 }.joined(separator: " "))
            ).font(TypeScale.caption.bold()).foregroundStyle(t.action)
          }
          Text(verbatim: row.text).font(TypeScale.body).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }.padding(.horizontal, own ? 14 : 0).padding(.vertical, own ? 10 : 0).paper(own ? t.wash : .clear)
        if own { Text(row.clock).font(TypeScale.compact).foregroundStyle(t.quiet) }
      }
      if !own {
        Spacer(minLength: 0)
        more
      }
    }.frame(maxWidth: .infinity, alignment: own ? .trailing : .leading)
      #if os(iOS) || PARLEY_MAC
        .contextMenu { if !d.sending { commands } }
      #endif
  }
}
func seconds(_ ms: Int) -> String { String(format: "%.1f s", Double(ms) / 1000) }
struct MessageBar: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @Environment(\.tones) var t
  @FocusState private var typing: Bool
  var mode: String {
    d.waking
      ? (!d.typedRecipients && d.mentions.isEmpty && d.team.leader != nil ? "預設喚醒領隊" : "喚醒所選成員")
      : d.kind == "note"
        ? "僅記錄背景" : d.kind == "decision" ? "拍板為決定" : d.kind == "dissent" ? "標記為異議" : labels[d.kind] ?? "本機"
  }
  var blocked: Bool {
    (d.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && d.mentions.isEmpty)
      || (d.kind == "dissent" && d.replyIDs.isEmpty)
  }
  func tag(_ name: String, _ selected: Bool, _ tap: @escaping () -> Void) -> some View {
    Button(action: tap) {
      Text(verbatim: name).font(TypeScale.caption.bold()).foregroundStyle(selected ? t.onAction : t.action)
        .padding(.horizontal, 11).padding(.vertical, 7).paper(selected ? t.action : t.wash, 17).frame(minHeight: 44)
    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
  }
  var body: some View {
    VStack(spacing: 0) {
      Rail {
        tag("@ 所有人", !d.mentions.isEmpty && d.mentions.count == d.team.members.count) { d.address(nil) }.disabled(
          d.team.members.isEmpty)
        ForEach(d.candidates) { m in
          tag(m.name, d.mentions.contains(m.id)) { d.address(m) }
            .accessibilityLabel(m.name + (m.id == d.team.leader ? "，領隊" : ""))
        }
      }
      VStack(alignment: .leading, spacing: 4) {
        if d.old.count > 1 {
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
        let hint = "發送群消息… 輸入 @ 選擇要喚醒的成員"
        #if os(iOS) || PARLEY_MAC
          TextField(hint, text: Binding(get: { d.input }, set: { d.typed($0) }), axis: .vertical).lineLimit(1...4)
            .focused($typing).textFieldStyle(.plain)
            .onChange(of: ui.edit) { _, _ in typing = true }
        #else
          Text(verbatim: d.input.isEmpty ? hint : d.input).foregroundStyle(d.input.isEmpty ? t.quiet : t.ink)
        #endif
        HStack(spacing: 1) {
          let ticket = d.ticket
          PasteTarget { [weak d] text in d?.receive(text, with: ticket) }
          Button {
            ui.attaching = true
          } label: {
            Image(systemName: "paperclip").iconHit("附加原句")
          }.disabled(!d.old.isEmpty)
          #if os(iOS) || PARLEY_MAC
            Menu {
              ForEach(["note", "decision", "dissent", "wake", "pin", "work", "bookmark"], id: \.self) { k in
                Button(
                  ["note": "僅記錄背景", "decision": "拍板為決定", "dissent": "標記為異議", "wake": "喚醒所選成員"][k] ?? labels[k] ?? ""
                ) {
                  d.kind = k == "wake" ? "note" : k
                  d.wake = k == "wake"
                  d.background = k == "note"
                  if !d.wake { d.mentions = [] }
                  if k == "dissent" && d.replyIDs.isEmpty { ui.attaching = true }
                }.disabled(!d.old.isEmpty || (k == "wake" && (d.local || d.work)))
              }
              Toggle("只留本機", isOn: $d.local).disabled(d.kind == "bookmark" || !d.old.isEmpty || d.wake)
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
      }.font(TypeScale.small).padding(.horizontal, 13).padding(.top, 12).padding(.bottom, 5).paper(t.canvas, 21)
        .padding(.horizontal, 12).padding(.bottom, 10)
    }
  }
  var selector: some View {
    Label(privateLink(d.input) ? "私人網址" : (d.local ? "本機 · " : "") + mode, systemImage: "chevron.down")
      .font(TypeScale.caption.bold()).foregroundStyle(t.action).frame(minHeight: 44)
  }
}
