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
  var taken = false
  var problem: String?
  /// Le dossier temporaire de l’archive ouverte, à jeter ensuite.
  var temporary: URL?
}

/// Les paquets de playbook : ouvrir une archive (double-clic, ou « Installer un paquet… »), la montrer dans l’écran
/// d’installation de l’Atelier, puis l’installer dans le dossier des playbooks. Les deux chemins passent par `open`.
final class PackageActions {
  private let state: AtelierState
  private let files: IlotFiles
  /// Met l’Atelier devant ; relit les playbooks après une installation.
  private let present: () -> Void
  private let reload: () -> Void
  /// La fenêtre où poser le choix d’une archive (celle des Réglages, d’où le geste part).
  private let window: () -> NSWindow?
  private var loaded: PackageLoad?
  private var opening: Task<Void, Never>?

  init(state: AtelierState, files: IlotFiles, present: @escaping () -> Void, reload: @escaping () -> Void,
       window: @escaping () -> NSWindow?) {
    self.state = state
    self.files = files
    self.present = present
    self.reload = reload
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
    let playbooks = files.playbooks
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
      self.state.packageInstall = PackageRequest(file: load.file, content: content, taken: load.taken,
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

  func install(approvedCodeSkills: Set<String>) {
    guard let loaded, let opened = loaded.opened else { return }
    let library = PlaybookLibrary(directory: files.playbooks)
    do {
      try library.install(opened.package, from: opened.root, approvedCodeSkills: approvedCodeSkills,
                          origin: loaded.origin)
    } catch {
      log.error("Paquet non installé : \(PackageText.installError(error), privacy: .public)")
      state.packageInstall?.problem = PackageText.installError(error)
      if case .alreadyExists = error { state.packageInstall?.taken = true }
      return
    }
    let title = opened.package.playbook.title
    cancel()
    reload()
    state.packageNotice = PackageText.installed(title)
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

  /// Lit l’archive (ou le dossier) et sa provenance, et regarde si le nom est déjà pris. Jamais sur l’acteur principal.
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
    if let package = load.opened?.package, PlaybookLibrary(directory: playbooks).isTaken(package.playbook.id) {
      load.taken = true
      load.problem = PackageText.installError(.alreadyExists(title: package.playbook.title))
    }
    return load
  }
}
