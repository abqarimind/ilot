import Foundation

/// « Faire le point » : ce qui a avancé aujourd’hui, ce qui bloque, les trois prochains gestes.
public struct DayReview: Codable, Equatable, Sendable {
  public var advanced: [String]
  public var blocked: [String]
  public var next: [String]

  public init(advanced: [String], blocked: [String], next: [String]) {
    self.advanced = advanced
    self.blocked = blocked
    self.next = next
  }
}

/// « Où on en est » : l’état d’un projet, ses risques, et un jalon suivant que l’utilisateur peut ajouter d’un clic.
public struct ProjectReview: Codable, Equatable, Sendable {
  public var state: String
  public var risks: [String]
  public var suggestedMilestone: String?

  public init(state: String, risks: [String], suggestedMilestone: String?) {
    self.state = state
    self.risks = risks
    self.suggestedMilestone = suggestedMilestone
  }
}

/// Prompts et lecture des réponses de l’IA de l’Atelier (spec E3). Les prompts ne contiennent que des faits du journal
/// et des fiches ; les réponses sont lues strictement, sinon rien.
public enum AtelierAI {
  public struct Line: Equatable, Sendable {
    public var at: Date
    public var text: String

    public init(at: Date, text: String) {
      self.at = at
      self.text = text
    }
  }

  public struct ProjectFacts: Equatable, Sendable {
    public var name: String
    public var agentTime: TimeInterval
    public var prompts: [Line]
    /// Débuts des réponses de l’agent (enregistrements `stop`).
    public var answers: [Line]
    /// Ce qu’une session du projet attend de toi maintenant, s’il y en a une.
    public var waiting: String?
  }

  public struct DayFacts: Equatable, Sendable {
    public var day: Date
    public var now: Date
    public var seances: [Seance]
    public var projects: [ProjectFacts]
  }

  /// Au plus, par projet, dans un prompt.
  static let promptsPerProject = 12
  static let answersPerProject = 4
  static let promptLength = 200
  static let answerLength = 160
  /// Longueur d’un élément de réponse.
  static let itemLength = 160

  // MARK: Faire le point

  /// Faits du jour tirés du journal ; ce qui attend maintenant vient du tableau des sessions en direct (`live`), pas
  /// des derniers enregistrements : une attente close sans trace dans le journal n’est pas annoncée.
  public static func dayFacts(records: [ActivityRecord], period: DateInterval, now: Date, seances: [Seance],
                              live: [Session], projectKey: (String) -> String, projectName: (String) -> String,
                              calendar: Calendar = .autoupdatingCurrent) -> DayFacts {
    let stats = ActivityStats.compute(records: records, period: period, seances: seances, workApps: [], now: now,
                                      projectKey: projectKey)
    let end = min(period.end, now)
    var cwd: [String: String] = [:]
    var prompts: [String: [Line]] = [:]
    var answers: [String: [Line]] = [:]
    for record in records.sorted(by: { $0.at < $1.at }) where record.kind.isHook {
      guard let id = record.session, record.at <= end else { continue }
      if let path = record.cwd { cwd[id] = path }
      guard record.at >= period.start, let path = cwd[id] else { continue }
      let key = projectKey(path)
      if record.kind == .prompt, let text = record.text {
        prompts[key, default: []].append(Line(at: record.at, text: AtelierText.clip(text, promptLength)))
      }
      if record.kind == .stop, let text = record.text {
        answers[key, default: []].append(Line(at: record.at, text: AtelierText.clip(text, answerLength)))
      }
    }
    var waiting: [String: String] = [:]
    for session in live {
      guard case .waiting(let reason, _) = session.phase else { continue }
      waiting[projectKey(session.cwd)] = switch reason {
      case .permission: session.waitingOn?.toolName.map { "une autorisation (\($0))" } ?? "une autorisation"
      case .question: "une réponse à sa question"
      case .finished: "ta relecture"
      }
    }
    let projects = stats.projects.map { project in
      ProjectFacts(name: projectName(project.key), agentTime: project.agentTime,
                   prompts: Array(prompts[project.key, default: []].suffix(promptsPerProject)),
                   answers: Array(answers[project.key, default: []].suffix(answersPerProject)),
                   waiting: waiting[project.key])
    }
    let dayStart = calendar.startOfDay(for: period.start)
    return DayFacts(day: dayStart, now: now,
                    seances: seances.filter { $0.interval(now: now).intersects(period) }, projects: projects)
  }

  public static func dayPrompt(_ facts: DayFacts, calendar: Calendar = .autoupdatingCurrent) -> String {
    func clock(_ date: Date) -> String { IslandText.clock(date, calendar: calendar) }
    var lines: [String] = []
    lines.append("Journée du \(AtelierText.dayTitle(facts.day, calendar: calendar)).")
    if facts.seances.isEmpty {
      lines.append("Séances : aucune.")
    } else {
      let spans = facts.seances.map { seance in
        clock(seance.start) + " → " + (seance.endedAt.map(clock) ?? "en cours")
      }
      lines.append("Séances : " + spans.joined(separator: " ; ") + ".")
    }
    if facts.projects.isEmpty {
      lines.append("Aucune activité d’agent enregistrée.")
    }
    for project in facts.projects {
      lines.append("")
      lines.append("Projet \(project.name) — \(IslandText.duration(seconds: project.agentTime)) d’agents.")
      for prompt in project.prompts { lines.append("- \(clock(prompt.at)) tu as demandé : « \(prompt.text) »") }
      for answer in project.answers { lines.append("- \(clock(answer.at)) l’agent a répondu : « \(answer.text) »") }
      if let waiting = project.waiting { lines.append("- maintenant, une session attend : \(waiting)") }
    }
    return """
      Tu aides le fondateur d’une agence à faire le point sur sa journée de travail avec des agents de code.
      Voici les seuls faits connus, tirés de son journal :

      \(lines.joined(separator: "\n"))

      N’invente rien : n’utilise que ces faits, et cite le projet concerné. Si rien ne bloque, « bloque » est vide.
      Réponds uniquement avec un objet JSON, sans texte autour, avec exactement ces clés :
      {"avancé": ["…"], "bloque": ["…"], "prochains": ["…", "…", "…"]}
      « prochains » contient trois gestes concrets. Chaque élément : une phrase en français, \(itemLength) caractères
      au plus, à la deuxième personne du singulier.
      """
  }

  public static func parseDay(_ result: String) -> DayReview? {
    guard let object = jsonObject(in: result),
          let advanced = strings(object["avancé"] ?? object["avance"]),
          let blocked = strings(object["bloque"]),
          let next = strings(object["prochains"]), !next.isEmpty
    else { return nil }
    return DayReview(advanced: advanced, blocked: blocked, next: Array(next.prefix(3)))
  }

  // MARK: Où on en est

  /// Faits sur deux semaines : la fiche, les conversations Desktop, les demandes récentes du projet.
  public static let projectWindow: TimeInterval = 14 * 86_400

  public static func projectPrompt(card: ProjectCard, sessions: [DesktopSession], records: [ActivityRecord], now: Date,
                                   projectKey: (String) -> String, calendar: Calendar = .autoupdatingCurrent,
                                   playbooks: [Playbook] = Playbook.defaults) -> String {
    func when(_ date: Date) -> String {
      AtelierText.dayMonth(date, calendar: calendar) + " à " + IslandText.clock(date, calendar: calendar)
    }
    var lines = ["Projet : \(card.name)"]
    if let client = card.client { lines.append("Client : \(client)") }
    if let nature = card.nature { lines.append("Nature : \(nature.label)") }
    if let id = card.playbook {
      let playbook = playbooks.first { $0.id == id }
      let step = playbook?.stage(card.step)
      lines.append("Playbook : \(playbook?.title ?? id)" + (step.map { " · étape en cours : \($0.title)" } ?? ""))
    }
    if let intent = card.intent { lines.append("Intention : \(intent)") }
    if card.milestones.isEmpty {
      lines.append("Jalons : aucun.")
    } else {
      lines.append("Jalons :")
      for milestone in card.milestones { lines.append("- [\(milestone.done ? "fait" : "à faire")] \(milestone.title)") }
    }
    let titled = sessions.filter { $0.title != nil }.prefix(10)
    if !titled.isEmpty {
      lines.append("Conversations Claude Desktop :")
      for session in titled {
        let date = session.lastActivityAt.map { " (" + when($0) + ")" } ?? ""
        lines.append("- « \(session.title ?? "") »\(date)")
      }
    }
    let since = now.addingTimeInterval(-projectWindow)
    var cwd: [String: String] = [:]
    var prompts: [Line] = []
    var answers: [Line] = []
    for record in records.sorted(by: { $0.at < $1.at }) where record.kind.isHook {
      guard let id = record.session else { continue }
      if let path = record.cwd { cwd[id] = path }
      guard record.at >= since, record.at <= now, let path = cwd[id], projectKey(path) == card.root,
            let text = record.text else { continue }
      if record.kind == .prompt { prompts.append(Line(at: record.at, text: AtelierText.clip(text, promptLength))) }
      if record.kind == .stop { answers.append(Line(at: record.at, text: AtelierText.clip(text, answerLength))) }
    }
    if prompts.isEmpty {
      lines.append("Aucune demande enregistrée ces deux dernières semaines.")
    } else {
      lines.append("Demandes récentes :")
      for prompt in prompts.suffix(20) { lines.append("- \(when(prompt.at)) : « \(prompt.text) »") }
    }
    if !answers.isEmpty {
      lines.append("Dernières réponses de l’agent :")
      for answer in answers.suffix(5) { lines.append("- \(when(answer.at)) : « \(answer.text) »") }
    }
    return """
      Tu aides le fondateur d’une agence à savoir où en est un projet client mené avec des agents de code.
      Voici les seuls faits connus :

      \(lines.joined(separator: "\n"))

      N’invente rien : n’utilise que ces faits. Sans risque visible, « risques » est vide. « jalon_suggere » est le
      prochain jalon utile, absent des jalons existants, ou null si les faits ne permettent pas d’en proposer un.
      Réponds uniquement avec un objet JSON, sans texte autour, avec exactement ces clés :
      {"etat": "…", "risques": ["…"], "jalon_suggere": "…"}
      « etat » : deux phrases au plus. Chaque texte en français, \(itemLength) caractères au plus, à la deuxième
      personne du singulier ; le jalon en quelques mots.
      """
  }

  public static func parseProject(_ result: String) -> ProjectReview? {
    guard let object = jsonObject(in: result),
          let state = (object["etat"] ?? object["état"]) as? String,
          !state.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          let risks = strings(object["risques"])
    else { return nil }
    var milestone: String?
    if let suggested = object["jalon_suggere"] as? String {
      let trimmed = suggested.trimmingCharacters(in: .whitespacesAndNewlines)
      milestone = trimmed.isEmpty ? nil : AtelierText.clip(trimmed, 80)
    }
    return ProjectReview(state: AtelierText.clip(state.trimmingCharacters(in: .whitespacesAndNewlines), 2 * itemLength),
                         risks: risks, suggestedMilestone: milestone)
  }

  // MARK: Lecture

  /// L’objet JSON de la réponse, même entouré de texte ou d’un bloc de code.
  static func jsonObject(in result: String) -> [String: Any]? {
    guard let open = result.firstIndex(of: "{"), let close = result.lastIndex(of: "}"), open < close else { return nil }
    return try? JSONSerialization.jsonObject(with: Data(result[open...close].utf8)) as? [String: Any]
  }

  /// Un tableau de textes : éléments vides retirés, chacun coupé à la longueur permise ; `nil` pour un autre type.
  static func strings(_ value: Any?) -> [String]? {
    guard let items = value as? [Any] else { return nil }
    var texts: [String] = []
    for item in items {
      guard let text = item as? String else { return nil }
      let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
      if !trimmed.isEmpty { texts.append(AtelierText.clip(trimmed, itemLength)) }
    }
    return texts
  }
}
