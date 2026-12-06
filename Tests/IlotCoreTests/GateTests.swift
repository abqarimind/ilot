import Foundation
import Testing
@testable import IlotCore

private let paris: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  return calendar
}()

/// Lundi 7 décembre 2026, à l’heure dite.
private func paris(_ hour: Int, _ minute: Int = 0, day: Int = 7) -> Date {
  paris.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

/// Un playbook inventé qui utilise toutes les clés de la porte.
private let edition = Playbook(id: "edition", title: "Édition", source: "Atelier Démo", stages: [
  PlaybookStage(id: "sommaire", title: "Sommaire", artifacts: ["sommaire.md"], exit: "Le sommaire est validé.",
                prompt: "Propose le sommaire."),
  PlaybookStage(id: "controle", title: "Contrôle", artifacts: ["qa.md"], exit: "Chaque page est prête.",
                prompt: "Contrôle chaque page.\nNote ce qui manque.", decider: "La directrice de création",
                verdicts: [Verdict(label: "Validé", advances: true), Verdict(label: "Validé avec réserves", advances: true),
                           Verdict(label: "À corriger", advances: false), Verdict(label: "Refusé", advances: false)]),
  PlaybookStage(id: "mise-en-page", title: "Mise en page", artifacts: ["maquette.md"], exit: "",
                prompt: "Prépare la maquette.", gate: .none),
])


// MARK: Markdown

@Test func `gate keys are written only when present, just under the stage title`() throws {
  let text = edition.markdown
  let lines = text.components(separatedBy: "\n")
  let control = try #require(lines.firstIndex(of: "## Contrôle"))
  #expect(Array(lines[control...].prefix(4)) == [
    "## Contrôle",
    "décideur: La directrice de création",
    "verdicts: Validé, Validé avec réserves (suite), À corriger, Refusé",
    "fichiers: qa.md",
  ])
  let layout = try #require(lines.firstIndex(of: "## Mise en page"))
  #expect(Array(lines[layout...].prefix(3)) == ["## Mise en page", "porte: aucune", "fichiers: maquette.md"])
  // Une étape ordinaire ne dit rien de sa porte : jamais « porte: humaine », la valeur par défaut.
  let summary = try #require(lines.firstIndex(of: "## Sommaire"))
  #expect(lines[summary + 1] == "fichiers: sommaire.md")
  #expect(!text.contains("porte: humaine"))
  // Les playbooks fournis n’utilisent pas ces clés : leurs fichiers de galerie ne changent pas. Seul le modèle s’en sert.
  for playbook in Playbook.defaults + Playbook.examples {
    for key in ["porte:", "décideur:", "verdicts:"] { #expect(!playbook.markdown.contains(key)) }
  }
}

@Test func `a playbook with every gate key survives its markdown`() {
  #expect(Playbook.parse(markdown: edition.markdown, id: edition.id) == edition)
}

@Test func `gate keys written by hand are read with tolerance`() {
  let text = """
  # Édition
  ## Contrôle
  Decideur :  Le client
  verdicts: Bon, Bon mais (SUITE), , À revoir
  porte: humaine
  fichiers: qa.md
  ## Calage
  Porte: Aucune
  fichiers: calage.md
  ## Inconnue
  porte: peut-être
  verdicts: Seul (suite)
  """
  let playbook = Playbook.parse(markdown: text, id: "edition")
  let control = playbook?.stages[0]
  #expect(control?.decider == "Le client")
  #expect(control?.verdicts == [Verdict(label: "Bon", advances: true), Verdict(label: "Bon mais", advances: true),
                                Verdict(label: "À revoir", advances: false)])
  #expect(control?.gate == .human)
  #expect(playbook?.stages[1].gate == GateKind.none)
  // Une valeur inconnue garde la porte humaine ; un seul verdict, marqué ou non, fait avancer.
  #expect(playbook?.stages[2].gate == .human)
  #expect(playbook?.stages[2].verdicts == [Verdict(label: "Seul", advances: true)])
}

/// Copie figée de la règle de lecture d’avant les verdicts : seules `fichiers`, `sortie`, `prompt` (et `source` en
/// tête) sont des clés ; une ligne inconnue continue la valeur précédente, ou est ignorée s’il n’y en a pas encore.
/// Partagée avec `PlaybookToolsLaneTests`.
func olderStages(_ markdown: String) -> [(title: String, files: String, exit: String, prompt: String)] {
  var stages: [(title: String, files: String, exit: String, prompt: String)] = []
  var current: [String: String] = [:]
  var title: String?
  var lastKey: String?
  func close() {
    if let title { stages.append((title, current["fichiers"] ?? "", current["sortie"] ?? "", current["prompt"] ?? "")) }
    current = [:]
    lastKey = nil
  }
  for raw in markdown.components(separatedBy: .newlines) {
    let line = raw.trimmingCharacters(in: .whitespaces)
    if line.hasPrefix("## ") {
      close()
      title = String(line.dropFirst(3))
    } else if line.isEmpty || line.hasPrefix("# ") {
      continue
    } else if let colon = line.firstIndex(of: ":"),
              case let key = line[..<colon].lowercased().trimmingCharacters(in: .whitespaces),
              ["fichiers", "sortie", "prompt", "source"].contains(key) {
      if title != nil {
        current[key] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        lastKey = key
      }
    } else if title != nil, let lastKey {
      current[lastKey, default: ""] += "\n" + line
    }
  }
  close()
  return stages
}

@Test func `an older reader ignores the gate keys without polluting files, exit or prompt`() {
  let stages = olderStages(edition.markdown)
  #expect(stages.map(\.title) == edition.stages.map(\.title))
  for (old, stage) in zip(stages, edition.stages) {
    #expect(old.files == stage.artifacts.joined(separator: ", "))
    #expect(old.exit == stage.exit)
    #expect(old.prompt == stage.prompt)
  }
}

// MARK: Verdicts

@Test func `the first verdict advances, a suite verdict too, the others keep the stage`() {
  let verdicts = Playbook.verdicts("Validé, Validé avec réserves (suite), À corriger, Refusé")
  #expect(verdicts.map(\.label) == ["Validé", "Validé avec réserves", "À corriger", "Refusé"])
  #expect(verdicts.map(\.advances) == [true, true, false, false])
  // Le premier avance toujours, même déclaré autrement dans le code.
  let stage = PlaybookStage(id: "x", title: "X", artifacts: [], exit: "", prompt: "",
                            verdicts: [Verdict(label: "Oui", advances: false)])
  #expect(stage.verdicts.first?.advances == true)

  let start = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "edition", step: "controle")
  for (verdict, step) in zip(verdicts, ["mise-en-page", "mise-en-page", "controle", "controle"]) {
    var card = start
    let decision = card.decide(verdict, of: edition, reason: nil, at: paris(10))
    #expect(card.step == step, "\(verdict.label)")
    #expect(decision.advanced == verdict.advances && decision.stage == "controle" && decision.cycle == 1)
    #expect(card.lastDecision == decision)
    // Décider confirme l’étape : une proposition d’après les fichiers ne la déplace plus.
    #expect(!card.stepIsProposed)
  }
}

@Test func `a verdict at the last stage starts a new cycle like a passed gate`() {
  var card = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "edition", step: "mise-en-page")
  let decision = card.decide(.gatePassed, of: edition, reason: nil, at: paris(10))
  #expect(card.step == "sommaire" && card.cycle == 2)
  #expect(decision.cycle == 1 && decision.stage == "mise-en-page")
}

@Test func `without verdicts the only choice is a passed gate`() {
  #expect(edition.stages[0].choices == [Verdict(label: "Porte franchie", advances: true)])
  #expect(edition.stages[1].choices.map(\.label) == ["Validé", "Validé avec réserves", "À corriger", "Refusé"])
}

@Test func `the reason is optional, on one line and clipped`() {
  var card = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "edition", step: "controle")
  let refused = Verdict(label: "Refusé", advances: false)
  #expect(card.decide(refused, of: edition, reason: "   ", at: paris(10)).reason == nil)
  #expect(card.decide(refused, of: edition, reason: "Le logo\nmanque", at: paris(10)).reason == "Le logo manque")
  let long = card.decide(refused, of: edition, reason: String(repeating: "a", count: 400), at: paris(10)).reason
  #expect(long?.count == GateDecision.reasonLimit && long?.hasSuffix("…") == true)
}

// MARK: Fiche et journal

@Test func `a decision is journaled and read back`() throws {
  let decision = GateDecision(playbook: "edition", stage: "controle", cycle: 2, verdict: "À corriger / reprendre",
                              advanced: false, reason: "Les légendes manquent.", date: paris(10, 30))
  let line = GateRecord.record(decision, root: "/u/lune").jsonLine
  #expect(line.contains(#""k":"gate""#) && line.contains(#""cwd":"/u/lune""#))
  #expect(line.contains(#""x":"edition/controle/2/reste/À corriger / reprendre""#))
  let read = try #require(ActivityRecord(jsonLine: line))
  #expect(read.kind == .gate && read.cwd == "/u/lune" && read.session == nil)
  #expect(GateRecord.decision(read) == decision)
  // Un verdict n’est pas un évènement de hook : ni temps d’agents, ni attente.
  #expect(!ActivityRecord.Kind.gate.isHook)
  #expect(GateRecord.decision(ActivityRecord(at: paris(10), kind: .gate, extra: "edition/controle")) == nil)
  #expect(GateRecord.decision(ActivityRecord(at: paris(10), kind: .look, extra: "a/b/1/suite/x")) == nil)

  // Écrit puis relu dans le journal durable.
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-gate-" + UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  let log = ActivityLog(directory: folder, calendar: paris)
  try log.append([GateRecord.record(decision, root: "/u/lune")])
  #expect(log.records(on: paris(0)).compactMap(GateRecord.decision) == [decision])
}

@Test func `the last decision is kept on the card, and older cards still load`() throws {
  var card = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "edition", step: "controle")
  card.decide(Verdict(label: "À corriger", advances: false), of: edition, reason: "Les légendes.", at: paris(10))
  let again = try JSONDecoder().decode(ProjectCard.self, from: JSONEncoder().encode(card))
  #expect(again == card && again.lastDecision?.reason == "Les légendes.")
  let old = #"{"root":"/u/lune","name":"Lune","playbook":"edition","step":"controle","stepIsProposed":false}"#
  #expect(try JSONDecoder().decode(ProjectCard.self, from: Data(old.utf8)).lastDecision == nil)
  let broken = #"{"root":"/u/lune","name":"Lune","lastDecision":{"verdict":3}}"#
  let read = try JSONDecoder().decode(ProjectCard.self, from: Data(broken.utf8))
  #expect(read.lastDecision == nil && read.name == "Lune")
}

@Test func `a gate decision shows in the day feed, without its reason`() {
  let decision = GateDecision(playbook: "edition", stage: "controle", cycle: 1, verdict: "À corriger",
                              advanced: false, reason: "secret", date: paris(11))
  let records = [
    GateRecord.record(decision, root: "/u/lune/sous-dossier"),
    GateRecord.record(decision, root: "/u/lune").with(at: paris(9, day: 6)),
  ]
  let day = DateInterval(start: paris(0), end: paris(23, 59))
  let events = DayFeed.events(records: records, period: day, now: paris(12)) { $0.hasPrefix("/u/lune") ? "/u/lune" : $0 }
  #expect(events.count == 1)
  #expect(events.first?.project == "/u/lune")
  #expect(events.first?.kind == .gate(verdict: "À corriger", advanced: false))
  let line = AtelierText.feedLine(events[0], calendar: paris)
  #expect(line.text == "Porte : À corriger" && line.detail == nil)
  #expect(PlaybookText.feed(verdict: PlaybookText.gatePassed) == "Porte franchie")
  // Rien ne compte comme du temps d’agents ni comme une session.
  let stats = ActivityStats.compute(records: records, period: day, seances: [], workApps: [], now: paris(12))
  #expect(stats.projects.isEmpty)
}

// MARK: Carte de la porte

@Test func `the gate card offers the verdicts, the decider and the pending decision`() {
  var card = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "edition", step: "controle")
  let fresh = GateOptions(card: card, playbook: edition, stage: edition.stages[1], now: paris(10), calendar: paris)
  #expect(fresh.decides && fresh.asksVerdict)
  #expect(fresh.decider == "Décide : La directrice de création")
  #expect(fresh.choices.map(\.title) == ["Validé", "Validé avec réserves", "À corriger", "Refusé"])
  #expect(fresh.choices[0].help == "Décision prise : passer à « Mise en page »")
  #expect(fresh.lastDecision == nil)

  card.decide(Verdict(label: "À corriger", advances: false), of: edition, reason: "Les légendes manquent.",
              at: paris(17, 40, day: 6))
  let options = GateOptions(card: card, playbook: edition, stage: edition.stages[1], now: paris(10), calendar: paris)
  #expect(options.lastDecision == "À corriger, hier : Les légendes manquent.")
  card.lastDecision?.reason = nil
  #expect(GateOptions(card: card, playbook: edition, stage: edition.stages[1], now: paris(17, 45, day: 6),
                      calendar: paris).lastDecision == "À corriger, il y a 5\u{202F}min")
  // Une fois l’étape changée à la main, la décision d’une autre étape ne se rappelle plus.
  card.step = "sommaire"
  #expect(card.pendingDecision == nil)
}

@Test func `a stage without verdicts keeps its single button, a stage without gate just moves on`() {
  let card = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "edition", step: "sommaire", cycle: 2)
  let plain = GateOptions(card: card, playbook: edition, stage: edition.stages[0], now: paris(10), calendar: paris)
  #expect(plain.decides && !plain.asksVerdict && plain.decider == nil)
  #expect(plain.choices.map(\.title) == ["Porte franchie"])
  let last = GateOptions(card: card, playbook: edition, stage: edition.stages[2], now: paris(10), calendar: paris)
  #expect(!last.decides && !last.asksVerdict)
  #expect(last.choices.map(\.title) == ["Nouveau cycle"])
  #expect(last.choices[0].verdict.advances)
  #expect(last.choices[0].help == "Le projet repart en « Sommaire », cycle 3")
  let developmentEnd = ProjectCard(root: "/u/a", name: "a", client: nil, playbook: "developpement", step: "maintain")
  let end = GateOptions(card: developmentEnd, playbook: .development, stage: Playbook.development.stages[5],
                        now: paris(10), calendar: paris)
  #expect(end.choices.map(\.title) == ["Nouveau cycle"] && end.choices[0].verdict == .gatePassed)
  var middle = edition
  middle.stages.swapAt(1, 2)
  let next = GateOptions(card: card, playbook: middle, stage: middle.stages[1], now: paris(10), calendar: paris)
  #expect(next.choices.map(\.title) == ["Étape suivante"])
}

// MARK: Prompts

@Test func `the stage prompt names the decider and lists the verdicts`() {
  let control = PlaybookPrompt.text(project: "Lune", playbook: edition, stage: edition.stages[1])
  #expect(control.contains("Décision de sortie à préparer pour La directrice de création : Chaque page est prête."))
  #expect(control.contains("Verdicts possibles : Validé, Validé avec réserves, À corriger, Refusé."))
  #expect(!control.contains("(suite)"))
  let plain = PlaybookPrompt.text(project: "Lune", playbook: edition, stage: edition.stages[0])
  #expect(plain.contains("Décision de sortie à préparer pour moi : Le sommaire est validé.") && !plain.contains("Verdicts"))
  var layout = edition.stages[2]
  layout.exit = "Une sortie oubliée."
  layout.verdicts = [Verdict(label: "Oui", advances: true)]
  let none = PlaybookPrompt.text(project: "Lune", playbook: edition, stage: layout)
  #expect(!none.contains("Décision de sortie") && !none.contains("Verdicts"))
  #expect(none.contains("Termine en écrivant maquette.md à la racine du projet."))
}

@Test func `the authoring prompt documents the optional gate keys`() {
  let authoring = PlaybookPrompt.authoring(directory: "/dossier/playbooks")
  #expect(authoring.contains("décideur:") && authoring.contains("verdicts:") && authoring.contains("porte: aucune"))
  #expect(authoring.contains("juste sous le titre de l’étape"))
}

@Test func `the reason never reaches a prompt sent to the AI`() {
  let secret = "MOTIF-CONFIDENTIEL"
  let root = "/u/lune"
  var card = ProjectCard(root: root, name: "Lune", client: "Lune", playbook: "edition", step: "controle")
  let decision = card.decide(Verdict(label: "Refusé", advances: false), of: edition, reason: secret, at: paris(10, 5))
  let records = [
    ActivityRecord(at: paris(10), kind: .prompt, session: "s", cwd: root, text: "Relis la page 3"),
    GateRecord.record(decision, root: root),
    ActivityRecord(at: paris(10, 10), kind: .stop, session: "s", cwd: root, text: "C’est relu."),
  ]
  let day = DateInterval(start: paris(0), end: paris(23, 59))
  let facts = AtelierAI.dayFacts(records: records, period: day, now: paris(12), seances: [], live: [],
                                 projectKey: { $0 }, projectName: { _ in "Lune" }, calendar: paris)
  let dayPrompt = AtelierAI.dayPrompt(facts, calendar: paris)
  #expect(dayPrompt.contains("Relis la page 3"))
  let projectPrompt = AtelierAI.projectPrompt(card: card, sessions: [], records: records, now: paris(12),
                                              projectKey: { $0 }, calendar: paris, playbooks: [edition])
  #expect(projectPrompt.contains("Relis la page 3"))
  for prompt in [dayPrompt, projectPrompt] {
    #expect(!prompt.contains(secret))
    #expect(!prompt.contains("Refusé"))
  }
}

private extension ActivityRecord {
  func with(at date: Date) -> ActivityRecord {
    var copy = self
    copy.at = date
    return copy
  }
}
