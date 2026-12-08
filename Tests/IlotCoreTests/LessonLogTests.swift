import Foundation
import Testing
@testable import IlotCore

private func lessonEntry(_ text: String? = "Écrire le titre en dernier.", at day: Date = loopDate(12, 8)) -> LessonEntry {
  LessonEntry(lesson: CycleLesson(cycle: 12, text: text, date: day), project: "Lettre du jeudi",
              playbook: "Lettre du jeudi")
}

@Suite("Les leçons écrites dans la base, un fichier par mois")
struct LessonLogTests {
  @Test func `la section suit le format de la spec`() {
    #expect(LessonLog.section(lessonEntry(), calendar: loopCalendar) == """
      ## 8 décembre 2026 · Lettre du jeudi, cycle 12
      Ce que je retiens : Écrire le titre en dernier.
      Playbook : Lettre du jeudi
      """)
  }

  @Test func `« Rien à retenir » s’écrit aussi`() {
    #expect(LessonLog.section(lessonEntry(nil, at: loopDate(4, 1, year: 2027)), calendar: loopCalendar) == """
      ## 1er avril 2027 · Lettre du jeudi, cycle 12
      Rien à retenir.
      Playbook : Lettre du jeudi
      """)
  }

  @Test func `une leçon sur plusieurs lignes ne casse pas le fichier`() {
    let section = LessonLog.section(lessonEntry("Deux choses :\n\n## pas un titre\n- relire à voix haute"),
                                    calendar: loopCalendar)
    #expect(section == """
      ## 8 décembre 2026 · Lettre du jeudi, cycle 12
      Ce que je retiens : Deux choses :
      \\## pas un titre
      - relire à voix haute
      Playbook : Lettre du jeudi
      """)
  }

  @Test func `le fichier du mois, son titre et le message du commit`() {
    #expect(LessonLog.relativePath(for: loopDate(12, 8), calendar: loopCalendar) == "lecons/2026-12.md")
    #expect(LessonLog.title(for: loopDate(12, 8), calendar: loopCalendar) == "# Leçons de décembre 2026")
    #expect(LessonLog.title(for: loopDate(4, 2, year: 2027), calendar: loopCalendar) == "# Leçons d’avril 2027")
    #expect(LessonLog.commitMessage(lessonEntry()) == "Leçon : Lettre du jeudi, cycle 12")
  }

  @Test func `les leçons s’ajoutent au fichier du mois, créé avec son titre s’il manque`() throws {
    let base = CompanyBase(root: try scratchFolder("base"))
    try base.prepare()
    let path = try LessonLog.append(lessonEntry(), to: base, calendar: loopCalendar)
    try LessonLog.append(lessonEntry(nil, at: loopDate(12, 17)), to: base, calendar: loopCalendar)
    #expect(path == "lecons/2026-12.md")
    #expect(try String(contentsOf: base.root.appendingPathComponent(path), encoding: .utf8) == """
      # Leçons de décembre 2026

      ## 8 décembre 2026 · Lettre du jeudi, cycle 12
      Ce que je retiens : Écrire le titre en dernier.
      Playbook : Lettre du jeudi

      ## 17 décembre 2026 · Lettre du jeudi, cycle 12
      Rien à retenir.
      Playbook : Lettre du jeudi

      """)
  }

  @Test func `la leçon est écrite puis commitée, d’elle seule`() throws {
    let sandbox = try GitSandbox(repository: false)
    let outcome = LessonLog.record(lessonEntry(), in: CompanyBase(root: sandbox.root), git: sandbox.base,
                                   calendar: loopCalendar)
    #expect(outcome == .committed)
    #expect(try sandbox.git("log", "-1", "--format=%s") == "Leçon : Lettre du jeudi, cycle 12")
    #expect(try sandbox.git("show", "--name-only", "--format=", "HEAD") == "lecons/2026-12.md")
  }

  @Test func `une écriture ratée le dit, sans rien lever`() throws {
    let root = try scratchFolder("base")
    // Un fichier occupe la place du dossier des leçons.
    try Data("pas un dossier".utf8).write(to: root.appendingPathComponent("lecons"))
    let git = BaseGit(root: root, executable: URL(fileURLWithPath: "/chemin/introuvable/git"))
    #expect(LessonLog.record(lessonEntry(), in: CompanyBase(root: root), git: git, calendar: loopCalendar) == .notWritten)
  }

  @Test func `l’entrée prend les noms lus par la personne`() {
    let entry = LessonEntry(CycleLesson(cycle: 3, text: nil, date: loopDate(12, 8)), project: "DELTA", in: letter)
    #expect(entry.playbook == "Lettre du jeudi")
    #expect(entry.project == "DELTA")
  }
}
