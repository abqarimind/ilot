import Foundation

/// Les trois formats d’export d’un playbook : ton playbook n’est pas enfermé dans Îlot.
public enum PlaybookExportFormat: String, Sendable, CaseIterable, Identifiable {
  /// L’archive `.plbk`, qu’Îlot (ou un autre) installe d’un double-clic.
  case package
  /// Un dossier de plugin Claude Code : `claude --plugin-dir <dossier>`.
  case claudePlugin
  /// Un dossier au format Agent Companies (`COMPANY.md`).
  case agentCompanies

  public var id: String { rawValue }
}

/// Pourquoi un export n’a pas eu lieu. Dans tous les cas, rien n’a été laissé à moitié écrit.
public enum PlaybookExportError: Error, Equatable, Sendable {
  /// Le playbook n’est plus dans le dossier.
  case missing
  /// Son fichier, ou son paquet, ne se lit plus.
  case unreadable
  /// L’écriture a échoué.
  case failed
}

public extension PlaybookLibrary {
  /// Exporte le playbook `id`. Pour `.package`, `destination` est l’archive voulue (`~/Downloads/marque.plbk`) ; pour
  /// les dossiers, celui qui recevra l’export. Un nom pris devient « marque-2 », « marque-3 »… Rend ce qui a été écrit.
  ///
  /// Le paquet est d’abord préparé dans un dossier temporaire : un playbook `.md` (ou la base intégrée) y devient un
  /// `PLAYBOOK.md` écrit en anglais ; un paquet installé y est copié tel qu’il est maintenant, sans `.ilot-*`, sans lien,
  /// sans le code d’une skill installée sans lui. Les trois formats partent de ce paquet propre.
  @discardableResult
  func export(_ id: String, as format: PlaybookExportFormat, to destination: URL) throws(PlaybookExportError) -> URL {
    let manager = FileManager.default
    let work = manager.temporaryDirectory.appendingPathComponent("ilot-export-" + UUID().uuidString, isDirectory: true)
    defer { try? manager.removeItem(at: work) }
    let root = try stage(id, into: work)
    let package: PlaybookPackage
    do {
      package = try PlaybookPackage.read(directory: root)
    } catch {
      throw .unreadable
    }
    switch format {
    case .package:
      let name = destination.deletingPathExtension().lastPathComponent
      return try ExportPlacement.place(in: destination.deletingLastPathComponent(),
                                       name: name.isEmpty ? package.playbook.id : name,
                                       extension: destination.pathExtension.isEmpty ? "plbk" : destination.pathExtension) {
        hidden, _ in try PackageArchive.create(from: root, at: hidden)
      }
    case .claudePlugin:
      return try ExportPlacement.place(in: destination, name: ExportMetadata.name(of: package.playbook)) { hidden, name in
        try ExportPlacement.write(PluginExport.files(package, folder: name), from: root, into: hidden)
      }
    case .agentCompanies:
      return try ExportPlacement.place(in: destination, name: ExportMetadata.name(of: package.playbook)) { hidden, _ in
        try ExportPlacement.write(AgentCompaniesExport.files(package), from: root, into: hidden)
      }
    }
  }

  /// Prépare le paquet propre de `id` dans `work/<slug>` et rend ce dossier.
  internal func stage(_ id: String, into work: URL) throws(PlaybookExportError) -> URL {
    let slug = Playbook.slug(id).isEmpty ? "playbook" : Playbook.slug(id)
    let root = work.appendingPathComponent(slug, isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      guard let location = location(of: id) else {
        guard let builtIn = Playbook.defaults.first(where: { $0.id == id }) else { throw PlaybookExportError.missing }
        try write(builtIn, into: root)
        return root
      }
      if location == file(id) {
        guard let text = try? String(contentsOf: location, encoding: .utf8),
              let playbook = Playbook.parse(markdown: text, id: id) else { throw PlaybookExportError.unreadable }
        try write(playbook, into: root)
      } else {
        try copyInstalled(location.deletingLastPathComponent(), into: root)
      }
      return root
    } catch let error as PlaybookExportError {
      throw error
    } catch {
      throw .failed
    }
  }

  private func write(_ playbook: Playbook, into root: URL) throws {
    try Data(playbook.markdown(language: .english).utf8)
      .write(to: root.appendingPathComponent(PackageScan.playbookFile))
  }

  /// Les fichiers qu’Îlot retient à la lecture du paquet installé, tels qu’ils sont maintenant ; le code d’une skill
  /// installée sans lui reste dehors, même ajouté depuis à la main.
  private func copyInstalled(_ folder: URL, into root: URL) throws {
    guard let package = try? PlaybookPackage.read(directory: folder) else { throw PlaybookExportError.unreadable }
    let leftOut = Set(PackageInstallRecord.read(from: folder)?.codeLeftOut ?? [])
    let approved = Set(package.skills.map(\.slug)).subtracting(leftOut)
    for path in Self.copyList(package, root: folder, approved: approved).paths {
      try Self.copy(path, from: folder, to: root)
    }
  }
}
