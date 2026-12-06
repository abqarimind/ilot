import Foundation
import Testing
@testable import IlotCore

/// Lundi 7 décembre 2026, 9 h + `minutes` (UTC : l’heure locale n’entre pas en jeu ici).
private func m(_ minutes: Double) -> Date {
  Date(timeIntervalSince1970: 1_796_634_000 + minutes * 60)
}

private func r(_ minutes: Double, _ kind: ActivityRecord.Kind, _ session: String? = nil, cwd: String? = nil,
               text: String? = nil, extra: String? = nil) -> ActivityRecord {
  ActivityRecord(at: m(minutes), kind: kind, session: session, cwd: cwd, text: text, extra: extra)
}

private let period = DateInterval(start: m(0), end: m(600))

@Test func `a prompt keeps what the agent answered`() {
  let feed = DayFeed.events(records: [
    r(0, .prompt, "a", cwd: "/dev/site", text: "Propose trois grilles"),
    r(20, .stop, "a", text: "## Grilles\n\nVoici trois grilles."),
    r(30, .prompt, "a", text: "Garde la deuxième"),
    r(31, .permission, "a", extra: "Bash"),
    r(32, .work, "a"),
    r(40, .stop, "a", text: "C’est fait."),
    r(50, .prompt, "a", text: "Et le pied de page"),
  ], period: period, now: m(55))
  #expect(feed.map(\.outcome) == ["## Grilles\n\nVoici trois grilles.", "C’est fait.", nil, nil])
}

@Test func `an event counts for the project where its session ends, like its lane`() {
  let records = [
    r(0, .prompt, "h", cwd: "/dev", text: "Trouve le dossier du site"),
    r(2, .stop, "h", cwd: "/dev"),
    r(5, .prompt, "h", cwd: "/dev/site", text: "Lis la grille"),
    r(9, .stop, "h", cwd: "/dev/site"),
  ]
  let feed = DayFeed.events(records: records, period: period, now: m(20))
  #expect(feed.map(\.project) == ["/dev/site", "/dev/site"])
  let lanes = DayTimeline.compute(records: records, period: period, seances: [], workApps: [], now: m(20)).lanes
  #expect(lanes.map(\.key) == ["/dev/site"])
}
