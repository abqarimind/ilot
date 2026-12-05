import Foundation

public struct Session: Equatable, Sendable, Identifiable {
  public enum Reason: Int, Equatable, Sendable {
    case permission = 0
    case question = 1
    case finished = 2
  }

  public enum Phase: Equatable, Sendable {
    case working(since: Date)
    case waiting(Reason, since: Date)
    /// Le tour s’est arrêté sur une limite d’usage : ni « à toi » ni dérive tant qu’elle dure.
    case limited(since: Date)
  }

  /// Ce que l'attente attend : sert à n'être réveillée que par l'évènement qui lui correspond.
  public struct WaitKey: Equatable, Sendable {
    public var agentID: String?
    public var toolName: String?

    public init(agentID: String? = nil, toolName: String? = nil) {
      self.agentID = agentID
      self.toolName = toolName
    }
  }

  public let id: String
  public var cwd: String
  public var title: String?
  public var transcriptPath: String?
  public var firstPrompt: String?
  public var lastPrompt: String?
  public var lastAssistantMessage: String?
  public var phase: Phase
  public var waitingOn: WaitKey?
  public var lastEventAt: Date

  public init(id: String, cwd: String, title: String? = nil, transcriptPath: String? = nil,
              firstPrompt: String? = nil, lastPrompt: String? = nil, lastAssistantMessage: String? = nil,
              phase: Phase, waitingOn: WaitKey? = nil, lastEventAt: Date? = nil) {
    self.id = id
    self.cwd = cwd
    self.title = title
    self.transcriptPath = transcriptPath
    self.firstPrompt = firstPrompt
    self.lastPrompt = lastPrompt
    self.lastAssistantMessage = lastAssistantMessage
    self.phase = phase
    self.waitingOn = waitingOn
    switch phase {
    case .working(let since), .waiting(_, let since), .limited(let since): self.lastEventAt = lastEventAt ?? since
    }
  }

  public var projectName: String {
    // Un chemin vide se résoudrait au dossier courant du processus.
    if cwd.isEmpty { return "Session" }
    let name = URL(fileURLWithPath: cwd).lastPathComponent
    return name.isEmpty || name == "/" ? "Session" : name
  }

  public var since: Date {
    switch phase {
    case .working(let since), .waiting(_, let since), .limited(let since): since
    }
  }
}

public struct SessionBoard: Equatable, Sendable {
  public internal(set) var sessions: [String: Session] = [:]
  private var ended: [String: Date] = [:]
  /// Limite d’usage en cours, commune à toutes les sessions.
  public internal(set) var limit: UsageLimit?
  /// Dernière fin de limite : l’app la compare à la précédente pour prévenir une seule fois.
  public internal(set) var lastReset: LimitReset?
  /// Sert à lire l’heure de reprise des limites.
  public var calendar: Calendar

  public init(calendar: Calendar = .autoupdatingCurrent) {
    self.calendar = calendar
  }

  static let autoResume = "quota_auto_resume_fired"

  static let handledNotifications: Set<String> = [
    "permission_prompt", "elicitation_dialog", "elicitation_url_dialog", "agent_needs_input",
    "elicitation_response", "elicitation_complete", "idle_prompt", autoResume,
  ]

  public mutating func apply(_ event: HookEvent) {
    // Une heure de reprise passée avant cet évènement s’applique d’abord : la relecture reste dans l’ordre.
    advance(to: event.at)
    let id = event.sessionID
    if event.kind == .sessionEnd {
      sessions[id] = nil
      ended[id] = event.at
      limit?.probes.remove(id)
      return
    }
    if let endedAt = ended[id] {
      // Seul un nouveau prompt, postérieur à la fin (reprise de session), rouvre une session terminée.
      guard event.kind == .userPromptSubmit, event.at > endedAt else { return }
      ended[id] = nil
    }
    if event.kind == .notification {
      guard let type = event.notificationType, Self.handledNotifications.contains(type) else { return }
      if type == Self.autoResume {
        if limit != nil { endLimit(at: event.at, cause: .autoResume, resumed: id) }
        return
      }
      if sessions[id] == nil, type == "elicitation_response" || type == "elicitation_complete" { return }
    }

    var session = sessions[id] ?? Session(id: id, cwd: event.cwd, phase: .working(since: event.at))
    // Un évènement plus ancien que la phase courante (lignes écrites dans le désordre) ne change que les données.
    let mayChangePhase = event.at >= session.since

    if !event.cwd.isEmpty { session.cwd = event.cwd }
    if let title = event.sessionTitle { session.title = title }
    if let path = event.transcriptPath { session.transcriptPath = path }
    if let prompt = event.prompt {
      if session.firstPrompt == nil { session.firstPrompt = prompt }
      session.lastPrompt = prompt
    }
    if let message = event.lastAssistantMessage { session.lastAssistantMessage = message }
    session.lastEventAt = max(session.lastEventAt, event.at)

    let wasLimited = if case .limited = session.phase { true } else { false }
    if mayChangePhase { Self.applyPhase(&session, event) }
    sessions[id] = session
    if mayChangePhase { trackLimit(event, wasLimited: wasLimited) }
  }

  private static func applyPhase(_ session: inout Session, _ event: HookEvent) {
    let at = event.at
    switch event.kind {
    case .userPromptSubmit:
      session.phase = .working(since: at)
      session.waitingOn = nil
    case .stop:
      if !event.hasBackgroundWork {
        wait(&session, .finished, key: nil, at: at)
        session.waitingOn = nil
      }
    case .stopFailure:
      if event.isRateLimit {
        if case .limited = session.phase { return }
        session.phase = .limited(since: at)
      } else {
        // Autre erreur d’API : le tour est fini, la session t’attend.
        wait(&session, .finished, key: nil, at: at)
      }
      session.waitingOn = nil
    case .permissionRequest:
      wait(&session, .permission, key: .init(agentID: event.agentID, toolName: event.toolName), at: at)
    case .notification:
      switch event.notificationType {
      case "permission_prompt":
        // Sans clé : n'importe quel PostToolUse lèverait l'attente. L'installateur enregistre toujours
        // PermissionRequest, qui arrive avant et fournit la clé ; cette ligne ne sert que de filet.
        wait(&session, .permission, key: nil, at: at)
      case "elicitation_dialog", "elicitation_url_dialog", "agent_needs_input":
        wait(&session, .question, key: .init(agentID: event.agentID, toolName: nil), at: at)
      case "elicitation_response", "elicitation_complete":
        if case .waiting(.question, _) = session.phase {
          session.phase = .working(since: at)
          session.waitingOn = nil
        }
      case "idle_prompt":
        // Claude a fini de répondre depuis ~60 s et rien n'a été tapé : la session t'attend, quoi qu'elle affichait.
        // Une permission ou une question abandonnée (Échap) devient « terminé », en gardant l'heure de début de l'attente.
        switch session.phase {
        case .working:
          wait(&session, .finished, key: nil, at: at)
        case .waiting(.permission, let since), .waiting(.question, let since):
          session.phase = .waiting(.finished, since: since)
          session.waitingOn = nil
        case .waiting(.finished, _), .limited:
          // Une session en limite reste à part : l’inactivité n’en fait pas « à toi ».
          break
        }
      default:
        break
      }
    case .postToolUse:
      guard case .waiting(let reason, _) = session.phase, reason != .finished else { return }
      if let key = session.waitingOn {
        guard key.agentID == event.agentID, key.toolName == nil || key.toolName == event.toolName else { return }
      }
      session.phase = .working(since: at)
      session.waitingOn = nil
    case .sessionEnd:
      break
    }
  }

  /// Passe en attente sans réinitialiser l'horodatage si la raison est déjà la même.
  private static func wait(_ session: inout Session, _ reason: Session.Reason, key: Session.WaitKey?, at date: Date) {
    if case .waiting(reason, _) = session.phase {
      if session.waitingOn == nil { session.waitingOn = key }
      return
    }
    session.phase = .waiting(reason, since: date)
    session.waitingOn = key
  }

  public mutating func prune(olderThan cutoff: Date) {
    sessions = sessions.filter { $0.value.lastEventAt >= cutoff }
    ended = ended.filter { $0.value >= cutoff }
    // Une limite sans heure de reprise ne s’oublie qu’en silence : on ne sait pas quand elle a pris fin.
    if let limit, limit.resetAt == nil, limit.since < cutoff { self.limit = nil }
  }

  public var waiting: [Session] {
    sessions.values
      .compactMap { session -> (Session, Session.Reason, Date)? in
        if case .waiting(let reason, let since) = session.phase { return (session, reason, since) }
        return nil
      }
      .sorted { ($0.1.rawValue, $0.2, $0.0.id) < ($1.1.rawValue, $1.2, $1.0.id) }
      .map(\.0)
  }

  /// Sessions arrêtées par la limite d’usage, de la plus ancienne à la plus récente.
  public var limited: [Session] {
    sessions.values
      .filter { if case .limited = $0.phase { true } else { false } }
      .sorted { ($0.since, $0.id) < ($1.since, $1.id) }
  }

  public var working: [Session] {
    sessions.values
      .filter { if case .working = $0.phase { true } else { false } }
      .sorted { ($0.since, $0.id) < ($1.since, $1.id) }
  }
}
