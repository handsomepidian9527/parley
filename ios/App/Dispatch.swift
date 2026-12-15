import Foundation

extension Desk {
  func roster(_ room: Room) -> Team {
    if let saved = register.teams[room.roomKey] { return saved }
    var members = [Member]()
    for row in (library[room.roomKey] ?? []).filter(\.helper).prefix(10) {
      let pair = row.text.components(separatedBy: "：")
      let name = pair[0]
      let role = Member(
        id: row.eventID, name: name, duty: pair.dropFirst().joined(separator: "："), mark: members.count % 6)
      if role.valid && !members.contains(where: { $0.name.lowercased() == name.lowercased() }) { members.append(role) }
    }
    if members.isEmpty && room == .first {
      members = Array(Member.catalog.prefix(3))
      for i in members.indices {
        members[i].id = "00000000-0000-4000-8000-00000000000\(i)"
        members[i].automaticTopic = members[i].name
        members[i].name = members[i].defaultName(members[i].name, in: members)
      }
    }
    return Team(members: members, revision: UUID(uuidString: "00000000-0000-4000-8000-000000000000")!)
  }
  var team: Team { roster(book.room) }
  func replaceTeam(_ value: Team, pictures: [String: Data] = [:]) throws {
    guard value.valid, !sending else { throw Trouble(code: "members") }
    var next = register
    let scope = book.room.roomKey
    for old in team.members {
      var p = try next.pocket(scope, old.id)
      if let replacement = value.members.first(where: { $0.id == old.id }) {
        if old.engine != replacement.engine && !p.notes.isEmpty {
          p.engineChanged = true
          next.store(p)
        }
      } else if !p.notes.isEmpty || !p.posts.isEmpty || p.dot?.isEmpty == false || lineDrafts[p.key]?.isEmpty == false {
        p.archiveName = old.name
        next.store(p)
      }
    }
    for seat in value.members {
      guard try next.pocket(scope, seat.id).archiveName == nil else { throw Trouble(code: "hidden") }
    }
    var fresh = value
    fresh.revision = UUID()
    next.teams[book.room.roomKey] = fresh
    if !pictures.isEmpty { next.portraits = (next.portraits ?? [:]).merging(pictures) { a, _ in a } }
    try commit(book, roster: next)
    if member == nil { line = nil }
    mentions = []
    background = !input.isEmpty
    wake = false
  }
  var archives: [Pocket] {
    (register.pockets ?? [:]).values.filter { p in
      p.archiveName != nil && p.room == book.room.roomKey && !team.members.contains { $0.id == p.member }
    }.sorted { $0.member < $1.member }
  }
  func clearArchive(_ key: String) throws {
    guard !sending, archives.contains(where: { $0.key == key }) else { throw Trouble(code: "hidden") }
    var next = register
    next.pockets?[key] = nil
    try commit(book, roster: next)
    lineDrafts[key] = nil
  }
  var typedRecipients: Bool {
    !background && kind == "note" && !work && !local && old.isEmpty
      && input.drop(while: \.isWhitespace).first == "@"
  }
  var waking: Bool {
    wake || typedRecipients
      || (!background && team.leader != nil && kind == "note" && !work && !local && !privateLink(input))
  }
  func typed(_ raw: String) {
    input = raw
    guard !local, kind == "note", !work, old.isEmpty, !background, raw.last?.isWhitespace == true,
      let result = try? team.addressed(raw), !result.ids.isEmpty, result.text.isEmpty
    else { return }
    let token = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !team.members.contains(where: { ("@" + $0.name).hasPrefix(token + " ") }) else { return }
    applyMentions(result)
  }
  func applyMentions(_ parsed: (ids: [String], text: String)) {
    guard !parsed.ids.isEmpty else { return }
    for id in parsed.ids where !mentions.contains(id) { mentions.append(id) }
    input = parsed.text
    wake = true
  }
  var completing: Bool {
    guard kind == "note", !local, old.isEmpty, !work, !background, !privateLink(input),
      let pos = input.lastIndex(of: "@"), pos == input.startIndex || input[input.index(before: pos)].isWhitespace
    else { return false }
    return !input[pos...].contains(where: \.isWhitespace)
  }
  var candidates: [Member] {
    guard let part = input.split(separator: "@", omittingEmptySubsequences: false).last, input.contains("@"),
      !part.contains(where: \.isWhitespace)
    else { return team.members }
    return team.members.filter { part.isEmpty || $0.name.localizedCaseInsensitiveContains(part) }
  }
  func address(_ member: Member?) {
    guard !sending, old.isEmpty, !local, kind == "note", !work else {
      message = "請先完成本機草稿，或切回「僅記錄背景」並關閉只留本機。"
      return
    }
    if let cut = input.lastIndex(of: "@"), cut == input.startIndex || input[input.index(before: cut)].isWhitespace,
      !input[cut...].contains(where: \.isWhitespace)
    {
      let token = input[input.index(after: cut)...]
      if token.isEmpty || member?.name.localizedCaseInsensitiveContains(String(token)) == true || token == "所有人" {
        input.removeSubrange(cut...)
      }
    }
    if let member {
      if mentions.contains(member.id) { mentions.removeAll { $0 == member.id } } else { mentions.append(member.id) }
    } else {
      mentions = mentions.count == team.members.count ? [] : team.members.map(\.id)
    }
    wake = !mentions.isEmpty
    background = !wake
  }
  // An earlier reply stays local. Only its exact, explicitly chosen text enters this one proof.
  func statement(_ id: String) throws -> Turn {
    guard line == nil, let r = register.reports[id], r.protected != true,
      let row = rows.first(where: { $0.eventID == id && $0.roomKey == book.room.roomKey }),
      r.member.valid, r.member.name == row.str("author"), !row.str("parent").isEmpty
    else { throw Trouble(code: "hidden") }
    let item = Turn(
      id: id, author: row.str("author"), body: row.text, mock: r.mock, batch: r.batch, memberID: r.member.id)
    guard item.matches(row) else { throw Trouble(code: "hidden") }
    return item
  }
  var previous: [String] {
    // A missing question or a newer unanswered turn must not revive a different batch.
    guard line == nil,
      let last = rows.last(where: { register.reports[$0.eventID] != nil || register.mentions[$0.eventID] != nil })
    else { return [] }
    let ask = last.status == "ask" ? last.eventID : last.str("parent")
    guard register.latest?[book.room.roomKey].map({ $0 == ask }) != false, register.mentions[ask] != nil,
      rows.contains(where: { $0.eventID == ask && $0.status == "ask" })
    else { return [] }
    let keys = rows.filter { $0.str("parent") == ask && register.reports[$0.eventID] != nil }.map(\.eventID)
    let batches = Set(keys.compactMap { register.reports[$0]?.batch })
    return batches.count == 1 && keys.allSatisfy { register.reports[$0]?.protected != true } ? keys : []
  }
  func others(_ id: String) -> [Member] {
    guard let item = try? statement(id) else { return [] }
    return team.members.filter { $0.id != item.memberID }
  }
  func proposed(_ id: String) -> [Member] {
    guard let r = register.reports[id], r.leader, team.leader == r.member.id, r.revision == team.revision,
      let turn = try? statement(id), turn.body.utf8.count <= 4096
    else { return [] }
    // Explicit, bounded @name tokens only. Never interpret prose or partial identifiers as instructions.
    let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "、，。！？：；,:;!?"))
    let options = others(id).sorted { $0.name.count > $1.name.count }
    let text = turn.body
    var found = Set<String>()
    var left = text[...]
    func boundary(_ char: Character) -> Bool { char.unicodeScalars.allSatisfy { separators.contains($0) } }
    var count = 0
    while let at = left.firstIndex(of: "@") {
      count += 1
      guard count <= 10, at == text.startIndex || boundary(text[text.index(before: at)]) else { return [] }
      left = text[text.index(after: at)...]
      guard
        let exact = options.first(where: { member in
          left.hasPrefix(member.name) && left.dropFirst(member.name.count).first.map(boundary) != false
        })
      else { return [] }
      found.insert(exact.id)
      left = left.dropFirst(exact.name.count)
    }
    return team.members.filter { found.contains($0.id) }
  }
  func relay(_ choice: RelayChoice?, replacing existing: Batch? = nil, omit: Bool? = nil) {
    guard !sending, !loading, batch === existing else { return }
    existing?.cancel()
    do {
      let next = try Batch(
        currentDraft(choice: choice, omit: omit ?? existing?.draft.omitNotes), in: book, roster: register)
      batch = next
    } catch {
      batch = nil
      message = error.localizedDescription
    }
  }
  func currentDraft(choice: RelayChoice? = nil, omit: Bool? = nil) throws -> GroupDraft {
    if let line {
      guard choice == nil, let m = member, m.id == line, compartment != nil,
        !privateInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else { throw Trouble(code: "empty") }
      return try route([line], question: privateInput, refs: [], relay: nil, omit: omit)
    }
    guard !local, !work, kind == "note", old.isEmpty, !privateLink(input) else { throw Trouble(code: "hidden") }
    var selection = mentions
    var question = input
    var cross: Relay?
    if let choice, choice != .previous {
      guard input.isEmpty, replyIDs.isEmpty, mentions.isEmpty, !wake, !background else {
        throw Trouble(code: "occupied")
      }
      let source: String
      switch choice {
      case .recommendation(let id):
        source = id
        selection = proposed(id).map(\.id)
        question = "請依主持建議分別檢視，指出具體疑慮與可行下一步。"
      case .respond(let id, let recipients):
        source = id
        selection = recipients
        question = recipients.count == 1 && recipients.first == team.leader ? "請整理分歧，提出收斂方案。" : "請反駁這段觀點並說明理由。"
      default: throw Trouble(code: "members")
      }
      guard !selection.isEmpty, Set(selection).isSubset(of: Set(others(source).map(\.id))) else {
        throw Trouble(code: "members")
      }
      cross = Relay(choice: choice, turns: [try statement(source)])
    } else {
      guard waking else { throw Trouble(code: "hidden") }
      if choice == .previous {
        let ids = previous
        guard !ids.isEmpty else { throw Trouble(code: "hidden") }
        cross = Relay(choice: .previous, turns: try ids.map(statement))
      }
    }
    return try route(selection, question: question, refs: replyIDs, relay: cross, omit: omit)
  }
  private func route(_ selection: [String], question: String, refs: [String], relay: Relay?, omit: Bool?) throws
    -> GroupDraft
  {
    let seats = try team.recipients(selection)
    #if os(iOS) || PARLEY_MAC
      let enabled = UserDefaults.standard.bool(forKey: "developerMode")
      guard Engine.allows(seats, review: codeReview != nil, developer: enabled) else { throw Trouble(code: "advanced") }
    #endif
    let moved = try seats.contains { try register.pocket(book.room.roomKey, $0.id).engineChanged == true }
    let engines = seats.map(\.engine)
    var bindings = [Engine: String]()
    var account: Access?
    for engine in Set(engines) {
      if let api = engine.personal { bindings[engine] = try personalWire.target(api) }
      if engine.bridge {
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
          throw Trouble(code: "bridge_only")
        }
        bindings[engine] = try BridgeClient.target(engine)
      }
    }
    #if os(macOS)
      if engines.contains(.agy) && !profiles.fixture { throw Trouble(code: "agy_disabled") }
    #endif
    #if os(iOS) || PARLEY_MAC
      if engines.contains(where: \.gateway) { account = Access.load() }
    #endif
    #if os(macOS)
      for engine in Set(engines) where engine.cli { bindings[engine] = try profiles.binding(engine) }
    #endif
    return GroupDraft(
      team: team, to: selection,
      text: question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        ? (codeReview == nil ? "請報到，簡述你在這一輪的工作。" : "請獨立檢查這段變更，指出風險與具體建議。") : question,
      refs: refs,
      ticket: ticket, access: account, bindings: bindings, relay: relay, direct: line,
      omitNotes: engines.contains(where: \.bridge) || (omit ?? moved),
      review: codeReview)
  }
  func submit(omit: Bool? = nil) {
    guard !sending, !loading else { return }
    if line != nil {
      relay(nil, omit: omit)
      return
    }
    if kind == "note", old.isEmpty, !work, !local, !background || wake, input.contains("@") {
      do { applyMentions(try team.addressed(input)) } catch {
        message = error.localizedDescription
        return
      }
    }
    if codeReview != nil
      && (!waking || mentions.isEmpty
        || !team.members.filter({ mentions.contains($0.id) }).allSatisfy({ $0.engine.cli || $0.engine == .mock }))
    {
      message = "請在共用議室點名本機工具或模擬席位。若只想記事，先移除 Git 摘錄。"
      return
    }
    if !waking {
      save()
      return
    }
    relay(nil, omit: omit)
  }
  func remind(_ b: Batch) -> Bool {
    reminder > 0 && (b.reserve >= reminder || b.lanes.contains { $0.member.engine.unpriced })
  }
  func permitted(_ b: Batch) -> Bool {
    guard !strict, !remind(b), let key = b.conversation else { return false }
    return b.reserve == 0 || permissions.contains(key)
  }
  func halt() {
    activeRelay?.endTrial(self)
    flight = nil
    activeRequests.removeAll()
    fragments = [:]
    job?.cancel()
  }
  // Both entry points converge before consume. A plain submit never turns an earlier one-off into a grant.
  func startChat(_ ui: HomeState?, review: Batch? = nil, remember: Bool = false) {
    guard job == nil, !sending, !loading, batch === review else { return }
    let held = ticket
    job = Task {
      defer { job = nil }
      guard held == ticket, batch === review, !Task.isCancelled else { return }
      if review == nil {
        let plain = !strict && codeReview == nil && (line != nil || replyIDs.isEmpty)
        submit(omit: plain ? true : nil)
      }
      guard let b = batch, review != nil || permitted(b) else { return }
      await dispatch(b, stream: true, remember: remember && review === b && !strict)
      ui?.tabulate(b, in: self)
    }
  }
  func currentFlight(_ id: String, _ prepared: GroupDraft) -> Bool {
    guard flight == id, book.room.roomKey == prepared.ticket.room, team == prepared.team,
      line == prepared.direct, wipeID == prepared.ticket.wipe, !Task.isCancelled
    else { return false }
    return true
  }
  func publish(_ value: String, lane: Lane, id: String, draft: GroupDraft) {
    guard currentFlight(id, draft), activeRequests[lane.member.id] == lane.id,
      draft.direct != nil || (lane.pocket.notes.isEmpty && draft.review == nil)
    else { return }
    fragments[lane.member.id] = value
  }
  nonisolated static func simulate(_ request: GroupDraft, _ m: Member, _ index: Int) -> String {
    if request.direct != nil { return "我會先" + m.duty + " 這段只在本席的專線回覆。" }
    let others = request.team.members.filter { $0.id != m.id }
    if m.id == request.team.leader, !others.isEmpty {
      let names = others.prefix(2).map { "@" + $0.name }.joined(separator: "、")
      if request.relay != nil { return "先試行，也訂下暫停標準。請 \(names) 共同驗證。" }
      return "建議請 \(names) 分別檢視，再由我整理分歧。"
    }
    if let relay = request.relay, !relay.turns.isEmpty {
      if case .recommendation = relay.choice {
        return index == 0 ? "我主張先小規模試行，保留撤回的機會。" : "我想先驗證第一次使用能否順利完成。"
      }
      return "只縮小規模還不夠。若連續三人卡住，就應暫停。"
    }
    return (index == 0 ? "我會" : "我負責") + m.duty
  }
  func dispatch(_ consent: Batch, stream: Bool = false, remember: Bool = false) async {
    guard batch === consent, !sending else { return }
    batch = nil
    do {
      #if os(macOS)
        if let patch = consent.draft.review {
          #if PARLEY_MAC
            guard UserDefaults.standard.bool(forKey: "developerMode") else { throw Trouble(code: "advanced") }
          #endif
          let runner = profiles
          let held = ticket
          loading = true
          let current = await Task.detached { try? runner.review(patch.root, in: patch.room) }.value
          loading = false
          guard held == ticket, !Task.isCancelled else {
            consent.cancel()
            return
          }
          guard current == patch, codeReview == patch else {
            codeReview = nil
            consent.cancel()
            message = "工作區或變更內容已變動。未派送，請重新預覽。"
            return
          }
        }
      #endif
      guard !Task.isCancelled else {
        consent.cancel()
        return
      }
      let routes = try consent.consume(
        current: currentDraft(choice: consent.draft.relay?.choice, omit: consent.draft.omitNotes), in: book,
        roster: register)
      var n = book
      let ask: String
      var registry = register
      if let direct = consent.draft.direct {
        var pocket = try registry.pocket(book.room.roomKey, direct)
        ask = UUID().uuidString
        pocket.posts.append(PrivatePost(id: ask, text: consent.draft.text))
        registry.store(pocket)
      } else {
        ask = try n.add(consent.draft.text, kind: "ask", refs: replyIDs, local: true)
        registry.mentions[ask] = routes.map(\.member.name)
        if registry.latest == nil { registry.latest = [:] }
        registry.latest?[book.room.roomKey] = ask
      }
      // Index exactly what all lanes just approved. The question and index commit atomically.
      let confirmed = Date()
      for lane in routes where !lane.pocket.notes.isEmpty {
        var p = try registry.pocket(consent.draft.ticket.room, lane.member.id)
        let engine = lane.member.engine
        let trace = NoteTrace(
          id: consent.id, request: lane.id, ask: ask, date: confirmed, engine: engine,
          direct: consent.draft.direct != nil,
          mock: engine == .mock || engine.bridge || (engine.gateway && consent.draft.access?.live == false),
          noteIDs: lane.pocket.notes.map(\.id))
        if p.traces == nil { p.traces = [] }
        p.traces?.append(trace)
        registry.store(p)
      }
      registry.teams[book.room.roomKey] = team
      try commit(n, roster: registry)
      if line != nil {
        privateInput = ""
      } else {
        reset()
        jump(ask)
      }
      sending = true
      flight = consent.id
      activeRequests = Dictionary(uniqueKeysWithValues: routes.map { ($0.member.id, $0.id) })
      progress = routes.map(\.member.name)
      defer {
        sending = false
        flight = nil
        activeRequests.removeAll()
        fragments = [:]
        progress = []
      }
      var failed = [String]()
      let prepared = consent.draft
      let run = consent.id
      let afterCommit = ticket
      let directAPI = personalWire
      #if os(macOS)
        let runner = profiles
      #endif
      await withTaskGroup(of: (Int, String?, Bool, Int).self) { jobs in
        for (index, lane) in routes.enumerated() {
          let update: Delta = { [weak self] text in self?.publish(text, lane: lane, id: run, draft: prepared) }
          jobs.addTask {
            let start = Date()
            do {
              let outcome: (String, Bool)
              guard Int(start.timeIntervalSince1970) < (lane.proof["expires"] as? Int ?? 0) else {
                throw Trouble(code: "expired")
              }
              try Task.checkCancellation()
              if lane.member.engine == .mock {
                let text = Self.simulate(prepared, lane.member, index)
                if stream {
                  try await Task.sleep(for: .milliseconds(220 + index * 75))
                  var prefix = ""
                  for ch in text {
                    try await Task.sleep(for: .milliseconds(42))
                    prefix.append(ch)
                    await update(prefix)
                  }
                } else {
                  try await Task.sleep(for: .milliseconds(420 + index * 375))
                }
                outcome = (text, true)
              } else if let api = lane.member.engine.personal {
                outcome = try await directAPI.send(api, lane.target, lane.payload, update)
              } else if lane.member.engine.bridge {
                guard try BridgeClient.target(lane.member.engine) == lane.target else {
                  throw Trouble(code: "approval_invalid")
                }
                outcome = try await BridgeClient.send(lane, stream: stream ? update : nil)
                guard outcome.1 else { throw Trouble(code: "reconcile") }
              } else if lane.member.engine.gateway, let account = prepared.access {
                outcome = try await account.send(
                  lane.proof, to: lane.member.engine.rawValue, key: lane.id, stream: stream ? update : nil)
              } else {
                #if os(macOS)
                  let answer = stream ? try await runner.stream(lane, update) : try runner.call(lane)
                  outcome = (answer, runner.fixture)
                #else
                  throw Trouble(code: "profile")
                #endif
              }
              return (index, outcome.0, outcome.1, Int(Date().timeIntervalSince(start) * 1000))
            } catch { return (index, nil, false, 0) }
          }
        }
        for await (index, text, simulated, ms) in jobs {
          let lane = routes[index]
          progress.removeAll { $0 == lane.member.name }
          activeRequests[lane.member.id] = nil
          fragments[lane.member.id] = nil
          guard currentFlight(run, prepared) else {
            jobs.cancelAll()
            continue
          }
          #if os(iOS) || PARLEY_MAC
            if lane.member.engine.gateway && prepared.access != Access.load() {
              failed.append(lane.member.name)
              continue
            }
          #endif
          let engine = lane.member.engine
          if (engine.bridge && (try? BridgeClient.target(engine)) != lane.target)
            || engine.personal.map({ (try? personalWire.target($0)) != lane.target }) == true
          {
            failed.append(lane.member.name)
            continue
          }
          guard let text else {
            failed.append(lane.member.name)
            continue
          }
          do {
            var next = book
            // Only the built-in fixed script can ignore its own prior public examples.
            let direct = prepared.direct != nil
            let guarded =
              direct || prepared.review != nil
              || lane.pocket.notes.contains { note in
                guard lane.member.engine == .mock, !note.kept, let id = note.source,
                  let origin = register.reports[id], origin.member.engine == .mock, origin.protected == false
                else { return true }
                return false
              }
            let body = guarded ? "私有脈絡回覆 · 不轉送" : text
            let id =
              direct
              ? UUID().uuidString
              : try next.add(
                body, kind: "answer", author: lane.member.name, source: "model", parent: ask, local: true)
            var updated = register
            let receipt = Receipt(
              member: lane.member, digest: lane.digest, request: lane.id,
              batch: consent.id, leader: prepared.team.leader == lane.member.id,
              target: Batch.auditTarget(lane.target, lane.member.engine),
              statuses: lane.quotes.reduce(into: [:]) { $0[$1.eventID] = $1.status },
              estimates: lane.tokens,
              reserve: lane.reserve, elapsed: ms,
              mock: simulated, expires: consent.expires, quotes: lane.quotes.map(\.eventID),
              forwarded: prepared.relay?.ids, revision: prepared.team.revision, protected: guarded,
              noteCount: lane.pocket.notes.count, reviewHash: prepared.review?.hash)
            var pocket = try updated.pocket(prepared.ticket.room, lane.member.id)
            if guarded { pocket.posts.append(PrivatePost(id: id, text: text, receipt: receipt, fromRoom: !direct)) }
            if !lane.pocket.notes.isEmpty { pocket.engineChanged = nil }
            pocket.summarize(text, source: id, localOnly: prepared.review != nil || engine.bridge)
            updated.store(pocket)
            if !direct { updated.reports[id] = receipt }
            try commit(next, roster: updated)
            if !direct { jump(id) }
          } catch { failed.append(lane.member.name) }
        }
      }
      if routes.allSatisfy({ $0.member.engine.bridge }) && (!failed.isEmpty || !currentFlight(run, prepared)) {
        if failed.count == routes.count, currentFlight(run, prepared), afterCommit == ticket {
          if line != nil {
            privateInput = prepared.text
          } else {
            input = prepared.text
            mentions = routes.map(\.member.id)
            wake = true
          }
        }
        message = "橋接模擬未完成。問題已留在本機，請確認 Mac 保持開啟及配對有效；不會改走 API。"
      } else if !currentFlight(run, prepared) {
        message =
          routes.allSatisfy({ $0.member.engine == .mock }) ? "已停止。未完成的模擬不會保存。" : "已停止接收。未完成的回覆不保存；外部請求可能已計費，請勿直接重送。"
      } else if !failed.isEmpty {
        message = failed.joined(separator: "、") + " 未收到或未保存。外送結果可能不明，請先核對帳務，不要直接重送。"
      } else if remember, let key = consent.conversation, !strict, !remind(consent) {
        permissions.insert(key)
      }
    } catch { message = error.localizedDescription }
  }
}
#if os(macOS)
  struct Profiles {
    var binary = [Engine: String](), home = [Engine: String]()
    var helper = Bundle.main.bundleURL.appending(path: "Contents/Helpers/parley-group")
    var folder = URL.temporaryDirectory.appending(path: "ParleyReview")
    #if PARLEY_MAC
      let fixture = false
    #else
      var fixture = true
    #endif
    var pins = [Engine: String]()
    var verified = false
    private var broken = false
    static let tools: [Engine] = [.claudeA, .claudeB, .agy]
    mutating func restore(_ url: URL) {
      guard FileManager.default.fileExists(atPath: url.path) else { return }
      broken = true
      guard let data = try? Data(contentsOf: url), data.count <= 65536,
        let saved = try? JSONDecoder().decode([Engine: String].self, from: data), !saved.isEmpty,
        saved.keys.allSatisfy(\.cli)
      else { return }
      for (engine, stamp) in saved {
        guard let item = try? JSONSerialization.jsonObject(with: Data(stamp.utf8)) as? Object,
          item.str("profile") == engine.rawValue
        else { return }
        let path = item.str("binary")
        if engine != .agy, let prior = binary[.claudeA], prior != path { return }
        edit(engine, folder: false, path: path)
        home[engine] = item.str("home")
      }
      pins = saved
      broken = false
      verified = false
    }
    mutating func edit(_ engine: Engine, folder: Bool, path: String) {
      verified = false
      let value = path.isEmpty ? nil : path
      if folder {
        home[engine] = value
      } else if engine == .agy {
        binary[engine] = value
      } else {
        binary[.claudeA] = value
        binary[.claudeB] = value
      }
    }
    static func stamp(_ value: String, directory: Bool) throws -> String {
      let fm = FileManager.default
      guard value.hasPrefix("/"), value != "/", value.utf8.count <= 4096, !value.contains(where: \.isNewline),
        URL(fileURLWithPath: value).resolvingSymlinksInPath().path == value,
        let info = try? fm.attributesOfItem(atPath: value),
        info[.type] as? FileAttributeType == (directory ? .typeDirectory : .typeRegular),
        let dev = info[.systemNumber] as? NSNumber, let ino = info[.systemFileNumber] as? NSNumber
      else { throw Trouble(code: "profile") }
      return "\(dev):\(ino)"
    }
    static func separate(_ path: String, from root: String) -> Bool {
      let a = path.precomposedStringWithCanonicalMapping.lowercased()
      let b = root.precomposedStringWithCanonicalMapping.lowercased()
      return a != b && !a.hasPrefix(b + "/") && !b.hasPrefix(a + "/")
    }
    func sample(_ key: Engine) throws -> String {
      guard let path = binary[key], let root = home[key], key.cli else { throw Trouble(code: "profile") }
      let fm = FileManager.default
      let homeID = try Self.stamp(root, directory: true)
      for (other, dir) in home where other != key {
        guard Self.separate(dir, from: root), try Self.stamp(dir, directory: true) != homeID else {
          throw Trouble(code: "overlap")
        }
      }
      guard binary.values.allSatisfy({ Self.separate($0, from: root) }), Self.separate(folder.path, from: root),
        fm.isExecutableFile(atPath: path), fm.isExecutableFile(atPath: helper.path)
      else { throw Trouble(code: "profile") }
      return String(
        decoding: try sortedData([
          "profile": key.rawValue, "binary": path, "home": root,
          "binaryId": try Self.stamp(path, directory: false), "homeId": homeID,
        ]), as: UTF8.self)
    }
    func health(_ key: Engine) -> String {
      if broken { return "綁定資訊不一致 · 已凍結" }
      if home[key] == nil && pins[key] == nil { return "未設定" }
      do {
        let probe = try sample(key)
        guard let anchor = pins[key] else { return "尚未核對" }
        guard anchor == probe else { return "路徑或身分改變 · 已凍結" }
        return verified ? "已就緒 · unverified" : "請重新核對 · unverified"
      } catch let issue as Trouble where issue.code == "overlap" { return "路徑重複或相含 · 拒絕" } catch {
        return "目錄缺失、改指或不可用 · 已凍結"
      }
    }
    mutating func confirm() throws {
      guard !broken, !home.isEmpty, home.keys.allSatisfy(\.cli), Set(pins.keys).isSubset(of: Set(home.keys)) else {
        throw Trouble(code: "profile")
      }
      var current = [Engine: String]()
      for key in home.keys {
        let value = try sample(key)
        guard pins[key].map({ $0 == value }) != false else { throw Trouble(code: "profile") }
        current[key] = value
      }
      pins = current
      verified = true
    }
    func binding(_ key: Engine) throws -> String {
      guard key != .agy || fixture else { throw Trouble(code: "agy_disabled") }
      guard !broken, verified, let anchor = pins[key], try sample(key) == anchor else { throw Trouble(code: "profile") }
      return anchor
    }
    func review(_ path: String, in room: String) throws -> CodeReview {
      let stamp = try Self.stamp(path, directory: true)
      guard home.values.allSatisfy({ Self.separate($0, from: path) }),
        binary.values.allSatisfy({ Self.separate($0, from: path) }), Self.separate(folder.path, from: path)
      else { throw Trouble(code: "overlap") }
      let bytes = try run(["root": path, "rootId": stamp], at: helper.deletingLastPathComponent(), preview: true)
      let review = CodeReview(room: room, root: path, rootID: stamp, bytes: bytes)
      guard review.summary?.files.isEmpty == false, !privateLink(review.text),
        try Self.stamp(path, directory: true) == stamp
      else { throw Trouble(code: "hidden") }
      return review
    }
    private func payload(_ lane: Lane) throws -> (Object, URL) {
      guard try binding(lane.member.engine) == lane.target,
        var data = try JSONSerialization.jsonObject(with: Data(lane.target.utf8)) as? Object
      else { throw Trouble(code: "profile") }
      data["proof"] = lane.proof
      data["binding"] = lane.binding
      let current = folder.appending(path: lane.id)
      guard !Task.isCancelled else { throw Trouble(code: "expired") }
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try FileManager.default.createDirectory(at: current, withIntermediateDirectories: false)
      return (data, current)
    }
    func call(_ lane: Lane) throws -> String {
      let (data, current) = try payload(lane)
      let result = try run(data, at: current)
      guard try binding(lane.member.engine) == lane.target, let body = String(data: result, encoding: .utf8),
        !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else { throw Trouble(code: "reconcile") }
      return body
    }
    func stream(_ lane: Lane, _ emit: Delta) async throws -> String {
      let (data, current) = try payload(lane)
      let (process, writer, reader, exit) = try launch(data, at: current, args: ["--stream"])
      // One dedicated reader per pipe, never wait for another process on Swift's cooperative executor.
      let pipe = AsyncThrowingStream<UInt8, Error>(bufferingPolicy: .bufferingOldest(262144)) { output in
        DispatchQueue.global(qos: .utility).async {
          var buf = [UInt8](repeating: 0, count: 8192)
          var remaining = 3_000_000
          pump: while true {
            let n = Darwin.read(reader.fileDescriptor, &buf, 8192)
            if n < 0 && errno == EINTR { continue }
            if n == 0 { break }
            if n < 0 || n > remaining {
              try? writer.close()
              remaining = -1
              break
            }
            remaining -= n
            for byte in buf.prefix(n) {
              guard case .enqueued = output.yield(byte) else {
                remaining = -1
                break pump
              }
            }
          }
          try? writer.close()
          try? reader.close()
          if remaining >= 0 && exit.wait(timeout: .now() + 3) == .success && process.terminationStatus == 0 {
            output.finish()
          } else {
            output.finish(throwing: Trouble(code: "reconcile"))
          }
        }
      }
      defer { try? writer.close() }
      let end = try await withTaskCancellationHandler {
        try await Frames.read(pipe, sse: false, emit)
      } onCancel: {
        try? writer.close()
      }
      try Task.checkCancellation()
      guard try binding(lane.member.engine) == lane.target else { throw Trouble(code: "reconcile") }
      return end.str("answer")
    }
    private func launch(_ data: Object, at current: URL, args: [String]) throws -> (
      Process, FileHandle, FileHandle, DispatchSemaphore
    ) {
      let process = Process()
      let exit = DispatchSemaphore(value: 0)
      process.terminationHandler = { _ in exit.signal() }
      process.arguments = args
      let input = Pipe()
      let output = Pipe()
      process.executableURL = helper
      process.currentDirectoryURL = current
      process.environment = [:]
      process.standardInput = input
      process.standardOutput = output
      process.standardError = FileHandle.nullDevice
      let bytes = try sortedData(data) + (args == ["--stream"] ? Data([10]) : Data())
      try Task.checkCancellation()
      try process.run()
      do { try input.fileHandleForWriting.write(contentsOf: bytes) } catch {
        try? input.fileHandleForWriting.close()
        throw error
      }
      return (process, input.fileHandleForWriting, output.fileHandleForReading, exit)
    }
    private func run(_ data: Object, at current: URL, preview: Bool = false) throws -> Data {
      let (process, writer, reader, exit) = try launch(data, at: current, args: preview ? ["--preview-local"] : [])
      try writer.close()
      let result = reader.readDataToEndOfFile()
      guard exit.wait(timeout: .now() + 3) == .success, process.terminationStatus == 0, !result.isEmpty,
        result.count <= (preview ? 4096 : 65536)
      else {
        throw Trouble(code: preview ? "hidden" : "reconcile")
      }
      return result
    }
  }
#endif
