import SwiftUI

extension Overview {
  var dissentCue: String? {
    guard dissent.count == 1, let row = dissent.first, row.roomKey == id, row.str("visibility") == "share",
      row.related.count == 1, row.str("parent").isEmpty, row.replaced.isEmpty,
      let key = row.related.first, !key.isEmpty
    else { return nil }
    let matches = events.filter { $0.eventID == key }
    guard matches.count == 1, let target = matches.first, target.roomKey == id, target.str("visibility") == "share",
      let cue = target.decisionCue
    else { return nil }
    return "\(row.author) \(cue)"
  }
}

extension Dictionary where Key == String, Value == Any {
  var decisionCue: String? {
    guard str("kind") == "decision", ["current", "conflict", "history"].contains(status),
      !text.isEmpty, text.utf8.count <= 72, !text.contains(where: \.isNewline), !privateLink(text)
    else { return nil }
    return "針對「\(text)」"
  }
}

struct RoomIndex: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var body: some View {
    let matched = d.overview.filter { item in
      ui.search.isEmpty || (item.room.label + " " + item.summary).localizedCaseInsensitiveContains(ui.search)
        || item.events.contains(where: {
          $0.str("kind") == "decision" && $0.text.localizedCaseInsensitiveContains(ui.search)
        })
    }
    let previous = matched.first { $0.room == d.book.room && ui.search.isEmpty }
    let rest = matched.filter { $0.id != previous?.id }
    VStack(alignment: .leading, spacing: 18) {
      if let previous {
        Button {
          ui.visit(d, previous.room)
        } label: {
          VStack(alignment: .leading, spacing: 10) {
            HStack {
              let fresh = previous.events.isEmpty && d.rooms.count == 1
              Label(
                "\(fresh ? "從這裡開始" : "上次開啟") · \(previous.room.title)",
                systemImage: fresh ? "arrow.right.circle" : "clock.arrow.circlepath"
              )
              .font(TypeScale.caption.weight(.semibold)).foregroundStyle(t.action)
              Spacer()
              Text(previous.date).font(TypeScale.caption).foregroundStyle(t.quiet)
            }
            HStack {
              Text(previous.room.name).font(TypeScale.title).lineLimit(2)
              Spacer()
              Image(systemName: "arrow.up.right").foregroundStyle(t.action).accessibilityHidden(true)
            }
            Text(previous.events.isEmpty ? "輸入 @ 點名席位，或記下第一個決定" : previous.summary)
              .font(TypeScale.body).lineLimit(2)
            if !previous.dissent.isEmpty {
              let note = previous.dissentCue.map { " · " + $0 } ?? ""
              Label("\(previous.dissent.count) 則異議\(note)", systemImage: "bubble.left").font(TypeScale.caption.bold())
                .foregroundStyle(t.quiet).lineLimit(2)
            }
          }.padding(18).paper(t.wash, 22)
        }.buttonStyle(.plain)
      }
      if let previous { DirectLinks(d: d, ui: ui, room: previous.room) }
      ForEach(Array(NSOrderedSet(array: rest.map { $0.room.project })) as? [String] ?? [], id: \.self) { key in
        let group = rest.filter { $0.room.project == key }
        VStack(spacing: 9) {
          SectionLabel(name: group.first?.room.title ?? "")
          VStack(spacing: 0) {
            ForEach(group) { item in
              if item.id != group.first?.id { Divider().padding(.leading, 16) }
              Button {
                ui.visit(d, item.room)
              } label: {
                VStack(alignment: .leading, spacing: 7) {
                  HStack {
                    Text(item.room.name).font(TypeScale.body.weight(.semibold)).lineLimit(2)
                    Spacer(minLength: 6)
                    if !item.dissent.isEmpty {
                      Label("\(item.dissent.count)", systemImage: "bubble.left.fill").font(TypeScale.caption.bold())
                        .foregroundStyle(t.ink).accessibilityLabel("\(item.dissent.count) 則未解異議")
                    }
                    Text(item.date).font(TypeScale.caption).foregroundStyle(t.quiet).padding(.leading, 7)
                  }
                  Text(verbatim: item.summary).font(TypeScale.small).foregroundStyle(
                    item.heads.count > 1 ? t.ink : t.quiet
                  ).lineLimit(2)
                  if let cue = item.dissentCue {
                    Text(verbatim: cue).font(TypeScale.caption.bold()).foregroundStyle(t.ink).lineLimit(2)
                  }
                }.rowHit().padding(16)
              }.buttonStyle(.plain)
              DirectLinks(d: d, ui: ui, room: item.room).padding(.horizontal, 12)
            }
          }.paper(t.card)
        }
      }
      if matched.isEmpty { Blank(symbol: "magnifyingglass", title: "找不到相符的議室", detail: "試試專案名稱或決定中的關鍵字。") }
      if d.rooms.count == 1 && ui.search.isEmpty {
        Button {
          ui.startRoom(d)
        } label: {
          Label("開新議室", systemImage: "plus.circle").rowHit().foregroundStyle(t.action)
        }.buttonStyle(.plain)
      }
    }.padding(16)
  }
}

struct Decisions: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var body: some View {
    let all = d.overview
    VStack(alignment: .leading, spacing: 22) {
      ForEach(["conflict", "current", "dissent"], id: \.self) { status in
        let rows = all.flatMap(\.events).filter { $0.status == status }.sorted { $0.stamp > $1.stamp }
        if !rows.isEmpty {
          let color = t.ink
          VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
              StatusPoint(status: status)
              Image(
                systemName: status == "current"
                  ? "checkmark.seal.fill" : status == "conflict" ? "arrow.triangle.branch" : "bubble.left.fill"
              )
              .accessibilityHidden(true)
              Text(status == "conflict" ? "尚待裁決" : status == "current" ? "現行決定" : "未解異議").accessibilityAddTraits(
                .isHeader)
              Text("\(rows.count)").monospacedDigit()
            }.font(TypeScale.body.weight(.semibold)).foregroundStyle(color).padding(.leading, 3)
            VStack(spacing: 0) {
              ForEach(rows, id: \.eventID) { row in
                if let item = all.first(where: { $0.id == row.roomKey }) {
                  if row.eventID != rows.first?.eventID { Divider().padding(.leading, 16) }
                  Button {
                    ui.visit(d, item.room, at: row.eventID)
                  } label: {
                    HStack {
                      VStack(alignment: .leading, spacing: 7) {
                        Text(item.room.label).font(TypeScale.caption).foregroundStyle(t.quiet)
                        Text(verbatim: status == "dissent" ? row.author + "：" + row.text : row.text).lineLimit(3)
                          .font(TypeScale.body.weight(status == "dissent" ? .regular : .medium))
                        if row.mask {
                          Label("只留本機", systemImage: "lock.fill").font(TypeScale.caption).foregroundStyle(t.quiet)
                        }
                      }.rowHit()
                      Image(systemName: "chevron.right").font(TypeScale.caption).foregroundStyle(t.quiet)
                        .accessibilityHidden(true)
                    }.padding(15)
                  }.buttonStyle(.plain).accessibilityHint("進入議室，定位這句原文")
                }
              }
            }.paper(t.card)
          }
        }
      }
      if !all.contains(where: { !$0.heads.isEmpty || !$0.dissent.isEmpty }) {
        Blank(symbol: "checkmark.seal", title: "還沒有要裁決的事", detail: "到議室寫下第一項決定，異議也會一起保留。")
        MainAction("回到議室") { ui.tab = 0 }
      }
    }.padding(16)
  }
}

struct InboxLead: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  var body: some View {
    HStack {
      VStack(alignment: .leading, spacing: 5) {
        Text("待核對 · \(d.inbox.count)").font(TypeScale.key)
        Text("選好議室再收錄，只留本機。").font(TypeScale.caption).foregroundStyle(t.quiet)
      }
      Spacer()
      let ticket = d.ticket
      PasteTarget { [weak d] text in d?.receive(text, with: ticket, inbox: true) }
    }.padding(.vertical, 8)
  }
}
struct Envelope: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let item: Incoming
  var body: some View {
    let text = item.body ?? ""
    let bookmark = privateLink(text)
    let hit = d.suggestion(text)
    let target = ui.targets[item.id] ?? hit?.0
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label(bookmark ? "私人書籤" : "文字", systemImage: bookmark ? "link" : "text.alignleft")
          .font(TypeScale.caption.bold()).foregroundStyle(t.action)
        Spacer()
        Button {
          ui.discard = item
        } label: {
          Image(systemName: "trash").iconHit("捨棄暫存").foregroundStyle(t.quiet)
        }.buttonStyle(.plain)
      }
      Text(verbatim: item.body ?? "無法讀取，請重新分享。").font(TypeScale.body).fixedSize(horizontal: false, vertical: true)
      if let hit {
        Text("依據：內容提到「\(hit.1)」").font(TypeScale.caption).foregroundStyle(t.quiet)
      }
      ViewThatFits(in: .horizontal) {
        HStack {
          choices(target)
          Spacer()
          save(target)
        }
        VStack(alignment: .leading) {
          choices(target)
          save(target)
        }
      }
    }.padding(.horizontal, 15).padding(.vertical, 8).paper(t.card)
  }
  @ViewBuilder func choices(_ room: Room?) -> some View {
    #if os(iOS) || PARLEY_MAC
      Menu {
        ForEach(d.rooms, id: \.roomKey) { r in Button(r.label) { ui.targets[item.id] = r } }
      } label: {
        choice(room)
      }.accessibilityLabel("選擇議室，目前為\(room?.label ?? "尚未指定")")
    #else
      choice(room)
    #endif
  }
  func choice(_ room: Room?) -> some View {
    Label(room?.label ?? "選擇議室", systemImage: "chevron.up.chevron.down")
      .font(TypeScale.caption.bold()).foregroundStyle(t.action).frame(minHeight: 44)
  }
  func save(_ room: Room?) -> some View {
    Button {
      if let room {
        d.accept(item, in: room)
        ui.targets[item.id] = nil
      }
    } label: {
      Text("收錄").font(TypeScale.small.bold()).padding(.horizontal, 16).frame(minHeight: 44)
        .foregroundStyle(room == nil ? t.quiet : t.onAction).paper(room == nil ? t.wash : t.action, 14)
    }.buttonStyle(.plain).disabled(room == nil || item.body == nil || d.sending)
      .accessibilityLabel("只在本機收錄至\(room?.label ?? "尚未指定的議室")")
  }
}
#if os(iOS) || PARLEY_MAC
  struct Inbox: View {
    @Environment(\.tones) var t
    @ObservedObject var d: Desk
    @ObservedObject var ui: HomeState
    var body: some View {
      VStack(spacing: 0) {
        InboxLead(d: d).padding(.horizontal, 16)
        if d.inbox.isEmpty {
          Blank(symbol: "tray", title: "都整理好了", detail: "在其他 App 分享文字或網址到 Parley，也可以按右上方貼上。")
          Spacer()
        } else {
          List(d.inbox) { item in
            Envelope(d: d, ui: ui, item: item).listRowSeparator(.hidden).listRowBackground(Color.clear)
              .swipeActions(allowsFullSwipe: false) { Button("捨棄", role: .destructive) { ui.discard = item } }
          }.listStyle(.plain).scrollContentBackground(.hidden)
        }
      }.background(t.canvas)
    }
  }
#endif
