import SwiftUI

@MainActor final class SetupForm: ObservableObject {
  @Published var name = ""
  @Published var project = ""
  @Published var title = ""
  @Published var tab = 0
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
  var titles: [String] { ["角色 Roles", "原生 Harness", "已有會話"] }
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
    GeometryReader { geo in
      let wide = geo.size.width >= 720
      VStack(spacing: 0) {
        SheetTitle(name: ui.editing ? "添加與管理成員" : "新建群聊", caption: "取消") { ui.creation = false }
        Viewport {
          VStack(alignment: .leading, spacing: 14) {
            if !ui.editing {
              let layout = wide ? AnyLayout(HStackLayout(spacing: 18)) : AnyLayout(VStackLayout(spacing: 8))
              layout {
                VStack(alignment: .leading, spacing: 4) {
                  Text("群名稱（可選）").font(TypeScale.caption.bold())
                  #if os(iOS) || PARLEY_MAC
                    TextField("留空依成員命名", text: $form.name).textFieldStyle(.plain).padding(10).paper(t.card, 10)
                  #else
                    Text(form.name.isEmpty ? "留空依成員命名" : form.name).rowHit().padding(.horizontal, 10).paper(t.card, 10)
                  #endif
                }
                VStack(alignment: .leading, spacing: 4) {
                  Text("預設專案／工作區").font(TypeScale.caption.bold())
                  #if os(iOS) || PARLEY_MAC
                    Menu {
                      ForEach(projects, id: \.project) { room in
                        Button(room.title) {
                          form.title = room.title
                          form.project = room.project
                        }
                      }
                      Button("新增工作區") {
                        form.project = ""
                        form.title = ""
                      }
                    } label: {
                      projectLabel
                    }
                    if form.project.isEmpty { TextField("新工作區名稱", text: $form.title).textFieldStyle(.roundedBorder) }
                  #else
                    projectLabel
                  #endif
                }
              }
            }
            VStack(alignment: .leading, spacing: 6) {
              #if os(iOS) || PARLEY_MAC
                Toggle(
                  "領隊模式",
                  isOn: Binding(
                    get: { form.team.leader != nil }, set: { form.team.leader = $0 ? form.team.members.first?.id : nil }
                  )
                )
                .toggleStyle(.switch).disabled(form.team.members.isEmpty)
              #else
                HStack {
                  Text("領隊模式")
                  Spacer()
                  Image(systemName: form.team.leader == nil ? "switch.2" : "crown.fill").foregroundStyle(t.verdict)
                }
              #endif
              Text("只有領隊能提議分工，其餘成員向領隊匯報。不指定對象時預設喚醒領隊；派送前仍由你核對。").font(TypeScale.caption).foregroundStyle(t.quiet)
            }.padding(13).paper(t.wash, 13)
            if ui.editing
              && d.rows.contains(where: { row in row.helper && !d.team.members.contains { $0.id == row.eventID } })
            {
              Text("有未列入的舊助手。用房內篩選搜尋「Parley 助手」可查看原本的本機紀錄。")
                .font(TypeScale.caption).foregroundStyle(t.quiet)
            }
            if wide {
              HStack(alignment: .top, spacing: 20) {
                library.frame(width: geo.size.width * 0.43)
                Divider()
                selected
              }
            } else {
              selected
              library
            }
          }.padding(.horizontal, 17).padding(.vertical, 8)
        }
        if !form.error.isEmpty { Text(form.error).foregroundStyle(t.concern).font(TypeScale.caption) }
        let ok = form.canSave(editing: ui.editing)
        if !ok && !form.team.members.isEmpty { Text("名稱請勿重複或含網址，任務須填寫。每群最多 10 位。").font(TypeScale.caption) }
        MainAction(ui.editing ? "儲存變更" : "創建群聊", disabled: !ok || d.sending, action: save).padding(16)
      }
    }.onAppear(perform: start)
  }
  var projectLabel: some View {
    HStack {
      Text(verbatim: form.title.isEmpty ? "新增工作區" : form.title)
      Spacer()
      Image(systemName: "chevron.down")
    }.rowHit().padding(.horizontal, 10).paper(t.card, 10)
  }
  var library: some View {
    VStack(alignment: .leading, spacing: 9) {
      #if os(iOS) || PARLEY_MAC
        Picker("來源", selection: $form.tab) { ForEach(titles.indices, id: \.self) { i in Text(titles[i]).tag(i) } }
          .pickerStyle(.segmented).labelsHidden()
        TextField("搜尋成員與職責", text: $form.filter).textFieldStyle(.roundedBorder)
      #else
        HStack {
          ForEach(titles, id: \.self) { item in
            Text(item).font(TypeScale.caption.bold()).foregroundStyle(item == titles[0] ? t.action : t.quiet)
          }
        }
        Label("搜尋成員與職責", systemImage: "magnifyingglass").font(TypeScale.caption).foregroundStyle(t.quiet).rowHit()
      #endif
      if form.tab == 0 {
        ForEach(form.roles) { option($0) }
        Button {
          form.add(Member(name: "", duty: "", mark: 5))
        } label: {
          Label("自訂角色", systemImage: "plus").rowHit()
        }.buttonStyle(.plain).disabled(form.team.members.count >= 10)
      } else if form.tab == 1 {
        Text("只使用你在設定中指定的引擎。不會自動切換或登入。").font(TypeScale.caption)
        ForEach(engines, id: \.self) { engine in
          option(Member(name: engine.label, duty: "獨立核對本次問題與原句。", engine: engine, mark: 5))
        }
      } else {
        Text("從裝置內的會話選取角色，不帶原群組的訊息或記憶。").font(TypeScale.caption)
        ForEach(d.rooms, id: \.roomKey) { room in
          SectionLabel(name: room.label)
          ForEach(d.roster(room).members) { option($0) }
        }
      }
    }
  }
  @ViewBuilder func option(_ m: Member) -> some View {
    if form.filter.isEmpty || (m.name + m.duty).localizedCaseInsensitiveContains(form.filter) {
      Button {
        form.add(m)
      } label: {
        HStack(spacing: 9) {
          Face(member: m)
          VStack(alignment: .leading, spacing: 4) {
            Text(m.name + " · " + m.engine.label).font(TypeScale.small.bold())
            Text(verbatim: m.duty).font(TypeScale.caption).foregroundStyle(t.quiet).lineLimit(2)
          }
          Spacer()
          Image(systemName: m.engine == .codex ? "lock" : "plus.circle").foregroundStyle(t.action)
        }.rowHit()
      }.buttonStyle(.plain).disabled(m.engine == .codex || form.team.members.count >= 10)
    }
  }
  var selected: some View {
    VStack(alignment: .leading, spacing: 9) {
      Text("已選成員 (\(form.team.members.count))").font(TypeScale.body.bold())
      if form.team.members.isEmpty { Text("選角色或自訂，加入後可編輯任務。").font(TypeScale.small).foregroundStyle(t.quiet) }
      ForEach($form.team.members) { $m in
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 6) {
            Face(member: m)
            Button {
              form.edit = form.edit == m.id ? nil : m.id
            } label: {
              VStack(alignment: .leading, spacing: 4) {
                Text(m.name.isEmpty ? "自訂角色" : m.name).font(TypeScale.small.bold())
                Text(m.engine.label + (form.team.leader == m.id ? " · 領隊" : "")).font(TypeScale.caption)
                  .foregroundStyle(t.verdict)
              }.rowHit()
            }
            Button {
              form.team.leader = form.team.leader == m.id ? nil : m.id
            } label: {
              Image(systemName: form.team.leader == m.id ? "crown.fill" : "crown").foregroundStyle(t.action).iconHit(
                "設定領隊")
            }
            Button {
              let key = m.id
              if form.team.leader == key { form.team.leader = nil }
              form.team.members.removeAll { $0.id == key }
            } label: {
              Image(systemName: "minus.circle").foregroundStyle(t.concern).iconHit("移除")
            }
          }.buttonStyle(.plain)
          #if os(iOS) || PARLEY_MAC
            if form.edit == m.id {
              TextField("角色名（最多 24 字）", text: $m.name)
              TextField("一句任務（最多 300 字）", text: $m.duty, axis: .vertical).lineLimit(1...5)
              Picker("引擎", selection: $m.engine) {
                ForEach(engines.filter { $0 != .codex }, id: \.self) { e in Text(e.label).tag(e) }
              }
            }
          #endif
        }.padding(.horizontal, 10).padding(.vertical, 8).textFieldStyle(.roundedBorder).paper(t.card, 13)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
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
      }.padding(20).disabled(d.sending).navigationTitle("本機引擎")
    }
  }
#endif
