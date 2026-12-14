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
      for i in members.indices { members[i].id = "start-\(i)" }
    }
    return Team(members: members, revision: UUID(uuidString: "00000000-0000-4000-8000-000000000000")!)
  }
  var team: Team { roster(book.room) }
  func replaceTeam(_ value: Team, pictures: [String: Data] = [:]) throws {
    guard value.valid, !sending else { throw Trouble(code: "members") }
    var next = register
    var fresh = value
    fresh.revision = UUID()
    next.teams[book.room.roomKey] = fresh
    if !pictures.isEmpty { next.portraits = (next.portraits ?? [:]).merging(pictures) { a, _ in a } }
    try commit(book, roster: next)
    mentions = []
    background = !input.isEmpty
    wake = false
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
    guard let r = register.reports[id],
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
    guard let last = rows.last(where: { register.reports[$0.eventID] != nil || register.mentions[$0.eventID] != nil })
    else { return [] }
    let ask = last.status == "ask" ? last.eventID : last.str("parent")
    guard register.latest?[book.room.roomKey].map({ $0 == ask }) != false, register.mentions[ask] != nil,
      rows.contains(where: { $0.eventID == ask && $0.status == "ask" })
    else { return [] }
    let keys = rows.filter { $0.str("parent") == ask && register.reports[$0.eventID] != nil }.map(\.eventID)
    let batches = Set(keys.compactMap { register.reports[$0]?.batch })
    return batches.count == 1 ? keys : []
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
  func relay(_ choice: RelayChoice?, replacing existing: Batch? = nil) {
    guard !sending, !loading, batch === existing else { return }
    existing?.cancel()
    do {
      let next = try Batch(currentDraft(choice: choice), in: book)
      batch = next
    } catch {
      batch = nil
      message = error.localizedDescription
    }
  }
  func currentDraft(choice: RelayChoice? = nil) throws -> GroupDraft {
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
    let engines = try team.recipients(selection).map(\.engine)
    var bindings = [Engine: String]()
    var account: Access?
    #if os(iOS) || PARLEY_MAC
      if engines.contains(where: \.gateway) { account = Access.load() }
    #endif
    #if os(macOS)
      for engine in Set(engines) where engine.cli { bindings[engine] = try profiles.binding(engine) }
    #endif
    return GroupDraft(
      team: team, to: selection,
      text: question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "請報到，簡述你在這一輪的工作。" : question,
      refs: replyIDs,
      ticket: ticket, access: account, bindings: bindings, relay: cross)
  }
  func submit() {
    guard !sending, !loading else { return }
    if kind == "note", old.isEmpty, !work, !local, !background || wake, input.contains("@") {
      do { applyMentions(try team.addressed(input)) } catch {
        message = error.localizedDescription
        return
      }
    }
    if !waking {
      save()
      return
    }
    attempt { batch = try Batch(currentDraft(), in: book) }
  }
  nonisolated static func simulate(_ request: GroupDraft, _ m: Member, _ index: Int) -> String {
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
  func dispatch(_ consent: Batch) async {
    guard batch === consent, !sending else { return }
    batch = nil
    do {
      let routes = try consent.consume(current: currentDraft(choice: consent.draft.relay?.choice), in: book)
      var n = book
      let ask = try n.add(consent.draft.text, kind: "ask", refs: replyIDs, local: true)
      var registry = register
      registry.mentions[ask] = routes.map(\.member.name)
      if registry.latest == nil { registry.latest = [:] }
      registry.latest?[book.room.roomKey] = ask
      registry.teams[book.room.roomKey] = team
      try commit(n, roster: registry)
      reset()
      jump(ask)
      sending = true
      progress = routes.map(\.member.name)
      defer {
        sending = false
        progress = []
      }
      var failed = [String]()
      let prepared = consent.draft
      #if os(macOS)
        let runner = profiles
      #endif
      await withTaskGroup(of: (Int, String?, Bool, Int).self) { jobs in
        for (index, lane) in routes.enumerated() {
          jobs.addTask {
            let start = Date()
            do {
              let outcome: (String, Bool)
              guard Int(start.timeIntervalSince1970) < (lane.proof["expires"] as? Int ?? 0) else {
                throw Trouble(code: "expired")
              }
              if lane.member.engine == .mock {
                try await Task.sleep(for: .milliseconds(420 + index * 375))
                outcome = (Self.simulate(prepared, lane.member, index), true)
              } else if lane.member.engine.gateway, let account = prepared.access {
                outcome = try await account.send(lane.proof, to: lane.member.engine.rawValue, key: lane.id)
              } else {
                #if os(macOS)
                  outcome = (try runner.call(lane), runner.fixture)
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
          guard let text, book.room.roomKey == prepared.ticket.room else {
            failed.append(lane.member.name)
            continue
          }
          do {
            var next = book
            let id = try next.add(
              text, kind: "answer", author: lane.member.name, source: "model", parent: ask, local: true)
            var updated = register
            updated.reports[id] = Receipt(
              member: lane.member, digest: lane.digest, request: lane.id,
              batch: consent.id, leader: prepared.team.leader == lane.member.id,
              target: Batch.auditTarget(lane.target, lane.member.engine),
              statuses: lane.quotes.reduce(into: [:]) { $0[$1.eventID] = $1.status },
              estimates: lane.tokens,
              reserve: lane.reserve, elapsed: ms,
              mock: simulated, expires: consent.expires, quotes: lane.quotes.map(\.eventID),
              forwarded: prepared.relay?.ids, revision: prepared.team.revision)
            try commit(next, roster: updated)
            jump(id)
          } catch { failed.append(lane.member.name) }
        }
      }
      if !failed.isEmpty { message = failed.joined(separator: "、") + " 未收到或未保存。外送結果可能不明，請先核對帳務，不要直接重送。" }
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
      let fixture = true
    #endif
    func binding(_ key: Engine) throws -> String {
      guard let path = binary[key], let root = home[key], key.cli else { throw Trouble(code: "profile") }
      let fm = FileManager.default
      func stamp(_ value: String, directory: Bool) throws -> String {
        let url = URL(fileURLWithPath: value).resolvingSymlinksInPath()
        guard value.hasPrefix("/"), url.path == value, value != "/", let info = try? fm.attributesOfItem(atPath: value),
          info[.type] as? FileAttributeType == (directory ? .typeDirectory : .typeRegular),
          let dev = info[.systemNumber] as? NSNumber, let ino = info[.systemFileNumber] as? NSNumber
        else { throw Trouble(code: "profile") }
        return "\(dev):\(ino)"
      }
      let homeID = try stamp(root, directory: true)
      for (other, value) in home where other != key {
        guard try stamp(value, directory: true) != homeID, !root.hasPrefix(value + "/"), !value.hasPrefix(root + "/")
        else { throw Trouble(code: "profile") }
      }
      guard fm.isExecutableFile(atPath: path), fm.isExecutableFile(atPath: helper.path), !path.hasPrefix(root + "/")
      else { throw Trouble(code: "profile") }
      return String(
        decoding: try sortedData([
          "profile": key.rawValue, "binary": path, "home": root, "binaryId": try stamp(path, directory: false),
          "homeId": homeID,
        ]), as: UTF8.self)
    }
    func call(_ lane: Lane) throws -> String {
      guard try binding(lane.member.engine) == lane.target,
        var data = try JSONSerialization.jsonObject(with: Data(lane.target.utf8)) as? Object
      else { throw Trouble(code: "profile") }
      data["proof"] = lane.proof
      data["binding"] = lane.binding
      let current = folder.appending(path: lane.id)
      guard !Task.isCancelled else { throw Trouble(code: "expired") }
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try FileManager.default.createDirectory(at: current, withIntermediateDirectories: false)
      let process = Process()
      let input = Pipe()
      let output = Pipe()
      process.executableURL = helper
      process.currentDirectoryURL = current
      process.environment = [:]
      process.standardInput = input
      process.standardOutput = output
      process.standardError = FileHandle.nullDevice
      try process.run()
      try input.fileHandleForWriting.write(contentsOf: sortedData(data))
      try input.fileHandleForWriting.close()
      let result = output.fileHandleForReading.readDataToEndOfFile()
      process.waitUntilExit()
      guard process.terminationStatus == 0, !result.isEmpty, result.count <= 65536,
        try binding(lane.member.engine) == lane.target,
        let body = String(data: result, encoding: .utf8)
      else { throw Trouble(code: "reconcile") }
      return body
    }
  }
#endif
