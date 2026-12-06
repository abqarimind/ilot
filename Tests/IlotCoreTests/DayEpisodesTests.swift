import Foundation
import Testing
@testable import IlotCore

/// 9 h + `minutes`, un jour fixe.
private func m(_ minutes: Double) -> Date {
  Date(timeIntervalSince1970: 1_796_634_000 + minutes * 60)
}

private func prompt(_ minutes: Double, _ project: String, _ text: String?, worked: Double = 5, ongoing: Bool = false,
                    session: String = "s", outcome: String? = nil) -> FeedEvent {
  FeedEvent(at: m(minutes), project: project, session: session,
            kind: .prompt(text: text, first: false, worked: worked * 60, ongoing: ongoing), outcome: outcome)
}

@Test func `exchanges on one project that follow each other form one episode`() {
  let events = [
    prompt(0, "/site", "Propose trois grilles", worked: 20, outcome: "Voici trois grilles."),
    prompt(10, "/crm", "Écris l’export"),
    // Reprise 15 min après la fin du travail : même séquence.
    prompt(35, "/site", "<task-notification>…", worked: 4),
    FeedEvent(at: m(38), project: "/site", session: "s", kind: .question),
    prompt(45, "/site", "Oui, garde-la", worked: 1, outcome: "C’est fait."),
    // 40 min de silence : une nouvelle séquence.
    prompt(86, "/site", "Refais le pied de page", worked: 0, ongoing: true),
  ]
  let episodes = DayEpisodes.group(events, now: m(90))
  // La plus récente d’abord.
  #expect(episodes.map(\.project) == ["/site", "/crm", "/site"])
  let afternoon = episodes[2]
  #expect(afternoon.start == m(0) && afternoon.end == m(46))
  #expect(afternoon.exchanges.count == 3)
  #expect(afternoon.questions == 1 && afternoon.permissions == 0)
  #expect(afternoon.worked == 25 * 60)
  // La première vraie demande, la dernière réponse.
  #expect(afternoon.lead == .request("Propose trois grilles"))
  #expect(afternoon.outcome == "C’est fait.")
  #expect(!afternoon.ongoing)
  let now = episodes[0]
  #expect(now.ongoing && now.end == m(90))
  #expect(now.lead == .request("Refais le pied de page"))
}

@Test func `an episode with no typed request leads with what it has`() {
  let episodes = DayEpisodes.group([prompt(0, "/site", "<command-name>/review</command-name>")], now: m(10))
  #expect(episodes[0].lead == .command("/review"))
}

@Test func `a wait with no request of the day still shows, alone`() {
  let episodes = DayEpisodes.group([FeedEvent(at: m(5), project: "/crm", session: "s", kind: .permission(tool: "Bash"))],
                                   now: m(10))
  #expect(episodes.count == 1)
  #expect(episodes[0].exchanges.isEmpty && episodes[0].permissions == 1)
  #expect(episodes[0].lead == .none)
}

@Test func `gates and limits stand alone, séances leave the list`() {
  let events = [
    FeedEvent(at: m(0), project: nil, session: nil, kind: .seanceStart(until: m(120))),
    prompt(1, "/site", "Lance"),
    FeedEvent(at: m(3), project: "/site", session: "s", kind: .limit),
    FeedEvent(at: m(4), project: "/lune", session: nil, kind: .gate(verdict: "Validé", advanced: true)),
    prompt(5, "/site", "Reprends"),
    FeedEvent(at: m(120), project: nil, session: nil, kind: .seanceEnd),
  ]
  let episodes = DayEpisodes.group(events, now: m(130))
  #expect(episodes.map(\.kind) == [.exchanges, .gate(verdict: "Validé", advanced: true), .limit, .exchanges])
  // La limite coupe la séquence : ce qui suit est une reprise.
  #expect(episodes[0].exchanges.count == 1 && episodes[3].exchanges.count == 1)
}

@Test func `lanes add up their agent time`() {
  let lane = ProjectLane(key: "/site", working: [DateInterval(start: m(0), end: m(20)),
                                                  DateInterval(start: m(30), end: m(35))],
                         waiting: [], workingNow: false, waitingNow: false)
  #expect(lane.worked == 25 * 60)
}

@Test func `only a project's latest episode carries its live state`() {
  let events = [prompt(0, "/site", "Propose", worked: 10), prompt(60, "/site", "Refais", worked: 0, ongoing: true),
                prompt(5, "/crm", "Exporte", worked: 10)]
  let episodes = DayEpisodes.group(events, now: m(70))
  let lanes = [
    ProjectLane(key: "/site", working: [], waiting: [], workingNow: true, waitingNow: false),
    ProjectLane(key: "/crm", working: [], waiting: [], workingNow: false, waitingNow: true),
  ]
  #expect(episodes.map { DayEpisodes.status($0, in: episodes, lanes: lanes) } == [.working, .waiting, .done])
}

@Test func `a lane's agent time reads short`() {
  #expect(AtelierText.laneWorked(4200) == "1\u{202F}h\u{202F}10")
  #expect(AtelierText.laneWorked(20) == "<\u{202F}1\u{202F}min")
}
