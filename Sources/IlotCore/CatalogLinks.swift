import Foundation

/// Une étape de playbook où un outil est conseillé, écrite dans une fiche sous `étapes conseillées:`.
///
/// - `developpement/design` : une étape précise ;
/// - `marque` : tout le playbook ;
/// - `*` : partout.
public struct StageRef: Hashable, Sendable {
  /// `nil` pour « partout ».
  public var playbook: String?
  /// `nil` pour tout le playbook.
  public var stage: String?

  public init(playbook: String?, stage: String? = nil) {
    self.playbook = playbook
    self.stage = stage
  }

  public static let everywhere = StageRef(playbook: nil)

  public var isEverywhere: Bool { playbook == nil }

  /// `nil` pour un texte vide. Les morceaux passent par `Playbook.slug`.
  public init?(text: String) {
    let trimmed = text.trimmingCharacters(in: .whitespaces)
    if trimmed == "*" {
      self = .everywhere
      return
    }
    let parts = trimmed.split(separator: "/", maxSplits: 1).map { Playbook.slug(String($0)) }
    guard let first = parts.first, !first.isEmpty else { return nil }
    let second = parts.count > 1 && !parts[1].isEmpty ? parts[1] : nil
    self.init(playbook: first, stage: second)
  }

  /// La forme écrite dans une fiche.
  public var text: String {
    guard let playbook else { return "*" }
    return stage.map { "\(playbook)/\($0)" } ?? playbook
  }

  /// Vrai si la référence couvre cette étape de ce playbook.
  public func covers(playbook other: String, stage otherStage: String?) -> Bool {
    guard let playbook else { return true }
    guard playbook == other else { return false }
    guard let stage else { return true }
    return stage == otherStage
  }
}

/// Une trace qui permet de reconnaître un outil déjà installé, écrite sous `détection:`.
///
/// `skill:frontend-design, plugin:superpowers, mcp:figma, claude-ai:notion, app:com.adobe.Photoshop`
public struct ToolSignature: Hashable, Sendable {
  public enum Kind: String, CaseIterable, Sendable {
    case skill
    case plugin
    case mcp
    /// Un connecteur branché dans claude.ai.
    case claudeAI = "claude-ai"
    /// Une application du Mac, par son identifiant de paquet.
    case app
  }

  public var kind: Kind
  /// Le nom tel qu’écrit, sans changement : la comparaison normalise des deux côtés.
  public var name: String

  public init(kind: Kind, name: String) {
    self.kind = kind
    self.name = name
  }

  /// `nil` sans deux-points, avec un genre inconnu ou un nom vide. Seul le premier deux-points sépare.
  public init?(text: String) {
    let trimmed = text.trimmingCharacters(in: .whitespaces)
    guard let colon = trimmed.firstIndex(of: ":") else { return nil }
    let rawKind = Playbook.slug(String(trimmed[..<colon]))
    let name = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces)
    guard let kind = Kind(rawValue: rawKind), !name.isEmpty else { return nil }
    self.init(kind: kind, name: name)
  }

  public var text: String { "\(kind.rawValue):\(name)" }
}
