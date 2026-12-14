import Foundation

@main struct Integration {
  @MainActor static func main() async throws {
    let x = try MacTools(URL(fileURLWithPath: CommandLine.arguments[1]))
    let d = x.d
    let fm = x.fm
    let saved = d.profiles.home[.claudeB]!
    let a = d.profiles.home[.claudeA]!
    precondition((try? d.profiles.binding(.claudeA)) == nil)
    for dir in [a, a + "/Inside", x.root.path] {
      if dir.hasSuffix("/Inside") { try fm.createDirectory(atPath: dir, withIntermediateDirectories: true) }
      d.profiles.edit(.claudeB, folder: true, path: dir)
      precondition((try? d.confirmProfiles()) == nil && d.profiles.health(.claudeA).contains("拒絕"))
    }
    d.profiles.edit(.claudeB, folder: true, path: saved)
    try d.confirmProfiles()
    let reopened = Desk(folder: d.localFolder)
    reopened.profiles.helper = x.helper
    precondition(
      !reopened.profiles.verified && reopened.profiles.home[.claudeB] == saved
        && (try? reopened.profiles.binding(.claudeB)) == nil)
    try reopened.confirmProfiles()
    let code = try x.patch()
    precondition(
      code.summary?.files.map(\.alias) == ["F1.swift"] && code.summary?.files[0].added == 1
        && code.summary?.files[0].removed == 1)
    precondition(
      !code.text.contains("DO_NOT_SEND") && !code.text.contains("scoring.swift") && !code.text.contains(x.root.path))
    let cancelled = try x.ready(code)
    d.batch = nil
    await d.dispatch(cancelled)
    let changed = try x.ready(code)
    try x.write("scoring.swift", x.after + "// changed\n")
    await d.dispatch(changed)
    precondition(d.codeReview == nil && d.message != nil)
    try x.write("scoring.swift", x.after)
    let moved = try x.ready(code)
    try fm.moveItem(atPath: saved, toPath: saved + "-old")
    precondition((try? reopened.profiles.binding(.claudeB)) == nil && d.profiles.health(.claudeB).contains("凍結"))
    try fm.createDirectory(atPath: saved, withIntermediateDirectories: true)
    precondition((try? reopened.confirmProfiles()) == nil)
    await d.dispatch(moved)
    try fm.moveItem(atPath: saved, toPath: saved + "-replacement")
    try fm.createSymbolicLink(atPath: saved, withDestinationPath: a)
    precondition((try? d.profiles.binding(.claudeB)) == nil)
    try fm.moveItem(atPath: saved, toPath: saved + "-alias")
    try fm.moveItem(atPath: saved + "-old", toPath: saved)
    let removed = try x.ready(code)
    d.codeReview = nil
    await d.dispatch(removed)
    let offRoom = try x.ready(code)
    x.ui.visit(d, .first)
    await d.dispatch(offRoom)
    precondition(d.codeReview == nil)
    x.ui.visit(d, x.room)
    precondition(d.register.reports.isEmpty && !fm.fileExists(atPath: d.profiles.folder.path))
    let two = try x.ready(code)
    let wires = try two.lanes.map { String(decoding: try sortedData($0.payload), as: UTF8.self) }
    precondition(
      wires.count == 2 && wires[0] != wires[1]
        && wires.allSatisfy {
          !$0.contains(x.root.path) && !$0.contains("DO_NOT_SEND") && $0.contains(code.summary!.baseline)
        })
    await d.dispatch(two)
    precondition(
      d.message == nil && d.register.reports.count == 2
        && d.register.reports.values.allSatisfy { $0.reviewHash == code.hash && $0.protected == true && $0.mock })
    precondition(d.previous.isEmpty && d.codeReview == nil)
    await d.dispatch(two)
    precondition(d.register.reports.count == 2)
    d.profiles.folder = x.root.appending(path: "all-jobs")
    let three = try x.ready(code, all: true)
    await d.dispatch(three)
    precondition(
      d.message == nil && d.register.reports.count == 5 && d.rows.allSatisfy { !$0.text.contains("turns * 25") })
    let local = try String(contentsOf: d.localFolder.appending(path: "parley.json"), encoding: .utf8)
    precondition(!local.contains(x.root.path) && !local.contains("scoring.swift") && !local.contains("DO_NOT_SEND"))
    try x.run(["config", "filter.test.clean", "not-a-real-filter"])
    precondition((try? x.patch()) == nil)
    try d.clearProfiles()
    precondition(!fm.fileExists(atPath: d.localPins.path))
    print(
      "R2 PASS: Mac helper, Desk + Rust, mock Claude A/B then A/B/AGY; isolated stdin, changed pin, deleted/redirected directory, stale HEAD diff, canceled and replayed approvals blocked, filters rejected."
    )
  }
}
