import AppKit
import IlotCore
import os

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "exports")

/// « Exporter », dans Réglages › Playbooks : choisir où (l’archive `.plbk`, ou le dossier qui recevra un plugin Claude
/// Code ou un paquet Agent Companies), écrire l’export hors de l’acteur principal, puis poser la ligne de retour. Tout
/// ce qui décide (le paquet propre, les noms, les textes) est dans IlotCore.
final class ExportActions {
  private let state: AtelierState
  /// Le dossier des playbooks : celui de la base quand elle existe, sinon celui d’Îlot.
  private let folder: () -> URL?
  /// La fenêtre où poser le choix (celle des Réglages, d’où le geste part).
  private let window: () -> NSWindow?

  init(state: AtelierState, folder: @escaping () -> URL?, window: @escaping () -> NSWindow?) {
    self.state = state
    self.folder = folder
    self.window = window
  }

  /// Demande où écrire l’export, puis l’écrit.
  func export(_ id: String, as format: PlaybookExportFormat) {
    let title = state.playbooks.first { $0.id == id }?.title ?? id
    let panel: NSSavePanel
    if format == .package {
      panel = NSSavePanel()
      panel.nameFieldStringValue = ExportText.suggestedName(id)
      panel.allowedContentTypes = [PackageActions.archiveType]
    } else {
      let open = NSOpenPanel()
      open.canChooseFiles = false
      open.canChooseDirectories = true
      open.allowsMultipleSelection = false
      open.message = ExportText.panelMessage(format, folder: ExportText.folderName(id))
      panel = open
    }
    panel.title = ExportText.panelTitle(format, playbook: title)
    panel.prompt = ExportText.panelPrompt
    panel.canCreateDirectories = true
    let finish: (NSApplication.ModalResponse) -> Void = { [weak self] response in
      guard response == .OK, let destination = panel.url else { return }
      self?.write(id, as: format, to: destination)
    }
    if let window = window() {
      panel.beginSheetModal(for: window, completionHandler: finish)
    } else {
      panel.begin(completionHandler: finish)
    }
  }

  /// « Montrer dans le Finder » : l’export sélectionné.
  func reveal(_ url: URL) {
    NSWorkspace.shared.activateFileViewerSelecting([url])
  }

  private func write(_ id: String, as format: PlaybookExportFormat, to destination: URL) {
    guard let playbooks = folder() else { return }
    Task { [weak self] in
      let result = await Self.run(id, as: format, to: destination, playbooks: playbooks)
      if case .failure(let error) = result {
        log.error("Export raté : \(ExportText.error(error), privacy: .public)")
      }
      self?.state.exportOutcome = ExportOutcome(playbook: id, format: format, result: result,
                                                home: FileManager.default.homeDirectoryForCurrentUser)
    }
  }

  /// L’écriture, jamais sur l’acteur principal.
  @concurrent
  private static func run(_ id: String, as format: PlaybookExportFormat, to destination: URL,
                          playbooks: URL) async -> Result<URL, PlaybookExportError> {
    do {
      return .success(try PlaybookLibrary(directory: playbooks).export(id, as: format, to: destination))
    } catch {
      return .failure(error)
    }
  }
}
