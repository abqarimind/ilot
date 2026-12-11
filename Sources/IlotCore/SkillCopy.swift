import Foundation

/// Une skill d’un paquet installé : `skills/<slug>/SKILL.md`.
public struct InstalledSkill: Equatable, Sendable, Identifiable {
  /// Le nom du dossier, et celui qu’elle prend dans Claude Code.
  public var slug: String
  /// `name`, sinon le nom du dossier.
  public var name: String
  public var description: String?

  public var id: String { slug }

  public init(slug: String, name: String, description: String? = nil) {
    self.slug = slug
    self.name = name
    self.description = description
  }
}

/// Pourquoi une skill n’a pas été copiée.
public enum SkillCopyError: Error, Equatable, Sendable {
  /// Un dossier de ce nom existe déjà dans la cible : il n’est jamais écrasé.
  case exists
  /// La skill, ou le paquet, n’est pas là.
  case missing
  case failed
}

public extension PlaybookLibrary {
  /// Les skills de chaque paquet installé, par identifiant de playbook et par nom de dossier. Un playbook `.md` n’en a
  /// pas ; un dossier caché ou un lien est ignoré.
  func packageSkills() -> [String: [InstalledSkill]] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
    var result: [String: [InstalledSkill]] = [:]
    for name in names where !name.hasPrefix(".") && !name.hasSuffix(".md") {
      let folder = directory.appendingPathComponent(name, isDirectory: true)
      let id = PlaybookPackage.id(of: folder)
      guard result[id] == nil, location(of: id)?.deletingLastPathComponent().standardizedFileURL
        == folder.standardizedFileURL else { continue }
      let skills = Self.skills(in: folder)
      if !skills.isEmpty { result[id] = skills }
    }
    return result
  }

  /// Copie la skill `slug` du paquet installé `id` dans `root/<slug>` (dans l’app, `~/.claude/skills`), seulement si
  /// rien n’y porte ce nom. Seuls les fichiers ordinaires voyagent ; le code d’une skill installée sans lui reste dehors,
  /// même s’il a été ajouté depuis. La copie se prépare dans un dossier caché, renommé à la fin. Rend le dossier copié.
  @discardableResult
  func copySkill(_ slug: String, of id: String, to root: URL) throws(SkillCopyError) -> URL {
    let manager = FileManager.default
    guard !slug.isEmpty, !slug.hasPrefix("."), !slug.contains("/"), let location = location(of: id),
          location != file(id) else { throw .missing }
    let folder = location.deletingLastPathComponent()
    let source = folder.appendingPathComponent("skills/\(slug)", isDirectory: true)
    guard Self.isDirectory(source), Self.isRegular(source.appendingPathComponent("SKILL.md")) else { throw .missing }
    let target = root.appendingPathComponent(slug, isDirectory: true)
    guard (try? manager.attributesOfItem(atPath: target.path)) == nil else { throw .exists }

    let withoutCode = PackageInstallRecord.read(from: folder)?.codeLeftOut.contains(slug) == true
    let staging = root.appendingPathComponent(".\(slug).copie-\(UUID().uuidString)", isDirectory: true)
    defer { try? manager.removeItem(at: staging) }
    do {
      try manager.createDirectory(at: staging, withIntermediateDirectories: true)
      for path in Self.regularFiles(in: source) {
        let file = source.appendingPathComponent(path)
        if withoutCode, PackageSkill.isCode("skills/\(slug)/\(path)", executable: manager.isExecutableFile(atPath: file.path)) {
          continue
        }
        let destination = staging.appendingPathComponent(path)
        try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try manager.copyItem(at: file, to: destination)
      }
      // Vérifié encore juste avant : `moveItem` refuse aussi une destination qui existe.
      guard (try? manager.attributesOfItem(atPath: target.path)) == nil else { throw SkillCopyError.exists }
      try manager.moveItem(at: staging, to: target)
    } catch let error as SkillCopyError {
      throw error
    } catch {
      throw .failed
    }
    return target
  }

  private static func skills(in folder: URL) -> [InstalledSkill] {
    let skillsFolder = folder.appendingPathComponent("skills", isDirectory: true)
    let names = (try? FileManager.default.contentsOfDirectory(atPath: skillsFolder.path)) ?? []
    return names.filter { !$0.hasPrefix(".") }.sorted().compactMap { slug in
      let file = skillsFolder.appendingPathComponent("\(slug)/SKILL.md")
      guard isDirectory(skillsFolder.appendingPathComponent(slug)), isRegular(file),
            let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
      let header = Frontmatter.parse(text)
      return InstalledSkill(slug: slug, name: header.text("name") ?? slug, description: header.text("description"))
    }
  }

  /// Les fichiers ordinaires d’un dossier, en chemins relatifs triés ; les liens et les dossiers cachés d’Îlot sont
  /// laissés de côté.
  private static func regularFiles(in folder: URL, prefix: String = "") -> [String] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    return names.sorted().flatMap { name -> [String] in
      guard name != ".DS_Store", !PackageLock.isReserved(name) else { return [] }
      let url = folder.appendingPathComponent(name)
      let path = prefix + name
      if isDirectory(url) { return regularFiles(in: url, prefix: path + "/") }
      return isRegular(url) ? [path] : []
    }
  }

  private static func isDirectory(_ url: URL) -> Bool {
    (try? FileManager.default.attributesOfItem(atPath: url.path))?[.type] as? FileAttributeType == .typeDirectory
  }

  private static func isRegular(_ url: URL) -> Bool {
    (try? FileManager.default.attributesOfItem(atPath: url.path))?[.type] as? FileAttributeType == .typeRegular
  }
}
