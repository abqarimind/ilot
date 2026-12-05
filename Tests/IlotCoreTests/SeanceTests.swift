import Foundation
import Testing
@testable import IlotCore

private let paris: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  return calendar
}()

/// Décembre 2026 : le 4 est un vendredi, le 5 un samedi, le 7 un lundi.
private func paris(_ hour: Int, _ minute: Int = 0, day: Int = 4) -> Date {
  paris.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func tempFile(_ name: String) throws -> URL {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-seance-" + UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  return dir.appendingPathComponent(name)
}

// MARK: Horaires

@Test func `default hours are weekdays from 9 to 18`() {
  let hours = WorkHours.standard
  #expect(hours.days.count == 7)
  #expect(hours.hours(on: paris(12, day: 7), calendar: paris) == DayHours(start: 9 * 60, end: 18 * 60))
  #expect(hours.hours(on: paris(12, day: 4), calendar: paris) == DayHours(start: 9 * 60, end: 18 * 60))
  #expect(hours.hours(on: paris(12, day: 5), calendar: paris) == nil)
  #expect(hours.hours(on: paris(12, day: 6), calendar: paris) == nil)
  #expect(hours.plannedDuration(on: paris(12, day: 7), calendar: paris) == 9 * 3600)
  #expect(hours.plannedDuration(on: paris(12, day: 6), calendar: paris) == 0)
}

@Test func `hours with the wrong number of days are clamped to a week, never a crash`() {
  let nine = DayHours(start: 9 * 60, end: 17 * 60)
  let short = WorkHours(days: [nine])
  #expect(short.days == [nine, nil, nil, nil, nil, nil, nil])
  #expect(WorkHours(days: Array(repeating: nine, count: 9)).days.count == 7)
  var broken = WorkHours.standard
  broken.days = []
  #expect(broken.hours(on: paris(12, day: 7), calendar: paris) == nil)
  #expect(broken.proposedEnd(now: paris(10, 0), calendar: paris) == paris(12, 0))
}

@Test func `the proposed end is today’s end if still ahead, otherwise two hours from now`() {
  let hours = WorkHours.standard
  #expect(hours.proposedEnd(now: paris(10, 15), calendar: paris) == paris(18, 0))
  #expect(hours.proposedEnd(now: paris(18, 0), calendar: paris) == paris(20, 0))
  #expect(hours.proposedEnd(now: paris(19, 30), calendar: paris) == paris(21, 30))
  #expect(hours.proposedEnd(now: paris(10, 0, day: 5), calendar: paris) == paris(12, 0, day: 5))
}

@Test func `preferences fall back to defaults and keep unknown keys out`() throws {
  let url = try tempFile("preferences.json")
  #expect(Preferences.load(from: url) == Preferences())
  try Data(#"{"driftGrace": 90}"#.utf8).write(to: url)
  let partial = Preferences.load(from: url)
  #expect(partial.driftGrace == 90)
  #expect(partial.workHours == .standard)
  #expect(partial.workApps == Preferences().workApps)
  try Data("pas du json".utf8).write(to: url)
  #expect(Preferences.load(from: url) == Preferences())
  // Un fichier illisible est mis de côté, pas écrasé à la prochaine écriture.
  #expect(!FileManager.default.fileExists(atPath: url.path))
  let aside = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
  #expect(aside.contains { $0.hasPrefix("preferences.json.illisible-") })
  var custom = Preferences()
  custom.workHours.days[5] = DayHours(start: 10 * 60, end: 12 * 60)
  custom.workApps = ["dev.zed.Zed"]
  try custom.save(to: url)
  #expect(Preferences.load(from: url) == custom)
  #expect(custom.policy.workBundleIDs == ["dev.zed.Zed"])
  #expect(custom.policy.driftGrace == custom.driftGrace)
}

@Test func `default work apps are those of the island policy`() {
  #expect(Set(Preferences().workApps) == IslandPolicy().workBundleIDs)
  #expect(Preferences().driftGrace == IslandPolicy.defaultDriftGrace)
}

// MARK: Séances

@Test func `start, extend and end a seance`() {
  var history = SeanceHistory()
  #expect(history.current == nil)
  history.start(at: paris(9, 0), until: paris(18, 0))
  #expect(history.current == Seance(start: paris(9, 0), plannedEnd: paris(18, 0)))
  history.extend(now: paris(18, 0, day: 4).addingTimeInterval(5))
  #expect(history.current?.plannedEnd == paris(18, 30).addingTimeInterval(5))
  history.end(at: paris(18, 10))
  #expect(history.current == nil)
  #expect(history.seances == [Seance(start: paris(9, 0), plannedEnd: paris(18, 30).addingTimeInterval(5), endedAt: paris(18, 10))])
}

@Test func `starting a new seance closes the open one`() {
  var history = SeanceHistory()
  history.start(at: paris(9, 0), until: paris(12, 0))
  history.start(at: paris(10, 0), until: paris(18, 0))
  #expect(history.seances.count == 2)
  #expect(history.seances[0].endedAt == paris(10, 0))
  #expect(history.current?.start == paris(10, 0))
}

@Test func `a planned end in the past is never accepted`() {
  var history = SeanceHistory()
  history.start(at: paris(10, 0), until: paris(9, 0))
  #expect(history.current?.plannedEnd == paris(12, 0))
}

@Test func `the end card is due at the planned end, closed silently if nobody saw it`() {
  var history = SeanceHistory()
  #expect(history.due(now: paris(18, 0), cardShown: false) == .none)
  history.start(at: paris(9, 0), until: paris(18, 0))
  #expect(history.due(now: paris(17, 59), cardShown: false) == .none)
  #expect(history.due(now: paris(18, 0), cardShown: false) == .showEndCard)
  #expect(history.due(now: paris(18, 0).addingTimeInterval(19), cardShown: false) == .showEndCard)
  #expect(history.due(now: paris(18, 0).addingTimeInterval(10), cardShown: true) == .none)
  // Mac en veille, app relancée : la séance se ferme à l’heure prévue, sans carte.
  #expect(history.due(now: paris(18, 0).addingTimeInterval(21), cardShown: false) == .closeSilently)
}

@Test func `a seance interval runs to its real end or to now`() {
  let open = Seance(start: paris(9, 0), plannedEnd: paris(18, 0))
  #expect(open.interval(now: paris(10, 0)) == DateInterval(start: paris(9, 0), end: paris(10, 0)))
  let closed = Seance(start: paris(9, 0), plannedEnd: paris(18, 0), endedAt: paris(17, 0))
  #expect(closed.interval(now: paris(20, 0)) == DateInterval(start: paris(9, 0), end: paris(17, 0)))
}

@Test func `seances overlapping a period`() {
  var history = SeanceHistory()
  history.start(at: paris(9, 0, day: 3), until: paris(18, 0, day: 3))
  history.end(at: paris(18, 0, day: 3))
  history.start(at: paris(23, 0, day: 3), until: paris(1, 0, day: 4))
  history.end(at: paris(1, 0, day: 4))
  history.start(at: paris(9, 0), until: paris(18, 0))
  let day = DateInterval(start: paris(0, 0), end: paris(0, 0, day: 5))
  #expect(history.seances(overlapping: day, now: paris(10, 0)).map(\.start) == [paris(23, 0, day: 3), paris(9, 0)])
}

@Test func `seance history survives a relaunch`() throws {
  let url = try tempFile("seances.json")
  #expect(try SeanceHistory.load(from: url) == SeanceHistory())
  var history = SeanceHistory()
  history.start(at: paris(9, 0).addingTimeInterval(0.5), until: paris(18, 0))
  try history.save(to: url)
  #expect(try SeanceHistory.load(from: url) == history)
  try Data("cassé".utf8).write(to: url)
  #expect(throws: (any Error).self) { try SeanceHistory.load(from: url) }
}

@Test func `a seance is extended by the chosen duration, from now once its end has passed`() {
  var history = SeanceHistory()
  history.start(at: paris(9, 0), until: paris(18, 0))
  // Avant la fin : on ajoute à la fin prévue.
  history.extend(now: paris(17, 0), by: 15 * 60)
  #expect(history.current?.plannedEnd == paris(18, 15))
  // Fin dépassée : on repart de maintenant.
  history.extend(now: paris(19, 0), by: 5 * 60)
  #expect(history.current?.plannedEnd == paris(19, 5))
}
