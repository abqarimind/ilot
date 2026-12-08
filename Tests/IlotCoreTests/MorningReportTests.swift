import Foundation
import Testing
@testable import IlotCore

/// Mardi 8 décembre 2026, 9 h, à Paris ; le dernier rapport date d’hier, 9 h.
private let now = loopDate(12, 8, 9)
private let since = loopDate(12, 7, 9)

/// La lettre du jeudi, rythme proposé par le playbook, cycle 12 commencé jeudi 3, leçon du cycle 11 notée.
private func lettre(step: String = "redaction", _ change: (inout ProjectCard) -> Void = { _ in }) -> ProjectCard {
  var card = letterCard(step: step)
  card.cycleStartedAt = loopDate(12, 3)
  card.lastLesson = CycleLesson(cycle: 11, text: "Écrire le titre en dernier.", date: loopDate(12, 3))
  change(&card)
  return card
}

private func signals(_ card: ProjectCard, file: StageFile? = nil, lastActivity: Date? = loopDate(12, 7, 18),
                     playbook: Playbook? = letter) -> ProjectSignals {
  ProjectSignals(card: card, playbook: playbook, lastActivity: lastActivity, stageFile: file)
}

private func report(_ projects: [ProjectSignals], records: [ActivityRecord] = []) -> MorningReport? {
  MorningReport.make(projects: projects, records: records, since: since, now: now, calendar: loopCalendar,
                     blockedDelay: Preferences.defaultBlockedDelay)
}

private func lines(_ card: ProjectCard, file: StageFile? = nil, lastActivity: Date? = loopDate(12, 7, 18),
                   records: [ActivityRecord] = []) -> [String] {
  let loop = report([signals(card, file: file, lastActivity: lastActivity)], records: records)?.loops.first
  return loop.map { [$0.heading] + $0.lines } ?? []
}

@Suite("Le rapport du matin : trois lignes par boucle")
struct MorningReportTests {
  @Test func `trois lignes par boucle, même quand rien ne s’est passé`() {
    #expect(lines(lettre()) == [
      "Lettre du jeudi · en forme",
      "Cycle 12, étape Rédaction (1 sur 2)",
      "Rien depuis le dernier rapport",
      "Prochaine échéance jeudi",
    ])
  }

  @Test func `ce qui s’est passé depuis le dernier rapport : fichier, décision, sessions et leur durée`() {
    let root = "/u/lettre"
    let decision = GateDecision(playbook: "lettre", stage: "envoi", cycle: 11, verdict: "Envoyé", advanced: true,
                                reason: nil, date: loopDate(12, 7, 11))
    let records = [
      // Avant le dernier rapport, ou dans un autre projet : ignorés.
      ActivityRecord(at: loopDate(12, 6, 14), kind: .prompt, session: "vieux", cwd: root),
      ActivityRecord(at: loopDate(12, 6, 15), kind: .stop, session: "vieux", cwd: root),
      ActivityRecord(at: loopDate(12, 7, 14), kind: .prompt, session: "ailleurs", cwd: "/u/autre"),
      ActivityRecord(at: loopDate(12, 7, 15), kind: .stop, session: "ailleurs", cwd: "/u/autre"),
      GateRecord.record(decision, root: "/u/autre"),
      // Depuis : une décision et deux sessions, 42 min et 28 min d’agent.
      GateRecord.record(decision, root: root),
      ActivityRecord(at: loopDate(12, 7, 16), kind: .prompt, session: "a", cwd: root),
      ActivityRecord(at: loopDate(12, 7, 16).addingTimeInterval(42 * 60), kind: .stop, session: "a", cwd: root),
      ActivityRecord(at: loopDate(12, 7, 18), kind: .prompt, session: "b", cwd: root + "/docs"),
      ActivityRecord(at: loopDate(12, 7, 18).addingTimeInterval(28 * 60), kind: .stop, session: "b", cwd: root + "/docs"),
    ]
    let file = StageFile(name: "brouillon.md", modified: loopDate(12, 7, 18).addingTimeInterval(1800))
    let loop = MorningReport.make(projects: [signals(lettre(), file: file)], records: records, since: since, now: now,
                                  calendar: loopCalendar, blockedDelay: Preferences.defaultBlockedDelay,
                                  projectKey: { $0.hasPrefix(root) ? root : $0 })?.loops.first
    #expect(loop?.lines[1] == "Depuis hier : brouillon.md écrit, décision « Envoyé » sur Envoi, 2 sessions (1\u{202F}h\u{202F}10)")
    // Deux décisions, une seule session courte.
    let two = [GateRecord.record(decision, root: root), GateRecord.record(decision, root: root),
               ActivityRecord(at: loopDate(12, 7, 16), kind: .prompt, session: "a", cwd: root),
               ActivityRecord(at: loopDate(12, 7, 16).addingTimeInterval(20), kind: .stop, session: "a", cwd: root)]
    #expect(lines(lettre(), records: two)[2] == "Depuis hier : 2 décisions, 1 session")
  }

  @Test func `la troisième ligne : le geste attendu, d’après la santé de la boucle`() {
    // Le brouillon est là depuis hier soir : à décider, sans être bloquée.
    let fresh = StageFile(name: "brouillon.md", modified: loopDate(12, 7, 20))
    #expect(lines(lettre(), file: fresh)[3] == "Ta décision est attendue avant jeudi")
    let old = StageFile(name: "brouillon.md", modified: loopDate(12, 5, 10))
    #expect(lines(lettre(), file: old) == [
      "Lettre du jeudi · bloquée",
      "Cycle 12, étape Rédaction (1 sur 2)",
      "Rien depuis le dernier rapport",
      "Ta décision sur brouillon.md attend depuis samedi",
    ])
    let late = lettre { $0.setRhythm(.weekly(weekday: 2), at: loopDate(11, 30)) }
    #expect(lines(late)[0] == "Lettre du jeudi · en retard")
    #expect(lines(late)[3] == "Termine le cycle 12 : le cycle d’hier n’a pas commencé")
    #expect(lines(lettre(), lastActivity: loopDate(11, 29)) == [
      "Lettre du jeudi · muette",
      "Cycle 12, étape Rédaction (1 sur 2)",
      "Rien depuis 9 jours",
      "Relance-la ou retire-lui son rythme",
    ])
    let noLesson = lettre { $0.lastLesson = nil }
    #expect(lines(noLesson)[0] == "Lettre du jeudi · sans leçon")
    #expect(lines(noLesson)[3] == "Le cycle 11 s’est fermé sans leçon")
    let dueToday = lettre { $0.setRhythm(.weekly(weekday: 3), at: loopDate(12, 1)) }
    #expect(lines(dueToday, file: fresh)[3] == "Ta décision est attendue aujourd’hui")
  }

  @Test func `une fiche sans étape dit seulement son cycle`() {
    #expect(lines(lettre { $0.step = nil })[1] == "Cycle 12")
  }

  @Test func `seules les boucles y sont, de la plus grave à la moins grave ; sans boucle, pas de rapport`() throws {
    var projet = letterCard()
    projet.root = "/u/site"
    projet.name = "Site DELTA"
    projet.setRhythm(nil, at: now)
    var veille = lettre()
    veille.root = "/u/veille"
    veille.name = "Veille DELTA"
    let blocked = StageFile(name: "brouillon.md", modified: loopDate(12, 5, 10))
    let made = try #require(report([signals(lettre()), signals(projet), signals(veille, file: blocked)]))
    #expect(made.loops.map(\.name) == ["Veille DELTA", "Lettre du jeudi"])
    #expect(made.loops.map(\.root) == ["/u/veille", "/u/lettre"])
    #expect(report([signals(projet)]) == nil)
    #expect(report([]) == nil)
  }

  @Test func `le rapport en Markdown, pour la base`() throws {
    let made = try #require(report([signals(lettre()), signals(lettre(), lastActivity: loopDate(11, 29)).renamed("Veille")]))
    #expect(made.markdown(calendar: loopCalendar) == """
      # Rapport du matin du 8 décembre 2026

      ## Veille · muette
      Cycle 12, étape Rédaction (1 sur 2)
      Rien depuis 9 jours
      Relance-la ou retire-lui son rythme

      ## Lettre du jeudi · en forme
      Cycle 12, étape Rédaction (1 sur 2)
      Rien depuis le dernier rapport
      Prochaine échéance jeudi

      """)
    #expect(MorningReport.relativePath(for: now, calendar: loopCalendar) == "rapports/2026-12-08.md")
    #expect(MorningReport.commitMessage(for: now, calendar: loopCalendar) == "Rapport du matin du 8 décembre")
    #expect(MorningReport.commitMessage(for: loopDate(1, 1, year: 2027), calendar: loopCalendar)
      == "Rapport du matin du 1er janvier")
    #expect(MorningReport.dayKey(now, calendar: loopCalendar) == "2026-12-08")
  }

  @Test func `depuis le dernier rapport : la date du dernier fichier, sinon 24 h`() {
    let calendar = loopCalendar
    func from(_ reports: [String: Date]) -> Date {
      MorningReport.since(reports: reports, now: now, calendar: calendar)
    }
    #expect(from([:]) == now.addingTimeInterval(-86_400))
    // Écrit le jour de son nom : depuis l’heure où il a été écrit.
    #expect(from(["2026-12-07.md": loopDate(12, 7, 9), "2026-12-04.md": loopDate(12, 4, 8), "notes.md": now])
      == loopDate(12, 7, 9))
    // Recopié depuis (une autre machine, un checkout) : depuis le début de son jour.
    #expect(from(["2026-12-05.md": loopDate(12, 8, 8)]) == loopDay(12, 5))
    // Le rapport du jour ne compte pas : le rapport d’aujourd’hui raconte depuis celui d’avant.
    #expect(from(["2026-12-08.md": loopDate(12, 8, 8), "2026-12-06.md": loopDate(12, 6, 8)]) == loopDate(12, 6, 8))
    // Au plus une semaine en arrière.
    #expect(from(["2026-10-01.md": loopDate(10, 1, 8)]) == loopDay(12, 1))
  }

  @Test func `écrit une fois par jour dans la base, commité, jamais réécrit`() throws {
    let sandbox = try GitSandbox(repository: false)
    let base = CompanyBase(root: sandbox.root)
    let made = try #require(report([signals(lettre())]))
    #expect(MorningReport.write(made, to: base, git: sandbox.base, calendar: loopCalendar) == .committed)
    let url = base.root.appendingPathComponent("rapports/2026-12-08.md")
    #expect(try String(contentsOf: url, encoding: .utf8) == made.markdown(calendar: loopCalendar))
    #expect(try sandbox.git("log", "-1", "--format=%s") == "Rapport du matin du 8 décembre")
    #expect(try sandbox.git("show", "--name-only", "--format=", "HEAD") == "rapports/2026-12-08.md")
    // Un second calcul le même jour ne touche à rien.
    try Data("corrigé à la main\n".utf8).write(to: url)
    let other = try #require(report([signals(lettre(), lastActivity: loopDate(11, 29))]))
    #expect(MorningReport.write(other, to: base, git: sandbox.base, calendar: loopCalendar) == .unchanged)
    #expect(try String(contentsOf: url, encoding: .utf8) == "corrigé à la main\n")
    #expect(MorningReport.exists(for: now, in: base, calendar: loopCalendar))
    #expect(!MorningReport.exists(for: loopDate(12, 9), in: base, calendar: loopCalendar))
    #expect(MorningReport.since(in: base, now: loopDate(12, 9, 9), calendar: loopCalendar) <= loopDate(12, 9, 9))
  }
}

private extension ProjectSignals {
  func renamed(_ name: String) -> ProjectSignals {
    var copy = self
    copy.card.name = name
    copy.card.root = "/u/" + name.lowercased()
    return copy
  }
}
