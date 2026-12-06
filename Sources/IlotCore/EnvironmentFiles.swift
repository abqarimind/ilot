import Foundation

/// Petits outils de lecture partagés par les sources de l’inventaire et par `ModelDetector`.
/// Aucun ne garde ni ne renvoie le contenu brut d’un fichier.
enum EnvironmentFiles {
  /// Un fichier présent mais illisible ou mal formé. Ne porte aucun contenu du fichier.
  struct Broken: Error {}

  /// `nil` si le fichier est absent ; lance `Broken` s’il existe sans être un objet JSON.
  static func object(at url: URL, fileManager: FileManager) throws -> [String: Any]? {
    var isDirectory: ObjCBool = false
    guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return nil }
    guard !isDirectory.boolValue, let data = fileManager.contents(atPath: url.path),
          let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { throw Broken() }
    return object
  }

  static func isDirectory(_ url: URL, fileManager: FileManager) -> Bool {
    var isDirectory: ObjCBool = false
    return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
  }

  /// Sous-dossiers visibles, triés par nom. `[]` si le dossier est absent ; lance `Broken` s’il existe sans se lister.
  static func subfolders(of url: URL, fileManager: FileManager) throws -> [URL] {
    guard isDirectory(url, fileManager: fileManager) else { return [] }
    guard let names = try? fileManager.contentsOfDirectory(atPath: url.path) else { throw Broken() }
    return names.filter { !$0.hasPrefix(".") }.sorted()
      .map { url.appendingPathComponent($0, isDirectory: true) }
      .filter { isDirectory($0, fileManager: fileManager) }
  }

  /// Les clés d’un dictionnaire `mcpServers`, triées : les valeurs (url, en-têtes, env, arguments) ne sont jamais lues.
  static func serverNames(in object: [String: Any]) -> [String] {
    ((object["mcpServers"] as? [String: Any])?.keys).map { $0.sorted() } ?? []
  }

  /// Les valeurs `name` d’un tableau d’objets, dans l’ordre, sans les objets sans nom.
  static func names(in value: Any?) -> [String] {
    ((value as? [Any]) ?? []).compactMap { item in
      guard let name = (item as? [String: Any])?["name"] as? String else { return nil }
      let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
      return trimmed.isEmpty ? nil : trimmed
    }
  }

  static func modified(_ url: URL) -> Date {
    (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
  }

  /// Les fichiers `local_*.json` de Claude Desktop, à toute profondeur, du plus récent au plus ancien.
  static func desktopSessionFiles(in directory: URL?, fileManager: FileManager) -> [(url: URL, modified: Date)] {
    guard let directory, isDirectory(directory, fileManager: fileManager),
          let walker = fileManager.enumerator(at: directory, includingPropertiesForKeys: [.contentModificationDateKey],
                                              options: [.skipsHiddenFiles])
    else { return [] }
    var files: [(url: URL, modified: Date)] = []
    for case let url as URL in walker where url.lastPathComponent.hasPrefix("local_") && url.pathExtension == "json" {
      files.append((url, modified(url)))
    }
    return files.sorted { ($0.modified, $1.url.path) > ($1.modified, $0.url.path) }
  }
}
