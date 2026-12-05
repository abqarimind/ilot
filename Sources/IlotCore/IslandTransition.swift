import Foundation

/// Quel mouvement mérite un changement d’état. Décidé par cause, pas par valeur : changer d’app (souvent au clavier,
/// des centaines de fois par jour) ne s’anime jamais.
public enum IslandTransition {
  public enum Cause: Sendable {
    /// Évènements des agents et passage du temps.
    case events
    /// L’app au premier plan a changé.
    case frontmost
    /// Un raccourci clavier : action répétée, jamais animée.
    case keyboard
  }

  public enum Kind: Equatable, Sendable {
    case none
    /// Une session se met à attendre : l’îlot sort de l’encoche.
    case alert
    /// Tout autre changement de forme ou de session.
    case settle
    /// La dérive passe un palier.
    case escalate
  }

  public static func kind(from old: IslandState, to new: IslandState, cause: Cause) -> Kind {
    if cause == .frontmost || cause == .keyboard { return .none }
    switch (card(old), card(new)) {
    case (nil, nil):
      return sameCase(old, new) ? .none : .settle
    case (nil, _?):
      return .alert
    case (_?, nil):
      return .settle
    case (let before?, let after?):
      if before != after { return .settle }
      return IslandMetrics.titleBand(for: old) == IslandMetrics.titleBand(for: new) ? .none : .escalate
    }
  }

  /// Identité de la carte affichée : une attente précise, ou un type d’annonce.
  private enum Card: Equatable {
    case focus(id: String, since: Date)
    case notice(Int)
  }

  private static func card(_ state: IslandState) -> Card? {
    if let session = state.focusSession { return .focus(id: session.id, since: session.since) }
    if let notice = state.notice { return .notice(notice.priority) }
    return nil
  }

  private static func sameCase(_ a: IslandState, _ b: IslandState) -> Bool {
    switch (a, b) {
    case (.idle, .idle), (.calm, .calm): true
    default: false
    }
  }
}
