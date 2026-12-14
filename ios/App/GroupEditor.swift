import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// Never store paths or original files. Redraw one bounded frame, then retain only pixel-bearing PNG chunks.
enum PortraitFile {
  static func load(_ url: URL) throws -> Data {
    let granted = url.startAccessingSecurityScopedResource()
    defer { if granted { url.stopAccessingSecurityScopedResource() } }
    let info = try url.resourceValues(forKeys: [
      .isRegularFileKey, .isSymbolicLinkKey, .isUbiquitousItemKey, .volumeIsLocalKey, .fileSizeKey,
    ])
    guard url.isFileURL, info.isRegularFile == true, info.isSymbolicLink != true, info.isUbiquitousItem != true,
      info.volumeIsLocal == true,
      (info.fileSize ?? Int.max) <= 8_388_608
    else { throw Trouble(code: "image") }
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    return try thumbnail(handle.read(upToCount: 8_388_609) ?? Data())
  }
  static func thumbnail(_ input: Data) throws -> Data {
    let bad = Trouble(code: "image")
    guard !input.isEmpty, input.count <= 8_388_608,
      let source = CGImageSourceCreateWithData(input as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
      let type = CGImageSourceGetType(source) as String?,
      [UTType.png.identifier, UTType.jpeg.identifier].contains(type),
      CGImageSourceGetCount(source) == 1,
      let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int,
      (1...8192).contains(w), (1...8192).contains(h), w * h <= 40_000_000,
      let thumb = CGImageSourceCreateThumbnailAtIndex(
        source, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: 384,
        ] as CFDictionary),
      let context = CGContext(
        data: nil, width: 144, height: 144, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw bad }
    let scale = 144 / CGFloat(min(thumb.width, thumb.height))
    let width = CGFloat(thumb.width) * scale
    let height = CGFloat(thumb.height) * scale
    context.interpolationQuality = .high
    context.draw(thumb, in: CGRect(x: (144 - width) / 2, y: (144 - height) / 2, width: width, height: height))
    let result = NSMutableData()
    guard let image = context.makeImage(),
      let dest = CGImageDestinationCreateWithData(result, UTType.png.identifier as CFString, 1, nil)
    else { throw bad }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { throw bad }
    let raw = result as Data
    var clean = Data(raw.prefix(8))
    var offset = 8
    while offset + 12 <= raw.count {
      let size = raw[offset..<offset + 4].reduce(0) { $0 * 256 + Int($1) }
      let end = offset + 12 + size
      guard end <= raw.count else { throw bad }
      if ["IHDR", "IDAT", "IEND"].contains(String(decoding: raw[(offset + 4)..<(offset + 8)], as: UTF8.self)) {
        clean.append(raw[offset..<end])
      }
      offset = end
    }
    guard picture(clean) != nil else { throw bad }
    return clean
  }
  static func picture(_ data: Data) -> CGImage? {
    guard data.count <= 100_000, let source = CGImageSourceCreateWithData(data as CFData, nil),
      CGImageSourceGetType(source) as String? == UTType.png.identifier,
      let p = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      p[kCGImagePropertyPixelWidth] as? Int == 144, p[kCGImagePropertyPixelHeight] as? Int == 144
    else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
  }
}

@MainActor final class SetupForm: ObservableObject {
  @Published var name = "" { didSet { refreshNames() } }
  @Published var clearingArchive: String?
  @Published var project = ""
  @Published var title = ""
  @Published var team = Team()
  @Published var filter = ""
  @Published var error = ""
  @Published var importing = false
  @Published var imageError = ""
  @Published var stageVisible = false
  @Published var edit: String?
  @Published var pictures = [String: Data]()
  let roles = Member.catalog
  var ready = false
  func canSave(editing: Bool) -> Bool {
    team.valid
      && (editing
        || (!team.members.isEmpty && name.count <= 80 && title.count <= 80
          && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
  }
  func refreshNames() {
    for i in team.members.indices {
      let role = team.members[i]
      if let fallback = role.automaticTopic {
        let next = role.defaultName(name.isEmpty ? fallback : name, in: team.members)
        if next != role.name { team.members[i].name = next }
      }
    }
  }
  func add(_ member: Member) {
    var new = member
    new.id = UUID().uuidString
    new.avatar?.picture = nil
    let source = new.name.isEmpty ? "新對話" : new.name
    new.automaticTopic = source
    new.name = new.defaultName(name.isEmpty ? source : name, in: team.members)
    team.members.append(new)
    edit = new.id
  }
}
private struct ArchivedLine: View {
  let p: Pocket
  let draft: String?
  let clear: () -> Void
  var title: String { (p.archiveName ?? "") + " · " + String(p.member.suffix(8)) }
  var body: some View {
    DisclosureGroup(title) {
      if let draft, !draft.isEmpty { Text(verbatim: "未送出 · " + draft) }
      ForEach(p.posts) { post in
        let name = post.receipt?.member.name ?? "我"
        Text(verbatim: name + " · " + post.text).textSelection(.enabled)
      }
      ForEach(p.notes) { note in
        let kind = note.kept ? "筆記 · " : "草稿 · "
        Text(verbatim: kind + note.text)
      }
      Button("清除此封存", role: .destructive, action: clear)
    }
  }
}
struct GroupEditor: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @StateObject var form = SetupForm()
  @Environment(\.tones) var t
  var projects: [Room] {
    var seen = Set<String>()
    return d.rooms.filter { seen.insert($0.project).inserted }
  }
  var engines: [Engine] {
    #if os(iOS)
      return Engine.allCases.filter { !$0.cli }
    #else
      return Engine.allCases
    #endif
  }
  func start() {
    guard !form.ready else { return }
    form.ready = true
    form.title = d.book.room.title
    form.project = d.book.room.project
    if ui.editing {
      form.team = d.team
      form.edit = ui.editingID
      form.name = d.book.room.name
    }
  }
  func save() {
    do {
      guard !d.sending, form.canSave(editing: ui.editing) else { throw Trouble(code: "members") }
      if ui.editing {
        try d.replaceTeam(form.team, pictures: form.pictures)
      } else {
        let generated = form.team.members.map(\.name).joined(separator: "、")
        let name = form.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let room = Room(
          project: form.project.isEmpty ? UUID().uuidString : form.project, title: form.title, id: UUID().uuidString,
          name: name.isEmpty ? generated : name)
        guard d.select(room, team: form.team, pictures: form.pictures) else {
          form.error = d.message ?? "建立失敗"
          d.message = nil
          return
        }
        ui.visit(d, room)
      }
      ui.creation = false
    } catch { form.error = error.localizedDescription }
  }

  var body: some View {
    #if os(iOS) || PARLEY_MAC
      NavigationStack {
        Form { sections }.formStyle(.grouped).scrollContentBackground(.hidden).background(t.canvas)
          .navigationTitle(ui.editing ? "管理席位" : "開新議室").inlineBar()
          .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("取消") { ui.creation = false } }
            ToolbarItem(placement: .confirmationAction) {
              Button(action: save) { Text(ui.editing ? "儲存" : "開啟").miniPrimary(t) }.buttonStyle(.plain).disabled(
                !form.canSave(editing: ui.editing) || d.sending)
            }
          }
      }.environment(\.portraits, (d.register.portraits ?? [:]).merging(form.pictures) { a, _ in a }).onAppear(
        perform: start)
    #else
      VStack(spacing: 0) {
        HStack {
          Text("取消").foregroundStyle(t.action)
          Spacer()
          Text(ui.editing ? "管理席位" : "開新議室").bold()
          Spacer()
          Text(ui.editing ? "儲存" : "開啟").miniPrimary(t)
        }.padding(18)
        Viewport { VStack(spacing: 20) { sections }.padding(18) }
      }
    #endif
  }
  @ViewBuilder func segment<Content: View>(_ name: String, @ViewBuilder rows: () -> Content) -> some View {
    #if os(iOS) || PARLEY_MAC
      Section(name) { rows() }.listRowBackground(t.card)
    #else
      VStack(alignment: .leading, spacing: 8) {
        SectionLabel(name: name)
        VStack(alignment: .leading, spacing: 10) { rows() }.frame(maxWidth: .infinity, alignment: .leading).padding(13)
          .paper(t.card, 13)
      }
    #endif
  }
  @ViewBuilder var sections: some View {
    if !ui.editing {
      segment("議室與主題") {
        #if os(iOS) || PARLEY_MAC
          TextField("議室名稱（留空依席位命名）", text: $form.name)
          Picker("歸屬專案", selection: $form.project) {
            ForEach(projects, id: \.project) { room in Text(room.title).tag(room.project) }
            Text("新增工作區").tag("")
          }.onChange(of: form.project) { _, value in form.title = projects.first { $0.project == value }?.title ?? "" }
          if form.project.isEmpty { TextField("本機工作區名稱", text: $form.title) }
        #else
          LabeledContent("議室名稱", value: form.name)
          Divider()
          LabeledContent("歸屬專案", value: form.title + "  ⌄")
        #endif
      }
    }
    segment("入席角色 · \(form.team.members.count) 席") {
      ForEach($form.team.members) { $m in
        VStack(alignment: .leading, spacing: 10) {
          HStack {
            Button {
              form.edit = form.edit == m.id ? nil : m.id
            } label: {
              HStack(spacing: 11) {
                Face(member: m, size: 38)
                VStack(alignment: .leading, spacing: 4) {
                  Text(m.name.isEmpty ? "自訂席位" : m.name).font(TypeScale.small.bold())
                  Text(m.duty.isEmpty ? "寫下一句任務" : m.duty).font(TypeScale.caption).foregroundStyle(t.quiet).lineLimit(2)
                }.rowHit()
                Text(m.engine.label).font(TypeScale.caption).foregroundStyle(t.action)
              }
            }.buttonStyle(.plain).accessibilityHint("展開編輯")
            Button {
              let id = m.id
              if form.team.leader == id { form.team.leader = nil }
              form.team.members.removeAll { $0.id == id }
            } label: {
              Image(systemName: "checkmark.circle.fill").foregroundStyle(t.ink).iconHit("移除" + m.name)
            }.buttonStyle(.plain)
          }
          if form.edit == m.id {
            #if os(iOS) || PARLEY_MAC
              NavigationLink {
                AvatarWorkshop(member: $m, form: form)
              } label: {
                Label("立體夥伴工坊", systemImage: "paintpalette")
              }
              TextField(
                "角色名（最多 24 字）",
                text: Binding(
                  get: { m.name },
                  set: { new in
                    m.automaticTopic = nil
                    m.name = new
                  }))
              if m.automaticTopic != nil {
                Text("預設：引擎.對話名稱，手動修改後保留。").font(TypeScale.caption).foregroundStyle(t.quiet)
              }
              TextField("任務（最多 300 字）", text: $m.duty, axis: .vertical).lineLimit(1...5)
              Picker(
                "引擎",
                selection: Binding(
                  get: { m.engine },
                  set: { new in
                    m.engine = new
                    form.refreshNames()
                  })
              ) {
                ForEach(engines.filter { $0 != .codex }, id: \.self) { e in Text(e.label).tag(e) }
              }
              if m.engine == .agy {
                Text("AGY 僅檢查綁定。無法保證關閉自動工具，正式派送已停用。").font(TypeScale.caption).foregroundStyle(t.quiet)
              }
            #else
              Label("立體夥伴工坊", systemImage: "paintpalette").foregroundStyle(t.action).rowHit()
              LabeledContent("引擎", value: m.engine.label)
            #endif
          }
        }
        Divider()
      }
      #if os(iOS) || PARLEY_MAC
        DisclosureGroup("從範本加入") {
          TextField("搜尋角色與任務", text: $form.filter)
          ForEach(form.roles) { option($0) }
          #if PARLEY_MAC
            DisclosureGroup("本機工具") {
              ForEach(engines.filter { $0.cli || $0 == .codex }, id: \.self) { e in
                option(Member(name: e.label, duty: "獨立核對本次提問與原句。", engine: e, mark: 5))
              }
            }
          #endif
          DisclosureGroup("沿用席位範本") {
            Text("只複製角色，不帶入原議室內容。").font(TypeScale.caption)
            ForEach(d.rooms, id: \.roomKey) { room in
              SectionLabel(name: room.label)
              ForEach(d.roster(room).members) { option($0) }
            }
          }
        }
      #else
        Label("從範本加入", systemImage: "chevron.right").font(TypeScale.small)
      #endif
      Button {
        form.add(Member(name: "", duty: "", mark: 5))
      } label: {
        Label("自訂席位", systemImage: "plus").foregroundStyle(t.action).rowHit()
      }.disabled(form.team.members.count >= 10)
      if ui.editing {
        Text("儲存移除後，舊專線與筆記會封存於此，不交給同名新席。換引擎後，帶入舊口袋須重新勾選。").font(TypeScale.caption).foregroundStyle(t.quiet)
      }
      if ui.editing
        && d.rows.contains(where: { row in row.helper && !d.team.members.contains { $0.id == row.eventID } })
      {
        Text("搜尋「Parley 助手」可找回未入席的舊本機紀錄。").font(TypeScale.caption)
      }
    }
    if ui.editing && !d.archives.isEmpty {
      segment("封存的專線 · 唯讀") {
        ForEach(d.archives, id: \.key) { p in
          ArchivedLine(p: p, draft: d.lineDrafts[p.key]) { form.clearingArchive = p.key }
        }
      }.alert(
        "清除這條封存專線、筆記、本機交接與含私有內容的回覆？", isPresented: present($form.clearingArchive), presenting: form.clearingArchive
      ) { key in
        Button("取消", role: .cancel) {}
        Button("只清除此封存", role: .destructive) {
          do { try d.clearArchive(key) } catch { form.error = error.localizedDescription }
        }
      } message: { _ in
        Text("僅在本機清除，議室核准記錄、外部服務與備份不會一併刪除。")
      }
    }
    segment("討論節奏") {
      #if os(iOS) || PARLEY_MAC
        Picker(
          "模式",
          selection: Binding(get: { form.team.leader ?? "" }, set: { form.team.leader = $0.isEmpty ? nil : $0 })
        ) {
          Text("自由點名").tag("")
          ForEach(form.team.members) { m in Text("主持人統籌 · " + m.name).tag(m.id) }
        }
      #else
        LabeledContent(
          "模式", value: form.team.members.first { $0.id == form.team.leader }.map { "主持人統籌 · " + $0.name } ?? "自由點名")
      #endif
      Text(form.team.leader == nil ? "自由點名時，未指定席位只記錄觀點。每一輪都由你一次核對後再派送。" : "未點名時由主持人回覆。主持人只能提案分工，每一輪都由你一次核對後再派送。").font(
        TypeScale.caption
      ).foregroundStyle(t.quiet).frame(maxWidth: .infinity, alignment: .leading)
    }
    if !form.error.isEmpty { Text(form.error).foregroundStyle(t.ink) }
    if !form.team.members.isEmpty && !form.canSave(editing: ui.editing) {
      Text("名稱不可重複，角色名與任務不可空白或有網址。議室和專案名最多 80 字。").font(TypeScale.caption)
    }
  }
  @ViewBuilder func option(_ m: Member) -> some View {
    if form.filter.isEmpty || (m.name + m.duty).localizedCaseInsensitiveContains(form.filter) {
      Button {
        form.add(m)
      } label: {
        HStack {
          Face(member: m)
          VStack(alignment: .leading) {
            Text(m.name + " · " + m.engine.label).font(TypeScale.small.bold())
            Text(m.duty).font(TypeScale.caption).lineLimit(2)
          }.rowHit()
          Image(systemName: m.engine == .codex ? "lock" : "plus.circle")
        }
      }.buttonStyle(.plain).disabled(m.engine == .codex || form.team.members.count >= 10)
    }
  }
}
#if os(macOS)
  @MainActor final class ToolForm: ObservableObject {
    @Published var clearing = false
    @Published var choosing = false
    @Published var reading = false
    @Published var feedback = ""
    @Published var path = ""
    @Published var selected: CodeReview?
    @Published var held: Desk.PasteTicket?
  }
  struct ProfileEditor: View {
    @ObservedObject var d: Desk
    @Environment(\.tones) var t
    @StateObject private var form = ToolForm()
    func path(_ e: Engine, _ dir: Bool) -> Binding<String> {
      Binding(
        get: { (dir ? d.profiles.home[e] : d.profiles.binary[e]) ?? "" },
        set: { text in
          d.profiles.edit(e, folder: dir, path: text)
          form.feedback = ""
        })
    }
    @ViewBuilder func field(_ title: String, _ e: Engine, _ dir: Bool = false) -> some View {
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(TypeScale.caption).foregroundStyle(t.quiet)
        #if PARLEY_MAC
          TextField("絕對路徑", text: path(e, dir), prompt: Text("絕對路徑").foregroundColor(t.quiet)).textFieldStyle(.plain)
            .accessibilityLabel(title)
        #else
          let value = path(e, dir).wrappedValue
          Text(verbatim: value.isEmpty ? "絕對路徑 · 尚未設定" : "測試用 / " + URL(fileURLWithPath: value).lastPathComponent)
            .foregroundStyle(value.isEmpty ? t.quiet : t.ink)
        #endif
        Divider()
      }
      if dir { health(e) }
    }
    var agyLock: String {
      let probe = Result { try d.profiles.binding(.agy) }
      guard case .failure(let e as Trouble) = probe, e.code == "agy_disabled" else { return "無法確認鎖定，請停止測試。" }
      return "AGY 派送仍鎖定。未啟動工具，也未檢查登入或 Hooks。"
    }
    @ViewBuilder func state(_ e: Engine) -> some View {
      let info = d.profiles.health(e).replacingOccurrences(of: "已就緒", with: e == .agy ? "路徑符合" : "已就緒")
      Label(e.label + " · " + info, systemImage: info.hasPrefix("已就緒") ? "checkmark.circle" : "info.circle")
        .font(TypeScale.caption).foregroundStyle(t.quiet)
    }
    @ViewBuilder func health(_ e: Engine) -> some View {
      #if PARLEY_MAC
        TimelineView(.periodic(from: .now, by: 2)) { _ in state(e) }
      #else
        state(e)
      #endif
    }
    var body: some View {
      VStack(spacing: 0) {
        Viewport {
          VStack(alignment: .leading, spacing: 14) {
            Text("離線驗收免登入、免填路徑。使用本機 CLI 前請自行登入官方工具並核對路徑，核准內容仍會交給供應商。").font(TypeScale.small).lineSpacing(4)
            VStack(alignment: .leading, spacing: 9) {
              Label("Claude Code", systemImage: "rectangle.on.rectangle").font(TypeScale.body.bold())
              field("claude 執行檔 · A／B 共用", .claudeA)
              field("分身 A · CLAUDE_CONFIG_DIR", .claudeA, true)
              field("分身 B · CLAUDE_CONFIG_DIR", .claudeB, true)
            }.padding(15).rowHit().paper(t.card)
            VStack(alignment: .leading, spacing: 9) {
              Label("AGY · Antigravity CLI 僅限單一帳號，派送關閉", systemImage: "lock").font(TypeScale.body.bold())
              field("agy 執行檔 · 請先在官方工具核對版本與 Google 登入狀態", .agy)
              field("獨立 HOME · 另備無機密的空白工作區，不要共用目錄", .agy, true)
              Text("Hooks 可能先於核准執行。離線檢查不會解鎖，也不會啟動 agy。").font(TypeScale.caption).foregroundStyle(t.quiet)
              Button("離線驗收 · 檢查 AGY 是否仍鎖定") { form.feedback = agyLock }.buttonStyle(.bordered)
            }.padding(15).rowHit().paper(t.card)
            Text("不讀憑證，不驗登入或餘額。HOME 不保證隔離鑰匙圈或 OAuth。訂閱或 API 用量請看官方工具。").font(TypeScale.caption).foregroundStyle(t.quiet)
            Text("路徑識別僅存本機，重開請重核。改指先查來源再清除綁定，僅用已限制工具的環境。").font(TypeScale.caption).foregroundStyle(t.quiet)
          }.padding(16)
        }
        if !form.feedback.isEmpty { Text(form.feedback).font(TypeScale.caption) }
        HStack(spacing: 14) {
          Button("清除綁定") { form.clearing = true }.frame(minHeight: 44)
          Spacer()
          Button {
            do {
              try d.confirmProfiles()
              form.feedback = "本次只核對路徑。AGY 正式派送仍關閉。"
            } catch { form.feedback = "尚未就緒。請檢查路徑與目錄是否重複、相含或改指。" }
          } label: {
            Text("核對綁定").miniPrimary(t)
          }
        }.padding(.horizontal, 16).padding(.vertical, 8).buttonStyle(.plain).frost(t.canvas)
      }.disabled(d.sending || d.loading).navigationTitle("連接模型 · 本機工具與雙分身")
        .alert("清除本機綁定？不會刪除工具、設定目錄或登出。", isPresented: $form.clearing) {
          Button("取消", role: .cancel) {}
          Button("清除綁定", role: .destructive) {
            do {
              try d.clearProfiles()
              form.feedback = "已清除"
            } catch { form.feedback = "本機設定未完整清除。" }
          }
        }
    }
  }
  struct PatchPanel: View {
    @ObservedObject var d: Desk
    @ObservedObject var ui: HomeState
    @StateObject var form = ToolForm()
    @Environment(\.tones) var t
    func read() async {
      guard !form.reading, !d.sending, d.line == nil else { return }
      form.reading = true
      form.feedback = ""
      form.selected = nil
      let held = d.ticket
      let runner = d.profiles
      let root = form.path
      let result = await Task.detached { try? runner.review(root, in: held.room) }.value
      form.reading = false
      guard held == d.ticket, root == form.path, let result else {
        form.feedback = "無可用摘錄。請選本機 Git 根目錄，檢查 HEAD、重新導向、篩選器或資料量。未派送。"
        return
      }
      form.selected = result
      form.held = held
    }
    var body: some View {
      VStack(spacing: 0) {
        SheetTitle(name: "本機工作區", caption: "取消") { ui.openPatch = false }
        Viewport {
          VStack(alignment: .leading, spacing: 15) {
            Text("僅摘錄符合條件的部分變更，不是完整 Diff。只看 HEAD 已追蹤的文字程式碼。檔名改用別名，原文仍可能含路徑或敏感資料，請逐行核對。").font(TypeScale.small)
              .lineSpacing(4)
            HStack {
              Button {
                form.choosing = true
              } label: {
                Label(form.path.isEmpty ? "選擇 Git 專案" : "換專案", systemImage: "folder").minorAction(t)
              }
              if !form.path.isEmpty {
                Text(verbatim: URL(fileURLWithPath: form.path).lastPathComponent).font(TypeScale.small)
              }
              Spacer()
              Button {
                Task { await read() }
              } label: {
                Text(form.reading ? "讀取中…" : "預覽本機安全變更").minorAction(t)
              }.disabled(form.path.isEmpty || form.reading)
            }.buttonStyle(.plain)
            if !form.feedback.isEmpty { Text(form.feedback).foregroundStyle(t.quiet) }
            if let candidate = form.selected {
              PatchText(code: candidate)
            } else {
              Label("排除 .env、金鑰、二進位、建置檔與符號連結。每檔最多摘錄 620 字。", systemImage: "lock").font(TypeScale.caption)
                .foregroundStyle(t.quiet)
            }
          }.padding(18)
        }
        VStack(spacing: 8) {
          Text("只附到本輪。點名本機工具或模擬席位後，仍須核對才會送出。").font(TypeScale.caption).foregroundStyle(t.quiet)
          MainAction("附加這份摘錄", disabled: form.selected == nil || form.held != d.ticket || d.sending) {
            if let code = form.selected, form.held == d.ticket, code.room == d.book.room.roomKey, d.line == nil,
              !d.sending
            {
              d.codeReview = code
              ui.openPatch = false
            }
          }
        }.padding(14).frost(t.canvas)
      }.background(t.canvas)
        #if PARLEY_MAC
          .fileImporter(isPresented: $form.choosing, allowedContentTypes: [.folder]) { result in
            guard let url = try? result.get(), url.isFileURL else { return }
            form.path = url.path
            form.selected = nil
            form.feedback = ""
          }
          .onAppear {
            if let code = d.codeReview {
              form.path = code.root
              form.selected = code
              form.held = d.ticket
            }
          }
        #endif
    }
  }
#endif

struct AvatarWorkshop: View {
  @Binding var member: Member
  @ObservedObject var form: SetupForm
  @Environment(\.tones) var t
  @Environment(\.dismiss) var dismiss
  var sample: Glance?
  var error: String { form.imageError }
  func set(_ value: AvatarSpec) {
    if let old = member.look.picture, form.pictures[old] != nil { form.pictures[old] = nil }
    member.look = value
    form.imageError = ""
  }
  func select(_ key: WritableKeyPath<AvatarSpec, Int>, _ n: Int) -> AvatarSpec {
    var spec = member.look
    spec.picture = nil
    spec[keyPath: key] = n
    return spec
  }
  @ViewBuilder func row(_ title: String, _ key: WritableKeyPath<AvatarSpec, Int>, _ names: [String]) -> some View {
    let current = member.look[keyPath: key]
    let color = names == AvatarSpec.colors
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(title).font(TypeScale.small.bold())
        Spacer()
        Text(names[current]).font(TypeScale.caption).foregroundStyle(t.quiet)
      }
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 4), count: names.count), spacing: 8)
      {
        ForEach(names.indices, id: \.self) { i in
          let selected = i == current && member.look.picture == nil
          Button {
            set(select(key, i))
          } label: {
            ZStack {
              if color {
                ClayLight(palette: i).frame(width: 32, height: 32).clipShape(Circle()).overlay(
                  Circle().strokeBorder(t.edge, lineWidth: 0.5))
              } else {
                Sculpture(spec: select(key, i), size: names.count == 4 ? 43 : 39)
              }
            }.frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
              .paper(t.card, 14, raised: false)
              .overlay {
                if selected {
                  RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(t.ink, lineWidth: 1.5)
                }
              }
          }.buttonStyle(.plain).accessibilityLabel(names[i]).accessibilityAddTraits(selected ? .isSelected : [])
        }
      }
    }
  }
  var body: some View {
    VStack(spacing: 0) {
      #if !os(iOS) && !PARLEY_MAC
        SheetTitle(name: "立體夥伴工坊", caption: "完成") {}
      #endif
      Viewport {
        VStack(spacing: 15) {
          VStack(spacing: 6) {
            Face(member: member, size: 158, stage: form.stageVisible && !form.importing, sample: sample)
              #if os(iOS) || PARLEY_MAC
                .onGeometryChange(for: Bool.self) { proxy in
                  guard let viewport = proxy.bounds(of: .scrollView) else { return false }
                  return viewport.intersects(CGRect(origin: .zero, size: proxy.size))
                } action: { visible in
                  form.stageVisible = visible
                }
                .onDisappear { form.stageVisible = false }
              #endif
            Text(member.name.isEmpty ? "自訂席位" : member.name).font(TypeScale.small.weight(.semibold))
              .multilineTextAlignment(.center)
          }.frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(
              RadialGradient(
                colors: [t.canvas.opacity(0.20), t.wash.opacity(0.41)], center: .center, startRadius: 22, endRadius: 270
              ), in: RoundedRectangle(cornerRadius: 24)
            )
            .paper(t.card, 24)
          row("形體", \.shape, AvatarSpec.shapes)
          row("釉色", \.palette, AvatarSpec.colors)
          row("神態", \.eyes, AvatarSpec.expressions)
          row("配件", \.ornament, AvatarSpec.ornaments)
          HStack(spacing: 12) {
            Button {
              set(
                AvatarSpec(
                  shape: .random(in: 0..<6), palette: .random(in: 0..<6), eyes: .random(in: 0..<4),
                  accessory: .random(in: 0..<4)))
            } label: {
              Label("隨機捏一個", systemImage: "dice").rowHit()
            }
            if member.look.picture != nil {
              Button("移除圖片") {
                var spec = member.look
                spec.picture = nil
                set(spec)
              }.rowHit()
            } else {
              Button {
                form.importing = true
              } label: {
                Label("本機圖片", systemImage: "photo").rowHit()
              }
            }
          }.font(TypeScale.small.bold()).foregroundStyle(t.action).buttonStyle(.plain)
          Text(error.isEmpty ? "僅留本機縮圖，不提問、不匯出。返回儲存或開啟議室才生效。" : error)
            .font(TypeScale.caption).foregroundStyle(error.isEmpty ? t.quiet : t.ink).fixedSize(
              horizontal: false, vertical: true)
        }.padding(.horizontal, 18).padding(.vertical, 10).frame(maxWidth: 510).frame(maxWidth: .infinity)
      }
    }.background(t.canvas)
      #if os(iOS) || PARLEY_MAC
        .navigationTitle("立體夥伴工坊").inlineBar()
        .toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button {
              dismiss()
            } label: {
              Text("完成").miniPrimary(t)
            }.buttonStyle(.plain)
          }
        }
        .fileImporter(isPresented: $form.importing, allowedContentTypes: [.png, .jpeg]) { result in
          do {
            let data = try PortraitFile.load(result.get())
            let key = UUID().uuidString
            var spec = member.look
            spec.picture = key
            set(spec)
            form.pictures[key] = data
          } catch { form.imageError = Trouble(code: "image").localizedDescription }
        }
      #endif
  }
}
