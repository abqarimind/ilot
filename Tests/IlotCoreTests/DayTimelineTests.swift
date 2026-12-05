import Foundation
import Testing
@testable import IlotCore

private let paris: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  return calendar
}()

/// Lundi 7 décembre 2026, 9 h + `minutes`.
private func m(_ minutes: Double) -> Date {
  paris.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 9))!.addingTimeInterval(minutes * 60)
}

private func span(_ a: Double, _ b: Double) -> DateInterval { DateInterval(start: m(a), end: m(b)) }

private func r(_ minutes: Double, _ kind: ActivityRecord.Kind, _ session: String? = nil, cwd: String? = nil,
               text: String? = nil, app: String? = nil, extra: String? = nil) -> ActivityRecord {
  ActivityRecord(at: m(minutes), kind: kind, session: session, cwd: cwd, text: text, app: app, extra: extra)
}

private let zed = "dev.zed.Zed"
private let safari = "com.apple.Safari"

private let records: [ActivityRecord] = [
  // Deux jours avant : rien n’en reste aujourd’hui.
  r(-2000, .prompt, "z", cwd: "/dev/old", text: "Nettoie"),
  r(0, .seanceStart, extra: ActivityRecord.timestamp(m(120))), r(0, .front, app: zed),
  r(0, .prompt, "a", cwd: "/dev/crm", text: "Ajoute l’export PDF des factures pour la recette de vendredi"),
  r(20, .prompt, "b", cwd: "/dev/site/web", text: "Refais le pied de page"),
  r(30, .stop, "a", cwd: "/dev/crm"),
  r(35, .front, app: safari),
  r(40, .stop, "b", cwd: "/dev/site/web"),
  r(45, .prompt, "b", cwd: "/dev/site/web", text: "Et la version mobile"),
  r(48, .front, app: zed),
  r(50, .prompt, "a", cwd: "/dev/crm", text: "Teste trois pages"),
  r(60, .permission, "a", cwd: "/dev/crm", extra: "Bash"),
  r(65, .work, "a"),
  r(70, .limit, "b", cwd: "/dev/site/web"),
  r(90, .stop, "a", cwd: "/dev/crm"),
  r(95, .front, app: safari),
  r(100, .question, "c", cwd: "/dev/crm"),
  r(120, .seanceEnd, extra: "fermer"),
  r(130, .prompt, "a", cwd: "/dev/crm", text: "Encore"),
]

private let seance = Seance(start: m(0), plannedEnd: m(120), endedAt: m(120))
private let day = DateInterval(start: m(-9 * 60), end: m(15 * 60))
private func key(_ path: String) -> String { path.hasPrefix("/dev/site") ? "/dev/site" : path }

@Test func `lanes show each project's work and waits, in order of first activity`() {
  let timeline = DayTimeline.compute(records: records, period: day, seances: [seance], workApps: [zed], now: m(140),
                                     projectKey: key)
  #expect(timeline.period == DateInterval(start: m(-540), end: m(140)))
  #expect(timeline.lanes.map(\.key) == ["/dev/crm", "/dev/site"])
  let crm = timeline.lanes[0]
  #expect(crm.working == [span(0, 30), span(50, 60), span(65, 90), span(130, 140)])
  // La question de la session c attend encore.
  #expect(crm.waiting == [span(30, 50), span(60, 65), span(90, 140)])
  #expect(crm.workingNow && crm.waitingNow)
  let site = timeline.lanes[1]
  #expect(site.working == [span(20, 40), span(45, 70)])
  #expect(site.waiting == [span(40, 45)])
  #expect(!site.workingNow && !site.waitingNow)
  #expect(timeline.seances == [span(0, 120)])
  // Ailleurs (Safari) pendant qu’une session attend, dans la séance.
  #expect(timeline.drift == [span(35, 48), span(95, 120)])
}

@Test func `the feed tells the day in plain events`() {
  let feed = DayFeed.events(records: records, period: DateInterval(start: m(0), end: m(15 * 60)), now: m(140),
                            projectKey: key)
  #expect(feed.map(\.at) == [m(0), m(0), m(20), m(45), m(50), m(60), m(70), m(100), m(120), m(130)])
  #expect(feed[0].kind == .seanceStart(until: m(120)))
  #expect(feed[1] == FeedEvent(at: m(0), project: "/dev/crm", session: "a",
                               kind: .prompt(text: "Ajoute l’export PDF des factures pour la recette de vendredi",
                                             first: true, worked: 30 * 60, ongoing: false)))
  #expect(feed[3].kind == .prompt(text: "Et la version mobile", first: false, worked: 25 * 60, ongoing: false))
  #expect(feed[3].project == "/dev/site")
  // Du prompt à l’arrêt, autorisation comprise : 10 + 25 min de travail.
  #expect(feed[4].kind == .prompt(text: "Teste trois pages", first: false, worked: 35 * 60, ongoing: false))
  #expect(feed[5].kind == .permission(tool: "Bash"))
  #expect(feed[6].kind == .limit)
  #expect(feed[7].kind == .question)
  #expect(feed[8].kind == .seanceEnd)
  #expect(feed[9].kind == .prompt(text: "Encore", first: false, worked: 10 * 60, ongoing: true))
}

@Test func `feed lines read as French`() {
  let calendar = paris
  func line(_ kind: FeedEvent.Kind) -> AtelierText.FeedLine {
    AtelierText.feedLine(FeedEvent(at: m(102), project: "/dev/crm", session: "a", kind: kind), calendar: calendar)
  }
  let launched = line(.prompt(text: "Ajoute l’export PDF des factures pour la recette de vendredi", first: true,
                              worked: 6 * 60, ongoing: false))
  #expect(launched.time == "10\u{202F}h\u{202F}42")
  #expect(launched.text == "tu as lancé “Ajoute l’export PDF des factures pour la recette…”")
  #expect(launched.detail == "l’agent a travaillé 6\u{202F}min")
  #expect(line(.prompt(text: "Encore", first: false, worked: 30, ongoing: false)).text == "tu as relancé “Encore”")
  #expect(line(.prompt(text: "Encore", first: false, worked: 30, ongoing: false)).detail == "l’agent a travaillé moins d’une minute")
  #expect(line(.prompt(text: nil, first: false, worked: 0, ongoing: true)).text == "tu as relancé l’agent")
  #expect(line(.prompt(text: nil, first: false, worked: 0, ongoing: true)).detail == "l’agent travaille")
  #expect(line(.permission(tool: "Bash")).text == "l’agent demande une autorisation")
  #expect(line(.permission(tool: "Bash")).detail == "Bash")
  #expect(line(.question).text == "l’agent te pose une question")
  #expect(line(.limit).text == "limite d’usage atteinte")
  #expect(line(.seanceStart(until: m(540))).text == "séance démarrée, jusqu’à 18\u{202F}h")
  #expect(line(.seanceEnd).text == "séance terminée")
}

@Test func `dates and relative times read as French`() {
  let now = m(0)
  #expect(AtelierText.dayTitle(now, calendar: paris) == "lundi 7 décembre")
  #expect(AtelierText.weekRange(start: m(0), calendar: paris) == "du 7 au 13 décembre")
  #expect(AtelierText.weekRange(start: m(-7 * 1440 + 0), calendar: paris) == "du 30 novembre au 6 décembre")
  #expect(AtelierText.relative(m(-0.5), now: now, calendar: paris) == "à l’instant")
  #expect(AtelierText.relative(m(-5), now: now, calendar: paris) == "il y a 5\u{202F}min")
  #expect(AtelierText.relative(m(-125), now: now, calendar: paris) == "il y a 2\u{202F}h")
  #expect(AtelierText.relative(m(-14 * 60), now: now, calendar: paris) == "hier")
  #expect(AtelierText.relative(m(-3 * 1440), now: now, calendar: paris) == "vendredi")
  #expect(AtelierText.relative(m(-20 * 1440), now: now, calendar: paris) == "17 novembre")
  #expect(AtelierText.weekdayShort(m(0), calendar: paris) == "lun.")
}
