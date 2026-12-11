import Foundation

/// Un connecteur est-il déjà chez toi ?
public enum ConnectorPresence: Equatable, Sendable {
  case present
  case missing
}

/// Un connecteur demandé par le paquet, et sa présence dans ton installation.
public struct PackageConnector: Equatable, Sendable, Identifiable {
  public var name: String
  public var access: ToolAccess?
  public var optional: Bool
  public var presence: ConnectorPresence

  public var id: String { name }

  public init(name: String, access: ToolAccess?, optional: Bool, presence: ConnectorPresence) {
    self.name = name
    self.access = access
    self.optional = optional
    self.presence = presence
  }
}

/// Un fait constaté qui mérite l’attention avant d’installer. Ce n’est pas un jugement : Îlot ne peut pas certifier
/// qu’une consigne est inoffensive.
public enum PackageSignal: Equatable, Sendable {
  /// Le nom d’une skill qui contient du code.
  case skillHasCode(String)
  /// Le nom d’un connecteur ou d’un outil d’étape qui engage de l’argent.
  case spendsMoney(String)
  /// Le chemin d’un texte qui contient des caractères invisibles.
  case invisibleCharacters(String)
  /// Les fichiers écartés.
  case rejectedFiles([String])
  /// Une référence qui ne mène nulle part.
  case brokenReference(PackageReference)

  // Le spec prévoit un signal pour le cumul « lecture de contenu extérieur + accès à des données privées + écriture
  // vers l’extérieur ». Les étiquettes actuelles (lecture, écriture, engage de l’argent) ne disent ni si un contenu
  // vient de l’extérieur, ni si une donnée est privée : ce signal attend des étiquettes plus fines.
}

/// Ce que l’écran d’installation affiche d’un paquet, dans l’ordre : ce qu’il apporte, ce qu’il demande, ce qui
/// mérite ton attention.
public struct PackageAudit: Equatable, Sendable {
  public var stageCount: Int
  /// Les étapes fermées par une décision humaine.
  public var humanGateCount: Int
  public var roles: [PackageRole]
  public var skills: [PackageSkill]
  /// Les noms des skills qui contiennent du code.
  public var skillsWithCode: [String]
  /// Les connecteurs demandés, dans l’ordre écrit.
  public var connectors: [PackageConnector]
  /// Vide quand rien n’est à signaler.
  public var signals: [PackageSignal]

  /// L’audit d’un paquet. `installed` contient les clés `ToolMatcher.normalize` des outils de ton installation.
  public static func audit(_ package: PlaybookPackage, installed: Set<String>) -> PackageAudit {
    let playbook = package.playbook
    let connectors = playbook.connectors.map { connector in
      PackageConnector(name: connector.name, access: connector.access, optional: connector.optional,
                       presence: installed.contains(ToolMatcher.normalize(connector.name)) ? .present : .missing)
    }
    let withCode = package.skills.filter(\.hasCode).map(\.name)

    var signals: [PackageSignal] = withCode.map { .skillHasCode($0) }
    // Les connecteurs d’abord, puis les outils des étapes qu’ils ne nomment pas déjà.
    var spending = Set<String>()
    for tool in playbook.connectors + playbook.stages.flatMap(\.tools) where tool.access == .spendsMoney {
      guard spending.insert(ToolMatcher.normalize(tool.name)).inserted else { continue }
      signals.append(.spendsMoney(tool.name))
    }
    signals += package.documents.keys.sorted()
      .filter { hasInvisibleCharacters(package.documents[$0] ?? "") }
      .map { .invisibleCharacters($0) }
    if !package.rejected.isEmpty { signals.append(.rejectedFiles(package.rejected)) }
    signals += package.brokenReferences.map { .brokenReference($0) }

    return PackageAudit(stageCount: playbook.stages.count,
                        humanGateCount: playbook.stages.filter { $0.gate == .human }.count,
                        roles: package.roles, skills: package.skills, skillsWithCode: withCode,
                        connectors: connectors, signals: signals)
  }

  /// Un caractère qui ne se voit pas et peut cacher une consigne : largeur nulle (U+200B à U+200F, U+2060 à U+2064,
  /// U+FEFF), contrôle de direction (U+202A à U+202E, U+2066 à U+2069), ou « tag » (U+E0000 à U+E007F). La marque
  /// d’ordre en tout début de texte, ordinaire, n’est pas comptée.
  public static func hasInvisibleCharacters(_ text: String) -> Bool {
    text.unicodeScalars.enumerated().contains { index, scalar in
      if index == 0, scalar == "\u{FEFF}" { return false }
      return invisible.contains { $0.contains(scalar.value) }
    }
  }

  private static let invisible: [ClosedRange<UInt32>] = [
    0x200B...0x200F, 0x2060...0x2064, 0xFEFF...0xFEFF, 0x202A...0x202E, 0x2066...0x2069, 0xE0000...0xE007F,
  ]
}
