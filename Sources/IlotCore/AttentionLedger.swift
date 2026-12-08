import Foundation

/// Ce qu’Îlot sait d’un projet pour dire s’il t’attend : la fiche, son playbook complet, sa dernière session Claude
/// Code et le fichier de son étape en cours. Les mêmes signaux servent au rapport du matin.
public struct ProjectSignals: Equatable, Sendable {
  public var card: ProjectCard
  /// Le playbook complet de la fiche (la voie est appliquée par `LoopHealth`).
  public var playbook: Playbook?
  public var lastActivity: Date?
  public var stageFile: StageFile?

  public init(card: ProjectCard, playbook: Playbook?, lastActivity: Date?, stageFile: StageFile?) {
    self.card = card
    self.playbook = playbook
    self.lastActivity = lastActivity
    self.stageFile = stageFile
  }
}

/// Une ligne de « Ce qui t’attend » : une session, une porte à décider ou une boucle à relancer.
public struct AttentionEntry: Identifiable, Equatable, Sendable {
  /// Dans l’ordre de la phrase de charge ; à ancienneté égale, une porte passe avant une boucle, une boucle avant une
  /// session.
  public enum Kind: Int, Comparable, Sendable {
    case gate
    case loop
    case session

    public static func < (a: Kind, b: Kind) -> Bool { a.rawValue < b.rawValue }
  }

  public enum Action: Equatable, Sendable {
    /// Reprendre la session dans Claude.
    case resume(sessionID: String)
    /// Ouvrir la fiche du projet.
    case openProject(root: String)
  }

  public var id: String
  public var kind: Kind
  /// Le projet.
  public var title: String
  /// La phrase courte : « Étape Envoi : envoi.md attend ta décision ».
  public var text: String
  public var since: Date
  /// `since` est un jour (l’échéance d’une boucle), pas une heure.
  public var sinceIsDay: Bool
  public var action: Action
  /// Pour une session : le début de la dernière réponse de l’agent, ou ce que tu lui avais demandé.
  public var summary: String?

  public init(id: String, kind: Kind, title: String, text: String, since: Date, sinceIsDay: Bool = false,
              action: Action, summary: String? = nil) {
    self.id = id
    self.kind = kind
    self.title = title
    self.text = text
    self.since = since
    self.sinceIsDay = sinceIsDay
    self.action = action
    self.summary = summary
  }

  /// Une session qui t’attend, telle que l’îlot la connaît.
  public static func session(id: String, project: String, since: Date, reason: Session.Reason,
                             summary: String?) -> AttentionEntry {
    AttentionEntry(id: "session:" + id, kind: .session, title: project, text: AttentionText.reason(reason),
                   since: since, action: .resume(sessionID: id), summary: summary)
  }

  /// « depuis lundi ».
  public func sinceText(now: Date, calendar: Calendar) -> String {
    AttentionText.since(since, isDay: sinceIsDay, now: now, calendar: calendar)
  }
}

/// « Ce qui t’attend » : en une seule liste, de la plus ancienne à la plus récente, les sessions qui t’attendent, les
/// portes à décider et les boucles dues aujourd’hui ou en retard ; en tête, la charge du jour en une phrase. Calculé
/// sans IA, d’après `LoopHealth`.
public struct AttentionLedger: Equatable, Sendable {
  public var entries: [AttentionEntry]
  /// « 3 décisions et 2 sessions t’attendent, la plus ancienne depuis lundi. »
  public var headline: String

  public var isEmpty: Bool { entries.isEmpty }

  /// Au-delà, la porte d’un projet sans rythme ne compte plus dans « Ce qui t’attend » : 14 jours.
  public static let dormantGateAge: TimeInterval = 14 * 24 * 3600

  public init(entries: [AttentionEntry], now: Date, calendar: Calendar) {
    self.entries = entries.sorted { ($0.since, $0.kind, $0.title) < ($1.since, $1.kind, $1.title) }
    headline = AttentionText.headline(self.entries, now: now, calendar: calendar)
  }

  /// - `sessions` : les sessions qui t’attendent (`AttentionEntry.session`).
  /// - `projects` : les projets suivis ; une porte vaut pour tout projet, une boucle pour un projet avec rythme.
  public init(sessions: [AttentionEntry], projects: [ProjectSignals], now: Date, calendar: Calendar,
              blockedDelay: TimeInterval) {
    var entries = sessions
    for project in projects {
      let card = project.card
      if let gate = LoopHealth.waitingGate(card: card, playbook: project.playbook, stageFile: project.stageFile) {
        // Un projet qui n’est pas une boucle et dont le fichier dort depuis longtemps est sans doute fini ou en
        // sommeil : il ne vient pas encombrer la liste (il reste visible sur sa fiche).
        if card.rhythm == nil, now.timeIntervalSince(gate.file.modified) > Self.dormantGateAge { continue }
        entries.append(AttentionEntry(
          id: "gate:" + card.root, kind: .gate, title: card.name,
          text: AttentionText.gate(stage: gate.stage.title, file: gate.file.name), since: gate.file.modified,
          action: .openProject(root: card.root)))
        // Sa porte suffit : décider fait repartir la boucle.
        continue
      }
      guard let health = LoopHealth.assess(card: card, playbook: project.playbook, now: now, calendar: calendar,
                                           blockedDelay: blockedDelay, lastActivity: project.lastActivity,
                                           stageFile: project.stageFile),
            health.isDue(on: now, calendar: calendar) else { continue }
      let late = calendar.startOfDay(for: now) > health.due
      entries.append(AttentionEntry(
        id: "loop:" + card.root, kind: .loop, title: card.name,
        text: late ? LoopText.late(health.due, now: now, calendar: calendar) : AttentionText.dueToday,
        since: health.due, sinceIsDay: true, action: .openProject(root: card.root)))
    }
    self.init(entries: entries, now: now, calendar: calendar)
  }
}

/// Les textes de « Ce qui t’attend » : français soigné, espaces fines avant les unités.
public enum AttentionText {
  public static let title = "Ce qui t’attend"
  public static let nothing = "Rien ne t’attend."
  public static let nothingHelp = "Quand un agent finit, qu’une porte attend ta décision ou qu’une boucle doit repartir, elle apparaît ici."
  public static let dueToday = "Son nouveau cycle est attendu aujourd’hui"
  public static let resume = "Reprendre"
  public static let resumeHelp = "Reprendre cette session dans Claude"
  public static let open = "Ouvrir la fiche"
  public static let openHelp = "Ouvrir la fiche du projet"

  /// Pourquoi une session t’attend.
  public static func reason(_ reason: Session.Reason) -> String {
    switch reason {
    case .permission: "Une autorisation est demandée"
    case .question: "Une question t’est posée"
    case .finished: "Terminé, à relire"
    }
  }

  /// « Étape Envoi : envoi.md attend ta décision ».
  public static func gate(stage: String, file: String) -> String {
    "Étape \(stage) : \(file) attend ta décision"
  }

  /// « depuis 5 min », « depuis 9 h 12 », « depuis hier », « depuis lundi », « depuis le 27 novembre » ; un jour
  /// (l’échéance d’une boucle) : « depuis ce matin » s’il s’agit d’aujourd’hui.
  public static func since(_ date: Date, isDay: Bool, now: Date, calendar: Calendar) -> String {
    switch dayDistance(date, now, calendar) {
    case ...0:
      if isDay { return "depuis ce matin" }
      let seconds = now.timeIntervalSince(date)
      return seconds < 3600
        ? "depuis " + IslandText.elapsed(seconds: Int(seconds))
        : "depuis " + IslandText.clock(date, calendar: calendar)
    case 1: return "depuis hier"
    case 2...6: return "depuis " + AtelierText.weekday(date, calendar: calendar)
    default: return "depuis le " + LoopText.dayMonth(date, calendar)
    }
  }

  /// La charge du jour. Une seule entrée : « Une décision t’attend depuis lundi. » ; plusieurs : « 3 décisions et 2
  /// sessions t’attendent, la plus ancienne depuis lundi. » ; aucune : « Rien ne t’attend. »
  public static func headline(_ entries: [AttentionEntry], now: Date, calendar: Calendar) -> String {
    guard let oldest = entries.min(by: { $0.since < $1.since }) else { return nothing }
    let when = oldest.sinceText(now: now, calendar: calendar)
    let words: [AttentionEntry.Kind: (one: String, many: String)] = [
      .gate: ("décision", "décisions"), .loop: ("boucle", "boucles"), .session: ("session", "sessions"),
    ]
    if entries.count == 1, let word = words[oldest.kind] {
      return "Une \(word.one) t’attend \(when)."
    }
    let parts = [AttentionEntry.Kind.gate, .loop, .session].compactMap { kind -> String? in
      let count = entries.filter { $0.kind == kind }.count
      guard count > 0, let word = words[kind] else { return nil }
      return "\(count) " + (count == 1 ? word.one : word.many)
    }
    let list = parts.count > 1 ? parts.dropLast().joined(separator: ", ") + " et " + (parts.last ?? "") : parts[0]
    return "\(list) t’attendent, la plus ancienne \(when)."
  }
}
