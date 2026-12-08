import AppKit
import IlotCore
import os
import UniformTypeIdentifiers

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "paquets")

/// Ce qu’une ouverture donne, en valeurs : le paquet lu et d’où l’installer, ou la phrase d’un refus.
nonisolated struct PackageLoad: Sendable {
  var file: String
  var opened: PackageArchive.Opened?
  var origin: PackageOrigin?
  /// Ce que ferait le paquet au playbook installé du même nom ; `nil` : une installation.
  var plan: PackageUpdatePlan?
  var problem: String?
  /// Le dossier temporaire de l’archive ouverte, à jeter ensuite.
  var temporary: URL?
}

/// Les paquets de playbook : ouvrir une archive (double-clic, ou « Installer un paquet… »), la montrer dans l’écran
/// d’installation de l’Atelier, puis l’installer dans le dossier des playbooks, ou mettre à jour celui qui y est déjà.
/// Les deux chemins passent par `open`. Copie aussi une skill d’un paquet installé dans Claude Code.
final class PackageActions {
  private let state: AtelierState
  /// Le dossier des playbooks : celui de la base quand elle existe, sinon celui d’Îlot.
  private let folder: () -> URL?
  /// Met l’Atelier devant ; relit les playbooks après une installation.
  private let present: () -> Void
  private let reload: () -> Void
  /// Le dossier d’un paquet qui vient d’être installé ou mis à jour, et le message de son commit dans la base.
  private let written: (URL, String) -> Void
  /// La fenêtre où poser le choix d’une archive (celle des Réglages, d’où le geste part).
  private let window: () -> NSWindow?
  private var loaded: PackageLoad?
  private var opening: Task<Void, Never>?

  init(state: AtelierState, folder: @escaping () -> URL?, present: @escaping () -> Void, reload: @escaping () -> Void,
       written: @escaping (URL, String) -> Void, window: @escaping () -> NSWindow?) {
    self.state = state
    self.folder = folder
    self.present = present
    self.reload = reload
    self.written = written
    self.window = window
  }

  /// Le type de l’archive : déclaré par l’app installée, sinon reconnu à son extension.
  static var archiveType: UTType {
    UTType("fr.lerouage.playbook") ?? UTType(filenameExtension: "plbk", conformingTo: .data) ?? .zip
  }

  /// Ouvre une archive (ou un dossier de paquet) hors de l’acteur principal, puis montre l’écran d’installation.
  func open(_ url: URL) {
    present()
    opening?.cancel()
    guard let playbooks = folder() else { return }
    opening = Task { [weak self] in
      let load = await Self.load(url, playbooks: playbooks)
      guard let self, !Task.isCancelled else {
        if let temporary = load.temporary { try? FileManager.default.removeItem(at: temporary) }
        return
      }
      self.opening = nil
      self.discard()
      self.loaded = load
      let content: PackageRequest.Content = load.opened.map { .ready($0.package, origin: load.origin) }
        ?? .failed(load.problem ?? PackageText.archiveError(.notAnArchive))
      self.state.packageInstall = PackageRequest(file: load.file, content: content, plan: load.plan,
                                                 problem: load.opened == nil ? nil : load.problem)
      self.present()
    }
  }

  /// « Installer un paquet… » : un choix filtré sur `.plbk`, posé sur la fenêtre d’où vient le geste.
  func choose() {
    let panel = NSOpenPanel()
    panel.title = PackageText.choosePackage
    panel.prompt = PackageText.openPrompt
    panel.allowedContentTypes = [Self.archiveType]
    panel.allowsMultipleSelection = false
    let finish: (NSApplication.ModalResponse) -> Void = { [weak self] response in
      guard response == .OK, let url = panel.url else { return }
      self?.open(url)
    }
    if let window = window() {
      panel.beginSheetModal(for: window, completionHandler: finish)
    } else {
      panel.begin(completionHandler: finish)
    }
  }

  /// Installe le paquet montré, ou met à jour celui du même nom quand l’écran l’a proposé. La mise à jour recalcule son
  /// plan au moment d’écrire : un fichier modifié entre-temps est gardé.
  func install(approvedCodeSkills: Set<String>) {
    guard let loaded, let opened = loaded.opened, let playbooks = folder() else { return }
    let library = PlaybookLibrary(directory: playbooks)
    let title = opened.package.playbook.title
    let version = opened.package.playbook.version
    let notice: String
    do {
      if let plan = loaded.plan {
        let installed = try library.update(opened.package, from: opened.root, approvedCodeSkills: approvedCodeSkills,
                                           origin: loaded.origin)
        let toCompare = plan.changes(approved: approvedCodeSkills).count { $0.action == .compare }
        notice = PackageText.updated(title, toCompare: toCompare)
        written(installed, BaseText.playbookUpdated(title, version: version))
      } else {
        let installed = try library.install(opened.package, from: opened.root, approvedCodeSkills: approvedCodeSkills,
                                            origin: loaded.origin)
        notice = PackageText.installed(title)
        written(installed, BaseText.playbookInstalled(title, version: version))
      }
    } catch {
      log.error("Paquet non installé : \(PackageText.installError(error), privacy: .public)")
      state.packageInstall?.problem = PackageText.installError(error)
      if error != .copyFailed { state.packageInstall?.taken = true }
      return
    }
    cancel()
    reload()
    state.packageNotice = notice
  }

  /// « Montrer les deux » : ta version (si elle est encore là) et la nouvelle, lue dans l’archive ouverte.
  func showComparison(_ path: String) {
    guard let loaded, let root = loaded.opened?.root, let folder = loaded.plan?.folder else { return }
    let files = [folder.appendingPathComponent(path), root.appendingPathComponent(path)]
      .filter { FileManager.default.fileExists(atPath: $0.path) }
    guard !files.isEmpty else { return }
    NSWorkspace.shared.activateFileViewerSelecting(files)
  }

  /// « Copier dans Claude Code » : la skill va dans `~/.claude/skills/<nom>`, jamais par-dessus une autre.
  func copySkill(_ slug: String, of playbook: String) {
    let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/skills", isDirectory: true)
    let key = SkillCopyKey(playbook: playbook, skill: slug)
    do {
      guard let playbooks = folder() else { return }
      try PlaybookLibrary(directory: playbooks).copySkill(slug, of: playbook, to: root)
      state.skillCopies[key] = SkillCopyFeedback(.success(()))
    } catch {
      log.error("Skill non copiée : \(PackageText.skillCopyError(error), privacy: .public)")
      state.skillCopies[key] = SkillCopyFeedback(.failure(error))
    }
  }

  /// Ferme l’écran et jette ce qui a été ouvert.
  func cancel() {
    opening?.cancel()
    opening = nil
    state.packageInstall = nil
    discard()
  }

  private func discard() {
    if let temporary = loaded?.temporary { try? FileManager.default.removeItem(at: temporary) }
    loaded = nil
  }

  /// Lit l’archive (ou le dossier) et sa provenance, puis ce que ferait le paquet au playbook du même nom, s’il y en a
  /// un. Jamais sur l’acteur principal.
  @concurrent
  static func load(_ url: URL, playbooks: URL) async -> PackageLoad {
    var load = PackageLoad(file: url.lastPathComponent, origin: PackageOrigin.read(url))
    let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    if isFolder {
      do {
        load.opened = PackageArchive.Opened(root: url, package: try PlaybookPackage.read(directory: url))
      } catch {
        load.problem = PackageText.readError(error)
      }
    } else {
      let temporary = FileManager.default.temporaryDirectory
        .appendingPathComponent("ilot-paquets", isDirectory: true).appendingPathComponent(UUID().uuidString)
      load.temporary = temporary
      do {
        load.opened = try PackageArchive.load(url, into: temporary)
      } catch {
        load.problem = PackageText.archiveError(error)
      }
    }
    if let opened = load.opened {
      load.plan = PlaybookLibrary(directory: playbooks).updatePlan(for: opened.package, from: opened.root)
    }
    return load
  }
}
