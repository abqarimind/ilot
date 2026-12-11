import Foundation
import IlotCore

extension AtelierState {
  /// « Ce qui t’attend », calculé par IlotCore : les sessions de l’îlot, les portes à décider et les boucles dues.
  var attention: AttentionLedger {
    AttentionLedger(
      sessions: waiting.map {
        .session(id: $0.id, project: $0.project, since: $0.since, reason: $0.reason, summary: $0.summary)
      },
      projects: projects.map(signals), now: now, calendar: calendar, blockedDelay: preferences.blockedDelay)
  }

  /// Ce qu’Îlot sait d’un projet pour la santé de sa boucle, « Ce qui t’attend » et le rapport du matin.
  func signals(_ item: ProjectItem) -> ProjectSignals {
    ProjectSignals(card: item.card, playbook: playbook(item.card.playbook), lastActivity: item.lastActivity,
                   stageFile: item.stageFile)
  }

  /// La carte du rapport est dépliée : à la main, sinon tant qu’elle n’a pas été lue aujourd’hui.
  var reportExpanded: Bool {
    reportExpandedByHand ?? (reportReadDay != MorningReport.dayKey(now, calendar: calendar))
  }

  func toggleReport() {
    reportExpandedByHand = !reportExpanded
  }

  /// La page quittée, le rapport compte comme lu : il s’ouvrira replié jusqu’au lendemain.
  func markReportRead() {
    guard morningReport != nil else { return }
    reportReadDay = MorningReport.dayKey(now, calendar: calendar)
    reportExpandedByHand = nil
  }

  /// Ouvre la fiche d’un projet depuis une autre page (Aujourd’hui).
  func open(project root: String) {
    guard place != .projects else {
      projectPath = [root]
      return
    }
    pendingProject = root
    place = .projects
  }
}
