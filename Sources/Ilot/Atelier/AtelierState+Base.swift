import Foundation
import IlotCore

/// Réglages › Base, tel que l’état le garde : ce qui a été lu sur le disque (hors de l’acteur principal), et le
/// compte rendu du dernier geste.
struct BasePanel: Equatable {
  /// `nil` : pas de base choisie.
  var summary: BaseSummary?
  /// Le dossier où se lisent les playbooks : celui de la base, sinon celui d’Îlot.
  var playbooksFolder = ""
  /// Le dossier où s’écrivent les skills décortiquées d’une session : celui de la base, sinon celui d’Îlot.
  var skillsFolder = ""
  /// Un geste est en cours (mise en place, déménagement) : ses boutons attendent.
  var working = false
  /// Ce qu’a donné le dernier geste, ou pourquoi il n’a pas eu lieu.
  var notice: String?
}

extension AtelierState {
  /// Le volet calculé par IlotCore.
  var baseScreen: BaseScreen {
    BaseScreen(summary: base.summary, home: FileManager.default.homeDirectoryForCurrentUser.path, now: now,
               calendar: calendar)
  }
}
