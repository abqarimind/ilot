import Foundation

/// Annonce passagère de l’îlot : une carte compacte, par-dessus l’état des sessions, le temps de sa durée.
public enum IslandNotice: Equatable, Sendable {
  /// Confirmation d’une séance démarrée au clavier.
  case seanceStarted(until: Date)
  /// « Limite atteinte · reprise à 2 h 20 », une fois par limite.
  case limitReached(resetAt: Date?)
  /// « Limites réinitialisées ».
  case limitsReset
  /// « Séance terminée » : trois chiffres et deux boutons.
  case seanceEnded(SeanceSummary)

  /// Durée d’affichage ; prolongée tant que le pointeur est sur la carte.
  public var duration: TimeInterval {
    switch self {
    case .seanceStarted: 2.5
    case .limitReached: 8
    case .limitsReset: 10
    case .seanceEnded: SeanceHistory.answerWindow
    }
  }

  /// La plus haute passe devant celle qui est affichée.
  var priority: Int {
    switch self {
    case .seanceStarted: 0
    case .limitReached: 1
    case .limitsReset: 2
    case .seanceEnded: 3
    }
  }

  /// Deux annonces de même type ne coexistent pas : la nouvelle remplace l’ancienne.
  func sameKind(as other: IslandNotice) -> Bool { priority == other.priority }
}

/// File des annonces : une seule affichée, les autres attendent par ordre d’importance.
public struct NoticeQueue: Equatable, Sendable {
  public struct Shown: Equatable, Sendable {
    public var notice: IslandNotice
    public var since: Date

    public init(notice: IslandNotice, since: Date) {
      self.notice = notice
      self.since = since
    }
  }

  public private(set) var current: Shown?
  public private(set) var pending: [IslandNotice] = []

  public init() {}

  public mutating func post(_ notice: IslandNotice, now: Date) {
    if let shown = current, shown.notice.sameKind(as: notice) {
      current = Shown(notice: notice, since: now)
      return
    }
    if let index = pending.firstIndex(where: { $0.sameKind(as: notice) }) {
      pending[index] = notice
      return
    }
    guard let shown = current else {
      current = Shown(notice: notice, since: now)
      return
    }
    if notice.priority > shown.notice.priority {
      // L’annonce interrompue reviendra, avec sa durée entière.
      enqueue(shown.notice)
      current = Shown(notice: notice, since: now)
    } else {
      enqueue(notice)
    }
  }

  /// Retire les annonces arrivées au bout de leur durée (sauf celle survolée) ; renvoie celles qui ont expiré.
  @discardableResult
  public mutating func advance(now: Date, hovered: Bool) -> [IslandNotice] {
    guard let shown = current, !hovered, now >= shown.since.addingTimeInterval(shown.notice.duration) else { return [] }
    showNext(now: now)
    return [shown.notice]
  }

  /// Retire les annonces qui répondent à `matches` (un bouton a été pressé) ; la suivante s’affiche aussitôt.
  public mutating func dismiss(now: Date, _ matches: (IslandNotice) -> Bool) {
    pending.removeAll(where: matches)
    if let shown = current, matches(shown.notice) { showNext(now: now) }
  }

  private mutating func showNext(now: Date) {
    current = pending.isEmpty ? nil : Shown(notice: pending.removeFirst(), since: now)
  }

  private mutating func enqueue(_ notice: IslandNotice) {
    let index = pending.firstIndex { $0.priority < notice.priority } ?? pending.endIndex
    pending.insert(notice, at: index)
  }
}
