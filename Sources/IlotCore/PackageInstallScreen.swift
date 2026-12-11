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

  /// Ce que l’écran propose : installer, mettre à jour, rien (déjà à jour), ou un refus et sa phrase.
  public enum Mode: Equatable, Sendable {
    case install
    case update
    case upToDate
    case refused(String)
  }

  public var mode: Mode
  /// Le bouton principal : « Installer » ou « Mettre à jour ».
  public var action: String
  /// En mise à jour : « Version 1.0 → 1.1 ». Déjà à jour : la phrase qui le dit.
  public var versionLine: String?
  public var upToDateText: String?
  /// Le plan d’une mise à jour, s’il y en a une.
  public var plan: PackageUpdatePlan?
  /// Les fichiers à comparer : ta version et la nouvelle, côte à côte.
  public var comparisons: [PackageUpdatePlan.File]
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

  /// `plan` : ce que ferait le paquet au playbook installé du même nom ; `nil` pour une installation.
  public init(_ package: PlaybookPackage, installed: Set<String>, origin: PackageOrigin?,
              plan: PackageUpdatePlan? = nil) {
    let playbook = package.playbook
    let audit = PackageAudit.audit(package, installed: installed)
    self.plan = plan
    switch plan?.outcome {
    case nil: mode = .install
    case .update?: mode = .update
    case .upToDate?: mode = .upToDate
    case .refused(let refusal)?: mode = .refused(PackageText.updateRefused(refusal))
    }
    action = mode == .update ? PackageText.updateAction : PackageText.install
    versionLine = mode == .update ? PackageText.versionChange(from: plan?.installedVersion, to: plan?.offeredVersion) : nil
    upToDateText = mode == .upToDate ? PackageText.upToDate(title: playbook.title, version: playbook.version) : nil
    comparisons = mode == .update ? (plan?.files ?? []).filter { $0.action == .compare && !$0.needsApproval } : []
    title = playbook.title
    description = playbook.description
    // Hors installation, la version se dit ailleurs : « Version 1.0 → 1.1 », « Tu as déjà… en version 1.1 ».
    byline = PackageText.byline(authors: playbook.authors, version: mode == .install ? playbook.version : nil,
                                license: playbook.license, origin: origin)
    signals = audit.signals.enumerated()
      .sorted { ($0.element.severity, $0.offset) < ($1.element.severity, $1.offset) }
      .map { PackageText.signal($0.element) }
    // En mise à jour, seule une skill au code nouveau ou changé demande ton accord.
    codeSkills = switch mode {
    case .install: package.skills.filter(\.hasCode)
    case .update: package.skills.filter { plan?.codeSkills.contains($0.slug) == true }
    case .upToDate, .refused: []
    }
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

  public static func updateNote(approvedCode: Bool) -> String {
    approvedCode ? PackageText.updateNoteWithCode : PackageText.updateNote
  }

  /// « Ce qui change », dans l’ordre : remplacés, ajoutés, gardés, retirés, puis à comparer (les fichiers suivent). Le
  /// code compte seulement si sa case est cochée.
  public func changeLines(approved: Set<String>) -> [String] {
    let changes = plan?.changes(approved: approved) ?? []
    let order: [PackageUpdatePlan.Action] = [.replace, .add, .keepYours, .removedUpstream, .compare]
    return order.compactMap { action in
      let count = changes.count { $0.action == action }
      return count == 0 ? nil : PackageText.changes(action, count: count)
    }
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
