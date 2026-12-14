import SwiftUI

@MainActor final class SetupForm: ObservableObject {
  @Published var name = ""
  @Published var project = ""
  @Published var title = ""
  @Published var team = Team()
  @Published var filter = ""
  @Published var error = ""
  @Published var edit: String?
  let roles = Member.catalog
  var ready = false
  func canSave(editing: Bool) -> Bool {
    team.valid
      && (editing
        || (!team.members.isEmpty && name.count <= 80 && title.count <= 80
          && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
  }
  func add(_ member: Member) {
    var new = member
    new.id = UUID().uuidString
    if team.members.contains(where: { $0.name == new.name }) { new.name += " \(team.members.count+1)" }
    team.members.append(new)
    edit = new.id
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
        try d.replaceTeam(form.team)
      } else {
        let generated = form.team.members.map(\.name).joined(separator: "、")
        let name = form.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let room = Room(
          project: form.project.isEmpty ? UUID().uuidString : form.project, title: form.title, id: UUID().uuidString,
          name: name.isEmpty ? generated : name)
        guard d.select(room, team: form.team) else {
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
        Form { sections }.formStyle(.grouped)
          .navigationTitle(ui.editing ? "管理席位" : "開新議室").inlineBar()
          .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("取消") { ui.creation = false } }
            ToolbarItem(placement: .confirmationAction) {
              Button(ui.editing ? "儲存" : "開啟", action: save).disabled(!form.canSave(editing: ui.editing) || d.sending)
            }
          }
      }.onAppear(perform: start)
    #else
      VStack(spacing: 0) {
        HStack {
          Text("取消").foregroundStyle(t.action)
          Spacer()
          Text(ui.editing ? "管理席位" : "開新議室").bold()
          Spacer()
          Text(ui.editing ? "儲存" : "開啟").foregroundStyle(t.action).bold()
        }.padding(18)
        Viewport { VStack(spacing: 20) { sections }.padding(18) }
      }
    #endif
  }
  @ViewBuilder func segment<Content: View>(_ name: String, @ViewBuilder rows: () -> Content) -> some View {
    #if os(iOS) || PARLEY_MAC
      Section(name) { rows() }
    #else
      VStack(alignment: .leading, spacing: 8) {
        SectionLabel(name: name)
        VStack(alignment: .leading, spacing: 10) { rows() }.padding(13).paper(t.card, 13)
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
              Image(systemName: "checkmark.circle.fill").foregroundStyle(t.verdict).iconHit("移除" + m.name)
            }.buttonStyle(.plain)
          }
          if form.edit == m.id {
            Label("選擇肖像", systemImage: "person.crop.square").font(TypeScale.caption.bold())
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 6)]) {
              ForEach(Face.names.indices, id: \.self) { i in
                Button {
                  m.mark = i
                } label: {
                  Face(member: Member(name: "", duty: "", mark: i), size: 34).iconHit(Face.names[i])
                    .background(m.mark == i ? t.wash : .clear, in: RoundedRectangle(cornerRadius: 12))
                    .overlay { if m.mark == i { RoundedRectangle(cornerRadius: 12).stroke(t.action, lineWidth: 2) } }
                }.buttonStyle(.plain).accessibilityLabel(Face.names[i]).accessibilityAddTraits(
                  m.mark == i ? .isSelected : [])
              }
            }
            #if os(iOS) || PARLEY_MAC
              TextField("角色名（最多 24 字）", text: $m.name)
              TextField("任務（最多 300 字）", text: $m.duty, axis: .vertical).lineLimit(1...5)
              Picker("引擎", selection: $m.engine) {
                ForEach(engines.filter { $0 != .codex }, id: \.self) { e in Text(e.label).tag(e) }
              }
            #else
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
      if ui.editing
        && d.rows.contains(where: { row in row.helper && !d.team.members.contains { $0.id == row.eventID } })
      {
        Text("搜尋「Parley 助手」可找回未入席的舊本機紀錄。").font(TypeScale.caption)
      }
    }
    segment("討論節奏") {
      #if os(iOS) || PARLEY_MAC
        Picker(
          "主持人統籌",
          selection: Binding(get: { form.team.leader ?? "" }, set: { form.team.leader = $0.isEmpty ? nil : $0 })
        ) {
          Text("自由點名").tag("")
          ForEach(form.team.members) { m in Text(m.name + " 主持").tag(m.id) }
        }
      #else
        LabeledContent("主持人統籌", value: form.team.members.first { $0.id == form.team.leader }?.name ?? "自由點名")
      #endif
      Text(form.team.leader == nil ? "自由點名時，未指定席位只記錄觀點。每一輪都由你一次核對後再派送。" : "未點名時由主持人回覆。主持人只能提案分工，每一輪都由你一次核對後再派送。").font(
        TypeScale.caption
      ).foregroundStyle(t.quiet)
    }
    if !form.error.isEmpty { Text(form.error).foregroundStyle(t.concern) }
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
#if PARLEY_MAC
  struct ProfileEditor: View {
    @ObservedObject var d: Desk
    @Environment(\.tones) var t
    func path(_ e: Engine, _ dir: Bool) -> Binding<String> {
      Binding(
        get: { (dir ? d.profiles.home[e] : d.profiles.binary[e]) ?? "" },
        set: { v in
          let path = v.isEmpty ? nil : v
          if dir { d.profiles.home[e] = path } else { d.profiles.binary[e] = path }
        })
    }
    var body: some View {
      Form {
        Text("僅在本次開啟期間使用。指定你信任的程式及各自獨立的設定目錄，可能使用已登入的付費帳號。路徑不同不代表身分已隔離。請使用已限制工具的環境。")
        ForEach([Engine.claudeA, .claudeB, .agy], id: \.self) { engine in
          Section(engine.label) {
            TextField("程式絕對路徑", text: path(engine, false))
            TextField("獨立設定目錄", text: path(engine, true))
          }
        }
        Button("清除本次設定") { d.profiles = Profiles() }.disabled(d.sending)
      }.padding(20).disabled(d.sending).navigationTitle("本機工具")
    }
  }
#endif
