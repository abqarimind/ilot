import Foundation

/// Le modèle vu en dernier, et quand.
public struct DetectedModel: Equatable, Sendable {
  /// Identifiant normalisé (`claude-opus-5-5`).
  public var id: String
  /// Date de modification du fichier où il a été lu.
  public var seenAt: Date

  public init(id: String, seenAt: Date) {
    self.id = id
    self.seenAt = seenAt
  }
}

/// Devine le modèle utilisé : `model` de la session de bureau la plus récente, ou `message.model` de la dernière
/// réponse du transcript le plus récent. La plus récente des deux sources gagne.
public enum ModelDetector {
  /// Combien d’octets lire à la fin d’un transcript.
  static let tailBytes = 65_536
  /// Combien de fichiers essayer, du plus récent au plus ancien, avant d’abandonner une source.
  static let attempts = 10

  /// En minuscules, sans suffixe entre crochets (`[1m]`), sans date finale `-AAAAMMJJ`. `nil` pour un nom vide ou
  /// synthétique (`<synthetic>`).
  public static func normalize(_ raw: String) -> String? {
    var text = raw.lowercased().replacing(/\[[^\]]*\]/, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, !text.hasPrefix("<") else { return nil }
    if let date = text.firstMatch(of: /-\d{8}$/), date.range.lowerBound != text.startIndex {
      text.removeSubrange(date.range)
    }
    return text
  }

  public static func detect(_ roots: EnvironmentRoots, fileManager: FileManager = .default) -> DetectedModel? {
    [fromDesktop(roots.desktopSessions, fileManager: fileManager),
     fromTranscripts(roots.claudeConfig.appendingPathComponent("projects", isDirectory: true), fileManager: fileManager)]
      .compactMap { $0 }
      .max { $0.seenAt < $1.seenAt }
  }

  /// L’identifiant du catalogue qui désigne `id` : le même, sinon le plus long qui le prolonge ou qu’il prolonge
  /// d’un suffixe qui n’est pas un numéro de version. `claude-opus-5-5-20261001` donne `claude-opus-5-5` ;
  /// `claude-opus-5-5` ne donne jamais `claude-opus-5`, qui est un autre modèle.
  public static func resolve(_ id: String, among catalogIDs: [String]) -> String? {
    let id = id.lowercased()
    if let exact = catalogIDs.first(where: { $0.lowercased() == id }) { return exact }
    return catalogIDs
      .filter { extends($0.lowercased(), id) || extends(id, $0.lowercased()) }
      .max { $0.count < $1.count }
  }

  // MARK: - Sources

  static func fromDesktop(_ directory: URL?, fileManager: FileManager) -> DetectedModel? {
    for file in EnvironmentFiles.desktopSessionFiles(in: directory, fileManager: fileManager).prefix(attempts) {
      guard let object = try? EnvironmentFiles.object(at: file.url, fileManager: fileManager),
            let raw = object["model"] as? String, let id = normalize(raw)
      else { continue }
      return DetectedModel(id: id, seenAt: file.modified)
    }
    return nil
  }

  /// Les `.jsonl` directement dans `projects/*/`, du plus récent au plus ancien.
  static func fromTranscripts(_ projects: URL, fileManager: FileManager) -> DetectedModel? {
    let folders = (try? EnvironmentFiles.subfolders(of: projects, fileManager: fileManager)) ?? []
    let files = folders.flatMap { folder in
      ((try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey],
                                             options: [.skipsHiddenFiles])) ?? [])
        .filter { $0.pathExtension == "jsonl" }
        .map { (url: $0, modified: EnvironmentFiles.modified($0)) }
    }
    for file in files.sorted(by: { $0.modified > $1.modified }).prefix(attempts) {
      if let id = lastAssistantModel(fileAt: file.url) { return DetectedModel(id: id, seenAt: file.modified) }
    }
    return nil
  }

  /// Le modèle de la dernière ligne `assistant` non synthétique, lue dans les derniers `tailBytes` octets.
  static func lastAssistantModel(fileAt url: URL) -> String? {
    guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
    defer { try? handle.close() }
    guard let size = try? handle.seekToEnd() else { return nil }
    let start = size > UInt64(tailBytes) ? size - UInt64(tailBytes) : 0
    guard (try? handle.seek(toOffset: start)) != nil, var data = try? handle.readToEnd() else { return nil }
    // La première ligne d’une fin de fichier est probablement coupée.
    if start > 0, let newline = data.firstIndex(of: 0x0A) { data = Data(data[data.index(after: newline)...]) }
    for line in String(decoding: data, as: UTF8.self).split(separator: "\n").reversed() where line.contains("\"assistant\"") {
      guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
            object["type"] as? String == "assistant", object["isSidechain"] as? Bool != true,
            let raw = (object["message"] as? [String: Any])?["model"] as? String, let id = normalize(raw)
      else { continue }
      return id
    }
    return nil
  }

  /// Vrai si `longer` vaut `prefix-reste` et que `reste` ne commence pas par un numéro de version (court et chiffré).
  static func extends(_ longer: String, _ prefix: String) -> Bool {
    guard longer.hasPrefix(prefix + "-") else { return false }
    let first = longer.dropFirst(prefix.count + 1).split(separator: "-", omittingEmptySubsequences: false).first ?? ""
    let isVersion = first.count < 8 && first.allSatisfy { $0.isASCII && $0.isNumber }
    return !first.isEmpty && !isVersion
  }
}
