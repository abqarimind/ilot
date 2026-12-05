import Foundation
import IlotCore

/// Annonces passagères de l’îlot (limites d’usage, séance) et notification système des fins de limite.
/// Une seule annonce à l’écran ; les autres attendent leur tour (voir `NoticeQueue`).
final class Announcements {
  private var queue = NoticeQueue()
  private var announcer: LimitAnnouncer?
  private let notifier: any UserNotifier

  init(notifier: any UserNotifier) {
    self.notifier = notifier
  }

  /// L’annonce affichée.
  var current: IslandNotice? { queue.current?.notice }

  /// La carte « Séance terminée » est affichée ou attend son tour.
  var endCardPosted: Bool {
    ([queue.current?.notice].compactMap { $0 } + queue.pending).contains { if case .seanceEnded = $0 { true } else { false } }
  }

  /// À appeler après la première lecture du spool : ce qui y est déjà ne sera pas annoncé comme nouveau.
  func begin(board: SessionBoard) {
    announcer = LimitAnnouncer(board: board)
  }

  /// Limite atteinte : une annonce si l’îlot est visible. Fin de limite récente : notification système, même hors séance,
  /// et annonce si l’îlot est visible.
  func update(board: SessionBoard, now: Date, visible: Bool) {
    guard var announcer else { return }
    for action in announcer.update(board: board, now: now, visible: visible) {
      switch action {
      case .showLimit(let resetAt):
        queue.post(.limitReached(resetAt: resetAt), now: now)
      case .notifyReset(let reset):
        let text = IslandText.resetNotification(sessions: reset.sessions.count)
        notifier.notify(title: text.title, body: text.body)
        if visible { queue.post(.limitsReset, now: now) }
      }
    }
    self.announcer = announcer
  }

  func post(_ notice: IslandNotice, now: Date) {
    queue.post(notice, now: now)
  }

  /// Retire l’annonce arrivée au bout de sa durée (gardée tant qu’elle est survolée) ; renvoie celles qui ont expiré.
  func advance(now: Date, hovered: Bool) -> [IslandNotice] {
    queue.advance(now: now, hovered: hovered)
  }

  func dismissEndCard(now: Date) {
    queue.dismiss(now: now) { if case .seanceEnded = $0 { true } else { false } }
  }

  /// Fin de séance : plus rien à annoncer à l’écran.
  func clear(now: Date) {
    queue.dismiss(now: now) { _ in true }
  }
}
