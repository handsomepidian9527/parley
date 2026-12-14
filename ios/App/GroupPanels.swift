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
      Button(action: close) { Text(caption).font(TypeScale.small.bold()).foregroundStyle(t.action).iconHit(caption) }
        .buttonStyle(.plain)
    }.padding(.horizontal, 17).padding(.vertical, 7)
  }
}
struct MemoryPane: View {
  @Environment(\.tones) var t
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  var side = false
  func show(_ id: String) {
    ui.memory = false
    d.jump(id)
  }
  var body: some View {
    VStack(spacing: 0) {
      SheetTitle(name: "✨ 共享記憶") { if side { ui.panel = false } else { ui.memory = false } }
      Viewport {
        VStack(alignment: .leading, spacing: 15) {
          Text("這個群聊的原句。只有核對卡上列出的內容會帶給成員。").font(TypeScale.caption).foregroundStyle(t.quiet)
          ForEach(["current", "conflict", "dissent", "history", "pin"], id: \.self) { status in
            let items = d.rows.filter { $0.status == status }
            if !items.isEmpty {
              Label(
                (["dissent": "未解異議", "conflict": "尚待裁決"][status] ?? labels[status] ?? "") + " · \(items.count)",
                systemImage: status == "current" ? "checkmark.seal" : "bubble.left"
              )
              .foregroundStyle(status == "dissent" || status == "conflict" ? t.concern : t.verdict).font(
                TypeScale.small.bold())
              ForEach(items, id: \.eventID) { row in
                VStack(alignment: .leading, spacing: 6) {
                  Button {
                    show(row.eventID)
                  } label: {
                    VStack(alignment: .leading, spacing: 5) {
                      Text(verbatim: row.text).font(TypeScale.body.weight(.medium)).fixedSize(
                        horizontal: false, vertical: true)
                      Text(row.author + " · " + row.clock + (row.mask ? " · 本機" : "") + " ↗").font(TypeScale.caption)
                        .foregroundStyle(t.quiet)
                    }.rowHit()
                  }.buttonStyle(.plain)
                  ForEach(row.replaced + row.related, id: \.self) { key in
                    Quotation(
                      title: row.status == "dissent" ? "反對" : row.replaced.contains(key) ? "取代" : "引用",
                      target: d.rows.first { $0.eventID == key }
                    ) { show(key) }
                  }
                  if ["current", "conflict"].contains(row.status) {
                    Button(row.status == "conflict" ? "裁決同範圍 \(row.decisions(in: d.rows).count) 項" : "更新決定") {
                      ui.memory = false
                      ui.reply(d, row, "decision", resolveAll: true)
                    }
                    .buttonStyle(.plain).font(TypeScale.caption.bold()).foregroundStyle(t.action).disabled(d.sending)
                  }
                }.padding(13).rowHit().paper(t.card, 15)
              }
            }
          }
          if d.here.heads.isEmpty && d.here.dissent.isEmpty {
            Text("還沒拍板。從訊息選單擷取決定，也可以直接記錄。").foregroundStyle(t.quiet).font(TypeScale.small)
          }
          Divider()
          Button {
            ui.memory = false
            if ui.canBegin(d) {
              d.kind = "decision"
              d.wake = false
              d.mentions = []
            }
            ui.edit = UUID()
          } label: {
            Label("記錄共享記憶", systemImage: "square.and.pencil").rowHit()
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
            if d.rows.isEmpty { Text("先在群聊記錄一句話。") }
          }
        }.padding(16)
      }
    }
  }
}
func reserveLabel(_ amount: Int) -> String { String(format: "US$%.2f", Double(amount) / 1_000_000) }
struct BatchPane: View {
  @ObservedObject var d: Desk
  let batch: Batch
  @Environment(\.tones) var t
  var body: some View {
    let count = batch.lanes.count
    let cli = batch.lanes.contains { $0.member.engine.cli }
    VStack(spacing: 0) {
      SheetTitle(name: "合併送出前核對", caption: "取消") {
        batch.cancel()
        d.batch = nil
      }
      GeometryReader { screen in
        Viewport {
          VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
              Text("\(count) 位成員 · 約 \(batch.tokens) tokens").font(TypeScale.key)
              Text("閘道總預留上限 " + reserveLabel(batch.reserve)).font(TypeScale.body.bold()).foregroundStyle(t.action)
              Text(
                cli
                  ? "CLI 設定檔不保證登入身分，可能另行計費，無法預估實際上限。" : batch.reserve == 0 ? "本機模擬，不外送、不收費。" : "預留額不等於帳單。各路分別核准，不互傳回答。"
              )
              .font(TypeScale.caption).foregroundStyle(t.quiet)
            }.padding(15).rowHit().paper(t.wash)
            Text(verbatim: batch.draft.text).font(TypeScale.body.bold())
            let layout =
              screen.size.width >= 620
              ? AnyLayout(HStackLayout(alignment: .top, spacing: 20))
              : AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            layout {
              VStack(alignment: .leading, spacing: 14) {
                ForEach(batch.lanes) { lane in
                  HStack(alignment: .top, spacing: 10) {
                    Face(member: lane.member)
                    VStack(alignment: .leading, spacing: 4) {
                      Text(verbatim: lane.member.name + " · " + lane.member.engine.label).font(TypeScale.small.bold())
                      Text(verbatim: lane.member.duty).font(TypeScale.small)
                      Text(
                        verbatim: lane.target + " · \(lane.tokens) tokens · "
                          + (lane.member.engine.cli ? "另計" : reserveLabel(lane.reserve))
                      )
                      .font(TypeScale.caption).foregroundStyle(t.quiet)
                      #if os(iOS) || PARLEY_MAC
                        DisclosureGroup("核對完整內容與摘要") {
                          Text(verbatim: String(decoding: (try? sortedData(lane.proof)) ?? Data(), as: UTF8.self))
                            .textSelection(.enabled)
                        }.font(TypeScale.caption)
                      #endif
                    }.frame(maxWidth: .infinity, alignment: .leading)
                  }
                }
              }.frame(maxWidth: .infinity, alignment: .leading)
              Divider()
              VStack(alignment: .leading, spacing: 12) {
                let evidence = batch.lanes.first?.quotes ?? []
                let quotes = evidence.filter { $0.status == "current" } + evidence.filter { $0.status != "current" }
                Text("各路相同引文 · \(quotes.count)").font(TypeScale.small.bold()).foregroundStyle(t.action)
                ForEach(quotes, id: \.eventID) { q in
                  let key = (q["links"] as? [String])?.first
                  let source = quotes.first { $0.eventID == key }
                  VStack(alignment: .leading, spacing: 4) {
                    Text((labels[q.status] ?? q.status) + " · " + q.author).font(TypeScale.caption.bold())
                      .foregroundStyle(
                        q.status == "dissent" ? t.concern : t.verdict)
                    Text(verbatim: q.text).font(TypeScale.small)
                    if let source {
                      Text(verbatim: (q.status == "dissent" ? "反對「" : "關聯「") + source.text + "」").font(
                        TypeScale.caption
                      )
                      .foregroundStyle(t.quiet)
                    }
                  }
                }
              }.frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("只帶本頁列出的原句、作者、狀態、關聯、識別碼與各自的角色指令。群聊問答不自動轉送。").font(TypeScale.caption).foregroundStyle(t.quiet)
          }.padding(.horizontal, 18).padding(.vertical, 8)
        }
      }
      VStack(spacing: 6) {
        Text(
          "核准期限 · " + Date(timeIntervalSince1970: Double(batch.expires)).formatted(.dateTime.hour().minute().second())
        )
        .font(TypeScale.caption).foregroundStyle(t.quiet)
        MainAction("確認喚醒 \(count) 位成員", disabled: d.sending) { Task { await d.dispatch(batch) } }
      }.padding(14).background(t.card)
    }
  }
}
struct AuditPane: View {
  @ObservedObject var d: Desk
  @ObservedObject var ui: HomeState
  let id: String
  @Environment(\.tones) var t
  var body: some View {
    VStack(spacing: 0) {
      SheetTitle(name: "查看過程") { ui.report = nil }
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
              "約 \(r.estimates) tokens · " + (r.member.engine.cli ? "CLI 費用另計" : "閘道預留上限 " + reserveLabel(r.reserve))
            ).font(TypeScale.small.bold())
            let parent = row.str("parent")
            Quotation(title: "本輪提問", target: d.rows.first { $0.eventID == parent }) {
              ui.report = nil
              d.jump(parent)
            }
            SectionLabel(name: "當時帶入的共享記憶 · \(r.quotes.count)")
            ForEach(r.quotes, id: \.self) { key in
              let target = d.rows.first { $0.eventID == key }
              let status = r.statuses?[key] ?? target?.str("kind") ?? ""
              Quotation(title: labels[status] ?? "原句", target: target) {
                ui.report = nil
                d.jump(key)
              }
              if status == "dissent", let key = target?.related.first, r.quotes.contains(key),
                let focus = d.rows.first(where: { $0.eventID == key })
              {
                Text(verbatim: "反對「" + focus.text + "」").font(TypeScale.caption.bold()).foregroundStyle(t.concern)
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
