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

private func wrapper(_ result: String, error: Bool = false) throws -> Data {
  try JSONSerialization.data(withJSONObject: ["type": "result", "is_error": error, "result": result])
}

// MARK: Pont

@Test func `the text call returns the result or a clear failure`() throws {
  #expect(ClaudeBridge.text(stdout: try wrapper("Bonjour")) == .success("Bonjour"))
  #expect(ClaudeBridge.text(stdout: try wrapper("Claude AI usage limit reached|1765000000", error: true)) == .failure(.limit))
  #expect(ClaudeBridge.text(stdout: try wrapper("You've hit your limit · resets 2:20am", error: true)) == .failure(.limit))
  #expect(ClaudeBridge.text(stdout: try wrapper("Failed to authenticate: OAuth session expired", error: true)) == .failure(.auth))
  #expect(ClaudeBridge.text(stdout: try wrapper("Invalid API key · Please run /login", error: true)) == .failure(.auth))
  #expect(ClaudeBridge.text(stdout: try wrapper("Internal server error", error: true)) == .failure(.failed))
  #expect(ClaudeBridge.text(stdout: Data()) == .failure(.failed))
  #expect(ClaudeBridge.text(stdout: try JSONSerialization.data(withJSONObject: ["is_error": false])) == .failure(.unusable))
}

@Test func `every failure has a plain French message`() {
  for failure in [BridgeFailure.missingCLI, .timeout, .limit, .auth, .unusable, .failed] {
    #expect(!failure.message.isEmpty)
    #expect(!failure.message.contains("'"), "apostrophe typographique : \(failure.message)")
  }
  #expect(BridgeFailure.timeout.message.contains("60\u{202F}s"))
}

// MARK: Faire le point

private let records: [ActivityRecord] = [
  ActivityRecord(at: m(0), kind: .seanceStart, extra: ActivityRecord.timestamp(m(180))),
  ActivityRecord(at: m(0), kind: .prompt, session: "a", cwd: "/dev/crm", text: "Ajoute l’export PDF des factures"),
  ActivityRecord(at: m(30), kind: .stop, session: "a", cwd: "/dev/crm", text: "L’export fonctionne sur une page."),
  ActivityRecord(at: m(40), kind: .prompt, session: "b", cwd: "/dev/site", text: "Refais le pied de page"),
  ActivityRecord(at: m(50), kind: .permission, session: "b", cwd: "/dev/site", extra: "Bash"),
]

@Test func `day facts come from the log only`() {
  let live = [Session(id: "b", cwd: "/dev/site", phase: .waiting(.permission, since: m(50)),
                      waitingOn: Session.WaitKey(toolName: "Bash"))]
  let facts = AtelierAI.dayFacts(records: records, period: DateInterval(start: m(-540), end: m(900)), now: m(60),
                                 seances: [Seance(start: m(0), plannedEnd: m(180))], live: live,
                                 projectKey: { $0 }, projectName: { $0 == "/dev/crm" ? "ruche-crm" : "site" },
                                 calendar: paris)
  #expect(facts.projects.map(\.name) == ["ruche-crm", "site"])
  #expect(facts.projects[0].agentTime == 30 * 60)
  #expect(facts.projects[0].prompts == [AtelierAI.Line(at: m(0), text: "Ajoute l’export PDF des factures")])
  #expect(facts.projects[0].answers == [AtelierAI.Line(at: m(30), text: "L’export fonctionne sur une page.")])
  #expect(facts.projects[1].waiting == "une autorisation (Bash)")
  let prompt = AtelierAI.dayPrompt(facts, calendar: paris)
  #expect(prompt.contains("lundi 7 décembre"))
  #expect(prompt.contains("ruche-crm"))
  #expect(prompt.contains("9\u{202F}h → en cours"))
  #expect(prompt.contains("« Ajoute l’export PDF des factures »"))
  #expect(prompt.contains("« L’export fonctionne sur une page. »"))
  #expect(prompt.contains("attend : une autorisation (Bash)"))
  #expect(prompt.contains(#"{"avancé": ["…"], "bloque": ["…"], "prochains": ["…", "…", "…"]}"#))
  #expect(prompt.contains("N’invente rien"))
}

@Test func `only the live board says who waits now`() {
  // L’autorisation demandée à 9 h 50 est dans le journal, mais la session n’attend plus : rien n’attend.
  let stale = AtelierAI.dayFacts(records: records, period: DateInterval(start: m(-540), end: m(900)), now: m(60),
                                 seances: [], live: [], projectKey: { $0 }, projectName: { $0 }, calendar: paris)
  #expect(stale.projects.allSatisfy { $0.waiting == nil })
  #expect(!AtelierAI.dayPrompt(stale, calendar: paris).contains("une session attend"))
  // Une session qui travaille n’attend pas ; une question et une fin de tour, si.
  let live = [
    Session(id: "b", cwd: "/dev/site", phase: .working(since: m(55))),
    Session(id: "a", cwd: "/dev/crm", phase: .waiting(.question, since: m(58))),
  ]
  let facts = AtelierAI.dayFacts(records: records, period: DateInterval(start: m(-540), end: m(900)), now: m(60),
                                 seances: [], live: live, projectKey: { $0 }, projectName: { $0 }, calendar: paris)
  #expect(facts.projects.map(\.waiting) == ["une réponse à sa question", nil])
  let finished = [Session(id: "a", cwd: "/dev/crm", phase: .waiting(.finished, since: m(58)))]
  #expect(AtelierAI.dayFacts(records: records, period: DateInterval(start: m(-540), end: m(900)), now: m(60),
                             seances: [], live: finished, projectKey: { $0 }, projectName: { $0 },
                             calendar: paris).projects.first?.waiting == "ta relecture")
}

@Test func `a day review is parsed strictly`() throws {
  let answer = """
    Voici le point :
    ```json
    {"avancé": ["L’export PDF de ruche-crm marche sur une page."], "bloque": [],
     "prochains": ["Teste une facture de trois pages.", "Réponds à l’autorisation sur site.", "Relis le pied de page.", "En trop"]}
    ```
    """
  #expect(AtelierAI.parseDay(answer) == DayReview(
    advanced: ["L’export PDF de ruche-crm marche sur une page."], blocked: [],
    next: ["Teste une facture de trois pages.", "Réponds à l’autorisation sur site.", "Relis le pied de page."]))
  #expect(AtelierAI.parseDay(#"{"avance": ["a"], "bloque": ["b"], "prochains": ["c"]}"#)
          == DayReview(advanced: ["a"], blocked: ["b"], next: ["c"]))
  #expect(AtelierAI.parseDay(#"{"avancé": ["a"], "bloque": [], "prochains": []}"#) == nil)
  #expect(AtelierAI.parseDay(#"{"avancé": "a", "bloque": [], "prochains": ["c"]}"#) == nil)
  #expect(AtelierAI.parseDay(#"{"bloque": [], "prochains": ["c"]}"#) == nil)
  #expect(AtelierAI.parseDay("Je ne peux pas répondre.") == nil)
}

// MARK: Où on en est

@Test func `project facts carry the card, the sessions and the recent prompts`() {
  var card = ProjectCard(root: "/dev/crm", name: "ruche-crm", client: "La Ruche", nature: .evolution, playbook: "developpement", step: "build",
                         intent: "Le CRM de l’agence.")
  card.milestones = [Milestone(title: "Lot 1", done: true), Milestone(title: "Export PDF", done: false)]
  let sessions = [DesktopSession(id: "local_1", cliID: nil, folder: "/dev/crm", title: "Lot 1 CRM Ruche",
                                 createdAt: nil, lastActivityAt: m(-1440), archived: false)]
  let prompt = AtelierAI.projectPrompt(card: card, sessions: sessions,
                                       records: records, now: m(60), projectKey: { $0 }, calendar: paris)
  #expect(prompt.contains("Projet : ruche-crm"))
  #expect(prompt.contains("Client : La Ruche"))
  #expect(prompt.contains("Nature : Évolution"))
  #expect(prompt.contains("Playbook : Développement · étape en cours : Build"))
  #expect(prompt.contains("Intention : Le CRM de l’agence."))
  #expect(prompt.contains("[fait] Lot 1"))
  #expect(prompt.contains("[à faire] Export PDF"))
  #expect(prompt.contains("« Lot 1 CRM Ruche »"))
  #expect(prompt.contains("« Ajoute l’export PDF des factures »"))
  #expect(!prompt.contains("Refais le pied de page"))
  #expect(prompt.contains(#"{"etat": "…", "risques": ["…"], "jalon_suggere": "…"}"#))
}

@Test func `a project review is parsed strictly`() {
  #expect(AtelierAI.parseProject(#"{"etat": "L’export avance.", "risques": ["Pas de test multi-pages."], "jalon_suggere": "Export PDF validé"}"#)
          == ProjectReview(state: "L’export avance.", risks: ["Pas de test multi-pages."], suggestedMilestone: "Export PDF validé"))
  #expect(AtelierAI.parseProject(#"{"état": "Calme.", "risques": [], "jalon_suggere": null}"#)
          == ProjectReview(state: "Calme.", risks: [], suggestedMilestone: nil))
  #expect(AtelierAI.parseProject(#"{"etat": "Calme.", "risques": [], "jalon_suggere": ""}"#)?.suggestedMilestone == nil)
  #expect(AtelierAI.parseProject(#"{"etat": "", "risques": []}"#) == nil)
  #expect(AtelierAI.parseProject(#"{"risques": []}"#) == nil)
}

// MARK: Cache

@Test func `answers are cached per day and per project`() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-ai-\(UUID().uuidString)")
  defer { try? FileManager.default.removeItem(at: folder) }
  let cache = AICache(directory: folder, calendar: paris)
  #expect(cache.dayURL(for: m(0)).lastPathComponent == "jour-2026-12-07.json")
  let crm = cache.projectURL(root: "/Users/a/dev/la-ruche/ruche-crm", day: m(0)).lastPathComponent
  #expect(crm.hasPrefix("projet-ruchecrm-") && crm.hasSuffix("-2026-12-07.json"))
  #expect(crm != cache.projectURL(root: "/Users/a/autre/ruche-crm", day: m(0)).lastPathComponent)
  let review = DayReview(advanced: ["a"], blocked: [], next: ["b"])
  #expect(cache.load(DayReview.self, from: cache.dayURL(for: m(0))) == nil)
  try cache.save(review, at: m(30), to: cache.dayURL(for: m(0)))
  #expect(cache.load(DayReview.self, from: cache.dayURL(for: m(0))) == CachedAnswer(createdAt: m(30), value: review))
  #expect(cache.load(DayReview.self, from: cache.dayURL(for: m(1440))) == nil)
}

@Test func `cached answers older than 30 days are pruned`() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-ai-\(UUID().uuidString)")
  defer { try? FileManager.default.removeItem(at: folder) }
  let cache = AICache(directory: folder, calendar: paris)
  let review = DayReview(advanced: [], blocked: [], next: ["b"])
  let old = cache.dayURL(for: m(-31 * 1440))
  let recent = cache.dayURL(for: m(-29 * 1440))
  let project = cache.projectURL(root: "/dev/crm", day: m(-40 * 1440))
  for url in [old, recent, project] { try cache.save(review, at: m(0), to: url) }
  let stray = folder.appendingPathComponent("notes.txt")
  try Data("à garder".utf8).write(to: stray)
  #expect(cache.prune(now: m(0)) == 2)
  let left = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
  #expect(left == [recent.lastPathComponent, "notes.txt"].sorted())
  // Dossier absent : rien à faire.
  #expect(AICache(directory: folder.appendingPathComponent("absent")).prune(now: m(0)) == 0)
}
