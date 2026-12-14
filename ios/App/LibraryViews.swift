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
  var banner: String? { d.inbox.isEmpty ? nil : "有 \(d.inbox.count) 則新分享 → 整理" }
  var matches: [Overview] {
    d.overview.reversed().filter { item in
      ui.search.isEmpty || (item.room.label + " " + item.summary).localizedCaseInsensitiveContains(ui.search)
        || item.events.contains(where: {
          $0.str("kind") == "decision" && $0.text.localizedCaseInsensitiveContains(ui.search)
        })
    }
  }
  var body: some View {
    let matches = self.matches
    VStack(alignment: .leading, spacing: 12) {
      if let banner {
        Button(action: { ui.tab = 2 }) {
          Label(banner, systemImage: "tray").font(TypeScale.small.bold()).rowHit().padding(.horizontal, 10).paper(
            t.wash)
        }
      }
      ForEach(matches) { item in
        Button(action: { ui.visit(d, item.room) }) { IndexLine(d: d, item: item) }
      }
      if matches.isEmpty { Blank(symbol: "magnifyingglass", title: "找不到相符的話題", detail: "試試另一個關鍵字。") }
    }.buttonStyle(.plain).padding(14)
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
          VStack(alignment: .leading, spacing: 10) {
            Label(
              (labels[status] ?? status) + " · " + String(rows.count),
              systemImage: status == "dissent" ? "bubble.left.fill" : "checkmark.seal"
            )
            .font(TypeScale.body.bold()).accessibilityAddTraits(.isHeader)
            ForEach(rows, id: \.eventID) { row in
              if let item = all.first(where: { $0.id == row.roomKey }) {
                Button(action: { ui.visit(d, item.room, at: row.eventID) }) {
                  VStack(alignment: .leading, spacing: 7) {
                    Text(item.room.label + (row.mask ? " · 只留本機" : "")).font(TypeScale.caption).foregroundStyle(t.quiet)
                    Text(verbatim: status == "dissent" ? row.author + "：" + row.text : row.text).font(TypeScale.body)
                      .lineLimit(3)
                  }.rowHit().padding(14).paper(t.card)
                }.buttonStyle(.plain).accessibilityHint("看原話")
              }
            }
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
        Text("選好話題再記下來，只留在這裡。").font(TypeScale.caption).foregroundStyle(t.quiet)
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
        Button(action: { ui.discard = item }) {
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
      }.accessibilityLabel("選擇話題，目前為\(room?.label ?? "尚未指定")")
    #else
      choice(room)
    #endif
  }
  func choice(_ room: Room?) -> some View {
    Label(room?.label ?? "選擇話題", systemImage: "chevron.up.chevron.down")
      .font(TypeScale.caption.bold()).foregroundStyle(t.action).frame(minHeight: 44)
  }
  func save(_ room: Room?) -> some View {
    Button {
      if let room {
        d.accept(item, in: room)
        ui.targets[item.id] = nil
      }
    } label: {
      Text("記下來").font(TypeScale.small.bold()).padding(.horizontal, 16).frame(minHeight: 44)
        .foregroundStyle(room == nil ? t.quiet : t.onAction).paper(room == nil ? t.wash : t.action, 14)
    }.buttonStyle(.plain).disabled(room == nil || item.body == nil || d.sending)
      .accessibilityLabel("只在這台裝置記到\(room?.label ?? "還沒選擇的話題")")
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

struct MarkIdea: View {
  @ObservedObject var d: Desk
  let row: Object
  @Environment(\.tones) var t
  func mark(_ decision: Bool, _ target: Object? = nil) {
    d.attempt { try d.jot(row.text, room: row.roomKey, decision: decision, source: row, target: target) }
  }
  var body: some View {
    let old = d.here.heads.first
    if row.mask { Text("這句只留在這台裝置。設為決定後，也不會一起複製。").font(TypeScale.caption).foregroundStyle(t.quiet) }
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 12) { actions(old).fixedSize() }
      VStack(alignment: .leading, spacing: 0) { actions(old) }
    }.font(TypeScale.caption.bold()).foregroundStyle(t.quiet).buttonStyle(.plain).disabled(d.sending)
  }
  @ViewBuilder func actions(_ old: Object?) -> some View {
    let decision = Label("設為決定", systemImage: "checkmark").frame(minHeight: 44)
    let reason = Label("記成不同意見", systemImage: "exclamationmark").frame(minHeight: 44)
    if let old, d.here.heads.count == 1, old.mask == row.mask {
      Menu(content: { Button("取代「" + old.text + "」") { mark(true, old) } }, label: { decision })
    } else if old == nil {
      Button(action: { mark(true) }, label: { decision })
    } else {
      let why = d.here.heads.count > 1 ? "有不同版本，請先在開發者模式選定一項。" : "有一句只留在這台裝置，不能取代另一句。"
      Button(action: { d.message = why }, label: { decision })
    }
    if d.here.heads.count > 1 {
      Menu {
        ForEach(d.here.heads, id: \.eventID) { target in Button(target.text) { mark(false, target) } }
      } label: {
        reason
      }
    } else {
      Button(action: { if let old { mark(false, old) } else { d.message = "先選一句設為決定，才能記下不同意見。" } }, label: { reason })
    }
  }
}

@MainActor func copyHere(_ text: String) -> Bool {
  #if os(iOS)
    UIPasteboard.general.setItems([["public.utf8-plain-text": text]], options: [.localOnly: true])
    return true
  #elseif PARLEY_MAC
    let board = NSPasteboard.general
    board.prepareForNewContents(with: .currentHostOnly)
    return board.setString(text, forType: .string)
  #else
    return false
  #endif
}
struct Highlights: View {
  @Environment(\.tones) var t
  let rows: [Object], demo: Bool
  let get: () -> String?, jump: (String) -> Void
  @StateObject private var flags = PocketEditor()
  func copy(_ expected: String, _ write: (String) -> Bool) -> Bool {
    guard let now = get(), expected.utf8.elementsEqual(now.utf8) else { return false }
    return write(now)
  }
  var body: some View {
    let heads = rows.filter { ["current", "conflict"].contains($0.status) }
    let issues = rows.filter { $0.status == "dissent" }
    let text = get()
    VStack(alignment: .leading, spacing: 15) {
      ForEach(heads, id: \.eventID) { row in
        VStack(alignment: .leading, spacing: 7) {
          HStack {
            StatusPoint(status: row.status)
            Text(row.status == "current" ? "現在的決定" : "還沒選定").font(TypeScale.small.bold())
            if row.mask && !demo { Label("只在這裡", systemImage: "lock").font(TypeScale.caption) }
          }.accessibilityAddTraits(.isHeader)
          Button(action: { jump(row.eventID) }) {
            Text(verbatim: row.text).font(TypeScale.title).rowHit()
          }
          ForEach(row.replaced, id: \.self) { id in
            if let old = rows.first(where: { $0.eventID == id }) {
              Button(action: { jump(id) }) {
                Label("原本是：" + old.text, systemImage: "clock.arrow.circlepath").lineLimit(2).rowHit()
                  .font(TypeScale.small).foregroundStyle(t.quiet)
              }.accessibilityHint("看原話")
            }
          }
        }.padding(18).paper(t.card)
      }
      if !issues.isEmpty {
        Text("不同意見").font(TypeScale.key).accessibilityAddTraits(.isHeader)
        ForEach(issues, id: \.eventID) { row in
          Button(action: { jump(row.eventID) }) {
            VStack(alignment: .leading, spacing: 6) {
              Text(verbatim: row.author + (row.mask && !demo ? " · 只留在這台裝置" : "")).font(TypeScale.small.bold())
              ForEach(row.related, id: \.self) { id in
                Text(verbatim: "針對「" + (rows.first { $0.eventID == id }?.text ?? "原話已移除") + "」").font(TypeScale.caption)
                  .foregroundStyle(t.quiet)
              }
              Text(verbatim: row.text).font(TypeScale.body)
            }.rowHit().padding(15).paper(t.card)
          }.accessibilityHint("看原話")
        }
      }
      if let text {
        MainAction(flags.copied ? "已複製 5 行 · 可以貼上了" : "複製重點帶去別的 AI") {
          flags.copied = copy(text, copyHere)
        }.onChange(of: text) { _, _ in flags.copied = false }
        Text(demo ? "只複製這個範例，不會送出。" : "只複製能分享的決定和不同意見，不會自動送出。").font(TypeScale.caption).foregroundStyle(t.quiet)
      } else if !heads.isEmpty {
        Text(heads.count > 1 ? "先選定一個決定，就能複製重點。" : "這項決定不能分享，不會放進剪貼簿。").font(TypeScale.caption).foregroundStyle(t.quiet)
      }
    }.buttonStyle(.plain)
  }
}
struct KeyPage: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @Environment(\.tones) var t
  @FocusState var focused: Bool
  var body: some View {
    let room = d.book.room.roomKey
    let wipe = d.wipeID
    let valid = { room == d.book.room.roomKey && wipe == d.wipeID && d.line == nil }
    let hint = ui.first == room && d.here.heads.isEmpty ? "寫下第一個決定…" : "記下想法、貼上剛聊到的重點…"
    let input = ui.jots[room] ?? ""
    VStack(spacing: 0) {
      if d.rows.allSatisfy(\.helper) {
        Spacer()
        VStack(spacing: 12) {
          MainAction("記下第一個決定") { focused = ui.beginFirst(d) }
          Button("看看怎麼運作（30 秒範例）", action: d.sample).frame(minHeight: 44).buttonStyle(.plain)
        }.frame(maxWidth: 334).padding()
        Spacer()
      } else {
        Viewport {
          VStack(alignment: .leading, spacing: 14) {
            Highlights(rows: d.rows, demo: false, get: { valid() ? d.brief : nil }, jump: { ui.locate(d, $0) })
            if d.here.heads.isEmpty { Text("先記下一句想法，或去討論把回覆設為決定。").font(TypeScale.small).foregroundStyle(t.quiet) }
            ForEach(
              d.rows.reversed().filter { ["note", "pin", "bookmark"].contains($0.status) && !$0.helper }, id: \.eventID
            ) { row in
              VStack(alignment: .leading, spacing: 2) {
                Button(action: { ui.locate(d, row.eventID) }) { Text(verbatim: row.text).rowHit() }.buttonStyle(.plain)
                if d.eligible(row) {
                  MarkIdea(d: d, row: row)
                } else if row.mask {
                  Text("只留在這台裝置").font(TypeScale.caption).foregroundStyle(t.quiet)
                }
              }.padding(14).paper(t.card)
            }
          }.padding(18)
        }
      }
      HStack {
        #if os(iOS) || PARLEY_MAC
          TextField(
            hint, text: Binding(get: { ui.jots[room] ?? "" }, set: { if valid() { ui.jots[room] = $0 } }),
            prompt: Text(hint).foregroundColor(t.quiet), axis: .vertical
          )
          .focused($focused).textFieldStyle(.plain).lineLimit(1...5)
        #else
          Text(verbatim: input.isEmpty ? hint : input).foregroundStyle(input.isEmpty ? t.quiet : t.ink)
        #endif
        Spacer(minLength: 0)
        Button {
          d.attempt {
            guard valid() else { return }
            try ui.saveJot(d, input, in: room)
            focused = false
          }
        } label: {
          Image(systemName: "arrow.up").miniPrimary(t).accessibilityLabel("記下來")
        }
        .buttonStyle(.plain).disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || d.sending)
      }.padding(12).paper(t.card).padding(14).frost(t.canvas)
    }
  }
}
