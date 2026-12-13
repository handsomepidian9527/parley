import SwiftUI
import UniformTypeIdentifiers

let ink = Color(red: 0.08, green: 0.18, blue: 0.23)
let paper = Color(red: 1, green: 0.98, blue: 0.94)
let apricot = Color(red: 1, green: 0.72, blue: 0.46)
let labels = [
  "current": "現行決定", "history": "歷史決定", "conflict": "尚待裁決", "dissent": "反方原句", "foreign": "外來紀錄", "note": "筆記",
  "work": "工作證據", "review": "互審", "ask": "提問", "answer": "回覆", "pin": "置頂", "bookmark": "私人書籤", "reference": "直接引用",
  "explicit": "指定原句", "recent": "近期問答",
]
@main
struct ParleyApp: App {
  @StateObject private var desk = Desk()
  var body: some Scene { WindowGroup { Home(d: desk).tint(ink) } }
}
struct Badge: View {
  @AppStorage("letter") var letter = "P"
  @AppStorage("round") var round = true
  @AppStorage("warm") var warm = true
  var body: some View {
    ZStack {
      Circle().fill(warm ? apricot : Color.mint).offset(x: 11, y: -6)
      Text(String(letter.prefix(2))).font(.headline).foregroundStyle(.white)
        .frame(width: 46, height: 46).background(ink, in: RoundedRectangle(cornerRadius: round ? 24 : 11))
    }.frame(width: 46, height: 46).accessibilityHidden(true)
  }
}
final class HomeState: ObservableObject {
  @Published var settings = false
  @Published var importing = false
  @Published var create = false
  @Published var work = false
  @Published var project = ""
  @Published var room = ""
  @Published var search = ""
  @Published var deleting: String?
}
struct Home: View {
  @ObservedObject var d: Desk
  @Environment(\.scenePhase) var phase
  @StateObject var ui = HomeState()
  @ViewBuilder var intro: some View {
    Section {
      HStack(spacing: 22) {
        Badge()
        VStack(alignment: .leading) {
          Text("Parley").font(.largeTitle.bold())
          Text("換個人接手，也保留不同意見。").font(.subheadline)
        }
      }.listRowBackground(paper)
      Menu {
        ForEach(d.rooms, id: \.self) { r in Button(r.label) { d.select(r) } }
        Button("新增專案或房間") {
          ui.project = d.book.room.title
          ui.room = ""
          ui.create = true
        }
      } label: {
        Label(d.book.room.label, systemImage: "chevron.up.chevron.down").accessibilityLabel(
          "切換房間：\(d.book.room.label)")
      }
      if d.rows.isEmpty {
        Text("先留下一句決定，再記下誰不同意。只有你確認後才會傳給模型。")
        Button("用三句範例試試看", action: d.sample).buttonStyle(.bordered)
      }
    }
    if !d.inbox.isEmpty {
      Section("收件匣 · 尚未收錄") {
        ForEach(d.inbox, id: \.self) { url in
          let t = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
          Button {
            d.capture(t, from: url)
          } label: {
            Text(verbatim: t).lineLimit(2)
          }
          .swipeActions { Button("捨棄", role: .destructive) { d.attempt { try d.discard(url) } } }
        }
      }
    }
  }
  @ViewBuilder var composer: some View {
    Section("收下一句") {
      TextField("貼上原句，或寫下想問的事", text: $d.input, axis: .vertical).lineLimit(2...6).id("composer")
      HStack {
        PasteButton(payloadType: String.self) { if let t = $0.first { d.capture(t) } }.accessibilityLabel("貼上文字")
        Picker("類別", selection: $d.kind) {
          ForEach(["note", "decision", "dissent", "pin", "work", "bookmark"], id: \.self) { k in
            Text(k == "decision" ? "我的決定" : (labels[k] ?? k)).tag(k)
          }
        }.disabled(!d.old.isEmpty)
      }
      if !d.old.isEmpty || !d.replyIDs.isEmpty {
        ForEach(d.old + d.replyIDs, id: \.self) { id in
          Text("原句：\(d.rows.first{$0.str("id")==id}?.str("body") ?? "缺失")").font(.callout)
        }
      }
      if d.kind == "dissent" && d.replyIDs.isEmpty { Text("請從下方原句選「提出異議」。") }
      if d.kind == "bookmark" {
        Text("只存網址，不抓取網頁。")
      } else {
        Toggle("只留本機", isOn: $d.local).disabled(d.kind == "decision" && !d.old.isEmpty)
      }
      HStack {
        Button("確認收錄", action: d.save).buttonStyle(.borderedProminent).disabled(
          d.input.isEmpty || (d.kind == "dissent" && d.replyIDs.isEmpty))
        Button("取消", action: d.reset).buttonStyle(.bordered)
      }
    }
    Section {
      Picker("交接", selection: $ui.work) {
        Text("近三輪").tag(false)
        Text("工作證據").tag(true)
      }.pickerStyle(.segmented)
      if d.loading {
        ProgressView("正在核對原句…")
      } else if d.sending {
        ProgressView("等待回覆…")
      } else {
        ForEach(["local", "openai", "anthropic"], id: \.self) { to in
          Button(to == "local" ? "查看本機記憶" : "預覽給 \(to=="openai" ? "OpenAI":"Anthropic") 的內容") {
            d.prepare(to, refs: d.replyIDs, work: ui.work)
          }.disabled(d.input.isEmpty || (to != "local" && (d.local || d.kind == "bookmark")))
        }
      }
    } header: {
      Text("換人接著想")
    } footer: {
      Text("按預覽不會送出。每次跨模型分享都需重新確認。")
    }
  }
  @ViewBuilder var timeline: some View {
    Section("原句與決定 · \(d.rows.count)") {
      TextField("找原句或作者", text: $ui.search)
      ForEach(
        d.rows.reversed().filter {
          ui.search.isEmpty || ($0.str("body") + $0.str("author")).localizedCaseInsensitiveContains(ui.search)
        }, id: \.eventID
      ) { e in
        Entry(d: d, e: e, search: $ui.search).id(e.eventID)
          .listRowBackground(d.focus == e.eventID ? apricot.opacity(0.45) : Color.white)
          .swipeActions { Button("刪除", role: .destructive) { ui.deleting = e.eventID } }
      }
    }
    Section("離線交換") {
      Button("預覽 Markdown 匯出") { d.prepare("export") }
      Button("從檔案匯入") { ui.importing = true }
    }
  }
  var body: some View {
    NavigationStack {
      ScrollViewReader { scroll in
        List {
          intro
          composer
          timeline
        }.scrollContentBackground(.hidden).background(paper).foregroundStyle(ink)
          .onChange(of: d.focus) { _, id in if let id { withAnimation { scroll.scrollTo(id, anchor: .center) } } }
      }
      .toolbar { Button("設定") { ui.settings = true } }
      .onChange(of: d.wipeID) { _, _ in
        ui.room = ""
        ui.project = ""
        ui.search = ""
        ui.deleting = nil
      }
      .onChange(of: phase) { _, next in if next == .active { d.refresh() } }
      .sheet(isPresented: $ui.settings) { Settings(d: d) }
      .sheet(item: $d.preview) { p in Review(d: d, p: p) }
      .alert(
        "記憶還沒核對完，尚未送出", isPresented: Binding(get: { d.delay != nil }, set: { if !$0 { d.delay = nil } }),
        presenting: d.delay
      ) { q in
        Button("等一下") { d.calculate(q, wait: true) }
        if q.str("destination") != "export" {
          Button("改成只預覽這句") { d.prepare(q.str("destination"), question: q.str("question"), only: true) }
        }
        Button("取消", role: .cancel) {}
      }
      .alert("新增房間", isPresented: $ui.create) {
        TextField("專案名稱", text: $ui.project)
        TextField("房間名稱", text: $ui.room)
        Button("建立") {
          let id = d.rooms.first { $0.title == ui.project }?.project ?? UUID().uuidString
          d.select(Room(project: id, title: ui.project, id: UUID().uuidString, name: ui.room))
        }.disabled(
          ui.project.isEmpty || ui.room.isEmpty || d.rooms.contains { $0.title == ui.project && $0.name == ui.room })
        Button("取消", role: .cancel) {}
      }
      .alert("刪除這句原文？", isPresented: Binding(get: { ui.deleting != nil }, set: { if !$0 { ui.deleting = nil } })) {
        Button("取消", role: .cancel) {}
        Button("刪除", role: .destructive) { if let id = ui.deleting { d.remove(id) } }
      }
      .alert(
        "Parley", isPresented: Binding(get: { d.message != nil && !ui.settings }, set: { if !$0 { d.message = nil } })
      ) {
        Button("好") {}
      } message: {
        Text(d.message ?? "")
      }
      .fileImporter(
        isPresented: $ui.importing, allowedContentTypes: [UTType(filenameExtension: "md") ?? .plainText, .plainText]
      ) { result in d.attempt { d.loadPack(try result.get()) } }
      .fileExporter(
        isPresented: $d.exporting, document: d.pack, contentType: Pack.markdown, defaultFilename: "Parley.md"
      ) { result in
        d.attempt { _ = try result.get() }
        d.pack = nil
      }
    }
  }
}
struct Entry: View {
  @ObservedObject var d: Desk
  let e: Object
  @Binding var search: String
  @Environment(\.openURL) var openURL
  @StateObject private var link = LinkState()
  var body: some View {
    let id = e.eventID
    let status = e.str("status")
    VStack(alignment: .leading, spacing: 9) {
      Text("\(labels[status] ?? status) · \(e.str("author"))").font(.caption.bold())
        .padding(6).background(["conflict", "dissent"].contains(status) ? apricot : paper, in: .capsule)
      Text(verbatim: e.str("body")).textSelection(.enabled)
      if e.str("visibility") == "local" { Text("僅限本機").font(.caption) }
      if e.str("kind") == "bookmark", let u = web(e.str("body")) {
        Button("前往 \(u.host(percentEncoded: true) ?? "")") { link.open = true }
          .alert("離開 Parley？", isPresented: $link.open) {
            Button("取消", role: .cancel) {}
            Button("開啟網頁") { openURL(u) }
          } message: {
            Text(verbatim: "瀏覽器將連線至 \(u.host(percentEncoded: true) ?? "")。")
          }
      }
      ForEach((e["refs"] as? [String] ?? []) + (e["supersedes"] as? [String] ?? []), id: \.self) { ref in
        if let prev = d.rows.first(where: { $0.str("id") == ref }) {
          Button("回到「\(prev.str("body").prefix(30))」") {
            search = ""
            d.focus = ref
          }
        } else {
          Text("原句已刪除或尚未匯入")
        }
      }
      if ["current", "conflict"].contains(status) {
        Button(status == "conflict" ? "為所有分歧另立決定" : "更新這項決定") {
          d.reset()
          d.kind = "decision"
          d.local = e.str("visibility") == "local"
          d.old = e.decisions(in: d.rows)
          d.focus = "composer"
        }
      }
      if e.str("kind") == "decision" {
        Button("提出異議") {
          d.reset()
          d.kind = "dissent"
          d.replyIDs = [id]
          d.local = e.str("visibility") == "local"
          d.focus = "composer"
        }
      }
      if e.str("visibility") == "share" && status != "foreign" {
        Button("引用這句提問") {
          d.replyIDs = [id]
          d.focus = "composer"
        }
      }
      if status == "answer" {
        let dest = e.str("author") == "openai" ? "anthropic" : "openai"
        Button("請 \(dest) 挑戰這一點 · 先預覽") { d.prepare(dest, refs: [id], question: "請挑戰這個回答，保留原先的反對理由。") }
      }
    }.buttonStyle(.bordered)
  }
}

final class LinkState: ObservableObject { @Published var open = false }
