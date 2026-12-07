import Foundation

/// Ce que l’écran d’installation affiche, calculé une fois : l’en-tête, les signaux du plus grave au moins grave, ce
/// que le paquet apporte (avec le texte brut à lire sur place), les skills à code et les connecteurs. La vue n’y
/// décide rien.
public struct PackageInstallScreen: Equatable, Sendable {
  /// Un élément à lire avant d’installer : une étape, un poste, une skill.
  public struct Detail: Equatable, Sendable, Identifiable {
    public var title: String
    public var text: String?
    /// Les fichiers d’une skill, relatifs à son dossier.
    public var files: [String]

    public var id: String { title }

    public init(title: String, text: String?, files: [String] = []) {
      self.title = title
      self.text = text
      self.files = files
    }
  }

  /// Une ligne de « Ce qu’il apporte ».
  public struct Line: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable {
      case stages
      case roles
      case skills
    }

    public var kind: Kind
    public var text: String
    /// Vide : rien à lire, pas de « Lire ».
    public var details: [Detail]

    public var id: Kind { kind }
  }

  public var title: String
  public var description: String?
  /// « auteurs · version · licence · provenance ».
  public var byline: String?
  /// Les phrases des signaux, la plus grave d’abord.
  public var signals: [String]
  public var lines: [Line]
  /// Les skills qui contiennent du code : une case chacune, décochée par défaut.
  public var codeSkills: [PackageSkill]
  public var connectors: [PackageConnector]

  public init(_ package: PlaybookPackage, installed: Set<String>, origin: PackageOrigin?) {
    let playbook = package.playbook
    let audit = PackageAudit.audit(package, installed: installed)
    title = playbook.title
    description = playbook.description
    byline = PackageText.byline(authors: playbook.authors, version: playbook.version, license: playbook.license,
                                origin: origin)
    signals = audit.signals.enumerated()
      .sorted { ($0.element.severity, $0.offset) < ($1.element.severity, $1.offset) }
      .map { PackageText.signal($0.element) }
    codeSkills = package.skills.filter(\.hasCode)
    connectors = audit.connectors
    lines = [
      Line(kind: .stages,
           text: PackageText.stagesAndDecisions(stages: audit.stageCount, decisions: audit.humanGateCount),
           details: playbook.stages.map { stage in
             Detail(title: stage.title, text: stage.gate == .none || stage.exit.isEmpty ? PackageText.noDecision : stage.exit)
           }),
      Line(kind: .roles, text: PackageText.rolesLine(package.roles.map(\.name)),
           details: package.roles.map { role in
             let parts = [role.description, role.instructions].compactMap { $0 }.filter { !$0.isEmpty }
             return Detail(title: role.name, text: parts.isEmpty ? nil : parts.joined(separator: "\n\n"))
           }),
      Line(kind: .skills, text: PackageText.skillsLine(count: package.skills.count, withCode: codeSkills.count),
           details: package.skills.map { skill in
             let prefix = "skills/\(skill.slug)/"
             let files = skill.files.map { $0.hasPrefix(prefix) ? String($0.dropFirst(prefix.count)) : $0 }
             return Detail(title: skill.name, text: skill.description, files: ["SKILL.md"] + files)
           }),
    ]
  }

  /// La note du pied : elle dit aussi le code quand une case est cochée.
  public static func note(approvedCode: Bool) -> String {
    approvedCode ? PackageText.installNoteWithCode : PackageText.installNote
  }
}

extension PackageSignal {
  /// Du plus grave au moins grave : du code, de l’argent, des caractères cachés, une référence cassée, des fichiers
  /// écartés (ils ne seront pas copiés).
  var severity: Int {
    switch self {
    case .skillHasCode: 0
    case .spendsMoney: 1
    case .invisibleCharacters: 2
    case .brokenReference: 3
    case .rejectedFiles: 4
    }
  }
}

public extension PackageAudit {
  /// Les clés `ToolMatcher.normalize` de ce qui est déjà chez toi, pour l’audit d’un paquet : l’installation lue (ses
  /// outils, et les fiches qu’elle a reconnues) si tu as accepté qu’Îlot la lise, et toujours les fiches marquées
  /// « Je l’ai ». Une fiche compte par son identifiant, son nom et ses traces (hors applications).
  static func installedKeys(readsEnvironment: Bool?, inventory: Set<String>, found: Set<String>, marks: CatalogMarks,
                            targets: [ToolMatcher.MatchTarget]) -> Set<String> {
    let reads = readsEnvironment == true
    var keys = reads ? inventory : []
    for target in targets where (reads && found.contains(target.id)) || marks.mark(for: target.id) == .have {
      keys.insert(ToolMatcher.normalize(target.id))
      keys.insert(ToolMatcher.normalize(target.name))
      for signature in target.signatures where signature.kind != .app {
        keys.insert(ToolMatcher.normalize(signature.name))
      }
    }
    return keys
  }
}
