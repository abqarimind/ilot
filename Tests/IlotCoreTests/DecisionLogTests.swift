import Foundation
import Testing
@testable import IlotCore

private var paris: Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
  paris.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

private func entry(reason: String? = "Le territoire « artisan exigeant » tient sur les trois écrans.",
                   at day: Date = date(2026, 12, 8, 10, 42)) -> DecisionEntry {
  DecisionEntry(
    decision: GateDecision(playbook: "marque", stage: "plateforme", cycle: 2, verdict: "Validé", advanced: true,
                           reason: reason, date: day),
    project: "La Ruche", stage: "Plateforme", playbook: "Marque")
}

@Suite("Les décisions écrites dans la base, un fichier par mois")
struct DecisionLogTests {
  @Test func `la section suit le format de la spec, heure à la française`() {
    #expect(DecisionLog.section(entry(), calendar: paris) == """
      ## 8 décembre 2026, 10\u{202F}h\u{202F}42 · La Ruche › Plateforme
      Verdict : Validé
      Motif : Le territoire « artisan exigeant » tient sur les trois écrans.
      Cycle : 2 · Playbook : Marque
      """)
  }

  @Test func `sans motif, la ligne du motif n’est pas écrite ; le premier du mois se dit « 1er »`() {
    let section = DecisionLog.section(entry(reason: nil, at: date(2027, 4, 1, 9, 0)), calendar: paris)
    #expect(section == """
      ## 1er avril 2027, 9\u{202F}h · La Ruche › Plateforme
      Verdict : Validé
      Cycle : 2 · Playbook : Marque
      """)
    #expect(!DecisionLog.section(entry(reason: "  "), calendar: paris).contains("Motif"))
  }

  @Test func `le fichier du mois et son titre, avec l’élision devant une voyelle`() {
    #expect(DecisionLog.relativePath(for: date(2026, 12, 8, 10, 42), calendar: paris) == "decisions/2026-12.md")
    #expect(DecisionLog.relativePath(for: date(2027, 3, 1, 0, 30), calendar: paris) == "decisions/2027-03.md")
    #expect(DecisionLog.title(for: date(2026, 12, 8, 10, 42), calendar: paris) == "# Décisions de décembre 2026")
    #expect(DecisionLog.title(for: date(2027, 4, 2, 10, 0), calendar: paris) == "# Décisions d’avril 2027")
    #expect(DecisionLog.title(for: date(2027, 8, 2, 10, 0), calendar: paris) == "# Décisions d’août 2027")
    #expect(DecisionLog.title(for: date(2027, 10, 2, 10, 0), calendar: paris) == "# Décisions d’octobre 2027")
  }

  @Test func `le message du commit nomme le projet, l’étape et le verdict`() {
    #expect(DecisionLog.commitMessage(entry()) == "Décision : La Ruche › Plateforme, Validé")
  }

  @Test func `les décisions s’ajoutent au fichier du mois, créé avec son titre s’il manque`() throws {
    let base = CompanyBase(root: try scratchFolder("base"))
    try base.prepare()
    let path = try DecisionLog.append(entry(), to: base, calendar: paris)
    #expect(path == "decisions/2026-12.md")
    try DecisionLog.append(entry(reason: nil, at: date(2026, 12, 9, 17, 5)), to: base, calendar: paris)
    let text = try String(contentsOf: base.root.appendingPathComponent(path), encoding: .utf8)
    #expect(text == """
      # Décisions de décembre 2026

      ## 8 décembre 2026, 10\u{202F}h\u{202F}42 · La Ruche › Plateforme
      Verdict : Validé
      Motif : Le territoire « artisan exigeant » tient sur les trois écrans.
      Cycle : 2 · Playbook : Marque

      ## 9 décembre 2026, 17\u{202F}h\u{202F}05 · La Ruche › Plateforme
      Verdict : Validé
      Cycle : 2 · Playbook : Marque

      """)
  }

  @Test func `un fichier du mois écrit à la main est complété, jamais réécrit`() throws {
    let base = CompanyBase(root: try scratchFolder("base"))
    try base.prepare()
    let file = base.decisions.appendingPathComponent("2026-12.md")
    try Data("# Mes décisions\nUne note sans retour à la ligne".utf8).write(to: file)
    try DecisionLog.append(entry(), to: base, calendar: paris)
    let text = try String(contentsOf: file, encoding: .utf8)
    #expect(text.hasPrefix("# Mes décisions\nUne note sans retour à la ligne\n\n## 8 décembre 2026"))
  }

  @Test func `une décision prise dans l’Atelier apparaît dans decisions avec son commit`() throws {
    let sandbox = try GitSandbox(repository: false)
    let base = CompanyBase(root: sandbox.root)
    let outcome = DecisionLog.record(entry(), in: base, git: sandbox.base, calendar: paris)
    #expect(outcome == .committed)
    #expect(try sandbox.git("log", "-1", "--format=%s") == "Décision : La Ruche › Plateforme, Validé")
    #expect(try sandbox.git("show", "--name-only", "--format=", "HEAD") == "decisions/2026-12.md")
  }

  @Test func `sans git, la décision est écrite quand même`() throws {
    let root = try scratchFolder("base")
    let base = CompanyBase(root: root)
    let git = BaseGit(root: root, executable: URL(fileURLWithPath: "/chemin/introuvable/git"))
    #expect(DecisionLog.record(entry(), in: base, git: git, calendar: paris) == .writtenWithoutHistory(.unavailable))
    #expect(FileManager.default.fileExists(atPath: base.decisions.appendingPathComponent("2026-12.md").path))
  }

  @Test func `l’entrée prend les titres de l’étape et du playbook suivis`() throws {
    let playbook = Playbook.development
    let stage = try #require(playbook.stages.dropFirst().first)
    let decision = GateDecision(playbook: playbook.id, stage: stage.id, cycle: 3, verdict: "Validé", advanced: true,
                                reason: nil, date: date(2026, 12, 8, 10, 42))
    let entry = DecisionEntry(decision, project: "DELTA", in: playbook)
    #expect(entry.stage == stage.title)
    #expect(entry.playbook == playbook.title)
    #expect(entry.project == "DELTA")
    let lost = GateDecision(playbook: playbook.id, stage: "disparue", cycle: 1, verdict: "Validé", advanced: true,
                            reason: nil, date: date(2026, 12, 8, 10, 42))
    #expect(DecisionEntry(lost, project: "DELTA", in: playbook).stage == "disparue")
  }
}

