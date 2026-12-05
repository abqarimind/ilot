import CoreGraphics
import Foundation
import Testing
@testable import IlotCore

private func t(_ s: TimeInterval) -> Date { Date(timeIntervalSince1970: s) }
private let claude = "com.anthropic.claudefordesktop"
private let safari = "com.apple.Safari"

private func board(_ events: HookEvent...) -> SessionBoard {
  var b = SessionBoard()
  for e in events { b.apply(e) }
  return b
}

@Test func `nothing running is idle`() {
  #expect(islandState(board: SessionBoard(), frontmostBundleID: safari, now: t(0), policy: .init()) == .idle)
}

@Test func `working sessions with nothing waiting are calm`() {
  let b = board(HookEvent(kind: .userPromptSubmit, sessionID: "a", cwd: "/p/a", at: t(10)))
  guard case .calm(let working) = islandState(board: b, frontmostBundleID: safari, now: t(500), policy: .init()) else {
    Issue.record("attendu : calm"); return
  }
  #expect(working.map(\.id) == ["a"])
}

@Test func `a waiting session is your turn while you are in a work app`() {
  let b = board(HookEvent(kind: .stop, sessionID: "a", cwd: "/p/a", at: t(10)),
                HookEvent(kind: .stop, sessionID: "b", cwd: "/p/b", at: t(20)))
  let state = islandState(board: b, frontmostBundleID: claude, now: t(900), policy: .init())
  #expect(state.focusSession?.id == "a")
  if case .yourTurn(_, let others) = state { #expect(others == 1) } else { Issue.record("attendu : yourTurn") }
}

@Test func `being elsewhere becomes drift only after the grace period`() {
  let b = board(HookEvent(kind: .stop, sessionID: "a", cwd: "/p/a", at: t(100)))
  let early = islandState(board: b, frontmostBundleID: safari, now: t(130), policy: .init())
  if case .yourTurn = early {} else { Issue.record("attendu : yourTurn avant 45 s") }
  let late = islandState(board: b, frontmostBundleID: safari, now: t(280), policy: .init())
  #expect(late == .drift(b.sessions["a"]!, seconds: 180, others: 0))
}

@Test func `a snoozed session is skipped until the snooze ends`() {
  let b = board(HookEvent(kind: .stop, sessionID: "a", cwd: "/p/a", at: t(100)))
  var policy = IslandPolicy()
  policy.snoozes["a"] = .init(waitSince: t(100), until: t(700))
  #expect(islandState(board: b, frontmostBundleID: safari, now: t(300), policy: policy) == .idle)
  #expect(islandState(board: b, frontmostBundleID: claude, now: t(701), policy: policy).focusSession?.id == "a")
}

@Test func `the island never widens inside the menu bar band`() {
  let notch = CGSize(width: 185, height: 32)
  let b = board(HookEvent(kind: .stop, sessionID: "a", cwd: "/p/a", at: t(0)))
  let s = b.sessions["a"]!
  #expect(IslandMetrics.metrics(for: .idle, expanded: false, notch: notch) == IslandMetrics(width: 179, height: 30, radius: 8, shoulder: 0, stemWidth: 179))
  // Au calme, barre des menus visible et sans survol : rien (spec V2, D2).
  #expect(IslandMetrics.metrics(for: .calm(working: [s]), expanded: false, notch: notch) == IslandMetrics(width: 179, height: 30, radius: 8, shoulder: 0, stemWidth: 179))
  let turn = IslandMetrics.metrics(for: .yourTurn(s, others: 0), expanded: false, notch: notch)
  #expect(turn == IslandMetrics(width: 400, height: 84, radius: 22, shoulder: 6, stemWidth: 185 + IslandMetrics.notchBleed))
  #expect(IslandMetrics.metrics(for: .drift(s, seconds: 179, others: 0), expanded: false, notch: notch) == turn)
  #expect(IslandMetrics.metrics(for: .drift(s, seconds: 180, others: 0), expanded: false, notch: notch).height == 94)
  #expect(IslandMetrics.metrics(for: .drift(s, seconds: 9_000, others: 0), expanded: false, notch: notch).height == 104)
  #expect(IslandMetrics.metrics(for: .yourTurn(s, others: 0), expanded: true, notch: notch) == IslandMetrics(width: 400, height: 254, radius: 29, shoulder: 6, stemWidth: 185 + IslandMetrics.notchBleed))
  #expect(IslandMetrics.metrics(for: .drift(s, seconds: 9_000, others: 0), expanded: true, notch: notch).height == 274)
  #expect(IslandMetrics.metrics(for: .idle, expanded: true, notch: notch) == IslandMetrics.metrics(for: .idle, expanded: false, notch: notch))
  for state in [IslandState.idle, .calm(working: [s]), .yourTurn(s, others: 0), .drift(s, seconds: 600, others: 0)] {
    for expanded in [false, true] {
      #expect(IslandMetrics.metrics(for: state, expanded: expanded, notch: notch).stemWidth <= notch.width + IslandMetrics.notchBleed)
    }
  }
}

@Test func `the title band is the same open or closed`() {
  let b = board(HookEvent(kind: .stop, sessionID: "a", cwd: "/p/a", at: t(0)))
  let s = b.sessions["a"]!
  #expect(IslandMetrics.titleBand(for: .yourTurn(s, others: 0)) == 46)
  #expect(IslandMetrics.titleBand(for: .drift(s, seconds: 420, others: 0)) == 66)
  #expect(IslandMetrics.titleBand(for: .calm(working: [s])) == 0)
  let notch = CGSize(width: 185, height: 32)
  for state in [IslandState.yourTurn(s, others: 0), .drift(s, seconds: 200, others: 0), .drift(s, seconds: 500, others: 0)] {
    let closed = IslandMetrics.metrics(for: state, expanded: false, notch: notch)
    let open = IslandMetrics.metrics(for: state, expanded: true, notch: notch)
    #expect(closed.height == notch.height + closed.shoulder + IslandMetrics.titleBand(for: state))
    #expect(open.height == closed.height + IslandMetrics.briefHeight)
  }
}

@Test func `a new wait on a snoozed session is shown at once`() {
  var b = board(HookEvent(kind: .stop, sessionID: "a", cwd: "/p/a", at: t(100)))
  var policy = IslandPolicy()
  policy.snoozes["a"] = .init(waitSince: t(100), until: t(700))
  b.apply(HookEvent(kind: .userPromptSubmit, sessionID: "a", cwd: "/p/a", at: t(200)))
  #expect(islandState(board: b, frontmostBundleID: claude, now: t(250), policy: policy) != .idle)
  b.apply(HookEvent(kind: .permissionRequest, sessionID: "a", cwd: "/p/a", at: t(300)))
  #expect(islandState(board: b, frontmostBundleID: claude, now: t(400), policy: policy).focusSession?.id == "a")
}

@Test func `drift seconds come from the longest wait`() {
  let b = board(HookEvent(kind: .stop, sessionID: "f", cwd: "/p/f", at: t(0)),
                HookEvent(kind: .permissionRequest, sessionID: "p", cwd: "/p/p", at: t(500)))
  let state = islandState(board: b, frontmostBundleID: safari, now: t(600), policy: .init())
  #expect(state == .drift(b.sessions["p"]!, seconds: 600, others: 1))
}

@Test func `an unknown frontmost app is your turn`() {
  let b = board(HookEvent(kind: .stop, sessionID: "a", cwd: "/p/a", at: t(0)))
  if case .yourTurn = islandState(board: b, frontmostBundleID: nil, now: t(5_000), policy: .init()) {} else {
    Issue.record("attendu : yourTurn")
  }
}

@Test func `drift escalates in three levels`() {
  #expect([0, 44, 179].map(IslandMetrics.driftLevel(seconds:)) == [0, 0, 0])
  #expect([180, 300, 419].map(IslandMetrics.driftLevel(seconds:)) == [1, 1, 1])
  #expect([420, 600, 90_000].map(IslandMetrics.driftLevel(seconds:)) == [2, 2, 2])
  let notch = CGSize(width: 185, height: 32)
  let b = board(HookEvent(kind: .stop, sessionID: "a", cwd: "/p/a", at: t(0)))
  let s = b.sessions["a"]!
  let early = IslandMetrics.metrics(for: .drift(s, seconds: 181, others: 0), expanded: false, notch: notch)
  let late = IslandMetrics.metrics(for: .drift(s, seconds: 419, others: 0), expanded: false, notch: notch)
  #expect(early == late)
}

@Test func `the policy starts with the default grace`() {
  #expect(IslandPolicy().driftGrace == IslandPolicy.defaultDriftGrace)
}

@Test func `a chosen waiting session comes first, the drift still measures the longest wait`() {
  var b = board(HookEvent(kind: .stop, sessionID: "a", cwd: "/p/a", at: t(0)))
  b.apply(HookEvent(kind: .stop, sessionID: "b", cwd: "/p/b", at: t(30)))
  let policy = IslandPolicy()
  let first = islandState(board: b, frontmostBundleID: nil, now: t(60), policy: policy)
  let chosen = islandState(board: b, frontmostBundleID: nil, now: t(60), policy: policy, focus: first.focusSession?.id == "a" ? "b" : "a")
  #expect(chosen.focusSession?.id != first.focusSession?.id)
  if case .yourTurn(_, let others) = chosen { #expect(others == 1) } else { Issue.record("à toi attendu") }
  // Une session choisie qui n’attend plus : retour à la plus urgente.
  #expect(islandState(board: b, frontmostBundleID: nil, now: t(60), policy: policy, focus: "z").focusSession?.id
    == first.focusSession?.id)
  #expect(visibleWaiting(board: b, now: t(60), policy: policy).count == 2)
}

@Test func `swiping cycles through the waiting sessions`() {
  let ids = ["a", "b", "c"]
  #expect(IslandFocus.neighbour(of: "a", in: ids, step: 1) == "b")
  #expect(IslandFocus.neighbour(of: "c", in: ids, step: 1) == "a")
  #expect(IslandFocus.neighbour(of: "a", in: ids, step: -1) == "c")
  #expect(IslandFocus.neighbour(of: "x", in: ids, step: 1) == "a")
  #expect(IslandFocus.neighbour(of: "a", in: [], step: 1) == nil)
}

@Test func `the duration scale is fine first, wide later`() {
  #expect(Array(DurationScale.all.prefix(10)) == Array(1...10))
  #expect(Array(DurationScale.all.suffix(5)) == [240, 300, 360, 420, 480])
  #expect(DurationScale.all == DurationScale.all.sorted())
  #expect(DurationScale.values(upTo: 60).last == 60)
  #expect(DurationScale.nearest(14, in: DurationScale.all) == 15)
  #expect(DurationScale.nearest(1000, in: DurationScale.all) == 480)
  #expect(DurationScale.label(15) == "15")
  #expect(DurationScale.label(120) == "2\u{202F}h")
  // Étiquettes : jamais deux sur des crans voisins.
  let indices = DurationScale.all.indices.filter { DurationScale.labelled.contains(DurationScale.all[$0]) }
  #expect(zip(indices, indices.dropFirst()).allSatisfy { $1 - $0 >= 2 })
}

@Test func `snooze durations step through the scale and stay in bounds`() {
  #expect(SnoozeDuration.step(from: 10, by: 1) == 15)
  #expect(SnoozeDuration.step(from: 30, by: 1) == 40)
  #expect(SnoozeDuration.step(from: 10, by: -1) == 9)
  #expect(SnoozeDuration.step(from: 1, by: -1) == 1)
  #expect(SnoozeDuration.step(from: 180, by: 1) == 180)
  #expect(SnoozeDuration.step(from: 7, by: 1) == 8)
}
