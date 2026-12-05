import Foundation

/// Limite d’usage : ouverte par un `StopFailure` `rate_limit`, levée à l’heure de reprise, sur `quota_auto_resume_fired`,
/// ou quand une demande envoyée pendant la limite par une session arrêtée par elle se termine par un `Stop` normal.
extension SessionBoard {
  /// Fait passer le temps : lève la limite si son heure de reprise est atteinte.
  public mutating func advance(to now: Date) {
    guard let limit, let reset = limit.resetAt, now >= reset else { return }
    endLimit(at: reset, cause: .time, resumed: nil)
  }

  /// `wasLimited` : la session était arrêtée par la limite quand l’évènement est arrivé. Seule une telle session peut
  /// prouver la fin de la limite : une autre (un autre modèle, par exemple) n’en dit rien.
  mutating func trackLimit(_ event: HookEvent, wasLimited: Bool) {
    let id = event.sessionID
    switch event.kind {
    case .stopFailure where event.isRateLimit:
      // Les détails de l’erreur viennent de l’API ; le dernier message de l’assistant peut citer autre chose.
      let reset = ResetTime.parse([event.errorDetails, event.lastAssistantMessage], after: event.at, calendar: calendar)
      if var current = limit {
        current.probes.remove(id)
        if let reset { current.resetAt = reset }
        limit = current
      } else {
        limit = UsageLimit(since: event.at, resetAt: reset)
      }
    case .userPromptSubmit:
      if wasLimited, let current = limit, event.at >= current.since { limit?.probes.insert(id) }
    case .stop where !event.hasBackgroundWork:
      if limit?.probes.contains(id) == true { endLimit(at: event.at, cause: .success, resumed: nil) }
    default:
      break
    }
  }

  /// Les sessions en limite repassent en « terminé » à `date` ; celle que Claude Code a relancée repart au travail.
  mutating func endLimit(at date: Date, cause: LimitReset.Cause, resumed: String?) {
    var released: [String] = []
    for (id, var session) in sessions {
      guard case .limited = session.phase else { continue }
      session.phase = id == resumed ? .working(since: date) : .waiting(.finished, since: date)
      session.waitingOn = nil
      session.lastEventAt = max(session.lastEventAt, date)
      sessions[id] = session
      released.append(id)
    }
    lastReset = LimitReset(at: date, cause: cause, sessions: released.sorted())
    limit = nil
  }
}
