import CryptoKit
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
  @AppStorage("developerMode") var developerMode = false
  func label(_ engine: Engine) -> String { developerMode ? engine.label : engine.basicLabel ?? "" }
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  @StateObject var form = SetupForm()
  @Environment(\.tones) var t
  var projects: [Room] {
    var seen = Set<String>()
    return d.rooms.filter { seen.insert($0.project).inserted }
  }
  var engines: [Engine] {
    if !developerMode { return Engine.allCases.filter { $0.basicLabel != nil } }
    #if os(iOS)
      return Engine.allCases.filter { !$0.cli && ($0.personal == nil || PersonalAPI.available) }
    #else
      return Engine.allCases.filter { !$0.bridge && ($0.personal == nil || PersonalAPI.available) }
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
    } else if !developerMode {
      form.team = Team(members: [Member(name: "試用夥伴", duty: "整理想法，保留不同意見。")])
    }
  }
  func save() {
    do {
      guard !d.sending, form.canSave(editing: ui.editing) else { throw Trouble(code: "members") }
      if ui.editing {
        try d.replaceTeam(form.team, pictures: form.pictures)
      } else {
        let generated = developerMode ? form.team.members.map(\.name).joined(separator: "、") : "新話題"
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
          .navigationTitle(ui.editing ? "管理夥伴" : "新話題").inlineBar()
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
          Text(ui.editing ? "管理夥伴" : "新話題").bold()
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
      segment("話題名稱") {
        #if os(iOS) || PARLEY_MAC
          TextField("例如：畢業旅行", text: $form.name)
          if developerMode {
            Picker("歸屬專案", selection: $form.project) {
              ForEach(projects, id: \.project) { room in Text(room.title).tag(room.project) }
              Text("新增工作區").tag("")
            }.onChange(of: form.project) { _, value in form.title = projects.first { $0.project == value }?.title ?? ""
            }
            if form.project.isEmpty { TextField("本機工作區名稱", text: $form.title) }
          }
        #else
          Text(form.name.isEmpty ? "例如：畢業旅行" : form.name)
          if developerMode { LabeledContent("歸屬專案", value: form.title + "  ⌄") }
        #endif
      }
    }
    if developerMode || ui.editing { members }
    if !form.error.isEmpty { Text(form.error).foregroundStyle(t.ink) }
    if !form.team.members.isEmpty && !form.canSave(editing: ui.editing) {
      Text(ui.editing || developerMode ? "夥伴不能同名，名字和任務不能留白或含網址。話題和專案名最多 80 字。" : "話題名稱最多 80 字。").font(TypeScale.caption)
    }
  }
  @ViewBuilder var members: some View {
    segment("討論夥伴") {
      ForEach($form.team.members) { $m in
        if developerMode || m.engine.basicLabel != nil {
          VStack(alignment: .leading, spacing: 10) {
            HStack {
              Button {
                form.edit = form.edit == m.id ? nil : m.id
              } label: {
                HStack(spacing: 11) {
                  Face(member: m, size: 38)
                  VStack(alignment: .leading, spacing: 4) {
                    Text(m.name.isEmpty ? "自訂夥伴" : m.name).font(TypeScale.small.bold())
                    Text(m.duty.isEmpty ? "寫下一句任務" : m.duty).font(TypeScale.caption).foregroundStyle(t.quiet).lineLimit(
                      2)
                  }.rowHit()
                  Text(label(m.engine)).font(TypeScale.caption).foregroundStyle(t.action)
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
                  "名稱（最多 24 字）", text: Binding(get: { m.name }, set: { (m.automaticTopic, m.name) = (nil, $0) }))
                TextField("任務（最多 300 字）", text: $m.duty, axis: .vertical).lineLimit(1...5)
                Picker("使用的 AI", selection: $m.engine) {
                  ForEach(engines.filter { $0 != .codex }, id: \.self) { e in Text(label(e)).tag(e) }
                }.onChange(of: m.engine) { _, _ in form.refreshNames() }
                if m.engine == .agy {
                  Text("AGY 僅檢查綁定。無法保證關閉自動工具，正式派送已停用。").font(TypeScale.caption).foregroundStyle(t.quiet)
                }
              #else
                Label("立體夥伴工坊", systemImage: "paintpalette").foregroundStyle(t.action).rowHit()
                LabeledContent("使用的 AI", value: label(m.engine))
              #endif
            }
          }
          Divider()
        }
      }
      #if os(iOS) || PARLEY_MAC
        DisclosureGroup("從範本加入") {
          TextField("搜尋角色與任務", text: $form.filter)
          ForEach(form.roles) { option($0) }
          #if PARLEY_MAC
            if developerMode {
              DisclosureGroup("本機工具") {
                ForEach(engines.filter { $0.cli || $0 == .codex }, id: \.self) { e in
                  option(Member(name: e.label, duty: "獨立核對本次提問與原句。", engine: e, mark: 5))
                }
              }
            }
          #endif
          DisclosureGroup("沿用夥伴範本") {
            Text("只複製夥伴，不帶入原話題的內容。").font(TypeScale.caption)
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
        Label("自訂夥伴", systemImage: "plus").foregroundStyle(t.action).rowHit()
      }.disabled(form.team.members.count >= 10)
      if ui.editing {
        Text("移除夥伴後，私聊和筆記會封存，不會轉給同名的新夥伴。更換 AI 後請重新選要帶的筆記。").font(TypeScale.caption).foregroundStyle(t.quiet)
      }
      if ui.editing
        && d.rows.contains(where: { row in row.helper && !d.team.members.contains { $0.id == row.eventID } })
      {
        Text("搜尋「Parley 助手」可找回以前的紀錄。").font(TypeScale.caption)
      }
    }
    if developerMode && ui.editing && !d.archives.isEmpty {
      segment("封存的私聊") {
        ForEach(d.archives, id: \.key) { p in
          ArchivedLine(p: p, draft: d.lineDrafts[p.key]) { form.clearingArchive = p.key }
        }
      }.alert(
        "清除這段私聊、筆記和相關回覆？", isPresented: present($form.clearingArchive), presenting: form.clearingArchive
      ) { key in
        Button("取消", role: .cancel) {}
        Button("只清除此封存", role: .destructive) {
          do { try d.clearArchive(key) } catch { form.error = error.localizedDescription }
        }
      } message: { _ in
        Text("只清除這部裝置的內容，話題確認記錄、外部服務與備份不會一併刪除。")
      }
    }
    if developerMode {
      segment("討論節奏") {
        #if os(iOS) || PARLEY_MAC
          Picker(
            "模式",
            selection: Binding(get: { form.team.leader ?? "" }, set: { form.team.leader = $0.isEmpty ? nil : $0 })
          ) {
            Text("自由點名").tag("")
            ForEach(form.team.members) { m in Text("由主控安排 · " + m.name).tag(m.id) }
          }
        #else
          LabeledContent(
            "模式", value: form.team.members.first { $0.id == form.team.leader }.map { "由主控安排 · " + $0.name } ?? "自由點名")
        #endif
        Text((form.team.leader == nil ? "自由點名時，未指定席位只記錄觀點。" : "未點名時由主持人回覆。主持人只能提案分工。") + "首次外送先核對，後續依對話設定。").font(
          TypeScale.caption
        ).foregroundStyle(t.quiet).frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }
  @ViewBuilder func option(_ m: Member) -> some View {
    if developerMode || m.engine.basicLabel != nil,
      form.filter.isEmpty || (m.name + m.duty).localizedCaseInsensitiveContains(form.filter)
    {
      Button(action: { form.add(m) }) {
        HStack {
          Face(member: m)
          VStack(alignment: .leading) {
            Text(m.name + " · " + label(m.engine)).font(TypeScale.small.bold())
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
    @Published var rehearsal = false
    func checkLock(_ read: () -> String) {
      guard rehearsal else { return }
      rehearsal = false
      feedback = read()
    }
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
      return "AGY 派送仍鎖定。只核對拒送規則，沒有啟動工具。"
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
              Text("Hooks 可能先於核准執行。無法確認已停用 Hooks、外掛與預先授權，亦未核實身分或訂閱額度。本機與遠端均不派送。").font(TypeScale.caption)
                .foregroundStyle(t.quiet)
              #if PARLEY_MAC
                Toggle("只做一次離線演練，不啟動 agy", isOn: $form.rehearsal)
              #else
                Label("只做一次離線演練，不啟動 agy", systemImage: "square")
              #endif
              Button("檢查 AGY 是否拒送") { form.checkLock { agyLock } }.buttonStyle(.bordered).disabled(!form.rehearsal)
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
              Button(action: { form.choosing = true }) {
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
            Text(member.name.isEmpty ? "自訂夥伴" : member.name).font(TypeScale.small.weight(.semibold))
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

// MARK: - Paired Mac · private text rehearsal only. No provider or tool is reachable here.
enum PairWire {
  static let denied = Trouble(code: "bridge")
  static let join = "/parley/v1/pair", review = "/parley/v1/review"
  static let mime = "application/octet-stream"
  static func valid(_ host: String) -> Bool {
    host.utf8.count <= 134
      && host.range(
        of: #"^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.){2}ts\.net\z"#,
        options: .regularExpression) != nil
  }
  static func secret() -> Data { SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) } }
  static func hash(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
  static func exact(_ data: Data, _ fields: Set<String>) throws -> Object {
    guard let o = try JSONSerialization.jsonObject(with: data) as? Object, Set(o.keys) == fields,
      try sortedData(o) == data
    else { throw denied }
    return o
  }
  static func uuid(_ id: String) -> Bool { UUID(uuidString: id)?.uuidString == id }
}

struct MacPass: Codable, Equatable, Identifiable {
  let host: String, id: String, key: Data, until: Int
  var active: Bool {
    let dt = Double(until) - Date().timeIntervalSince1970
    return PairWire.valid(host) && PairWire.uuid(id) && key.count == 32 && dt > 0 && dt <= 90 * 86400 + 60
  }
  func target(_ e: Engine) throws -> String {
    guard active, e.bridge else { throw PairWire.denied }
    return "\(e.label) · https://\(host) · \(id)"
  }
  func seal(_ o: Object, path: String, request: String, part: Int = -1) throws -> Data {
    let box = try AES.GCM.seal(sortedData(o), using: SymmetricKey(data: key), authenticating: aad(path, request, part))
    guard let bytes = box.combined else { throw PairWire.denied }
    return bytes.base64EncodedData()
  }
  func open(_ data: Data, path: String, request: String, part: Int = -1) throws -> Data {
    guard let raw = Data(base64Encoded: data), raw.base64EncodedData() == data else { throw PairWire.denied }
    return try AES.GCM.open(
      .init(combined: raw), using: SymmetricKey(data: key), authenticating: aad(path, request, part))
  }
  private func aad(_ path: String, _ request: String, _ part: Int) -> Data {
    Data("POST https://\(host)\(path)\nmock-text\n\(id)\n\(request)\n\(part < 0 ? "request" : "response-\(part)")".utf8)
  }
}

struct BridgeEnvelope {
  let pass: MacPass, path: String, id: String, body: Data
  init(_ pass: MacPass, path: String, id: String, object: Object) throws {
    guard pass.active, PairWire.uuid(id), [PairWire.join, PairWire.review].contains(path) else { throw PairWire.denied }
    self.pass = pass
    self.path = path
    self.id = id
    body = try pass.seal(object, path: path, request: id)
    guard body.count <= 16384 else { throw PairWire.denied }
  }
  func request() throws -> URLRequest {
    guard pass.active, let url = URL(string: "https://" + pass.host + path), url.host == pass.host else {
      throw PairWire.denied
    }
    var r = URLRequest(url: url, timeoutInterval: 10)
    r.httpMethod = "POST"
    r.httpBody = body
    r.setValue(PairWire.mime, forHTTPHeaderField: "Content-Type")
    r.setValue(pass.id, forHTTPHeaderField: "X-Parley-Device")
    r.setValue(id, forHTTPHeaderField: "Idempotency-Key")
    return r
  }
  // Each LF-delimited record authenticates the direction, original request and ordinal before display.
  func receive<S: AsyncSequence>(_ bytes: S, _ emit: @escaping @MainActor @Sendable (String) -> Void) async throws
    -> Object where S.Element == UInt8
  {
    var frame = Data()
    var total = 0
    var seq = 0
    var pair: Object?
    let pipe = AsyncThrowingStream<UInt8, Error>.makeStream()
    let reading = Task { try await Frames.read(pipe.stream, sse: true, emit) }
    defer {
      pipe.continuation.finish()
      reading.cancel()
    }
    for try await b in bytes {
      try Task.checkCancellation()
      total += 1
      guard frame.count < 2048, total <= 8192, pass.active else { throw PairWire.denied }
      if b != 10 {
        frame.append(b)
        continue
      }
      let data = try pass.open(frame, path: path, request: id, part: seq)
      if path == PairWire.join {
        guard seq == 0 else { throw PairWire.denied }
        pair = try PairWire.exact(data, ["device", "expires", "secret"])
      } else {
        for u in Data("data: ".utf8) + data + Data("\n\n".utf8) { pipe.continuation.yield(u) }
      }
      frame = Data()
      seq += 1
    }
    try Task.checkCancellation()
    guard frame.isEmpty, seq > 0, pass.active else { throw PairWire.denied }
    if let pair { return pair }
    pipe.continuation.finish()
    let done = try await reading.value
    guard done["mock"] as? Bool == true, done["reservedMicros"] as? Int == 0 else { throw PairWire.denied }
    return done
  }
  func deliver(_ emit: @escaping @MainActor @Sendable (String) -> Void = { _ in }) async throws -> Object {
    let c = URLSessionConfiguration.ephemeral
    c.httpCookieStorage = nil
    c.httpShouldSetCookies = false
    c.urlCache = nil
    c.urlCredentialStorage = nil
    c.timeoutIntervalForResource = 20
    let s = URLSession(configuration: c, delegate: NoRedirect(), delegateQueue: nil)
    defer { s.invalidateAndCancel() }
    do {
      let r = try request()
      try Task.checkCancellation()
      let (bytes, resp) = try await s.bytes(for: r)
      guard let http = resp as? HTTPURLResponse, http.url == r.url, http.statusCode == 200,
        http.mimeType == PairWire.mime
      else { throw PairWire.denied }
      return try await receive(bytes, emit)
    } catch { throw PairWire.denied }
  }
}

enum BridgeClient {
  static let slot = "bridge.client"
  static func current(_ vault: DeviceVault = DeviceVault()) throws -> MacPass {
    guard let data = try vault.read(slot), let p = try? JSONDecoder().decode(MacPass.self, from: data), p.active else {
      throw PairWire.denied
    }
    return p
  }
  static func forget() throws { try DeviceVault().clear(slot) }
  static func target(_ engine: Engine) throws -> String { try current().target(engine) }
  static func endpoint(_ engine: Engine, _ target: String, _ id: String, _ hash: String) -> String {
    PairWire.hash(Data("parley.s2\n\(engine.rawValue)\n\(target)\n\(id)\n\(hash)".utf8))
  }
  static func invitation(_ host: String, _ code: String) throws -> BridgeEnvelope {
    guard PairWire.valid(host), code.utf8.count == 44, let key = Data(base64Encoded: code), key.count == 32,
      key.base64EncodedString() == code
    else { throw PairWire.denied }
    let inv = MacPass(host: host, id: UUID().uuidString, key: key, until: Int(Date().timeIntervalSince1970) + 120)
    return try BridgeEnvelope(inv, path: PairWire.join, id: UUID().uuidString, object: ["scope": "mock-text"])
  }
  static func save(_ o: Object, _ offer: BridgeEnvelope, vault: DeviceVault = DeviceVault()) throws -> MacPass {
    guard offer.path == PairWire.join, offer.pass.active, PairWire.uuid(o.str("device")),
      let expiry = o["expires"] as? Int, let key = Data(base64Encoded: o.str("secret"))
    else { throw PairWire.denied }
    let p = MacPass(host: offer.pass.host, id: o.str("device"), key: key, until: expiry)
    guard p.active, try vault.read(slot) == nil else { throw PairWire.denied }
    try vault.write(slot, JSONEncoder().encode(p))
    return p
  }
  static func prepared(_ lane: Lane, _ p: MacPass) throws -> BridgeEnvelope {
    guard try p.target(lane.member.engine) == lane.target, lane.pocket.notes.isEmpty, lane.quotes.isEmpty,
      lane.payload.str("question").utf8.count <= 4096, lane.binding.str("review").isEmpty
    else { throw PairWire.denied }
    try checkOutbound(lane.payload.str("question"), [])
    return try BridgeEnvelope(
      p, path: PairWire.review, id: lane.id,
      object: [
        "engine": lane.member.engine.rawValue,
        "proof": lane.proof, "binding": PairWire.hash(try sortedData(lane.binding)),
      ])
  }
  static func send(_ lane: Lane, stream: Delta?) async throws -> (String, Bool) {
    let packet = try prepared(lane, current())
    let result = try await packet.deliver { text in stream?(text) }
    try Task.checkCancellation()
    guard result.str("route") == lane.member.engine.rawValue, try current() == packet.pass else {
      throw PairWire.denied
    }
    return (result.str("answer"), true)
  }
}

#if os(macOS)
  import Network

  // A single HTTP/1.1 POST per local proxy connection. Never infer authority from forwarded headers.
  struct LocalPost {
    let path: String, device: String, id: String, body: Data
    static func parse(_ packet: Data, host: String) throws -> Self? {
      let bad = PairWire.denied
      guard packet.count <= 24576 else { throw bad }
      guard let cut = packet.range(of: Data("\r\n\r\n".utf8)) else {
        guard packet.count <= 8192 else { throw bad }
        return nil
      }
      guard cut.upperBound <= 8192, let raw = String(data: packet[..<cut.lowerBound], encoding: .utf8) else {
        throw bad
      }
      var lines = raw.components(separatedBy: "\r\n")
      let request = lines.removeFirst()
      guard let path = [PairWire.join, PairWire.review].first(where: { request == "POST " + $0 + " HTTP/1.1" }) else {
        throw bad
      }
      var hdr = [String: String]()
      for line in lines {
        let fields = line.split(separator: ":", maxSplits: 1)
        guard fields.count == 2,
          fields[0].utf8.allSatisfy({
            (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45
          }),
          fields[1].utf8.allSatisfy({ $0 >= 32 && $0 != 127 })
        else { throw bad }
        let name = fields[0].lowercased()
        guard hdr[name] == nil, !name.hasPrefix("sec-fetch-"),
          ![
            "origin", "referer", "cookie", "authorization", "transfer-encoding", "upgrade", "content-encoding",
            "expect", "trailer", "tailscale-funnel-request",
          ].contains(name)
        else { throw bad }
        hdr[name] = fields[1].trimmingCharacters(in: .whitespaces)
      }
      guard PairWire.valid(host), hdr["host"] == host || hdr["host"] == host + ":443",
        hdr["tailscale-user-login"]?.isEmpty == false, hdr["content-type"] == PairWire.mime,
        let device = hdr["x-parley-device"], PairWire.uuid(device), let id = hdr["idempotency-key"], PairWire.uuid(id),
        let digits = hdr["content-length"], let n = Int(digits), String(n) == digits, (1...16384).contains(n)
      else { throw bad }
      let count = packet.count - cut.upperBound
      guard count <= n else { throw bad }
      return count == n ? Self(path: path, device: device, id: id, body: packet.suffix(n)) : nil
    }
  }

  @MainActor final class BridgeHost: ObservableObject {
    static let shared = BridgeHost()
    @Published private(set) var failed = false
    @Published private(set) var ready = false
    @Published private(set) var address = ""
    @Published private(set) var offer: MacPass?
    // Commit a replay receipt before emitting even the first byte. One Keychain value is the transaction.
    private struct Registry: Codable {
      var peers = [String: MacPass](), used = [String: Int](), floor = 0
    }
    private static let slot = "bridge.server"
    private let vault: DeviceVault
    init(vault: DeviceVault = DeviceVault()) { self.vault = vault }
    @Published private var registry = Registry()
    var peers: [String: MacPass] { registry.peers }
    private func stamp() -> Int { Int(Date().timeIntervalSince1970) }
    private func persisted() throws -> Registry {
      guard let data = try vault.read(Self.slot) else { return Registry() }
      let r = try JSONDecoder().decode(Registry.self, from: data)
      guard r.floor <= stamp(), r.used.count <= 32, r.peers.count <= 4 else { throw PairWire.denied }
      return r
    }
    private func restore(_ host: String) throws {
      let r = try persisted()
      guard
        r.peers.allSatisfy({
          $0.key == $0.value.id && $0.value.host == host && ($0.value.active || $0.value.until <= stamp())
        })
      else { throw PairWire.denied }
      registry = r
    }
    private func update(_ change: (inout Registry) throws -> Void) throws {
      var changed = registry
      changed.floor = stamp()
      guard changed.floor >= registry.floor else { throw PairWire.denied }
      changed.used = changed.used.filter { $0.value > changed.floor }
      try change(&changed)
      do {
        if changed.peers.isEmpty {
          try vault.clear(Self.slot)
        } else {
          try vault.write(Self.slot, JSONEncoder().encode(changed))
        }
      } catch {
        stop()
        failed = true
        throw PairWire.denied
      }
      registry = changed
    }
    private var listener: NWListener?

    private var active = [UUID: (NWConnection, String)]()
    func stop() {
      failed = false
      listener?.cancel()
      listener = nil
      ready = false
      address = ""
      offer = nil
      registry = Registry()
      for pair in active.values { pair.0.cancel() }
      active.removeAll()
    }
    func forgetAll() throws {
      stop()
      try vault.clear(Self.slot)
    }
    func revoke(_ id: String) throws {
      guard peers[id] != nil else { throw PairWire.denied }
      defer {
        for (ticket, pair) in active where pair.1 == id {
          pair.0.cancel()
          active[ticket] = nil
        }
      }
      do { try update { $0.peers[id] = nil } } catch {
        stop()
        failed = true
        throw PairWire.denied
      }
    }
    func discardOffer() { offer = nil }
    func invite() {
      guard ready, peers.values.filter(\.active).count < 4 else { return }
      let code = MacPass(
        host: address, id: UUID().uuidString, key: PairWire.secret(), until: Int(Date().timeIntervalSince1970) + 120)
      offer = code
      Task { [weak self, id = code.id] in
        try? await Task.sleep(for: .seconds(120))
        if self?.offer?.id == id { self?.offer = nil }
      }
    }
    func respond(_ r: LocalPost) throws -> [Data] {
      let bad = PairWire.denied
      guard ready, stamp() >= registry.floor else { throw bad }
      do {
        let stored = try persisted()
        guard stored.floor == registry.floor, stored.peers == registry.peers, stored.used == registry.used else {
          throw bad
        }
      } catch {
        stop()
        failed = true
        throw bad
      }
      if r.path == PairWire.join {
        guard let p = offer, p.active, p.until <= stamp() + 120, peers.values.filter(\.active).count < 4 else {
          throw bad
        }
        let inv = MacPass(host: p.host, id: r.device, key: p.key, until: p.until)
        let data = try inv.open(r.body, path: r.path, request: r.id)
        guard try PairWire.exact(data, ["scope"]).str("scope") == "mock-text" else { throw bad }
        let pass = MacPass(
          host: address, id: UUID().uuidString, key: PairWire.secret(), until: stamp() + 90 * 86400)
        let packet = try inv.seal(
          ["device": pass.id, "secret": pass.key.base64EncodedString(), "expires": pass.until],
          path: r.path, request: r.id, part: 0)
        offer = nil
        try update { book in
          book.peers = book.peers.filter { $0.value.active }
          book.peers[pass.id] = pass
        }
        return [packet]
      }
      guard r.path == PairWire.review, let p = peers[r.device], p.active, p.host == address else { throw bad }
      let envelope = try PairWire.exact(p.open(r.body, path: r.path, request: r.id), ["engine", "binding", "proof"])
      let proof = envelope.obj("proof")
      let hash = envelope.str("binding")
      let payload = proof.obj("payload")
      let text = payload.str("question")
      guard let engine = Engine(rawValue: envelope.str("engine")), engine.bridge, hash.utf8.count == 64,
        hash.allSatisfy(\.isHexDigit),
        !text.isEmpty, text.utf8.count <= 4096, registry.used[r.id] == nil
      else { throw bad }
      try checkOutbound(text, [])
      let endpoint = try BridgeClient.endpoint(engine, p.target(engine), r.id, hash)
      let query: Object = [
        "project": payload.str("project"), "room": payload.str("room"), "topic": payload.str("topic"),
        "mode": "work", "destination": "local", "question": text, "classes": [], "refs": [], "endpoint": endpoint,
      ]
      let checked = try Bridge.call([
        "op": "approve", "query": query, "now": Int(Date().timeIntervalSince1970),
        "preview": proof, "confirmed": true,
      ])
      guard !proof.isEmpty, try sortedData(checked.obj("approved")) == sortedData(proof) else { throw bad }
      guard let expiry = proof["expires"] as? Int else { throw bad }
      try update { book in
        guard book.used.count < 32, expiry > book.floor else { throw bad }
        book.used[r.id] = expiry
      }
      let parts = [
        "［\(engine.label)］", engine == .bridgeA ? "收到 \(text.count) 個字元。" : "收到 \(text.utf8.count) 個位元組。", "沒有呼叫模型。",
      ]
      var rows: [Object] = parts.map { ["delta": $0] }
      rows.append(["answer": parts.joined(), "route": engine.rawValue, "mock": true, "reservedMicros": 0])
      return try rows.enumerated().map { try p.seal($0.element, path: r.path, request: r.id, part: $0.offset) }
    }

    func start(_ host: String) throws {
      #if PARLEY_MAC
        guard UserDefaults.standard.bool(forKey: "developerMode") else { throw PairWire.denied }
      #endif
      try listen(host, port: 7922)
    }
    #if !PARLEY_MAC
      func syntheticFixture(_ host: String) throws {
        try restore(host)
        address = host
        ready = true
      }
      func loopbackFixture(_ host: String) throws { try listen(host, port: .any) }
      var fixturePort: NWEndpoint.Port? { listener?.port }
    #endif
    private func listen(_ host: String, port: NWEndpoint.Port) throws {
      guard PairWire.valid(host), listener == nil else { throw PairWire.denied }
      try restore(host)
      let params = NWParameters.tcp
      params.requiredInterfaceType = .loopback
      params.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: port)
      let l = try NWListener(using: params)
      failed = false
      address = host
      listener = l
      l.stateUpdateHandler = { [weak self, weak l] state in
        Task { @MainActor in
          guard let self, let l, self.listener === l else { return }
          switch state {
          case .ready where port == .any || l.port == port: self.ready = true
          case .ready, .failed, .cancelled, .waiting:
            self.stop()
            self.failed = true
          default: break
          }
        }
      }
      l.newConnectionHandler = { [weak self, weak l] c in
        Task { @MainActor in
          guard let self, let l, self.listener === l, self.active.count < 12,
            case .hostPort(.ipv4(.loopback), _) = c.endpoint
          else {
            c.cancel()
            return
          }
          self.handle(c)
        }
      }
      l.start(queue: .main)
    }
    private func handle(_ c: NWConnection) {
      let ticket = UUID()
      active[ticket] = (c, "")
      c.start(queue: .main)
      Task {
        try? await Task.sleep(for: .seconds(10))
        if let pair = active.removeValue(forKey: ticket) { pair.0.cancel() }
      }
      Task {
        defer {
          active[ticket] = nil
          c.cancel()
        }
        do {
          var bytes = Data()
          while active[ticket] != nil {
            let chunk: Data? = await withCheckedContinuation { done in
              c.receive(minimumIncompleteLength: 1, maximumLength: 24576) { data, _, _, err in
                done.resume(returning: err == nil ? data : nil)
              }
            }
            guard let chunk, !chunk.isEmpty, active[ticket] != nil else { return }
            bytes += chunk
            guard let post = try LocalPost.parse(bytes, host: address) else { continue }
            active[ticket]?.1 = post.device
            let rows = try respond(post)
            var head = Data(
              "HTTP/1.1 200 OK\r\nContent-Type: \(PairWire.mime)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
                .utf8)
            for (i, row) in rows.enumerated() {
              if i > 0 { try await Task.sleep(for: .milliseconds(130)) }
              guard active[ticket] != nil, post.path == PairWire.join || peers[post.device]?.active == true else {
                return
              }
              let ok: Bool = await withCheckedContinuation { done in
                c.send(
                  content: head + row + Data([10]),
                  completion: .contentProcessed { err in done.resume(returning: err == nil) })
              }
              guard ok else { return }
              head = Data()
            }
            return
          }
        } catch { return }
      }
    }
  }
#endif

@MainActor final class BridgeForm: ObservableObject {
  @Published var clearing = false
  @Published var host = ""
  @Published var secret = ""
  @Published var paired: MacPass?
  @Published var privateOnly = false
  @Published var linking = false
  @Published var status = ""
  var attempt: Task<Void, Never>?
}
struct BridgeSettings: View {
  #if os(macOS)
    @ObservedObject private var service = BridgeHost.shared
  #endif
  @Environment(\.tones) var t
  private let desktop: Bool, preview: Bool
  @StateObject private var form = BridgeForm()
  private let desk: Desk?
  init(previewMac: Bool? = nil, desk: Desk? = nil) {
    self.desk = desk
    preview = previewMac != nil
    #if os(macOS)
      desktop = previewMac ?? true
    #else
      desktop = false
    #endif
  }
  var body: some View {
    Viewport {
      VStack(alignment: .leading, spacing: 16) {
        Label("私有 Mac 橋接", systemImage: "lock.shield").font(TypeScale.key).accessibilityAddTraits(.isHeader)
        Text("只驗收模擬 A／B。每次核對後，只傳本輪文字和核准識別碼。不能使用訂閱、執行工具或讀檔。").font(TypeScale.body)
        VStack(alignment: .leading, spacing: 10) {
          Text("只連自己的 Mac").font(TypeScale.body.bold())
          Text("Tailscale Serve 僅限本人私網 HTTPS。不可開 Funnel、公網或區網 HTTP。").foregroundStyle(t.quiet)
          #if os(iOS) || PARLEY_MAC
            TextField("完整主機名，如 mac.example.ts.net", text: $form.host)
              .autocorrectionDisabled()
              #if os(iOS)
                .textInputAutocapitalization(.never)
                .keyboardType(.asciiCapable)
              #endif
              .disabled(form.linking || locked).onChange(of: form.host) { _, _ in
                form.privateOnly = false
                form.secret = ""
              }
            if !locked { Toggle("已核對主機名與私人存取範圍", isOn: $form.privateOnly) }
          #else
            Text("完整主機名，如 mac.example.ts.net").foregroundStyle(t.quiet)
            Label("已核對主機名與私人存取範圍", systemImage: "square")
          #endif
        }.padding(16).paper(t.card)
        VStack(alignment: .leading, spacing: 10) {
          #if os(macOS)
            if desktop { controls } else { pairing }
          #else
            pairing
          #endif
        }.padding(16).paper(t.card)
        if !form.status.isEmpty { Text(form.status).font(TypeScale.small.bold()) }
        Text("配對保留 90 天，僅存兩端本機鑰匙圈。Mac 重開後需手動啟用。休眠時請留草稿，不補送也不會自動切到付費 API。").foregroundStyle(t.quiet)
      }.padding(16).font(TypeScale.small).foregroundStyle(t.ink).buttonStyle(.plain)
    }.background(t.canvas).navigationTitle("私有 Mac 橋接").allowsHitTesting(!preview)
      .onDisappear {
        form.attempt?.cancel()
        form.secret = ""
        #if os(macOS)
          if desktop && !preview { service.discardOffer() }
        #endif
      }
      .onAppear {
        guard !preview else { return }
        #if os(macOS)
          if desktop {
            form.host = service.address
            return
          }
        #endif
        form.paired = try? BridgeClient.current()
        form.host = form.paired?.host ?? ""
      }
  }
  private var locked: Bool {
    #if os(macOS)
      if desktop { return !service.address.isEmpty }
    #endif
    return form.paired != nil
  }
  @ViewBuilder private var pairing: some View {
    Text("這部 iPhone").font(TypeScale.body.bold())
    if let saved = form.paired {
      Text("已存配對 · \(saved.id.prefix(8)) · 未檢查連線")
      Text("到期 \(Date(timeIntervalSince1970:Double(saved.until)).formatted())")
    } else {
      #if os(iOS) || PARLEY_MAC
        SecureField("Mac 上的單次配對碼", text: $form.secret).autocorrectionDisabled().privacySensitive().disabled(
          form.linking
        )
        #if os(iOS)
          .textInputAutocapitalization(.never)
        #endif
      #else
        Label("Mac 上的單次配對碼", systemImage: "key").foregroundStyle(t.quiet)
      #endif
      Button {
        form.linking = true
        form.attempt = Task {
          defer {
            form.attempt = nil
            form.linking = false
            form.secret = ""
          }
          do {
            let offer = try BridgeClient.invitation(form.host, form.secret)
            let response = try await offer.deliver()
            try Task.checkCancellation()
            form.paired = try BridgeClient.save(response, offer)
            form.status = "已配對。可加入「Mac 橋接模擬」A、B 席。"
          } catch { form.status = "配對未完成。請確認主機、私網與配對碼；如有舊配對請先移除。" }
        }
      } label: {
        Text(form.linking ? "正在配對…" : "只與此 Mac 配對").miniPrimary(t)
      }
      .disabled(!form.privateOnly || !PairWire.valid(form.host) || form.secret.isEmpty || form.linking)
    }
    Button("忘記本機配對", role: .destructive) {
      do {
        if let desk, desk.team.members.contains(where: { $0.engine.bridge && desk.activeRequests[$0.id] != nil }) {
          desk.halt()
        }
        try BridgeClient.forget()
        form.paired = nil
        form.status = "已移除本機資料。請在 Mac 撤銷舊裝置。"
      } catch { form.status = "無法清除，請確認裝置已解鎖。" }
    }.disabled(form.linking)
  }
  #if os(macOS)
    @ViewBuilder private var controls: some View {
      Text("只在這台 Mac 接收").font(TypeScale.body.bold())
      Text("請自行將 Serve 的 HTTPS 443 指向 127.0.0.1:7922。這裡不會代設網路。").foregroundStyle(t.quiet)
      if !service.address.isEmpty {
        Text(service.ready ? "只在本機等候，尚未驗證遠端可達。" : "正在啟動本機接收…")
        if let ticket = service.offer {
          Text("在自己的 iPhone 輸入，兩分鐘內有效一次。勿截圖或轉傳。")
          Text(verbatim: ticket.key.base64EncodedString()).font(.body.monospaced()).privacySensitive().textSelection(
            .disabled)
        }
        Button("產生新的單次配對碼") { service.invite() }.disabled(
          !service.ready || service.peers.values.filter(\.active).count >= 4)
        ForEach(Array(service.peers.values).sorted { $0.id < $1.id }) { p in
          LabeledContent("裝置 \(p.id.prefix(8)) · \(Date(timeIntervalSince1970:Double(p.until)).formatted())") {
            Button("撤銷", role: .destructive) {
              do {
                try service.revoke(p.id)
                form.status = "已撤銷此裝置。"
              } catch { form.status = "未能寫入撤銷結果。已停止橋接，請解鎖後清除配對。" }
            }
          }
        }
        Button("暫停接收，保留配對") {
          service.stop()
          form.privateOnly = false
        }
      } else {
        if service.failed { Text("橋接已停。請核對權限、配對資料及本機埠。") }
        Button {
          do {
            try service.start(form.host)
            form.status = ""
          } catch { form.status = "無法啟用。請核對原主機名與鑰匙圈存取。" }
        } label: {
          Text("只在此 Mac 開啟橋接").miniPrimary(t)
        }
        .disabled(!form.privateOnly || !PairWire.valid(form.host))
      }
      Button("停止並撤銷全部裝置", role: .destructive) { form.clearing = true }
        .alert("要停止接收並清除所有配對嗎？", isPresented: $form.clearing) {
          Button("取消", role: .cancel) {}
          Button("確認撤銷", role: .destructive) {
            do {
              try service.forgetAll()
              form.status = "已停止並撤銷。"
            } catch { form.status = "已停止，尚未清除配對，請解鎖後再試。" }
            form.privateOnly = false
          }
        }
    }
  #endif
}
