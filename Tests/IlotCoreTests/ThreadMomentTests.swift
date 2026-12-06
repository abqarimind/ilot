import Foundation
import Testing
@testable import IlotCore

private let paris: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  return calendar
}()

/// Lundi 7 décembre 2026, 9 h + `minutes`, heure de Paris.
private func m(_ minutes: Double) -> Date {
  paris.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 9))!.addingTimeInterval(minutes * 60)
}

private func span(_ a: Double, _ b: Double) -> DateInterval { DateInterval(start: m(a), end: m(b)) }

private let timeline = DayTimeline(
  period: span(-540, 120),
  lanes: [
    ProjectLane(key: "/crm", working: [span(0, 30)], waiting: [span(30, 120)], workingNow: false, waitingNow: true),
    ProjectLane(key: "/site", working: [span(20, 40), span(60, 120)], waiting: [span(40, 60)], workingNow: true,
                waitingNow: false),
    ProjectLane(key: "/carnet", working: [span(100, 110)], waiting: [], workingNow: false, waitingNow: false),
  ],
  seances: [span(10, 50)], drift: [span(35, 45)])

private let feed = [
  FeedEvent(at: m(0), project: "/crm", session: "a", kind: .prompt(text: "Écris l’export", first: true, worked: 1800,
                                                                    ongoing: false), outcome: "## Export\n\nL’export est prêt.",
            answeredAt: m(30)),
  // Une demande dont la réponse viendra après l’instant regardé.
  FeedEvent(at: m(100), project: "/carnet", session: "c",
            kind: .prompt(text: "Indexe", first: true, worked: 600, ongoing: false), outcome: "C’est indexé.",
            answeredAt: m(110)),
  FeedEvent(at: m(20), project: "/site", session: "b",
            kind: .prompt(text: "<task-notification>…", first: true, worked: 1200, ongoing: false)),
  FeedEvent(at: m(60), project: "/site", session: "b",
            kind: .prompt(text: "Refais la grille", first: false, worked: 3600, ongoing: true)),
]

@Test func `a moment says what each busy project was doing, working first`() {
  let moment = ThreadMoment.at(m(38), timeline: timeline, feed: feed)
  #expect(moment.seance == span(10, 50))
  #expect(moment.drift)
  #expect(moment.lanes == [
    ThreadMoment.Lane(key: "/site", state: .working(since: m(20)), request: .taskNotification, outcome: nil),
    ThreadMoment.Lane(key: "/crm", state: .waiting(since: m(30)), request: .request("Écris l’export"),
                      outcome: "## Export\n\nL’export est prêt."),
  ])
  // Un projet sans rien à cet instant n’y est pas.
  #expect(!moment.lanes.contains { $0.key == "/carnet" })
}

@Test func `a quiet moment is empty`() {
  let moment = ThreadMoment.at(m(-200), timeline: timeline, feed: feed)
  #expect(moment.lanes.isEmpty && moment.seance == nil && !moment.drift)
}

@Test func `the thread summary names where the agents went`() {
  #expect(AtelierText.threadSummary([("Site DELTA", 4200), ("La Ruche", 1920), ("Carnet", 300)])
          == "Aujourd’hui, surtout Site DELTA (1\u{202F}h\u{202F}10), puis La Ruche (32\u{202F}min).")
  #expect(AtelierText.threadSummary([("Site DELTA", 4200)])
          == "Un seul projet aujourd’hui : Site DELTA (1\u{202F}h\u{202F}10).")
  #expect(AtelierText.threadSummary([("Site DELTA", 4200), ("Carnet", 0)])
          == "Un seul projet au travail aujourd’hui : Site DELTA (1\u{202F}h\u{202F}10).")
  // Moins d’une minute d’agents : rien à dire.
  #expect(AtelierText.threadSummary([("Site DELTA", 20)]) == nil)
  #expect(AtelierText.threadSummary([]) == nil)
}

@Test func `thread texts read as French`() {
  #expect(AtelierText.prompt(.request("Propose trois grilles pour l’accueil de la boutique en ligne du client"))
          == "Propose trois grilles pour l’accueil de la boutique en ligne du client")
  // Au-delà de 80 caractères, coupé sur un mot.
  #expect(AtelierText.prompt(.request(String(repeating: "grille ", count: 20)))?.hasSuffix("grille…") == true)
  #expect(AtelierText.prompt(.command("/review")) == "/review")
  #expect(AtelierText.prompt(.taskNotification) == "tâche de fond terminée")
  #expect(AtelierText.prompt(.automatic) == "message de Claude Code")
  #expect(AtelierText.prompt(.none) == nil)
  #expect(AtelierText.momentState(.working(since: m(20)), calendar: paris) == "au travail depuis 9\u{202F}h\u{202F}20")
  #expect(AtelierText.momentState(.waiting(since: m(30)), calendar: paris) == "t’attend depuis 9\u{202F}h\u{202F}30")
  let fold = ThreadScale.Fold(shown: span(-480, -60), quiet: span(-509, -10))
  #expect(AtelierText.fold(fold, calendar: paris) == "Aucun agent au travail de 0\u{202F}h\u{202F}31 à 8\u{202F}h\u{202F}50")
  #expect(AtelierText.span(from: m(0), to: m(107), calendar: paris) == "9\u{202F}h – 10\u{202F}h\u{202F}47")
  #expect(AtelierText.span(from: m(0), to: m(0.5), calendar: paris) == "9\u{202F}h")
}

@Test func `an episode's details count what happened, neutrally`() {
  func event(_ kind: FeedEvent.Kind) -> FeedEvent { FeedEvent(at: m(0), project: "/site", session: "s", kind: kind) }
  let prompt = event(.prompt(text: "Fais-le", first: false, worked: 60, ongoing: false))
  let episode = DayEpisode(kind: .exchanges, project: "/site",
                           events: [prompt, prompt, event(.question), event(.permission(tool: "AskUserQuestion")),
                                    event(.permission(tool: "Bash"))], start: m(0), end: m(10))
  // `AskUserQuestion` est une question, pas une autorisation.
  #expect(episode.questions == 2 && episode.permissions == 1)
  #expect(AtelierText.episodeCounts(episode) == "2 échanges · 2 questions · 1 autorisation")
  let single = DayEpisode(kind: .exchanges, project: "/site", events: [prompt], start: m(0), end: m(1))
  #expect(AtelierText.episodeCounts(single) == nil)
}

@Test func `the probe says the request of a working project, the answer of a waiting one`() {
  let working = ThreadMoment.Lane(key: "/site", state: .working(since: m(0)), request: .command("/review"), outcome: nil)
  #expect(AtelierText.momentDetail(working) == "/review")
  let waiting = ThreadMoment.Lane(key: "/crm", state: .waiting(since: m(0)), request: .request("Exporte"),
                                  outcome: "## Export\n\nL’export est prêt.")
  #expect(AtelierText.momentDetail(waiting) == "L’export est prêt.")
  // Sans réponse lisible, la demande.
  let silent = ThreadMoment.Lane(key: "/crm", state: .waiting(since: m(0)), request: .request("Exporte"), outcome: nil)
  #expect(AtelierText.momentDetail(silent) == "Exporte")
}

@Test func `an instant inside a fold reads as the fold, its edges as hours`() {
  let fold = ThreadScale.Fold(shown: span(-480, -60), quiet: span(-509, -10))
  let scale = ThreadScale(range: span(-540, 120), folds: [fold])
  #expect(scale.fold(containing: m(-300)) == fold)
  #expect(scale.fold(containing: m(-480)) == nil)
  #expect(scale.fold(containing: m(30)) == nil)
}

@Test func `episode titles and unfolded exchanges read as French`() {
  func event(_ kind: FeedEvent.Kind) -> FeedEvent { FeedEvent(at: m(0), project: "/site", session: "s", kind: kind) }
  let notification = event(.prompt(text: "<task-notification>…", first: false, worked: 600, ongoing: false))
  let typed = event(.prompt(text: "Garde la deuxième", first: false, worked: 20, ongoing: false))
  let episode = DayEpisode(kind: .exchanges, project: "/site", events: [notification, typed], start: m(0), end: m(11))
  #expect(AtelierText.episodeTitle(episode) == "Garde la deuxième")
  let alone = DayEpisode(kind: .exchanges, project: "/site", events: [event(.question)], start: m(0), end: m(0))
  #expect(AtelierText.episodeTitle(alone) == "l’agent te pose une question")
  #expect(AtelierText.exchangeLine(notification) == ("tâche de fond terminée", "10\u{202F}min"))
  #expect(AtelierText.exchangeLine(typed) == ("Garde la deuxième", "<\u{202F}1\u{202F}min"))
  #expect(AtelierText.exchangeLine(event(.prompt(text: nil, first: false, worked: 0, ongoing: true)))
          == ("une demande", "en cours"))
  #expect(AtelierText.exchangeLine(event(.permission(tool: "AskUserQuestion"))) == ("l’agent te pose une question", nil))
  #expect(AtelierText.exchangeLine(event(.permission(tool: "Bash"))) == ("l’agent demande une autorisation · Bash", nil))
  #expect(AtelierText.olderEpisodes(3, expanded: false) == "Voir les 3 plus anciennes")
  #expect(AtelierText.olderEpisodes(1, expanded: false) == "Voir la plus ancienne")
  #expect(AtelierText.olderEpisodes(3, expanded: true) == "Masquer les plus anciennes")
}

@Test func `an answer given later is not read at an earlier instant`() {
  let timeline = DayTimeline(period: span(0, 120), lanes: [
    ProjectLane(key: "/carnet", working: [span(100, 102)], waiting: [span(102, 104)], workingNow: false, waitingNow: false),
  ], seances: [], drift: [])
  // L’agent attend une autorisation à 103 ; il ne répondra qu’à 110.
  let moment = ThreadMoment.at(m(103), timeline: timeline, feed: feed)
  #expect(moment.lanes == [ThreadMoment.Lane(key: "/carnet", state: .waiting(since: m(102)), request: .request("Indexe"),
                                             outcome: nil)])
}

@Test func `a project that worked since its wait began waits since that work`() {
  // Une session attend depuis 10 ; une autre du même projet a travaillé de 40 à 60 : à 70, l’attente part de 60.
  let timeline = DayTimeline(period: span(0, 120), lanes: [
    ProjectLane(key: "/site", working: [span(0, 10), span(40, 60)], waiting: [span(10, 120)], workingNow: false,
                waitingNow: true),
  ], seances: [], drift: [])
  let moment = ThreadMoment.at(m(70), timeline: timeline, feed: [])
  #expect(moment.lanes.map(\.state) == [.waiting(since: m(60))])
}

@Test func `a crowded probe keeps one line per waiting project`() {
  let lane = { (key: String, state: ThreadMoment.State) in
    ThreadMoment.Lane(key: key, state: state, request: .none, outcome: nil)
  }
  let few = ThreadMoment(at: m(0), seance: nil, drift: false, lanes: [lane("/a", .waiting(since: m(0)))])
  #expect(few.showsDetail(few.lanes[0]))
  let many = ThreadMoment(at: m(0), seance: nil, drift: false,
                          lanes: [lane("/a", .working(since: m(0)))] + (1...3).map { lane("/w\($0)", .waiting(since: m(0))) })
  #expect(many.showsDetail(many.lanes[0]))
  #expect(!many.showsDetail(many.lanes[1]))
}
