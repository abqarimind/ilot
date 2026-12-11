import Foundation
import IlotCore

/// « Nouveau cycle » cliqué : la décision qui fermera le cycle, en attendant la réponse à « Ce que tu retiens de ce
/// cycle ? ». Annuler la feuille ne décide rien.
struct LessonRequest: Identifiable, Equatable {
  let id = UUID()
  var root: String
  var verdict: Verdict
  /// Le motif tapé sous la décision, s’il y en a un.
  var reason: String?
  var project: String
  /// Le cycle qui se ferme.
  var cycle: Int
}

extension AtelierState {
  /// Le rythme de la fiche : choisi, ou proposé par son playbook.
  func loopRhythm(_ card: ProjectCard) -> LoopRhythm? {
    card.loopRhythm(proposedBy: playbook(card.playbook))
  }

  /// La santé de la boucle, calculée par IlotCore ; `nil` pour un projet sans rythme.
  func loopHealth(_ item: ProjectItem) -> LoopHealth? {
    LoopHealth.assess(card: item.card, playbook: playbook(item.card.playbook), now: now, calendar: calendar,
                      blockedDelay: preferences.blockedDelay, lastActivity: item.lastActivity,
                      stageFile: item.stageFile)
  }

  /// La base, si elle est choisie et que son dossier a été trouvé à la dernière lecture.
  var memoryBase: CompanyBase? {
    guard let summary = base.summary, summary.found else { return nil }
    return CompanyBase(root: URL(fileURLWithPath: summary.path, isDirectory: true))
  }
}
