import Foundation

/// Décide quand parler des limites d’usage : « Limite atteinte » une fois par limite, quand l’îlot est visible ;
/// « Limites réinitialisées » à chaque fin de limite récente, même hors séance (notification système).
public struct LimitAnnouncer: Equatable, Sendable {
  public enum Action: Equatable, Sendable {
    case showLimit(resetAt: Date?)
    case notifyReset(LimitReset)
  }

  /// Une fin de limite plus ancienne (relecture du spool au lancement) ne prévient plus.
  public static let freshness: TimeInterval = 120

  private var shownLimit: Date?
  private var handledReset: LimitReset?

  /// Ce que le tableau sait déjà au lancement ne sera pas annoncé comme nouveau.
  public init(board: SessionBoard) {
    handledReset = board.lastReset
  }

  public mutating func update(board: SessionBoard, now: Date, visible: Bool) -> [Action] {
    var actions: [Action] = []
    if let reset = board.lastReset, reset != handledReset {
      handledReset = reset
      if now.timeIntervalSince(reset.at) <= Self.freshness { actions.append(.notifyReset(reset)) }
    }
    if let limit = board.limit, visible, shownLimit != limit.since {
      shownLimit = limit.since
      actions.append(.showLimit(resetAt: limit.resetAt))
    }
    return actions
  }
}
