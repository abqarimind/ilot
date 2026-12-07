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
  /// Un playbook du même nom existe déjà : « Installer » est grisé.
  var taken = false
  /// La phrase d’une installation impossible (nom déjà pris, copie échouée), dite dans la feuille.
  var problem: String?
}

/// L’écran d’installation vu depuis l’état : ce qui est déjà chez toi, et l’écran calculé par IlotCore.
extension AtelierState {
  /// Ce qui est déjà chez toi : l’installation lue si tu l’as accepté, et les fiches marquées « Je l’ai ».
  var packageInstalledKeys: Set<String> {
    PackageAudit.installedKeys(readsEnvironment: preferences.readsEnvironment, inventory: inventoryKeys,
                               found: Set(inventoryMatches.keys), marks: catalogMarks, targets: catalog.matchTargets)
  }

  /// L’écran d’un paquet lu ; recalculé quand l’installation ou les marques arrivent après l’ouverture.
  func packageScreen(_ package: PlaybookPackage, origin: PackageOrigin?) -> PackageInstallScreen {
    PackageInstallScreen(package, installed: packageInstalledKeys, origin: origin)
  }
}
