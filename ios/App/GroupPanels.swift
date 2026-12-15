import SwiftUI

struct SheetTitle: View {
  @Environment(\.tones) var t
  let name: String
  var caption = "關閉"
  let close: () -> Void
  var body: some View {
    HStack {
      Text(name).font(TypeScale.key).accessibilityAddTraits(.isHeader)
      Spacer()
      Button(action: close) {
        if caption == "完成" {
          Text(caption).miniPrimary(t)
        } else {
          Text(caption).font(TypeScale.small.weight(.medium)).foregroundStyle(t.quiet).iconHit(caption)
        }
      }
      .buttonStyle(.plain)
    }.padding(.horizontal, 17).padding(.vertical, 7)
  }
}

struct MemoryPane: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var side = false, desktopPreview = true
  func show(_ id: String) {
    if !side { ui.memory = false }
    ui.locate(d, id)
  }
  @ViewBuilder func options(_ row: Object) -> some View {
    Button(action: { ui.propose(d, reason: row) }, label: { Text("以此理由另立新決定").minorAction(t) })
    if row.related.count == 1, let key = row.related.first {
      Button(action: { show(key) }, label: { Text("跳回原句").minorAction(t) }).disabled(original(key) == nil)
    }
  }
  // One group per actual supersession step. Multiple direct parents are peers, never a chain.
  func predecessors(_ row: Object) -> [[String]] {
    var levels = [[String]]()
    var keys = row.replaced
    var seen = Set<String>()
    while !keys.isEmpty && seen.isDisjoint(with: keys) {
      levels.append(keys)
      seen.formUnion(keys)
      guard keys.count == 1, let parent = original(keys[0]) else { break }
      keys = parent.replaced
    }
    return levels.reversed()
  }
  func original(_ key: String) -> Object? { d.rows.first { $0.eventID == key } }
  var body: some View {
    if d.line == nil, ui.atlas?.room == d.book.room.roomKey {
      mapBody(d.topicNodes)
    } else {
      memoryBody
    }
  }
  var memoryBody: some View {
    VStack(spacing: 0) {
      SheetTitle(name: "記憶與裁決") { ui.memory = false }
      Viewport {
        VStack(alignment: .leading, spacing: 15) {
          #if os(macOS)
            if d.line == nil && desktopPreview {
              Button {
                ui.sharing.toggle()
              } label: {
                HStack {
                  Label("本機 MCP", systemImage: "link")
                  Spacer()
                  if d.mcpGrant != nil { Text("授權中") }
                  Text("\(d.offers.count) 待核對")
                  Image(systemName: ui.sharing ? "chevron.up" : "chevron.down")
                }.rowHit()
              }.accessibilityValue(ui.sharing ? "已展開" : "已收合")
              if ui.sharing { LocalAccess(d: d, show: show).id(d.book.room.roomKey) }
            }
          #endif
          if d.line == nil {
            Button(
              action: { ui.atlas = (d.book.room.roomKey, nil) }, label: { Label("主題決策地圖", systemImage: "map").rowHit() }
            )
          }
          Text("決策演變").font(TypeScale.small.weight(.medium)).foregroundStyle(t.quiet)
          if d.here.heads.isEmpty { Text("還沒有拍板。").foregroundStyle(t.quiet) }
          ForEach(d.here.heads, id: \.eventID) { row in
            VStack(alignment: .leading, spacing: 6) {
              ForEach(predecessors(row), id: \.self) { level in
                if level.count > 1 {
                  Label("同時取代 \(level.count) 項", systemImage: "arrow.triangle.merge").font(TypeScale.caption.bold())
                    .foregroundStyle(t.quiet)
                }
                ForEach(level, id: \.self) { key in
                  Button(action: { show(key) }) {
                    Text(verbatim: (level.count > 1 ? "• " : "") + (original(key)?.text ?? "原句已移除")).foregroundStyle(
                      t.quiet
                    ).rowHit()
                  }.disabled(original(key) == nil)
                }
                Image(systemName: "arrow.down").foregroundStyle(t.quiet)
              }
              let conflict = row.status == "conflict"
              Button(action: { show(row.eventID) }) {
                VStack(alignment: .leading, spacing: 4) {
                  HStack(spacing: 6) {
                    StatusPoint(status: row.status)
                    Text((conflict ? "尚待裁決" : "現行拍板") + (row.mask ? " · 本機" : "")).font(
                      TypeScale.caption.weight(.medium)
                    )
                    .foregroundStyle(t.quiet)
                  }
                  Text(verbatim: row.text).font(TypeScale.body.bold())
                  Text(row.author + " · " + row.clock).font(TypeScale.caption).foregroundStyle(t.quiet)
                }.rowHit()
              }
              ForEach(row.related, id: \.self) { key in
                Quotation(title: "依據", target: original(key)) { show(key) }
              }
              Button {
                ui.memory = false
                ui.reply(d, row, "decision", resolveAll: true)
              } label: {
                Text(conflict ? "裁決同範圍 \(row.decisions(in:d.rows).count) 項" : "更新決定").minorAction(t)
              }
            }.padding(15).paper(t.card, 16)
          }
          HStack(spacing: 6) {
            StatusPoint(status: "dissent")
            Text("未解反對理由 · \(d.here.dissent.count)").foregroundStyle(t.quiet).font(TypeScale.small.weight(.medium))
          }.padding(.top, 5)
          ForEach(d.here.dissent, id: \.eventID) { row in
            VStack(alignment: .leading, spacing: 5) {
              Button(action: { show(row.eventID) }) {
                Text(verbatim: row.text).font(TypeScale.body.weight(.medium)).rowHit()
              }.accessibilityHint("跳回理由原文")
              Text(row.author + " · " + row.clock + (row.mask ? " · 本機" : "")).font(TypeScale.caption).foregroundStyle(
                t.quiet)
              ForEach(row.related, id: \.self) { key in
                Quotation(title: "反對", target: original(key)) { show(key) }
              }
              ViewThatFits(in: .horizontal) {
                HStack { options(row).fixedSize() }
                VStack(alignment: .leading, spacing: 1) { options(row) }
              }
            }.padding(15).paper(t.card, 16)
          }
          Divider()
          ForEach(d.rows.filter { ["history", "pin"].contains($0.status) }, id: \.eventID) { row in
            Button(action: { show(row.eventID) }) {
              VStack(alignment: .leading) {
                Text((labels[row.status] ?? "歷史") + (row.mask ? " · 本機" : "")).font(TypeScale.caption).foregroundStyle(
                  t.quiet)
                Text(verbatim: row.text)
                ForEach(row.replaced, id: \.self) { key in
                  Text(verbatim: "取代「" + (original(key)?.text ?? "原句已移除") + "」").font(TypeScale.caption)
                }
              }.rowHit()
            }
          }
          Button {
            ui.memory = false
            if ui.canBegin(d) {
              d.kind = "decision"
              d.wake = false
              d.mentions = []
            }
            ui.editDiscussion()
          } label: {
            Label("記錄議室記憶", systemImage: "square.and.pencil").rowHit()
          }
          Button {
            ui.memory = false
            d.prepare("export")
          } label: {
            Label("預覽匯出 Markdown", systemImage: "square.and.arrow.up").rowHit()
          }
          Button {
            ui.memory = false
            ui.importing = true
          } label: {
            Label("匯入 Markdown", systemImage: "square.and.arrow.down").rowHit()
          }
        }.padding(16).font(TypeScale.small).buttonStyle(.plain)
      }.disabled(d.sending || d.loading)
    }.background(t.canvas)
  }
}
struct PickQuote: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var body: some View {
    VStack {
      SheetTitle(name: !d.old.isEmpty ? "這次將取代以下決定" : d.kind == "dissent" ? "反對哪一句？" : "選擇原句") { ui.attaching = false }
      Viewport {
        VStack(spacing: 10) {
          if !d.old.isEmpty {
            ForEach(d.old, id: \.self) { id in
              Text(verbatim: d.rows.first { $0.eventID == id }?.text ?? "原句已移除").rowHit()
              Divider()
            }
          } else {
            ForEach(d.rows.reversed().filter { !$0.helper }, id: \.eventID) { row in
              Quotation(title: row.mask ? "本機 · 不外送" : "引用", target: row) {
                d.replyIDs = [row.eventID]
                if row.mask {
                  d.local = true
                  d.wake = false
                  d.mentions = []
                }
                ui.attaching = false
              }.disabled(d.wake && row.mask)
            }
            if d.rows.isEmpty { Text("先在議室記錄一句話。") }
          }
        }.padding(16)
      }
    }
  }
}
func reserveLabel(_ amount: Int) -> String { String(format: "US$%.2f", Double(amount) / 1_000_000) }
struct PatchText: View {
  let code: CodeReview
  @Environment(\.tones) var t
  var body: some View {
    if let summary = code.summary {
      VStack(alignment: .leading, spacing: 12) {
        Label("本輪 Git 摘錄 · \(summary.files.count) 檔", systemImage: "doc.text.magnifyingglass").font(
          TypeScale.body.bold())
        Text(verbatim: "HEAD  " + summary.baseline).font(TypeScale.caption.monospaced()).foregroundStyle(t.quiet)
          .textSelection(.enabled)
        ForEach(summary.files) { file in
          VStack(alignment: .leading, spacing: 8) {
            HStack {
              Text(verbatim: file.alias).font(TypeScale.small.bold())
              Spacer()
              Text("+\(file.added)    −\(file.removed)").font(TypeScale.caption.monospaced())
            }
            Text(verbatim: file.snippet).font(TypeScale.caption.monospaced()).lineSpacing(4).fixedSize(
              horizontal: false, vertical: true
            ).textSelection(.enabled)
            Text(verbatim: "差異指紋  " + file.version).font(TypeScale.micro.monospaced()).foregroundStyle(t.quiet)
          }.padding(14).rowHit().paper(t.card)
        }
        Text("只供審查，不執行程式或工具。統計涵蓋整份差異，每檔最多 620 字。").font(TypeScale.caption).foregroundStyle(t.quiet)
        Text(verbatim: "SHA-256  " + code.hash).font(TypeScale.micro.monospaced()).foregroundStyle(t.quiet)
        #if PARLEY_MAC
          DisclosureGroup("查看送出摘錄完整 JSON") { Text(verbatim: code.text).textSelection(.enabled) }.font(TypeScale.caption)
        #endif
      }
    }
  }
}
struct BatchPane: View {
  @AppStorage("developerMode") var developerMode = false
  @ObservedObject var d: Desk
  let batch: Batch
  var ui: HomeState? = nil
  final class Choice: ObservableObject { @Published var remember = false }
  @StateObject private var choice = Choice()
  @Environment(\.tones) var t
  var body: some View {
    let count = batch.lanes.count
    let cli = batch.lanes.contains { $0.member.engine.cli }
    let direct = batch.lanes.contains { $0.member.engine.personal != nil }
    let bridge = batch.lanes.contains { $0.member.engine.bridge }
    let remoteMock = batch.reserve > 0 && batch.draft.access?.live == false
    VStack(spacing: 0) {
      SheetTitle(name: !developerMode ? "送出前確認" : batch.draft.direct == nil ? "合併送出前核對" : "1:1 專線核對", caption: "取消") {
        batch.cancel()
        d.batch = nil
      }
      GeometryReader { screen in
        Viewport {
          VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
              if !developerMode {
                Text(direct ? "這次會送給 AI" : "試用模式").font(TypeScale.key)
                Text(direct ? "下方的提問和內容會交給你選的 AI 公司，依用量另計費，目前無法預估。" : "只在這台裝置試用，不會送出或收費。").font(TypeScale.small)
              } else {
                Text("\(count) 席 · 約 \(batch.tokens) tokens").font(TypeScale.key)
                Text(
                  bridge
                    ? "私人橋接 · 僅模擬"
                    : direct && batch.reserve == 0
                      ? "個人 API 直連 · 按用量另計"
                      : cli && batch.reserve == 0
                        ? "使用本機 CLI · 費用另計" : (remoteMock ? "模擬閘道 · 測試預留 " : "閘道總預留上限 ") + reserveLabel(batch.reserve)
                ).font(
                  TypeScale.body.bold()
                ).foregroundStyle(t.action)
                Text(
                  bridge
                    ? "只傳本次問題與核准識別到已配對的 Mac；不連模型，不帶共享原句或口袋。"
                    : remoteMock
                      ? "送至個人閘道測試，閘道不呼叫模型。"
                      : batch.reserve > 0
                        ? "閘道預留不等於帳單，也不含其他通道。"
                        : direct || cli ? "逐席核對下方目的地與內容。" : "本機模擬，不外送、不收費。"
                ).font(TypeScale.caption).foregroundStyle(t.quiet)
                if direct { Text("直連把提問與所列材料交給各席指定的官方 API，依專案計費，無法預估總額。").font(TypeScale.small) }
                if cli { Text("CLI 在 Mac 啟動，核准內容會傳給供應商。登入身分未驗，費用另計。").font(TypeScale.small) }
              }
            }.padding(12).rowHit().paper(t.card)
            if d.remind(batch) {
              Label("達到單輪提醒金額，或無法預估費用。", systemImage: "bell").font(TypeScale.small.bold())
            }
            let relay = batch.draft.relay
            let includes = relay?.choice == .previous
            if developerMode, !bridge, batch.draft.review == nil, relay == nil || includes, !d.previous.isEmpty {
              Button {
                d.relay(includes ? nil : .previous, replacing: batch)
              } label: {
                Label("帶入上一輪席位原話（\(d.previous.count) 則）", systemImage: includes ? "checkmark.square.fill" : "square")
                  .font(TypeScale.small.bold()).rowHit().foregroundStyle(t.action)
              }.buttonStyle(.plain).accessibilityValue(includes ? "已帶入" : "未帶入")
            }
            if let relay {
              let names = batch.lanes.map { $0.member.name }.joined(separator: "、")
              VStack(alignment: .leading, spacing: 8) {
                ForEach(relay.turns) { item in
                  Text(verbatim: "將把 \(item.label) 的這段發言轉給 \(names) 檢視").font(TypeScale.small.bold()).foregroundStyle(
                    t.action)
                  Text(verbatim: item.body).font(TypeScale.body).fixedSize(horizontal: false, vertical: true)
                }
                Text("只限這次。不另附原提問，原話中的引述會保留。").font(TypeScale.caption).foregroundStyle(t.quiet)
              }.padding(14).rowHit().paper(t.card)
            }
            Text(verbatim: batch.draft.text).font(TypeScale.body.bold())
            if !bridge && batch.lanes.contains(where: { !$0.pocket.notes.isEmpty || !$0.pocket.folded.isEmpty }) {
              Button {
                d.relay(batch.draft.relay?.choice, replacing: batch, omit: !batch.draft.omitNotes)
              } label: {
                Label("附上每位夥伴自己的筆記", systemImage: batch.draft.omitNotes ? "square" : "checkmark.square.fill")
                  .font(TypeScale.small.weight(.medium)).rowHit()
              }.buttonStyle(.plain).accessibilityValue(batch.draft.omitNotes ? "不帶入" : "已帶入")
              Text(batch.draft.omitNotes ? "這次不附筆記。" : "每位夥伴只看到自己的筆記，回覆可能重述內容。").font(
                TypeScale.caption
              ).foregroundStyle(t.quiet)
            }
            let layout =
              screen.size.width >= 620
              ? AnyLayout(HStackLayout(alignment: .top, spacing: 20))
              : AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            layout {
              VStack(alignment: .leading, spacing: 10) {
                SectionLabel(name: bridge ? "接收端 · 無私有筆記" : "對象與各自的筆記")
                ForEach(batch.lanes) { lane in
                  HStack(alignment: .top, spacing: 10) {
                    Face(member: lane.member)
                    VStack(alignment: .leading, spacing: 4) {
                      Text(
                        verbatim: lane.member.name + " · "
                          + (developerMode ? lane.member.engine.label : lane.member.engine.basicLabel ?? "其他夥伴")
                      ).font(TypeScale.small.bold())
                      Text(verbatim: lane.member.duty).font(TypeScale.small)
                      if developerMode {
                        Text("私有約 \(lane.pocket.tokens) / 600 tokens").font(TypeScale.caption).foregroundStyle(t.quiet)
                      }
                      ForEach(lane.pocket.notes) { note in
                        Text(verbatim: (note.kept ? "筆記 · " : "草稿 · ") + note.text)
                          .font(TypeScale.small).fixedSize(horizontal: false, vertical: true)
                      }
                      if !lane.pocket.folded.isEmpty {
                        #if os(iOS) || PARLEY_MAC
                          DisclosureGroup("折疊 \(lane.pocket.folded.count) 則 · 本機回看，不送出") {
                            ForEach(lane.pocket.folded) { note in
                              DisclosureGroup("原句 · " + String(note.id.prefix(6))) { Text(verbatim: note.text) }
                            }
                          }.font(TypeScale.caption)
                        #else
                          Text("折疊 \(lane.pocket.folded.count) 則 · 不送出").font(TypeScale.caption)
                        #endif
                      }
                      if developerMode {
                        Text(
                          verbatim: (bridge
                            ? lane.target.components(separatedBy: " · ").dropLast().joined(separator: " · ")
                            : Batch.auditTarget(lane.target, lane.member.engine)) + " · \(lane.tokens) tokens · "
                            + (lane.member.engine.unpriced ? "費用另計" : reserveLabel(lane.reserve))
                        )
                        .font(TypeScale.caption).foregroundStyle(t.quiet)
                        #if os(iOS) || PARLEY_MAC
                          DisclosureGroup("核對完整內容與摘要") {
                            if lane.member.engine.cli { Text(verbatim: "本機路徑，不外送：" + lane.target) }
                            if lane.member.engine.separate { Text(verbatim: "核准綁定：" + lane.target) }
                            Text(verbatim: String(decoding: (try? sortedData(lane.proof)) ?? Data(), as: UTF8.self))
                              .textSelection(.enabled)
                          }.font(TypeScale.caption)
                        #endif
                      } else if let api = lane.member.engine.personal {
                        Text(verbatim: api.name + " · " + api.model + " · 按用量計費").font(TypeScale.caption)
                      }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                  }.padding(11).paper(t.card, 15)
                }
              }.frame(maxWidth: .infinity, alignment: .leading)
              Divider()
              VStack(alignment: .leading, spacing: 12) {

                let evidence = batch.lanes.first?.quotes ?? []
                let quotes = evidence.filter { $0.status == "current" } + evidence.filter { $0.status != "current" }
                Text("一起看的重點 · \(quotes.count)" + (batch.draft.review != nil ? " · 下捲核對 Git 摘錄" : "")).font(
                  TypeScale.small.bold()
                ).foregroundStyle(t.action)
                ForEach(quotes, id: \.eventID) { q in
                  let key = (q["links"] as? [String])?.first
                  let source = quotes.first { $0.eventID == key }
                  VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                      StatusPoint(status: q.status)
                      Text((labels[q.status] ?? q.status) + " · " + q.uiAuthor(developer: developerMode))
                        .font(TypeScale.caption.weight(.medium)).foregroundStyle(t.quiet)
                    }
                    Text(verbatim: q.text).font(TypeScale.small)
                    if let source {
                      Text(verbatim: (q.status == "dissent" ? "反對「" : "關聯「") + source.text + "」").font(
                        TypeScale.caption
                      )
                      .foregroundStyle(t.quiet)
                    }
                  }
                }
                if let code = batch.draft.review {
                  Divider()
                  PatchText(code: code)
                }
              }.frame(maxWidth: .infinity, alignment: .leading)
            }
          }.padding(.horizontal, 18).padding(.vertical, 8)
        }
      }
      VStack(spacing: 6) {
        Text(
          "請在這之前確認 · "
            + Date(timeIntervalSince1970: Double(batch.expires)).formatted(.dateTime.hour().minute().second())
        )
        .font(TypeScale.caption).foregroundStyle(t.quiet)
        if !d.strict, batch.reserve > 0, batch.conversation != nil, !d.remind(batch) {
          Button {
            choice.remember.toggle()
          } label: {
            Label(
              "本次開啟期間，允許 ↑ 直送同席位及相同共享原句，不帶筆記。",
              systemImage: choice.remember ? "checkmark.square.fill" : "square"
            )
            .font(TypeScale.small).rowHit()
          }.buttonStyle(.plain).accessibilityValue(choice.remember ? "已允許" : "未允許")
        }
        MainAction("確認送給 \(count) 位夥伴", disabled: d.sending) {
          d.startChat(ui, review: batch, remember: choice.remember)
        }
      }.padding(14).frost(t.canvas)
    }
  }
}
struct AuditPane: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let id: String
  @Environment(\.tones) var t
  func show(_ id: String) {
    ui.report = nil
    d.jump(id)
  }
  var body: some View {
    VStack(spacing: 0) {
      SheetTitle(name: "引文與核准") { ui.report = nil }
      Viewport {
        if let r = d.register.reports[id], let row = d.rows.first(where: { $0.eventID == id }) {
          VStack(alignment: .leading, spacing: 15) {
            HStack {
              Face(member: r.member, size: 38)
              Text(r.member.name).font(TypeScale.key)
              Spacer()
              Text(seconds(r.elapsed)).font(TypeScale.caption)
            }
            Text(verbatim: r.member.duty)
            Text(
              verbatim: r.member.engine == .mock
                ? "本機模擬 · 未外送" : (r.mock ? "本輪模擬 · " : "") + r.member.engine.label + " · " + r.target
            ).font(TypeScale.caption)
              .foregroundStyle(t.quiet)
            Text(
              "約 \(r.estimates) tokens · "
                + (r.member.engine.unpriced ? "費用另計" : r.mock ? "模擬" : "閘道預留上限 " + reserveLabel(r.reserve))
            ).font(TypeScale.small.bold())
            if let code = r.reviewHash {
              Text(verbatim: "Git 摘錄 SHA-256  " + code).font(TypeScale.caption.monospaced()).foregroundStyle(t.quiet)
            }
            if let count = r.noteCount { Text("已核准本席私有筆記 \(count) 則").font(TypeScale.caption) }
            let parent = row.str("parent")
            Quotation(title: "本輪提問", target: d.rows.first { $0.eventID == parent }) { show(parent) }
            if let ids = r.forwarded {
              SectionLabel(name: "本人指定轉述")
              ForEach(ids, id: \.self) { key in
                let turn = d.rows.first { $0.eventID == key }
                Quotation(title: "轉述", target: turn) { show(key) }
              }
            }
            SectionLabel(name: "當時帶入的議室記憶 · \(r.quotes.count)")
            ForEach(r.quotes, id: \.self) { key in
              let target = d.rows.first { $0.eventID == key }
              let status = r.statuses?[key] ?? target?.str("kind") ?? ""
              Quotation(title: labels[status] ?? "原句", target: target) { show(key) }
              if status == "dissent", let key = target?.related.first, r.quotes.contains(key),
                let focus = d.rows.first(where: { $0.eventID == key })
              {
                Text(verbatim: "反對「" + focus.text + "」").font(TypeScale.caption.bold()).foregroundStyle(t.ink)
              }
            }
            Text("已逐路核准 · 有效至 " + Date(timeIntervalSince1970: Double(r.expires)).formatted())
            Text(verbatim: "SHA-256\n\(r.digest)\n批次 \(r.batch)\n請求 \(r.request)").font(TypeScale.compact)
              .foregroundStyle(t.quiet).textSelection(.enabled)
            Text("只列核准與路由紀錄，不含模型內部思考。").font(TypeScale.caption)
          }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    }
  }
}

#if os(macOS)
  struct LocalAccess: View {
    @Environment(\.tones) var t
    @Environment(\.scenePhase) var phase
    @ObservedObject var d: Desk
    let show: (String) -> Void
    final class Display: ObservableObject { @Published var until: Date? }
    @StateObject private var display = Display()
    func action(_ label: String, _ run: @escaping () throws -> Void) -> some View {
      Button(action: { d.attempt(run) }, label: { Text(label).minorAction(t) })
    }
    var body: some View {
      let room = d.book.room
      VStack(alignment: .leading, spacing: 8) {
        Text(verbatim: room.label + " · " + Batch.hash(Data(room.roomKey.utf8)).prefix(6)).font(TypeScale.small.bold())
        if let grant = d.mcpGrant {
          Text(
            (grant.propose ? "讀取與提案" : "僅讀取") + " · " + grant.until.formatted(date: .omitted, time: .shortened) + " 截止")
          if display.until == grant.until {
            Text("僅提供給信任的本機程式。請勿傳給模型。").foregroundStyle(t.quiet)
            Text(verbatim: grant.code).textSelection(.enabled).privacySensitive().font(.body.monospaced())
          }
          action(display.until == grant.until ? "隱藏授權碼" : "查看授權碼") {
            display.until = display.until == grant.until ? nil : grant.until
          }
          action("立即撤銷") { d.stopMCP() }
        } else {
          Text("限本議室的共享決定與異議摘要。持碼程式可能傳至雲端。提案只入匣，不會拍板。").foregroundStyle(t.quiet)
          ForEach([false, true], id: \.self) { propose in
            action(propose ? "讀取與提案 · 10 分鐘" : "僅讀取 · 10 分鐘") { try d.authorizeMCP(propose: propose, in: room) }
          }
        }
      }.font(TypeScale.small).padding(14).paper(t.card, 16)
        .onChange(of: phase) { _, _ in display.until = nil }
      ForEach(d.offers) { p in
        let row = d.source(p)
        VStack(alignment: .leading, spacing: 8) {
          Text("外部提案 · 來源未驗證").font(TypeScale.caption.bold()).foregroundStyle(t.quiet)
          if let row {
            Text(verbatim: p.text).font(TypeScale.body)
            Quotation(title: "所指原句", target: row) { show(row.eventID) }
            Button {
              d.attempt { try d.review(p, accept: true) }
            } label: {
              Text("只收為本機筆記").miniPrimary(t)
            }
          } else {
            Text("原句已撤回或版本變更。")
          }
          action("拒絕提案") { try d.review(p, accept: false) }
        }.padding(14).paper(t.card, 16)
      }
    }
  }
#endif

extension MemoryPane {
  // The sealed version includes event ID, body and status. Never hold the original text in navigation state.
  func selectedNode(_ nodes: [Object]) -> Object? {
    guard d.line == nil, ui.atlas?.room == d.book.room.roomKey else { return nil }
    return nodes.first { $0.receiptVersion == ui.atlas?.source }
  }
  func jumpFromMap(_ version: String) {
    let nodes = d.topicNodes
    guard let current = selectedNode(nodes), let row = nodes.first(where: { $0.receiptVersion == version }),
      ([current.eventID] + current.replaced + current.related).contains(row.eventID)
    else { return }
    show(row.eventID)
  }
  func mapBody(_ nodes: [Object]) -> some View {
    let room = d.book.room
    let index = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($1.eventID, "#\($0 + 1)") })
    return VStack(spacing: 0) {
      SheetTitle(name: ui.atlas?.source == nil ? "主題決策地圖" : "來源收據", caption: "返回") {
        ui.atlas = ui.atlas?.source == nil ? nil : (room.roomKey, nil)
      }
      Viewport {
        VStack(alignment: .leading, spacing: 12) {
          Text(verbatim: room.label + (room.topic.map { " · " + $0 } ?? "")).font(TypeScale.small.bold())
          if ui.atlas?.source != nil {
            if let row = selectedNode(nodes) {
              sourceCard(row, nodes)
            } else {
              Text("來源已撤回或版本變更。")
            }
          } else {
            Text(nodes.isEmpty ? "目前沒有可見的共享決定或異議。" : "只看共享內容 · 點一項查看來源").font(TypeScale.caption).foregroundStyle(
              t.quiet)
            ForEach(nodes, id: \.eventID) { row in
              Button {
                ui.atlas = (room.roomKey, row.receiptVersion)
              } label: {
                VStack(alignment: .leading, spacing: 5) {
                  HStack {
                    StatusPoint(status: row.status)
                    let status = row.status == "dissent" ? "未解異議" : labels[row.status] ?? ""
                    Text((index[row.eventID] ?? "") + " · " + status).font(TypeScale.small.bold())
                    Spacer()
                    Image(systemName: "doc.text.magnifyingglass")
                  }
                  Text(verbatim: row.memoryReceipt.str("excerpt")).font(TypeScale.body).lineLimit(3)
                  links(row.replaced.count > 1 ? "同時取代" : "取代", row.replaced, index)
                  links(row.status == "dissent" ? "反對" : "依據", row.related, index)
                }.rowHit().padding(14).paper(t.card, 16)
              }.accessibilityHint("查看來源收據")
            }
          }
        }.padding(16).font(TypeScale.small).buttonStyle(.plain)
      }
    }.background(t.canvas)
  }
  @ViewBuilder func links(_ title: String, _ ids: [String], _ index: [String: String]) -> some View {
    if !ids.isEmpty {
      Label(title + " " + ids.map { index[$0] ?? "其他依據" }.joined(separator: "、"), systemImage: "arrow.turn.up.left")
        .font(TypeScale.caption).foregroundStyle(t.quiet)
    }
  }
  func sourceCard(_ row: Object, _ nodes: [Object]) -> some View {
    let r = row.memoryReceipt
    return VStack(alignment: .leading, spacing: 10) {
      let kind = ["owner": "本人", "model": "模型", "tool": "工具"][r.str("author_kind")] ?? "外部"
      Text(verbatim: kind + " · " + row.author + " · " + row.clock).font(TypeScale.small.bold())
      Text(r.str("source_kind") == "manual_unverified" ? "手動提供，來源未驗證" : "外部提供，來源未驗證").foregroundStyle(t.quiet)
      Text(verbatim: row.text).font(TypeScale.body)
      Button(action: { jumpFromMap(row.receiptVersion) }, label: { Text("跳回原句").miniPrimary(t) })
      ForEach(Array((row.replaced + row.related).enumerated()), id: \.offset) { i, id in
        if let linked = nodes.first(where: { $0.eventID == id }) {
          Quotation(title: i < row.replaced.count ? "取代" : row.status == "dissent" ? "反對" : "依據", target: linked) {
            jumpFromMap(linked.receiptVersion)
          }
        }
      }
      Divider()
      Text(verbatim: "原句識別 · " + r.str("event_id") + "\n版本 · " + r.str("revision")).font(TypeScale.caption.monospaced())
        .foregroundStyle(t.quiet)
    }.padding(14).paper(t.card, 16)
  }
}

// Auto-relay has its own one-shot, local-only session. Never enqueue it on normal chat routes.
extension RelayEngine: Identifiable {
  func beginTrial(_ d: Desk, question: String, ids: [String], limit: Int, enabled: Bool) throws {
    guard d.activeRelay == nil else { throw Trouble(code: "occupied") }
    try start(d, question: question, ids: ids, limit: limit, enabled: enabled)
    d.activeRelay = self
  }
  func endTrial(_ d: Desk) {
    if d.activeRelay === self { d.activeRelay = nil }
    stop()
  }
  func nextTrial(_ id: String, in d: Desk, enabled: Bool) throws {
    guard d.activeRelay === self, let next = request, next.id == id else { return }
    do { try advance(demo(next), for: id, in: d, enabled: enabled) } catch {
      endTrial(d)
      throw error
    }
  }
}

// The button approves the exact local candidate it displays, never the summary of a later session.
struct RelayReview: Equatable {
  let ticket: Desk.PasteTicket
  let replies: [String]
  let body: String
  let previous: String?
  let version: String?
  let decision: Bool
  @MainActor init?(_ d: Desk, _ run: RelayEngine) {
    guard d.activeRelay === run, !run.running, run.valid(in: d), let agreement = run.agreement,
      run.summary != nil, !agreement.isEmpty, (try? checkOutbound(agreement, [])) != nil
    else { return nil }
    let heads = d.here.heads
    let prior = heads.count == 1 && heads[0].mask && heads[0].status == "current" ? heads[0] : nil
    decision = heads.isEmpty || prior != nil
    previous = prior?.text
    version = prior?.receiptVersion
    body = "（本機試用）" + agreement
    ticket = d.ticket
    replies = run.turns.map(\.id)
  }
  @MainActor func adopt(_ d: Desk, _ run: RelayEngine, enabled: Bool) throws {
    guard enabled, !Task.isCancelled, self == Self(d, run) else { throw Trouble(code: "approval_invalid") }
    try d.jot(body, room: ticket.room, decision: decision, target: decision ? d.here.heads.first : nil, keepLocal: true)
    run.endTrial(d)
  }
}

struct RelayPreferences: View {
  @ObservedObject var d: Desk
  @AppStorage("chat.autoRelay") private var enabled = false
  @AppStorage("chat.relayLimit") private var limit = 3
  @Environment(\.tones) var t
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      #if os(iOS) || PARLEY_MAC
        Toggle("允許席位自動互相接力", isOn: $enabled)
          .toggleStyle(.switch).rowHit().disabled(d.sending || d.strict && !enabled)
      #else
        HStack {
          Text("允許席位自動互相接力")
          Spacer()
          Text(enabled ? "開啟" : "關閉").font(TypeScale.small)
        }.rowHit()
      #endif
      Text(d.strict ? "嚴格核對中，不能開啟接力。" : "僅限本機試用。在「討論」點「接力討論」，每輪都要你按開始。")
        .font(TypeScale.caption).foregroundStyle(t.quiet)
      if enabled && !d.strict {
        Divider()
        Text("每輪最多幾棒？第一位回覆算一棒。").font(TypeScale.small)
        HStack {
          ForEach(2...5, id: \.self) { n in
            Button {
              limit = n
            } label: {
              Text("\(n) 棒").font(TypeScale.small.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(n == limit ? t.onAction : t.ink).paper(
                  n == limit ? t.action : t.wash, 12, raised: false)
            }.buttonStyle(.plain).accessibilityAddTraits(n == limit ? .isSelected : [])
          }
        }
      }
    }.padding(15).paper(t.card)
  }
}

@MainActor private final class RelayPrompt: ObservableObject {
  @Published var question = "新功能該一次開放，還是先小規模試用？"
  @Published var skipped = Set<String>()
  @Published var notice = ""
}

struct RelayPanel: View {
  @ObservedObject var d: Desk
  @ObservedObject var run: RelayEngine
  @AppStorage("developerMode") private var developer = false
  @AppStorage("chat.autoRelay") private var enabled = false
  @AppStorage("chat.relayLimit") private var limit = 3
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @Environment(\.tones) var t
  @StateObject private var prompt = RelayPrompt()
  private var allowed: Bool { developer && enabled && !d.strict && (2...5).contains(limit) }
  private var seats: [Member] { d.team.members.filter { $0.engine == .mock } }
  private var people: [String] {
    let ids = seats.map(\.id).filter { !prompt.skipped.contains($0) }
    if let first = d.team.leader, ids.contains(first) { return [first] + ids.filter { $0 != first } }
    return ids
  }
  private func close() {
    run.endTrial(d)
    dismiss()
  }
  private func begin() {
    prompt.notice = ""
    do {
      try run.beginTrial(d, question: prompt.question, ids: people, limit: limit, enabled: allowed && phase == .active)
    } catch { prompt.notice = error.localizedDescription }
  }
  private var setup: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("想討論什麼？").font(TypeScale.key)
      Group {
        #if os(iOS) || PARLEY_MAC
          TextField("寫下這一輪的問題", text: $prompt.question, axis: .vertical)
            .textFieldStyle(.plain).lineLimit(2...5)
        #else
          Text(verbatim: prompt.question).rowHit()
        #endif
      }.padding(14).paper(t.card)
      Text("試用席位用預設台詞示範接棒。只帶這個問題、可分享的重點與上一棒立場，不帶私聊或筆記。")
        .foregroundStyle(t.quiet).font(TypeScale.small).lineSpacing(3)
      SectionLabel(name: "選至少兩位試用夥伴")
      VStack(spacing: 0) {
        ForEach(seats) { person in
          let chosen = !prompt.skipped.contains(person.id)
          Button {
            if chosen { prompt.skipped.insert(person.id) } else { prompt.skipped.remove(person.id) }
          } label: {
            HStack {
              Face(member: person, size: 36)
              Text(verbatim: person.name).font(TypeScale.small).multilineTextAlignment(.leading)
              Spacer()
              if person.id == people.first { Text("第一棒").font(TypeScale.caption).foregroundStyle(t.quiet) }
              Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
            }.rowHit().padding(.vertical, 4)
          }.buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
        }
        if seats.count < 2 { Text("請先回到話題，加入至少兩位試用夥伴。").font(TypeScale.small).rowHit() }
      }.padding(.horizontal, 14).padding(.vertical, 6).paper(t.card)
      if people.count > limit {
        Text("最多 \(limit) 棒，有人輪不到。這輪不會形成全員共識。").font(TypeScale.small).foregroundStyle(t.quiet)
      }
      MainAction(
        "開始本機接力 · 最多 \(limit) 棒",
        disabled: !allowed || people.count < 2
          || prompt.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        action: begin)
    }
  }
  @ViewBuilder private var report: some View {
    if let summary = run.summary {
      VStack(alignment: .leading, spacing: 8) {
        Text("說法一致的部分與分歧").font(TypeScale.key)
        Text(verbatim: summary).font(TypeScale.small).lineSpacing(4)
        Text("所有選中的夥伴都說出同一點，才列為共識。沒有自動寫入。").font(TypeScale.caption).foregroundStyle(t.quiet)
      }.frame(maxWidth: .infinity, alignment: .leading).padding(16).paper(t.card)
      if let review = RelayReview(d, run) {
        if let previous = review.previous {
          Text(verbatim: "將取代這個本機決定：" + previous).font(TypeScale.small).foregroundStyle(t.quiet)
        }
        if !review.decision { Text("保留原決定，只能另存本機筆記。").font(TypeScale.small).foregroundStyle(t.quiet) }
        Text(verbatim: review.body).font(TypeScale.body.weight(.medium))
        MainAction(review.decision ? "確認設為本機決定" : "另存本機筆記") {
          do {
            try review.adopt(d, run, enabled: allowed && phase == .active && limit == run.limit)
            dismiss()
          } catch { prompt.notice = error.localizedDescription }
        }
      }
    }
    if !run.turns.isEmpty {
      SectionLabel(name: "每一棒的原話 · 估計輸入 \(run.totalTokens) tokens")
      ForEach(run.turns.reversed()) { reply in
        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Face(member: reply.member, size: 32)
            Text(verbatim: "#\(reply.hop) " + reply.member.name).font(TypeScale.small.weight(.semibold))
          }
          Text(verbatim: reply.text).lineSpacing(3).font(TypeScale.small)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(14).paper(t.card)
      }
    }
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        VStack(alignment: .leading, spacing: 3) {
          Text("接力討論").font(TypeScale.key).accessibilityAddTraits(.isHeader)
          Text("本機固定範例，未呼叫 AI").font(TypeScale.caption).foregroundStyle(t.quiet)
        }
        Spacer()
        if run.running {
          Button {
            run.endTrial(d)
          } label: {
            Text("立即中止").miniPrimary(t)
          }
          .buttonStyle(.plain).layoutPriority(1).accessibilityHint("立即停止，不會寫入決定")
        } else {
          Button("關閉", action: close).buttonStyle(.plain).iconHit("關閉")
        }
      }.padding(.horizontal, 18).padding(.vertical, 8)
      Divider()
      Viewport {
        VStack(alignment: .leading, spacing: 16) {
          if !prompt.notice.isEmpty { Text(verbatim: prompt.notice).font(TypeScale.small.bold()) }
          if !allowed {
            Text("接力已關閉。")
          } else if run.reason == nil && !run.running {
            setup
          } else {
            if let reason = run.reason { Text(verbatim: reason).font(TypeScale.small).foregroundStyle(t.quiet) }
            if run.valid(in: d) && limit == run.limit {
              if let next = run.request {
                HStack {
                  Face(member: next.member, size: 46, waiting: true)
                  VStack(alignment: .leading, spacing: 4) {
                    Text("第 \(next.hop) 棒／最多 \(run.limit) 棒").font(TypeScale.caption).foregroundStyle(t.quiet)
                    Text(verbatim: next.member.name + " 接棒中").font(TypeScale.key)
                  }
                }
              }
              Text(verbatim: prompt.question).font(TypeScale.body.weight(.medium)).lineSpacing(3)
              report
            }
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
      }
    }.background(t.canvas)
      .task(id: run.request?.id) { [id = run.request?.id] in
        guard let id else { return }
        do {
          try await Task.sleep(for: .milliseconds(1400))
          try Task.checkCancellation()
          try run.nextTrial(id, in: d, enabled: allowed && phase == .active && limit == run.limit)
        } catch is CancellationError {} catch { prompt.notice = error.localizedDescription }
      }
      .onChange(of: d.ticket) { _, _ in close() }
      .onChange(of: phase) { _, value in if value != .active { close() } }
      .onChange(of: allowed) { _, value in if !value { close() } }
      .onChange(of: limit) { _, _ in close() }
      .onDisappear { run.endTrial(d) }
  }
}
