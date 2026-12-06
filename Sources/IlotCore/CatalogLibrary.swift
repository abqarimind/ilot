import Foundation

/// Le catalogue lu sur le disque, et les fichiers qu’il a fallu laisser de côté.
public struct CatalogLoad: Equatable, Sendable {
  public var catalog: Catalog
  /// Noms des fichiers illisibles ou rejetés (« pinceau.md », « modeles/modele-flou.md »), triés.
  public var rejected: [String]

  public init(catalog: Catalog, rejected: [String]) {
    self.catalog = catalog
    self.rejected = rejected
  }
}

/// Lit le catalogue : les fiches fournies avec Îlot (`Catalogue/`, et ses modèles dans `Catalogue/modeles/`), puis
/// les fiches personnelles, qui remplacent une fiche fournie de même nom. N’écrit jamais rien sur le disque.
public struct CatalogLibrary: Sendable {
  public let bundled: URL?
  public let personal: URL?

  public init(bundled: URL?, personal: URL?) {
    self.bundled = bundled
    self.personal = personal
  }

  public func load() -> CatalogLoad {
    var rejected: [String] = []
    var entries: [String: CatalogEntry] = [:]
    for (folder, origin) in [(bundled, CatalogEntry.Origin.bundled), (personal, .personal)] {
      guard let folder else { continue }
      for file in Self.markdownFiles(in: folder) {
        let id = String(file.deletingPathExtension().lastPathComponent)
        if let text = Self.read(file), let entry = CatalogEntry.parse(markdown: text, id: id, origin: origin) {
          entries[id] = entry
        } else {
          rejected.append(file.lastPathComponent)
        }
      }
    }

    var models: [CatalogModel] = []
    if let bundled {
      for file in Self.markdownFiles(in: bundled.appendingPathComponent("modeles", isDirectory: true)) {
        let id = String(file.deletingPathExtension().lastPathComponent)
        if let text = Self.read(file), let model = CatalogModel.parse(markdown: text, id: id) {
          models.append(model)
        } else {
          rejected.append("modeles/" + file.lastPathComponent)
        }
      }
    }

    let sorted = entries.values.sorted {
      let order = $0.name.localizedStandardCompare($1.name)
      return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
    }
    return CatalogLoad(catalog: Catalog(entries: sorted, models: models), rejected: rejected.sorted())
  }

  /// Les fichiers `.md` du dossier, sans les sous-dossiers ni `README.md` ; rien si le dossier manque.
  private static func markdownFiles(in folder: URL) -> [URL] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    return names.sorted().compactMap { name in
      guard name.lowercased().hasSuffix(".md"), name.lowercased() != "readme.md", !name.hasPrefix(".") else { return nil }
      let url = folder.appendingPathComponent(name)
      var isDirectory: ObjCBool = false
      guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
        return nil
      }
      return url
    }
  }

  private static func read(_ url: URL) -> String? {
    try? String(contentsOf: url, encoding: .utf8)
  }
}
