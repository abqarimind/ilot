import Foundation
import IlotCore

/// Un paquet ouvert pour l’écran d’installation : lu, ou refusé avec sa raison.
struct PackageRequest: Identifiable, Equatable {
  enum Content: Equatable {
    case ready(PlaybookPackage, origin: PackageOrigin?)
    /// L’archive ou le paquet est refusé : la phrase, et un seul bouton « Fermer ».
    case failed(String)
  }

  let id = UUID()
  /// Le nom du fichier ouvert, tel quel.
  var file: String
  var content: Content
  /// Ce que ferait le paquet au playbook installé du même nom ; `nil` : une installation.
  var plan: PackageUpdatePlan?
  /// Le bouton principal est grisé : un playbook du même nom est apparu, ou la mise à jour a été refusée.
  var taken = false
  /// La phrase d’une installation impossible (nom déjà pris, copie échouée), dite dans la feuille.
  var problem: String?
}

/// Une skill d’un paquet installé, dans « Copier dans Claude Code ».
struct SkillCopyKey: Hashable {
  var playbook: String
  var skill: String
}

/// Ce qu’a donné « Copier dans Claude Code » : « Copiée », ou la raison d’un refus.
struct SkillCopyFeedback: Equatable {
  enum Kind {
    case copied
    /// Une skill de ce nom est déjà dans Claude Code : rien n’a été écrasé.
    case exists
    case failed
  }

  var kind: Kind
  var text: String

  init(_ result: Result<Void, SkillCopyError>) {
    switch result {
    case .success: (kind, text) = (.copied, PackageText.skillCopied)
    case .failure(let error): (kind, text) = (error == .exists ? .exists : .failed, PackageText.skillCopyError(error))
    }
  }
}

/// L’écran d’installation vu depuis l’état : ce qui est déjà chez toi, et l’écran calculé par IlotCore.
extension AtelierState {
  /// Ce qui est déjà chez toi : l’installation lue si tu l’as accepté, et les fiches marquées « Je l’ai ».
  var packageInstalledKeys: Set<String> {
    PackageAudit.installedKeys(readsEnvironment: preferences.readsEnvironment, inventory: inventoryKeys,
                               found: Set(inventoryMatches.keys), marks: catalogMarks, targets: catalog.matchTargets)
  }

  /// L’écran d’un paquet lu ; recalculé quand l’installation ou les marques arrivent après l’ouverture.
  func packageScreen(_ package: PlaybookPackage, origin: PackageOrigin?, plan: PackageUpdatePlan?) -> PackageInstallScreen {
    PackageInstallScreen(package, installed: packageInstalledKeys, origin: origin, plan: plan)
  }
}
