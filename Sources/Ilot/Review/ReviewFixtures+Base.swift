#if DEBUG
import Foundation
import IlotCore

/// La base inventée de Réglages › Base : un chemin sous le dossier de l’utilisateur (abrégé en `~`), jamais lu ni
/// écrit, et aucun `git` lancé.
extension ReviewFixtures {
  static var basePath: String {
    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents/La Ruche").path
  }

  /// 12 commits, le dernier il y a 3 min ; deux playbooks attendent encore dans le dossier d’Îlot.
  static var baseSummary: BaseSummary {
    BaseSummary(path: basePath, found: true, git: .ready, history: BaseHistory(commits: 12, last: now - 180),
                pendingPlaybooks: ["marque.md", "lettre-du-jeudi"])
  }

  /// Le dépôt en plein conflit, tout déjà déménagé.
  static var basePaused: BaseSummary {
    BaseSummary(path: basePath, found: true, git: .paused(.conflict), history: BaseHistory(commits: 31, last: now - 7200),
                pendingPlaybooks: [])
  }
}
#endif
