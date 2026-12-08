import Foundation

/// Le rapport du matin : la météo de ce qui doit tourner. Trois lignes par boucle, même quand rien ne s’est passé :
/// où elle en est, ce qui s’est passé depuis le dernier rapport, le geste attendu ou la prochaine échéance. Les projets
/// sans rythme n’y sont pas ; sans aucune boucle, il n’y a pas de rapport. Calculé sans IA, d’après `LoopHealth`, le
/// journal et le fichier de l’étape.
public struct MorningReport: Equatable, Sendable {
  public struct Loop: Identifiable, Equatable, Sendable {
    public var root: String
    public var name: String
    public var state: LoopHealth.State
    /// « Cycle 12, étape Rédaction (2 sur 3) », « Depuis hier : brouillon.md écrit », « Ta décision est attendue
    /// avant jeudi ».
    public var lines: [String]

    public var id: String { root }

    /// « Lettre du jeudi · en forme ».
    public var heading: String { name + " · " + state.label.lowercased() }
  }

  /// Le jour du rapport.
  public var date: Date
  /// De la plus grave à la moins grave, puis par nom.
  public var loops: [Loop]

  /// - `records` : le journal, depuis un peu avant `since` (l’état de chaque session à son début).
  /// - `since` : le dernier rapport (`since(reports:now:calendar:)`).
  /// - `projectKey` : dossier d’une session → racine de son projet.
  public static func make(projects: [ProjectSignals], records: [ActivityRecord], since: Date, now: Date,
                          calendar: Calendar, blockedDelay: TimeInterval,
                          projectKey: (String) -> String = { $0 }) -> MorningReport? {
    let window = DateInterval(start: min(since, now), end: now)
    var loops: [Loop] = []
    var stats: [String: ProjectStats]?
    for project in projects {
      guard let playbook = project.playbook,
            let health = LoopHealth.assess(card: project.card, playbook: playbook, now: now, calendar: calendar,
                                           blockedDelay: blockedDelay, lastActivity: project.lastActivity,
                                           stageFile: project.stageFile) else { continue }
      if stats == nil {
        let computed = ActivityStats.compute(records: records, period: window, seances: [], workApps: [], now: now,
                                             projectKey: projectKey)
        stats = Dictionary(computed.projects.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
      }
      let card = project.card
      let decisions = records.filter { $0.kind == .gate && window.contains($0.at) && $0.at < now }
        .filter { $0.cwd.map(projectKey) == card.root }
        .compactMap(GateRecord.decision)
      var facts: [String] = []
      if let file = project.stageFile, window.contains(file.modified), file.modified < now {
        facts.append(ReportText.written(file.name))
      }
      if let decision = decisions.first {
        facts.append(decisions.count == 1
          ? ReportText.decision(decision.verdict, stage: playbook.stage(decision.stage)?.title ?? decision.stage)
          : ReportText.decisions(decisions.count))
      }
      if let worked = stats?[card.root], worked.sessions > 0 {
        facts.append(ReportText.sessions(worked.sessions, agentTime: worked.agentTime))
      }
      let news = facts.isEmpty
        ? (health.state == .silent ? health.text : ReportText.nothingNew)
        : ReportText.since(window.start, now: now, calendar: calendar) + " : " + facts.joined(separator: ", ")
      loops.append(Loop(root: card.root, name: card.name, state: health.state, lines: [
        position(card, playbook), news, next(health, project, now: now, calendar: calendar),
      ]))
    }
    guard !loops.isEmpty else { return nil }
    loops.sort { ($0.state, $0.name) < ($1.state, $1.name) }
    return MorningReport(date: calendar.startOfDay(for: now), loops: loops)
  }

  /// « Cycle 12, étape Rédaction (2 sur 3) », dans la voie suivie ; « Cycle 12 » sans étape posée.
  private static func position(_ card: ProjectCard, _ playbook: Playbook) -> String {
    let followed = card.following(playbook)
    guard let stage = followed.stage,
          let index = followed.playbook.stages.firstIndex(where: { $0.id == stage.id }) else {
      return "Cycle \(card.cycle)"
    }
    return "Cycle \(card.cycle), étape \(stage.title) (\(index + 1) sur \(followed.playbook.stages.count))"
  }

  /// Le geste attendu, d’après l’état le plus grave ; en forme, la décision à prendre avant l’échéance, ou l’échéance.
  private static func next(_ health: LoopHealth, _ project: ProjectSignals, now: Date, calendar: Calendar) -> String {
    switch health.state {
    case .blocked, .lessonMissing:
      return health.text
    case .late:
      let day = LoopText.ofDay(health.due, now: now, calendar: calendar)
      return "Finis le cycle \(project.card.cycle) pour lancer celui " + day
    case .silent:
      return ReportText.relaunch
    case .fine:
      guard LoopHealth.waitingGate(card: project.card, playbook: project.playbook,
                                   stageFile: project.stageFile) != nil else { return health.text }
      let day = LoopText.day(health.due, now: now, calendar: calendar)
      return "Ta décision est attendue " + (day == "aujourd’hui" ? day : "avant " + day)
    }
  }

  /// Le rapport tel qu’il s’écrit dans `rapports/AAAA-MM-JJ.md` :
  ///
  ///     # Rapport du matin du 8 décembre 2026
  ///
  ///     ## Lettre du jeudi · en forme
  ///     Cycle 12, étape Rédaction (2 sur 3)
  ///     Depuis hier : brouillon.md écrit
  ///     Ta décision est attendue avant jeudi
  public func markdown(calendar: Calendar = .autoupdatingCurrent) -> String {
    let sections = loops.map { (["## " + $0.heading] + $0.lines).joined(separator: "\n") }
    return ([Self.title(for: date, calendar: calendar)] + sections).joined(separator: "\n\n") + "\n"
  }
}

/// Les textes du rapport du matin.
public enum ReportText {
  public static let title = "Le rapport du matin"
  public static let nothingNew = "Rien depuis le dernier rapport"
  public static let relaunch = "Relance-la ou retire-lui son rythme"
  public static let expand = "Déplier le rapport"
  public static let collapse = "Replier le rapport"

  /// « brouillon.md écrit ».
  static func written(_ file: String) -> String { file + " écrit" }

  /// « décision « Validé » sur Rédaction ».
  static func decision(_ verdict: String, stage: String) -> String { "décision « \(verdict) » sur \(stage)" }

  static func decisions(_ count: Int) -> String { "\(count) décisions" }

  /// « 1 session », « 2 sessions (1 h 10) » : la durée est le temps d’agent.
  static func sessions(_ count: Int, agentTime: TimeInterval) -> String {
    let text = count == 1 ? "1 session" : "\(count) sessions"
    return agentTime >= 60 ? text + " (" + IslandText.duration(seconds: agentTime) + ")" : text
  }

  /// « Depuis hier », « Depuis lundi », « Depuis le 1er décembre », « Depuis 9 h ».
  static func since(_ date: Date, now: Date, calendar: Calendar) -> String {
    switch dayDistance(date, now, calendar) {
    case ...0: "Depuis " + IslandText.clock(date, calendar: calendar)
    case 1: "Depuis hier"
    case 2...6: "Depuis " + AtelierText.weekday(date, calendar: calendar)
    default: "Depuis le " + LoopText.dayMonth(date, calendar)
    }
  }

  /// Sous le titre de la carte : « 2 boucles · 1 attend ton geste ».
  public static func summary(_ report: MorningReport) -> String {
    let count = report.loops.count
    var text = count == 1 ? "1 boucle" : "\(count) boucles"
    let needs = report.loops.filter(\.state.needsYou).count
    if needs > 0 { text += needs == 1 ? " · 1 attend ton geste" : " · \(needs) attendent ton geste" }
    return text
  }
}
