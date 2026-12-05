import Foundation
import Testing
@testable import IlotCore

private let paris: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  return calendar
}()

/// Lundi 7 décembre 2026, 9 h + `minutes`.
private func m(_ minutes: Double, day: Int = 7) -> Date {
  paris.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 9))!.addingTimeInterval(minutes * 60)
}

/// Durée en minutes.
private func min(_ minutes: Double) -> TimeInterval { minutes * 60 }

private let zed = "dev.zed.Zed"
private let safari = "com.apple.Safari"
private let workApps: Set<String> = [zed]

private func r(_ minutes: Double, _ kind: ActivityRecord.Kind, _ session: String? = nil, cwd: String? = nil,
               app: String? = nil, extra: String? = nil, day: Int = 7) -> ActivityRecord {
  ActivityRecord(at: m(minutes, day: day), kind: kind, session: session, cwd: cwd, app: app, extra: extra)
}

/// « Dans 10 min » posé à `minutes`, jusqu’à `until`.
private func snooze(_ minutes: Double, _ session: String, until: Double) -> ActivityRecord {
  r(minutes, .snooze, session, extra: ActivityRecord.timestamp(m(until)))
}

/// Séance de 9 h à 11 h ; deux sessions, deux projets, quatre changements d’app.
private let morning: [ActivityRecord] = [
  r(0, .seanceStart), r(0, .front, app: zed),
  r(0, .prompt, "a", cwd: "/dev/crm"),
  r(20, .prompt, "b", cwd: "/dev/site"),
  r(30, .stop, "a", cwd: "/dev/crm"),
  r(35, .front, app: safari),
  r(40, .stop, "b", cwd: "/dev/site"),
  r(45, .prompt, "b", cwd: "/dev/site"),
  r(48, .front, app: zed),
  r(50, .prompt, "a", cwd: "/dev/crm"),
  r(60, .permission, "a", cwd: "/dev/crm"),
  r(65, .work, "a"),
  r(70, .limit, "b", cwd: "/dev/site"),
  r(90, .stop, "a", cwd: "/dev/crm"),
  r(95, .front, app: safari),
]

private let seance = Seance(start: m(0), plannedEnd: m(120), endedAt: m(120))

@Test func `seance stats from real records`() {
  let stats = ActivityStats.compute(records: morning, period: seance.interval(now: m(200)), seances: [seance],
                                    workApps: workApps, now: m(200))
  #expect(stats.seanceTime == min(120))
  #expect(stats.agentsWorking == min(85))
  #expect(stats.yourTurn == min(55))
  #expect(stats.drift == min(38))
  #expect(stats.usefulWork == min(82))
  #expect(stats.resumeLatencies == [min(5), min(20)])
  #expect(stats.resumes == 2)
  #expect(stats.resumeLatency == min(12.5))
  #expect(stats.projects == [
    ProjectStats(key: "/dev/crm", agentTime: min(65), prompts: 2, sessions: 1),
    ProjectStats(key: "/dev/site", agentTime: min(45), prompts: 2, sessions: 1),
  ])
  #expect(stats.summary == SeanceSummary(usefulWork: min(82), resumes: 2, drift: min(38)))
}

@Test func `projects can be grouped by client`() {
  let stats = ActivityStats.compute(records: morning, period: seance.interval(now: m(200)), seances: [seance],
                                    workApps: workApps, now: m(200)) { _ in "LA-RUCHE" }
  #expect(stats.projects == [ProjectStats(key: "LA-RUCHE", agentTime: min(85), prompts: 4, sessions: 2)])
}

@Test func `an open seance stops at now`() {
  let open = Seance(start: m(0), plannedEnd: m(120))
  let stats = ActivityStats.compute(records: morning, period: open.interval(now: m(60)), seances: [open],
                                    workApps: workApps, now: m(60))
  #expect(stats.period == DateInterval(start: m(0), end: m(60)))
  #expect(stats.seanceTime == min(60))
  // Travail : [0, 40] et [45, 60].
  #expect(stats.agentsWorking == min(55))
  // Attente : [30, 50] ; dérive : Safari de 35 à 48.
  #expect(stats.yourTurn == min(20))
  #expect(stats.drift == min(13))
}

@Test func `records before the period set the state at its start`() {
  let records = [r(-30, .prompt, "c", cwd: "/dev/x"), r(10, .stop, "c"), r(25, .prompt, "c"), r(130, .stop, "c")]
  let stats = ActivityStats.compute(records: records, period: DateInterval(start: m(0), end: m(120)), seances: [],
                                    workApps: workApps, now: m(500))
  #expect(stats.agentsWorking == min(105))
  #expect(stats.yourTurn == min(15))
  #expect(stats.resumeLatencies == [min(15)])
  #expect(stats.projects == [ProjectStats(key: "/dev/x", agentTime: min(105), prompts: 1, sessions: 1)])
  // Sans séance, pas de dérive ni de travail utile.
  #expect(stats.seanceTime == 0)
  #expect(stats.drift == 0)
  #expect(stats.usefulWork == 0)
}

@Test func `a resume after the period is not counted`() {
  let records = [r(0, .prompt, "a"), r(100, .stop, "a"), r(130, .prompt, "a")]
  let stats = ActivityStats.compute(records: records, period: DateInterval(start: m(0), end: m(120)), seances: [],
                                    workApps: workApps, now: m(500))
  #expect(stats.resumeLatencies.isEmpty)
  #expect(stats.resumeLatency == nil)
  #expect(stats.yourTurn == min(20))
}

@Test func `a session silent for eight hours stops counting`() {
  let records = [r(0, .prompt, "a", cwd: "/dev/x")]
  let stats = ActivityStats.compute(records: records, period: DateInterval(start: m(0), end: m(20 * 60.0)), seances: [],
                                    workApps: workApps, now: m(24 * 60.0))
  #expect(stats.agentsWorking == min(480))
}

@Test func `a session end closes everything and questions count as waiting`() {
  let records = [r(0, .prompt, "a"), r(10, .question, "a"), r(12, .work, "a"), r(20, .idle, "a"), r(25, .end, "a")]
  let stats = ActivityStats.compute(records: records, period: DateInterval(start: m(0), end: m(120)), seances: [],
                                    workApps: workApps, now: m(500))
  #expect(stats.agentsWorking == min(18))
  #expect(stats.yourTurn == min(7))
}

@Test func `an unknown front app is never drift`() {
  let records = [r(0, .prompt, "a"), r(10, .stop, "a"), r(30, .front, app: safari)]
  let stats = ActivityStats.compute(records: records, period: seance.interval(now: m(200)), seances: [seance],
                                    workApps: workApps, now: m(200))
  #expect(stats.drift == min(90))
}

// MARK: Veille, délai de dérive, sommeil

/// Séance de 9 h à 11 h : a attend de 10 à 100, Safari devant dès 20 ; le Mac dort de 30 à 60.
private let asleep: [ActivityRecord] = [
  r(0, .seanceStart), r(0, .front, app: zed),
  r(0, .prompt, "a", cwd: "/dev/crm"), r(10, .stop, "a", cwd: "/dev/crm"),
  r(20, .front, app: safari),
  r(30, .sleep), r(60, .wake), r(60, .front, app: safari),
  r(100, .prompt, "a", cwd: "/dev/crm"),
]

@Test func `sleep is neither seance time, useful work nor drift`() {
  let stats = ActivityStats.compute(records: asleep, period: seance.interval(now: m(200)), seances: [seance],
                                    workApps: workApps, now: m(200))
  #expect(stats.seanceTime == min(90))
  // Dérive : de 20 à 30, puis de 60 à 100.
  #expect(stats.drift == min(50))
  #expect(stats.usefulWork == min(40))
  // L’attente elle-même est un fait : elle reste comptée.
  #expect(stats.yourTurn == min(90))
}

@Test func `sleep without a wake lasts until the end of the period`() {
  let records = [r(0, .prompt, "a"), r(10, .stop, "a"), r(20, .front, app: safari), r(30, .sleep)]
  let stats = ActivityStats.compute(records: records, period: seance.interval(now: m(200)), seances: [seance],
                                    workApps: workApps, now: m(200))
  #expect(stats.seanceTime == min(30))
  #expect(stats.drift == min(10))
}

@Test func `a front record without app, written when Ilot quits, ends the drift`() {
  let records = [r(0, .prompt, "a"), r(10, .stop, "a"), r(10, .front, app: safari), r(30, .front)]
  let stats = ActivityStats.compute(records: records, period: seance.interval(now: m(200)), seances: [seance],
                                    workApps: workApps, now: m(200))
  #expect(stats.drift == min(20))
}

@Test func `drift starts after the grace, as on the island`() {
  // Safari passe devant 15 s après le stop : la dérive commence 45 s après le début de l’attente.
  let quick = [r(0, .prompt, "a"), r(10, .stop, "a"), r(10.25, .front, app: safari), r(30, .prompt, "a")]
  let stats = ActivityStats.compute(records: quick, period: seance.interval(now: m(200)), seances: [seance],
                                    workApps: workApps, driftGrace: 45, now: m(200))
  #expect(stats.drift == min(19.25))
  // Attente commencée dans Zed : passé le délai, la dérive commence dès le passage à Safari.
  let late = [r(0, .front, app: zed), r(0, .prompt, "a"), r(10, .stop, "a"), r(20, .front, app: safari),
              r(30, .prompt, "a")]
  let lateStats = ActivityStats.compute(records: late, period: seance.interval(now: m(200)), seances: [seance],
                                        workApps: workApps, driftGrace: 45, now: m(200))
  #expect(lateStats.drift == min(10))
}

@Test func `a snoozed wait is not drift until the snooze ends or the next prompt`() {
  let base = [r(0, .prompt, "a"), r(10, .stop, "a"), r(10, .front, app: safari)]
  let ended = ActivityStats.compute(records: base + [snooze(12, "a", until: 22), r(40, .prompt, "a")],
                                    period: seance.interval(now: m(200)), seances: [seance], workApps: workApps,
                                    now: m(200))
  #expect(ended.drift == min(20))
  let answered = ActivityStats.compute(records: base + [snooze(12, "a", until: 50), r(30, .prompt, "a"),
                                                        r(35, .stop, "a"), r(45, .prompt, "a")],
                                       period: seance.interval(now: m(200)), seances: [seance], workApps: workApps,
                                       now: m(200))
  // De 10 à 12, puis la nouvelle attente de 35 à 45 : le sommeil ne couvrait que la précédente.
  #expect(answered.drift == min(12))
  // Une autre session qui attend reste de la dérive.
  let other = ActivityStats.compute(records: base + [r(0, .prompt, "b"), r(11, .stop, "b"), snooze(12, "a", until: 22),
                                                     r(40, .prompt, "a"), r(40, .prompt, "b")],
                                    period: seance.interval(now: m(200)), seances: [seance], workApps: workApps,
                                    now: m(200))
  #expect(other.drift == min(30))
}

@Test func `the swimlanes show the drift and seances the stats count`() {
  let records = asleep + [snooze(70, "a", until: 80)]
  let stats = ActivityStats.compute(records: records, period: seance.interval(now: m(200)), seances: [seance],
                                    workApps: workApps, driftGrace: 45, now: m(200))
  let timeline = DayTimeline.compute(records: records, period: seance.interval(now: m(200)), seances: [seance],
                                     workApps: workApps, driftGrace: 45, now: m(200))
  #expect(stats.drift == min(40))
  #expect(timeline.drift.reduce(0) { $0 + $1.duration } == stats.drift)
  #expect(timeline.seances == [DateInterval(start: m(0), end: m(30)), DateInterval(start: m(60), end: m(120))])
  #expect(timeline.lanes.first?.waiting == [DateInterval(start: m(10), end: m(100))])
}

@Test func `the week has seven days starting on monday`() {
  let records = [r(0, .prompt, "a", cwd: "/dev/x"), r(30, .stop, "a"),
                 r(0, .prompt, "a", day: 8), r(60, .stop, "a", day: 8)]
  let week = ActivityStats.week(containing: m(0, day: 10), records: records, seances: [], workApps: workApps,
                                now: m(0, day: 20), calendar: paris)
  #expect(week.count == 7)
  #expect(week.first?.period.start == paris.startOfDay(for: m(0, day: 7)))
  #expect(week.last?.period.end == paris.startOfDay(for: m(0, day: 14)))
  #expect(week.map(\.agentsWorking) == [min(30), min(60), min(0), min(0), min(0), min(0), min(0)])
}

@Test func `interval sets merge and intersect`() {
  let a = IntervalSet([(0, 10), (5, 15), (20, 30)])
  #expect(a.spans == [IntervalSet.Span(start: 0, end: 15), IntervalSet.Span(start: 20, end: 30)])
  #expect(a.total == 25)
  let b = IntervalSet([(12, 22), (29, 40)])
  #expect(a.intersection(b).spans == [IntervalSet.Span(start: 12, end: 15), IntervalSet.Span(start: 20, end: 22), IntervalSet.Span(start: 29, end: 30)])
  #expect(IntervalSet([(3, 3), (5, 4)]).total == 0)
  #expect(a.subtracting(IntervalSet([(2, 4), (8, 22), (25, 40)])).spans == [
    IntervalSet.Span(start: 0, end: 2), IntervalSet.Span(start: 4, end: 8), IntervalSet.Span(start: 22, end: 25),
  ])
  #expect(a.subtracting(IntervalSet()).spans == a.spans)
  #expect(a.subtracting(IntervalSet([(-5, 50)])).spans.isEmpty)
}
