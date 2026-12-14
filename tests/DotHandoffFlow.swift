import Foundation

extension GroupFlow {
  @MainActor static func dotHandoff() async throws {
    let (root, ui) = (URL.currentDirectory().appending(path: ".build/dot-\(UUID())"), HomeState())
    var d = Desk(folder: root)
    let (a, team, tag) = (d.team.members[0].id, d.team, "DOT_LOCAL")
    ui.enter(d, .first, a)
    let (k, json) = (d.compartment!.key, #"{"v":1,"kind":"handoff","note":"DOT_LOCAL"}"#)
    let stage = { (s: String) in try d.previewDot(k, raw: s) }
    let stale = { (p: DotDraft) in (try? d.confirmDot(p, raw: tag)) == nil }
    var bad = [" ", "https://x.test", "@所有人", "一\n二", String(repeating: "文", count: 121), json + "!"]
    bad += [json.replacingOccurrences(of: "1,", with: "true,"), String(repeating: " ", count: 2048) + tag]
    for s in bad + ["v", "seat", "destination", "title", "origin"].map({ json.dropLast() + ",\"\($0)\":1}" }) {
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
    ui.enter(d, .first, a)
    try d.changePocket(k) { p in p.notes = [PrivateNote(text: "N1"), PrivateNote(text: "N2")] }
    let card = try stage(json)
    precondition(card.text == tag && d.dotNotes(k).isEmpty && d.batch == nil && d.rows.isEmpty)
    try d.confirmDot(card, raw: json)
    precondition((try? d.confirmDot(card, raw: json)) == nil && (try? d.confirmDot(stage(tag), raw: tag)) == nil)
    d = Desk(folder: root)
    ui.enter(d, .first, a)
    precondition(d.dotNotes(k).map(\.text) == [tag] && !d.handoff.contains(tag) && d.sharedBrain.isEmpty)
    let lane = try d.testCard("確認").lanes[0]
    let wire = try sortedData(lane.wire)
    precondition(lane.pocket.notes.map(\.text) == ["N2", "N1"] && !String(decoding: wire, as: UTF8.self).contains(tag))
    let other = Room(project: "other", title: Room.first.title, id: Room.first.id, name: Room.first.name)
    precondition(d.select(other, team: team))
    ui.enter(d, other, a)
    precondition(d.dotNotes(k).isEmpty && d.dotNotes(d.compartment!.key).isEmpty)
    ui.enter(d, .first, a)
    precondition((try? d.deleteDot(k, id: d.dotNotes(k)[0].id, confirmed: false)) == nil)
    try d.deleteDot(k, id: d.dotNotes(k)[0].id, confirmed: true)
    precondition(d.dotNotes(k).isEmpty && d.compartment?.notes.count == 2)
    print("Manual Dot: 13 rejected inputs, stable target, replay, storage, isolation and deletion passed.")
  }
}
