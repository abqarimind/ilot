import Foundation

/// Un poste du paquet : `postes/<slug>/AGENTS.md` (ou `roles/<slug>/AGENTS.md`), au format Agent Companies.
public struct PackageRole: Equatable, Sendable, Identifiable {
  /// Le nom du dossier : c’est lui que cite la clé `poste:` d’une étape.
  public var slug: String
  /// `name`, sinon le nom du dossier.
  public var name: String
  public var title: String?
  public var description: String?
  /// Les skills que le poste utilise (`skills`), telles qu’écrites.
  public var skills: [String]
  /// Les consignes du poste : le Markdown sous l’en-tête.
  public var instructions: String

  public var id: String { slug }

  public init(slug: String, name: String, title: String? = nil, description: String? = nil, skills: [String] = [],
              instructions: String = "") {
    self.slug = slug
    self.name = name
    self.title = title
    self.description = description
    self.skills = skills
    self.instructions = instructions
  }
}

/// Une skill du paquet : `skills/<slug>/SKILL.md`, au format Agent Skills, avec ses autres fichiers.
public struct PackageSkill: Equatable, Sendable, Identifiable {
  public var slug: String
  /// `name`, sinon le nom du dossier.
  public var name: String
  public var description: String?
  /// Un dossier `scripts/`, un fichier exécutable ou un fichier de script (`.sh`, `.py`…) se trouve dans la skill.
  public var hasCode: Bool
  /// Ses autres fichiers, en chemins relatifs au paquet : ils voyagent avec elle, sans être lus.
  public var files: [String]

  public var id: String { slug }

  public init(slug: String, name: String, description: String? = nil, hasCode: Bool = false, files: [String] = []) {
    self.slug = slug
    self.name = name
    self.description = description
    self.hasCode = hasCode
    self.files = files
  }
}

/// Une référence du paquet qui ne mène nulle part.
public enum PackageReference: Equatable, Hashable, Sendable {
  /// Une étape cite un poste (`poste:`) absent de `postes/`.
  case stageRole(stage: String, role: String)
  /// Un poste cite une skill absente de `skills/`.
  case roleSkill(role: String, skill: String)
}

/// Pourquoi un dossier n’est pas un paquet.
public enum PackageReadError: Error, Equatable, Sendable {
  /// Le chemin manque, n’est pas un dossier, ou est un lien symbolique.
  case notADirectory
  /// Pas de `PLAYBOOK.md` (un lien symbolique ne compte pas).
  case missingPlaybook
  /// `PLAYBOOK.md` n’est pas du texte, ou n’a pas de titre et d’étape.
  case unreadablePlaybook
  /// Plus de fichiers et de dossiers que le plafond.
  case tooManyFiles(limit: Int)
  /// Plus d’octets que le plafond.
  case tooLarge(limit: Int)
}

/// Un paquet de playbook, lu depuis un dossier : le playbook, ses postes, ses skills, ses modèles, et ce qui a été
/// écarté. Seuls les fichiers prévus sont lus ; un lien symbolique n’est jamais suivi.
///
/// ```text
/// marque/
/// ├── PLAYBOOK.md                  obligatoire
/// ├── postes/<nom>/AGENTS.md       ou roles/<nom>/AGENTS.md
/// ├── skills/<nom>/SKILL.md        et les fichiers de la skill
/// ├── modeles/*.md                 ou templates/*.md
/// └── LICENCE                      ou LICENSE (.md, .txt)
/// ```
public struct PlaybookPackage: Equatable, Sendable {
  /// Les plafonds au-delà desquels un paquet est refusé.
  public struct Limits: Equatable, Sendable {
    /// Fichiers et dossiers, liens compris.
    public var maxFiles: Int
    public var maxBytes: Int

    public init(maxFiles: Int, maxBytes: Int) {
      self.maxFiles = maxFiles
      self.maxBytes = maxBytes
    }

    /// 500 éléments, 20 Mo.
    public static let standard = Limits(maxFiles: 500, maxBytes: 20 * 1024 * 1024)
  }

  /// L’identifiant est le nom du dossier en slug, sans l’extension `.plbk`.
  public var playbook: Playbook
  /// Par nom de dossier.
  public var roles: [PackageRole]
  /// Par nom de dossier.
  public var skills: [PackageSkill]
  /// Les noms des fichiers de `modeles/`.
  public var templates: [String]
  /// Le nom du fichier de licence, s’il y en a un.
  public var licenseFile: String?
  /// Les chemins relatifs écartés, dans l’ordre alphabétique ; un dossier finit par « / ».
  public var rejected: [String]
  /// Les références qui ne mènent nulle part.
  public var brokenReferences: [PackageReference]
  /// Les textes lus, par chemin relatif : la matière de l’audit.
  public var documents: [String: String]

  public init(playbook: Playbook, roles: [PackageRole] = [], skills: [PackageSkill] = [], templates: [String] = [],
              licenseFile: String? = nil, rejected: [String] = [], brokenReferences: [PackageReference] = [],
              documents: [String: String] = [:]) {
    self.playbook = playbook
    self.roles = roles
    self.skills = skills
    self.templates = templates
    self.licenseFile = licenseFile
    self.rejected = rejected
    self.brokenReferences = brokenReferences
    self.documents = documents
  }

  /// Lit le paquet d’un dossier.
  public static func read(directory: URL, limits: Limits = .standard) throws(PackageReadError) -> PlaybookPackage {
    let scan = try PackageScan(root: directory, limits: limits)
    var rejected = scan.rejected
    var documents: [String: String] = [:]

    func text(_ path: String) -> String? {
      guard let text = try? String(contentsOf: directory.appendingPathComponent(path), encoding: .utf8) else {
        rejected.append(path)
        return nil
      }
      documents[path] = text
      return text
    }

    guard scan.hasPlaybook else { throw .missingPlaybook }
    guard let source = try? String(contentsOf: directory.appendingPathComponent(PackageScan.playbookFile),
                                   encoding: .utf8),
          let playbook = Playbook.parse(markdown: source, id: id(of: directory)) else { throw .unreadablePlaybook }
    documents[PackageScan.playbookFile] = source

    let roles = scan.roles.compactMap { folder -> PackageRole? in
      guard let source = text(folder.path + "/AGENTS.md") else { return nil }
      let header = Frontmatter.parse(source)
      return PackageRole(slug: folder.slug, name: header.text("name") ?? folder.slug, title: header.text("title"),
                         description: header.text("description"), skills: header.list("skills"),
                         instructions: header.body.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    let skills = scan.skills.compactMap { folder -> PackageSkill? in
      guard let source = text(folder.path + "/SKILL.md") else { return nil }
      let header = Frontmatter.parse(source)
      return PackageSkill(slug: folder.slug, name: header.text("name") ?? folder.slug,
                          description: header.text("description"), hasCode: folder.hasCode, files: folder.files)
    }
    let templates = scan.templates.filter { text($0) != nil }.map { ($0 as NSString).lastPathComponent }
    if let license = scan.licenseFile { _ = text(license) }

    return PlaybookPackage(playbook: playbook, roles: roles, skills: skills, templates: templates,
                           licenseFile: scan.licenseFile, rejected: rejected.sorted(),
                           brokenReferences: references(playbook: playbook, roles: roles, skills: skills),
                           documents: documents)
  }

  /// « Atelier Démo.plbk » → « atelier-demo ».
  static func id(of directory: URL) -> String {
    let name = directory.pathExtension.lowercased() == "plbk"
      ? directory.deletingPathExtension().lastPathComponent : directory.lastPathComponent
    return Playbook.slug(name)
  }

  /// Les étapes qui citent un poste absent, puis les postes qui citent une skill absente. Les noms se comparent en slug.
  static func references(playbook: Playbook, roles: [PackageRole], skills: [PackageSkill]) -> [PackageReference] {
    let roleKeys = Set(roles.map { Playbook.slug($0.slug) })
    let skillKeys = Set(skills.flatMap { [Playbook.slug($0.slug), Playbook.slug($0.name)] })
    let stageRefs = playbook.stages.compactMap { stage -> PackageReference? in
      guard let role = stage.role, !roleKeys.contains(Playbook.slug(role)) else { return nil }
      return .stageRole(stage: stage.title, role: role)
    }
    let skillRefs = roles.flatMap { role in
      role.skills.filter { !skillKeys.contains(Playbook.slug($0)) }.map { PackageReference.roleSkill(role: role.slug, skill: $0) }
    }
    return stageRefs + skillRefs
  }

  /// Un nom de fichier de script : `.sh`, `.py`, `.js`, `.ts`, `.rb`, `.swift`, `.command`.
  public static func isScript(_ name: String) -> Bool {
    let ext = (name as NSString).pathExtension.lowercased()
    return ["sh", "py", "js", "ts", "rb", "swift", "command"].contains(ext)
  }
}
