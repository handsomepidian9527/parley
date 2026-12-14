import Foundation

#if os(macOS) && !PARLEY_MAC
  extension GroupFlow {
    @MainActor static func reflect() async throws {
      let (root, ui) = (URL.currentDirectory().appending(path: ".build/reflect-\(UUID())"), HomeState())
      var d = Desk(folder: root)
      var team = d.team
      let a = team.members[0].id
      ui.enter(d, .first, a)
      try d.keepNote(d.compartment!.key, text: "TRACE_PRIVATE")
      let (key, note) = (d.compartment!.key, d.compartment!.notes[0].id)
      let history = { d.history(key, noteID: note) }
      d.privateInput = "QUERY_PRIVATE"
      d.submit()
      let cancelled = d.batch!
      precondition(history().isEmpty && cancelled.lanes[0].pocket.notes.map(\.id) == [note])
      d.relay(nil, replacing: cancelled, omit: true)
      await d.dispatch(cancelled)
      await d.dispatch(d.batch!)
      precondition(history().isEmpty && d.compartment!.posts.count == 2)
      d.privateInput = "CONFIRM_PRIVATE"
      d.submit()
      let accepted = d.batch!
      await d.dispatch(accepted)
      await d.dispatch(accepted)
      precondition(history().map(\.request) == [accepted.lanes[0].id] && history()[0].direct)
      d = Desk(folder: root)
      ui.enter(d, .first, a)
      let view = d.reviewed(key, noteID: note, batch: accepted.id)
      precondition(view?.question == "CONFIRM_PRIVATE" && view?.response == d.compartment!.posts.last?.text)
      precondition(d.history(key, noteID: "unknown").isEmpty && !d.handoff.contains("PRIVATE") && d.rows.isEmpty)
      team.members[0].engine = .anthropic
      try d.replaceTeam(team)
      precondition(history().first?.engine == .mock && d.compartment?.engineChanged == true)
      ui.enter(d, .first, team.members[1].id)
      precondition(history().isEmpty && d.reviewed(key, noteID: note, batch: accepted.id) == nil)
      let other = Room(project: "other", title: "test", id: "ideas", name: "test")
      precondition(d.select(other, team: team))
      ui.enter(d, other, a)
      precondition(history().isEmpty)
      ui.enter(d, .first, a)
      try d.changePocket(key) { $0.forget($0.posts.last!.id) }
      precondition(d.reviewed(key, noteID: note, batch: accepted.id)!.response == nil)
      try d.changePocket(key) { $0.forget(history().first!.ask) }
      precondition(history().isEmpty)
      team.members[0].id = UUID().uuidString
      try d.replaceTeam(team)
      ui.enter(d, .first, team.members[0].id)
      precondition(history().isEmpty && d.compartment?.notes.isEmpty == true)
      d.remove(nil, confirmedWipe: true)
      precondition(Desk(folder: root).register.pockets == nil)
      print("Reflect: confirmed only, omission, isolation, reload, replay, rebinding, deletion, wipe passed.")
    }
  }
#endif
