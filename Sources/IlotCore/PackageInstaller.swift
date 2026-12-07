import Foundation

/// Pourquoi un paquet ne s’installe pas.
public enum PackageInstallError: Error, Equatable, Sendable {
  /// Un playbook du même identifiant existe déjà (fichier `.md`, dossier, ou la base intégrée).
  case alreadyExists(title: String)
  /// L’identifiant du paquet est vide.
  case invalidName
  /// La copie a échoué : rien n’a été installé.
  case copyFailed
}

/// Ce qu’Îlot note dans `.ilot-install.json`, à la racine du paquet installé : la version, la provenance, le jour, et
/// les skills dont le code a été laissé de côté. Les empreintes viendront avec les mises à jour.
public struct PackageInstallRecord: Codable, Equatable, Sendable {
  public static let fileName = ".ilot-install.json"

  public var version: String?
  public var origin: PackageOrigin?
  public var installedAt: Date
  /// Les noms de dossier des skills installées sans leur code.
  public var codeLeftOut: [String]

  public init(version: String?, origin: PackageOrigin?, installedAt: Date, codeLeftOut: [String]) {
    self.version = version
    self.origin = origin
    self.installedAt = installedAt
    self.codeLeftOut = codeLeftOut
  }

  /// Le fichier d’un paquet installé ; `nil` s’il manque ou ne se lit pas.
  public static func read(from folder: URL) -> PackageInstallRecord? {
    guard let data = try? Data(contentsOf: folder.appendingPathComponent(fileName)) else { return nil }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try? decoder.decode(PackageInstallRecord.self, from: data)
  }

  func data() throws -> Data {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(self)
  }
}

public extension PackageSkill {
  /// Un fichier de skill qui est du code : sous un dossier `scripts/`, un script (`.sh`, `.py`…) ou un exécutable.
  /// `path` est relatif au paquet (`skills/<nom>/…`).
  static func isCode(_ path: String, executable: Bool) -> Bool {
    let parts = path.split(separator: "/").map(String.init)
    let folders = parts.count > 3 ? parts[2..<(parts.count - 1)] : []
    return executable || folders.contains("scripts") || PlaybookPackage.isScript(parts.last ?? "")
  }
}

public extension PlaybookLibrary {
  /// Un playbook de cet identifiant existe : un fichier `<id>.md`, une entrée `<id>`, ou la base intégrée.
  func isTaken(_ id: String) -> Bool {
    Playbook.defaults.contains { $0.id == id }
      || FileManager.default.fileExists(atPath: file(id).path)
      || (try? FileManager.default.attributesOfItem(atPath: directory.appendingPathComponent(id).path)) != nil
  }

  /// Installe un paquet lu depuis `root` en dossier `<id>/` : seuls les fichiers retenus à la lecture sont copiés.
  /// Une skill à code absente de `approvedCodeSkills` (noms de dossier) arrive sans son code. La copie se fait dans un
  /// dossier caché voisin, renommé à la fin : un paquet est installé en entier ou pas du tout. Rend le dossier installé.
  @discardableResult
  func install(_ package: PlaybookPackage, from root: URL, approvedCodeSkills: Set<String>,
               origin: PackageOrigin? = nil, now: Date = Date()) throws(PackageInstallError) -> URL {
    let id = package.playbook.id
    guard !id.isEmpty, !id.hasPrefix(".") else { throw .invalidName }
    guard !isTaken(id) else { throw .alreadyExists(title: package.playbook.title) }
    let manager = FileManager.default
    let destination = directory.appendingPathComponent(id, isDirectory: true)
    let staging = directory.appendingPathComponent(".\(id).installation-\(UUID().uuidString)", isDirectory: true)
    defer { try? manager.removeItem(at: staging) }
    do {
      try manager.createDirectory(at: staging, withIntermediateDirectories: true)
      let (paths, leftOut) = Self.copyList(package, root: root, approved: approvedCodeSkills)
      for path in paths {
        let source = root.appendingPathComponent(path)
        // Un fichier ordinaire seulement : un lien glissé après la lecture n’est jamais suivi.
        guard (try manager.attributesOfItem(atPath: source.path))[.type] as? FileAttributeType == .typeRegular
        else { throw PackageInstallError.copyFailed }
        let target = staging.appendingPathComponent(path)
        try manager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try manager.copyItem(at: source, to: target)
      }
      let record = PackageInstallRecord(version: package.playbook.version, origin: origin, installedAt: now,
                                        codeLeftOut: leftOut)
      try record.data().write(to: staging.appendingPathComponent(PackageInstallRecord.fileName), options: .atomic)
      // Vérifié encore juste avant : `moveItem` refuse aussi une destination qui existe.
      guard !isTaken(id) else { throw PackageInstallError.alreadyExists(title: package.playbook.title) }
      try manager.moveItem(at: staging, to: destination)
    } catch let error as PackageInstallError {
      throw error
    } catch {
      throw .copyFailed
    }
    return destination
  }

  /// Les chemins à copier, dans l’ordre, et les skills dont le code reste de côté. Les textes lus (playbook, postes,
  /// `SKILL.md`, modèles, licence), puis les fichiers des skills, sans leur code si elles ne sont pas approuvées.
  private static func copyList(_ package: PlaybookPackage, root: URL,
                               approved: Set<String>) -> (paths: [String], leftOut: [String]) {
    var leftOut: [String] = []
    var paths = package.documents.keys.sorted()
    for skill in package.skills {
      let keepsCode = !skill.hasCode || approved.contains(skill.slug)
      if !keepsCode { leftOut.append(skill.slug) }
      paths += skill.files.filter { path in
        keepsCode || !PackageSkill.isCode(path, executable: FileManager.default.isExecutableFile(
          atPath: root.appendingPathComponent(path).path))
      }
    }
    return (paths, leftOut)
  }
}
