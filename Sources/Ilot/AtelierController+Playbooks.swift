import AppKit
import IlotCore

/// Le dossier des playbooks et les paquets : relire, ouvrir, créer, ajouter un exemple ; ouvrir une archive `.plbk`,
/// l’installer ou mettre à jour le paquet du même nom (`PackageActions`) ; copier une skill dans Claude Code ;
/// exporter un playbook (`ExportActions`). Avec une
/// base, le dossier est celui de la base, et chaque playbook qu’Îlot y écrit est commité.
extension AtelierController {
  /// Où se lisent et s’écrivent les playbooks : la base quand elle existe, sinon le dossier d’Îlot.
  var playbooksFolder: URL { base.playbooksFolder }

  /// Playbooks : celui de départ écrit s’il manque (dans le dossier d’Îlot seulement : dans la base, il n’est écrit que
  /// si on l’ouvre), puis tout le dossier relu (fichiers ajoutés ou modifiés à la main compris), et les skills des
  /// paquets installés.
  func loadPlaybooks() {
    let library = PlaybookLibrary(directory: playbooksFolder)
    if base.current == nil { library.installDefaults() }
    let playbooks = library.load()
    if playbooks != state.playbooks { state.playbooks = playbooks }
    let skills = library.packageSkills()
    if skills != state.packageSkills { state.packageSkills = skills }
  }

  /// Le dossier des playbooks a changé (base choisie, déménagement, paquet installé) : tout est relu.
  func playbooksChanged() {
    loadPlaybooks()
    discover()
  }

  func openPlaybook(_ id: String?) {
    let folder = playbooksFolder
    let library = PlaybookLibrary(directory: folder)
    // Dans la base, un playbook de départ n’existe en fichier qu’au moment de le modifier.
    if let id, base.current != nil, library.location(of: id) == nil, Playbook.defaults.contains(where: { $0.id == id }) {
      for written in library.installDefaults() {
        let title = Playbook.defaults.first { $0.id == written }?.title ?? written
        base.commitPlaybook(at: library.file(written), message: BaseText.playbookAdded(title))
      }
    }
    loadPlaybooks()
    if let id {
      // Un paquet installé s’ouvre par son PLAYBOOK.md.
      NSWorkspace.shared.open(library.location(of: id) ?? library.file(id))
    } else {
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
  }

  func createPlaybook(title: String) -> Bool {
    let library = PlaybookLibrary(directory: playbooksFolder)
    guard let url = library.create(title: title) else { return false }
    base.commitPlaybook(at: url, message: BaseText.playbookAdded(title.trimmingCharacters(in: .whitespacesAndNewlines)))
    loadPlaybooks()
    NSWorkspace.shared.open(url)
    return true
  }

  func installPlaybook(_ playbook: Playbook) {
    let library = PlaybookLibrary(directory: playbooksFolder)
    if library.install(playbook) {
      base.commitPlaybook(at: library.file(playbook.id), message: BaseText.playbookAdded(playbook.title))
    }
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
  func exportPlaybook(_ id: String, as format: PlaybookExportFormat) { exports.export(id, as: format) }
  func revealExport(_ url: URL) { exports.reveal(url) }

  // MARK: Base

  func chooseBase() { base.choose() }
  func createBase() { base.createInDocuments() }
  func revealBase() { base.reveal() }
  func movePlaybooks() { base.movePlaybooks() }

  /// Le chemin de la base, enregistré dans les préférences (sans toucher au reste).
  func saveBasePath(_ path: String) {
    var preferences = Preferences.load(from: files.preferences)
    preferences.basePath = path
    settings.save(preferences)
  }
}
