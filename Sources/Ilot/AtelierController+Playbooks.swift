import AppKit
import IlotCore

/// Le dossier des playbooks et les paquets : relire, ouvrir, créer, ajouter un exemple ; ouvrir une archive `.plbk`,
/// l’installer ou mettre à jour le paquet du même nom (`PackageActions`) ; copier une skill dans Claude Code.
extension AtelierController {
  /// Playbooks : celui de départ écrit s’il manque, puis tout le dossier relu (fichiers ajoutés ou modifiés à la main
  /// compris), et les skills des paquets installés.
  func loadPlaybooks() {
    let library = PlaybookLibrary(directory: files.playbooks)
    library.installDefaults()
    let playbooks = library.load()
    if playbooks != state.playbooks { state.playbooks = playbooks }
    let skills = library.packageSkills()
    if skills != state.packageSkills { state.packageSkills = skills }
  }

  func openPlaybook(_ id: String?) {
    loadPlaybooks()
    let folder = files.playbooks
    if let id {
      // Un paquet installé s’ouvre par son PLAYBOOK.md.
      NSWorkspace.shared.open(PlaybookLibrary(directory: folder).location(of: id) ?? folder.appendingPathComponent(id + ".md"))
    } else {
      NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
  }

  func createPlaybook(title: String) -> Bool {
    guard let url = PlaybookLibrary(directory: files.playbooks).create(title: title) else { return false }
    loadPlaybooks()
    NSWorkspace.shared.open(url)
    return true
  }

  func installPlaybook(_ playbook: Playbook) {
    PlaybookLibrary(directory: files.playbooks).install(playbook)
    loadPlaybooks()
    // Les projets dont les fichiers correspondent à ce playbook le prennent à la prochaine relecture.
    discover()
  }

  /// Double-clic sur une archive `.plbk`, ou « Installer un paquet… » : la même ouverture.
  func openPackage(_ url: URL) { packages.open(url) }
  func choosePackage() { packages.choose() }
  func installPackage(approvedCodeSkills: Set<String>) { packages.install(approvedCodeSkills: approvedCodeSkills) }
  func cancelPackage() { packages.cancel() }
  func showComparison(_ path: String) { packages.showComparison(path) }
  func copySkill(_ slug: String, of playbook: String) { packages.copySkill(slug, of: playbook) }
}
