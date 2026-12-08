import Foundation

/// Le fichier de l’étape en cours, trouvé dans le dossier du projet, et sa date de modification : depuis quand il
/// attend la décision de sa porte (voir `PlaybookDetector.stageFile`).
public struct StageFile: Equatable, Sendable {
  public var name: String
  public var modified: Date

  public init(name: String, modified: Date) {
    self.name = name
    self.modified = modified
  }
}

/// La santé d’une boucle, calculée par Îlot sans IA : son état le plus grave, la phrase qui le dit, et l’échéance du
/// cycle en cours. Une fiche sans rythme n’est pas une boucle : elle n’a pas d’état.
public struct LoopHealth: Equatable, Sendable {
  /// Du plus grave au moins grave.
  public enum State: Int, CaseIterable, Comparable, Sendable {
    /// Le fichier de l’étape existe et sa porte attend ta décision depuis plus du délai réglé.
    case blocked
    /// L’échéance du rythme est passée et le cycle n’a pas repris.
    case late
    /// Pas une session Claude Code dans son dossier depuis plus d’un rythme.
    case silent
    /// Le dernier cycle s’est fermé sans leçon.
    case lessonMissing
    /// Rien de tout cela.
    case fine

    public static func < (a: State, b: State) -> Bool { a.rawValue < b.rawValue }

    /// La boucle attend ton geste (décider, relancer le cycle) : la seule raison d’une couleur d’attente.
    public var needsYou: Bool { self == .blocked || self == .late }

    public var label: String {
      switch self {
      case .blocked: "Bloquée"
      case .late: "En retard"
      case .silent: "Muette"
      case .lessonMissing: "Sans leçon"
      case .fine: "En forme"
      }
    }
  }

  public var state: State
  /// « Ta décision sur brouillon.md attend depuis lundi ».
  public var text: String
  public var rhythm: LoopRhythm
  /// L’échéance du cycle en cours : le jour où le cycle suivant doit commencer (début du jour). Sans début de cycle
  /// connu, la prochaine date du rythme.
  public var due: Date

  public init(state: State, text: String, rhythm: LoopRhythm, due: Date) {
    self.state = state
    self.text = text
    self.rhythm = rhythm
    self.due = due
  }

  /// La boucle est due aujourd’hui, ou en retard.
  public func isDue(on now: Date, calendar: Calendar) -> Bool {
    calendar.startOfDay(for: now) >= due
  }

  /// L’état le plus grave de la boucle ; `nil` pour une fiche sans rythme ou archivée.
  ///
  /// - `playbook` : le playbook complet de la fiche (la voie est appliquée ici) ; son rythme est proposé tant que la
  ///   fiche n’en a pas choisi.
  /// - `blockedDelay` : `Preferences.blockedDelay`.
  /// - `lastActivity` : la dernière session Claude Code dans le dossier du projet, d’après le journal.
  /// - `stageFile` : le fichier de l’étape en cours, s’il existe (`PlaybookDetector.stageFile`).
  public static func assess(card: ProjectCard, playbook: Playbook?, now: Date, calendar: Calendar,
                            blockedDelay: TimeInterval, lastActivity: Date?, stageFile: StageFile?) -> LoopHealth? {
    guard let rhythm = loopRhythm(card, playbook) else { return nil }
    let all = conditions(card: card, playbook: playbook, now: now, calendar: calendar, blockedDelay: blockedDelay,
                         lastActivity: lastActivity, stageFile: stageFile)
    if let worst = all.first { return worst }
    let due = due(card, rhythm, now: now, calendar: calendar)
    return LoopHealth(state: .fine, text: LoopText.nextDue(due, now: now, calendar: calendar), rhythm: rhythm, due: due)
  }

  /// Tous les états qui s’appliquent, du plus grave au moins grave, sans « En forme ». Vide : la boucle va bien (ou
  /// n’en est pas une).
  public static func conditions(card: ProjectCard, playbook: Playbook?, now: Date, calendar: Calendar,
                                blockedDelay: TimeInterval, lastActivity: Date?,
                                stageFile: StageFile?) -> [LoopHealth] {
    guard let rhythm = loopRhythm(card, playbook), let playbook else { return [] }
    let due = due(card, rhythm, now: now, calendar: calendar)
    var found: [LoopHealth] = []
    func add(_ state: State, _ text: String) {
      found.append(LoopHealth(state: state, text: text, rhythm: rhythm, due: due))
    }
    if let file = waitingGate(card: card, playbook: playbook, stageFile: stageFile)?.file,
       now.timeIntervalSince(file.modified) > blockedDelay {
      add(.blocked, LoopText.blocked(file: file.name, since: file.modified, now: now, calendar: calendar))
    }
    if card.cycleStartedAt != nil, calendar.startOfDay(for: now) > due {
      add(.late, LoopText.late(due, now: now, calendar: calendar))
    }
    if rhythm.isSilent(since: lastActivity, now: now, calendar: calendar) {
      add(.silent, LoopText.silent(since: lastActivity, now: now, calendar: calendar))
    }
    if let cycle = card.cycleClosedWithoutLesson {
      add(.lessonMissing, LoopText.lessonMissing(cycle: cycle))
    }
    return found
  }

  /// La porte de l’étape en cours attend une décision : le fichier de l’étape est là, déposé depuis le début du
  /// cycle, et la décision revient à une personne. Sans délai : « Bloquée » ajoute le délai réglé ; « Ce qui t’attend »
  /// la montre dès le dépôt. Vaut pour tout projet, boucle ou non ; `nil` pour une archive.
  public static func waitingGate(card: ProjectCard, playbook: Playbook?,
                                 stageFile: StageFile?) -> (stage: PlaybookStage, file: StageFile)? {
    guard !card.archived, let playbook, let file = stageFile else { return nil }
    let followed = card.following(playbook)
    guard let stage = followed.stage, stage.gate == .human,
          // Une boucle réécrit les mêmes fichiers : celui d’avant le début du cycle est celui du cycle d’avant.
          file.modified >= card.cycleStartedAt ?? .distantPast,
          // Une décision prise depuis le dépôt du fichier (« À corriger ») : c’est à l’agent de jouer.
          !(followed.card.pendingDecision.map { $0.date >= file.modified } ?? false) else { return nil }
    return (stage, file)
  }

  private static func loopRhythm(_ card: ProjectCard, _ playbook: Playbook?) -> LoopRhythm? {
    guard !card.archived, playbook != nil else { return nil }
    return card.loopRhythm(proposedBy: playbook)
  }

  private static func due(_ card: ProjectCard, _ rhythm: LoopRhythm, now: Date, calendar: Calendar) -> Date {
    card.cycleStartedAt.map { rhythm.due(cycleStartedAt: $0, calendar: calendar) }
      ?? rhythm.occurrence(onOrAfter: now, calendar: calendar)
  }
}

/// Les phrases de la santé d’une boucle : français soigné, dates relatives comme ailleurs dans l’Atelier.
public enum LoopText {
  /// « Ta décision sur brouillon.md attend depuis lundi ».
  public static func blocked(file: String, since date: Date, now: Date, calendar: Calendar) -> String {
    let days = dayDistance(date, now, calendar)
    let when = switch days {
    case 0: SettingsText.clock(minutes: calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date))
    case 1: "hier"
    case 2...6: AtelierText.weekday(date, calendar: calendar)
    default: "le " + dayMonth(date, calendar)
    }
    return "Ta décision sur \(file) attend depuis \(when)"
  }

  /// « Le cycle de jeudi n’a pas commencé », « … d’hier… », « … du 26 novembre… ».
  public static func late(_ due: Date, now: Date, calendar: Calendar) -> String {
    "Le cycle \(ofDay(due, now: now, calendar: calendar)) n’a pas commencé"
  }

  /// « d’hier », « de jeudi », « du 26 novembre » : le jour d’une échéance passée.
  static func ofDay(_ due: Date, now: Date, calendar: Calendar) -> String {
    switch dayDistance(due, now, calendar) {
    case 1: "d’hier"
    case 2...6: "de " + AtelierText.weekday(due, calendar: calendar)
    default: "du " + dayMonth(due, calendar)
    }
  }

  /// « Rien depuis 9 jours » ; « Aucune session récente dans son dossier » si le journal n’en garde aucune.
  public static func silent(since last: Date?, now: Date, calendar: Calendar) -> String {
    guard let last else { return "Aucune session récente dans son dossier" }
    let days = dayDistance(last, now, calendar)
    return "Rien depuis \(days) jour" + (days > 1 ? "s" : "")
  }

  /// « Le cycle 11 s’est fermé sans leçon ».
  public static func lessonMissing(cycle: Int) -> String {
    "Le cycle \(cycle) s’est fermé sans leçon"
  }

  /// « Prochaine échéance jeudi », « … aujourd’hui », « … demain », « … le 5 janvier ».
  public static func nextDue(_ due: Date, now: Date, calendar: Calendar) -> String {
    "Prochaine échéance " + day(due, now: now, calendar: calendar)
  }

  /// « 26 novembre », « 1er décembre ».
  static func dayMonth(_ date: Date, _ calendar: Calendar) -> String {
    let day = calendar.component(.day, from: date)
    return LoopRhythm.frenchDay(day) + " " + AtelierText.months[(calendar.component(.month, from: date) - 1) % 12]
  }

  /// « aujourd’hui », « demain », « jeudi » (dans la semaine), « le 5 janvier ».
  public static func day(_ date: Date, now: Date, calendar: Calendar) -> String {
    switch dayDistance(now, date, calendar) {
    case 0: "aujourd’hui"
    case 1: "demain"
    case 2...6: AtelierText.weekday(date, calendar: calendar)
    default: "le " + dayMonth(date, calendar)
    }
  }
}
