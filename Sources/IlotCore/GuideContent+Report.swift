import Foundation

/// Le rapport du matin du guide « Tes boucles » : deux boucles inventées, calculées et écrites par `MorningReport`
/// lui-même, le jeudi 10 décembre 2026 à 8 h.
extension Guide {
  static var reportExample: String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
    calendar.firstWeekday = 2
    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
      calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? Date()
    }
    let letterRoot = "/exemple/lettre-du-jeudi"
    let watchRoot = "/exemple/veille"
    // La lettre : cycle 12 commencé jeudi dernier, le brouillon écrit hier soir après une session de 40 min.
    var letter = ProjectCard(root: letterRoot, name: "Lettre du jeudi", client: nil, playbook: "lettre",
                             step: "redaction", stepIsProposed: false, cycle: 12)
    letter.cycleStartedAt = date(3, 9)
    letter.lastLesson = CycleLesson(cycle: 11, text: nil, date: date(3, 9))
    // La veille : chaque lundi, cycle 31, plus une session depuis neuf jours.
    var watch = ProjectCard(root: watchRoot, name: "Veille concurrence", client: nil, playbook: "veille",
                            step: "collecte", stepIsProposed: false, cycle: 31)
    watch.setRhythm(.weekly(weekday: 2), at: date(7, 9))
    watch.lastLesson = CycleLesson(cycle: 30, text: nil, date: date(7, 9))
    let records = [
      ActivityRecord(at: date(9, 17), kind: .prompt, session: "a", cwd: letterRoot),
      ActivityRecord(at: date(9, 17, 40), kind: .stop, session: "a", cwd: letterRoot),
    ]
    let report = MorningReport.make(
      projects: [
        ProjectSignals(card: letter, playbook: reportLetter, lastActivity: date(9, 17, 40),
                       stageFile: StageFile(name: "brouillon.md", modified: date(9, 17, 38))),
        ProjectSignals(card: watch, playbook: reportWatch, lastActivity: date(1, 11), stageFile: nil),
      ],
      records: records, since: date(9, 8), now: date(10, 8), calendar: calendar, blockedDelay: 2 * 86_400)
    return report?.markdown(calendar: calendar) ?? ""
  }

  private static let reportLetter = Playbook.parse(markdown: headerExample + """


    ## Envoi
    fichiers: envoi.md
    sortie: La lettre est partie.
    prompt: Prépare l’envoi.
    """, id: "lettre")

  private static let reportWatch = Playbook.parse(markdown: """
    # Veille
    rythme: chaque lundi

    ## Collecte
    fichiers: collecte.md
    sortie: Les nouveautés de la semaine sont rassemblées.
    prompt: Rassemble ce qui a changé chez les concurrents.

    ## Synthèse
    fichiers: synthese.md
    sortie: La synthèse tient sur une page.
    prompt: Écris la synthèse.
    """, id: "veille")
}
