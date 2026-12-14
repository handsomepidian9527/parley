import Foundation

extension GroupFlow {
  @MainActor static func dotHandoff() async throws {
    for room in [false, true] {
      let (root, initial, ui) = fixture("manual")
      var d = initial
      let (a, team, tag) = (d.team.members[0].id, d.team, "MANUAL_ONLY")
      func open(_ whereTo: Room = .first) { if room { ui.visit(d, whereTo) } else { ui.enter(d, whereTo, a) } }
      open()
      let key = { room ? d.geminiKey : d.compartment!.key }
      let (k, json) = (key(), #"{"v":1,"kind":"handoff","note":"MANUAL_ONLY"}"#)
      let stage = { (s: String) in try d.previewDot(k, raw: s) }
      let stale = { (p: DotDraft) in (try? d.confirmDot(p, raw: p.raw)) == nil }
      var bad = [" ", "https://x.test", "@所有人", "一\n二", String(repeating: "文", count: 121), json + "!"]
      bad += [json.replacingOccurrences(of: "1,", with: "true,"), String(repeating: " ", count: 2048) + tag]
      bad += ["v", "seat", "destination", "title", "origin"].map { json.dropLast() + ",\"\($0)\":1}" }
      for s in bad + (room ? [json, tag + " ", "https://g.co/gemini/share/test"] : []) {
        _ = try stage(tag)
        precondition((try? stage(s)) == nil && d.dotDraft == nil)
      }
      let cancelled = try stage(tag)
      d.cancelDot()
      precondition(stale(cancelled) && d.dotNotes(k).isEmpty)
      precondition((try? d.confirmDot(stage(tag), raw: tag + " ")) == nil)
      precondition((try? d.confirmDot(stage(tag), raw: tag, now: .distantFuture)) == nil)
      let revision = try stage(tag)
      try d.replaceTeam(d.team)
      precondition(stale(revision))
      let moved = try stage(tag)
      ui.enter(d, .first, team.members[1].id)
      precondition(stale(moved) && (try? stage(tag)) == nil)
      open()
      if !room { try d.changePocket(k) { $0.notes = [PrivateNote(text: "N1"), PrivateNote(text: "N2")] } }
      let (raw, card) = try (room ? tag : json, stage(room ? tag : json))
      precondition(card.key == k && card.text == tag && d.dotNotes(k).isEmpty && d.batch == nil && d.rows.isEmpty)
      try d.confirmDot(card, raw: raw)
      precondition((try? d.confirmDot(card, raw: raw)) == nil && (try? d.confirmDot(stage(tag), raw: tag)) == nil)
      d = Desk(folder: root)
      open()
      precondition(d.dotNotes(k).map(\.text) == [tag] && !d.handoff.contains(tag) && d.sharedBrain.isEmpty)
      precondition((try? d.testExport().contains(tag)) == false && (try? d.team.addressed("@Gemini 測試")) == nil)
      let lanes = try d.testCard(room ? "@所有人 確認" : "確認").lanes
      precondition(lanes.map(\.member) == (room ? team.members : [team.members[0]]))
      precondition(lanes.allSatisfy { (try? sortedData($0.wire).contains(Data(tag.utf8))) == false })
      precondition(lanes.flatMap(\.pocket.notes).map(\.text) == (room ? [] : ["N2", "N1"]))
      d.reset()
      let pending = try stage(tag + "2")
      let other = Room(project: "other", title: Room.first.title, id: Room.first.id, name: Room.first.name)
      precondition(d.select(other, team: team))
      open(other)
      precondition(d.dotNotes(k).isEmpty && d.dotNotes(key()).isEmpty && stale(pending))
      open()
      precondition((try? d.deleteDot(k, id: d.dotNotes(k)[0].id, confirmed: false)) == nil)
      try d.deleteDot(k, id: d.dotNotes(k)[0].id, confirmed: true)
      precondition(d.dotNotes(k).isEmpty && (room || d.compartment?.notes.count == 2))
      precondition(!room || Desk(folder: root).dotNotes(k).isEmpty)
      try d.confirmDot(stage(tag), raw: tag)
      d.remove(nil, confirmedWipe: true)
      precondition(Desk(folder: root).register.gemini == nil && d.register.pockets == nil)
    }
    print("Manual Dot: + Gemini validation, scoped consent, replay, local isolation, no extra routes, deletion passed.")
  }
}
