import Foundation

/// Pourquoi un paquet ne s’installe pas.
public enum PackageInstallError: Error, Equatable, Sendable {
  /// Un playbook du même identifiant existe déjà (fichier `.md`, dossier, ou la base intégrée).
  case alreadyExists(title: String)
  /// L’identifiant du paquet est vide.
  case invalidName
  /// La copie a échoué : rien n’a été installé, ou rien n’a changé.
  case copyFailed
  /// Une mise à jour : ce paquet est déjà installé tel quel.
  case upToDate(title: String)
  /// Une mise à jour refusée : ce paquet ne met pas à jour celui qui est installé.
  case updateRefused(PackageUpdatePlan.Refusal)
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
      let originCopy = staging.appendingPathComponent(PackageLock.originFolder, isDirectory: true)
      for path in paths {
        try Self.copy(path, from: root, to: staging)
        try Self.copy(path, from: root, to: originCopy)
      }
      let record = PackageInstallRecord(version: package.playbook.version, origin: origin, installedAt: now,
                                        codeLeftOut: leftOut, files: PackageLock.digests(of: paths, in: staging),
                                        authors: package.playbook.authors)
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

  /// Copie un fichier ordinaire de `root` vers le même chemin sous `target`, en remplaçant ce qui s’y trouve. Un lien
  /// glissé après la lecture n’est jamais suivi.
  static func copy(_ path: String, from root: URL, to target: URL) throws {
    let manager = FileManager.default
    let source = root.appendingPathComponent(path)
    guard (try manager.attributesOfItem(atPath: source.path))[.type] as? FileAttributeType == .typeRegular
    else { throw PackageInstallError.copyFailed }
    let destination = target.appendingPathComponent(path)
    try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
    if (try? manager.attributesOfItem(atPath: destination.path)) != nil { try manager.removeItem(at: destination) }
    try manager.copyItem(at: source, to: destination)
  }

  /// Les chemins à copier, dans l’ordre, et les skills dont le code reste de côté. Les textes lus (playbook, postes,
  /// `SKILL.md`, modèles, licence), puis les fichiers des skills, sans leur code si elles ne sont pas approuvées.
  static func copyList(_ package: PlaybookPackage, root: URL,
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
