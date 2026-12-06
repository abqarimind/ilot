import Foundation

/// Rapproche l’inventaire de l’environnement des fiches du catalogue.
public enum ToolMatcher {
  /// Ce que le catalogue donne d’une fiche pour la reconnaître. Le catalogue construit cette forme lui-même.
  public struct MatchTarget: Sendable {
    public var id: String
    public var name: String
    /// Les traces `détection:` de la fiche. Dès qu’il y en a une, seules elles comptent.
    public var signatures: [ToolSignature]

    public init(id: String, name: String, signatures: [ToolSignature]) {
      self.id = id
      self.name = name
      self.signatures = signatures
    }
  }

  /// Ce qui a été trouvé pour une fiche. Un outil désactivé (`enabled == false`) n’est pas « installé » :
  /// il est rangé à part, pour que l’interface puisse dire « installé mais désactivé ».
  public struct Match: Equatable, Sendable {
    public var installed: [InstalledTool]
    public var disabled: [InstalledTool]

    public init(installed: [InstalledTool], disabled: [InstalledTool]) {
      self.installed = installed
      self.disabled = disabled
    }

    public var isInstalled: Bool { !installed.isEmpty }
  }

  /// La clé qui sert à comparer deux noms, dans cet ordre : sans le préfixe « claude.ai » ; sans un dernier mot
  /// opaque (8 caractères hexadécimaux ou plus, ou un UUID) ; coupé à `@` ; passé par `Playbook.slug` ; sans les
  /// affixes `-mcp-server`, `-mcp`, `mcp-`, `-server`. Aucune étape ne vide le nom.
  public static func normalize(_ name: String) -> String {
    var text = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if let prefix = text.range(of: "claude.ai", options: [.caseInsensitive, .anchored]) {
      let rest = text[prefix.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
      if !rest.isEmpty { text = rest }
    }
    var words = text.split(whereSeparator: \.isWhitespace)
    if words.count > 1, let last = words.last, isOpaqueID(last) {
      words.removeLast()
      text = words.joined(separator: " ")
    }
    if let at = text.firstIndex(of: "@"), at != text.startIndex { text = String(text[..<at]) }
    var key = Playbook.slug(text)
    for suffix in ["-mcp-server", "-mcp"] { key = dropping(suffix: suffix, from: key) }
    if key.hasPrefix("mcp-"), key.count > 4 { key.removeFirst(4) }
    key = dropping(suffix: "-server", from: key)
    return key
  }

  /// Identifiant de fiche → ce qui a été trouvé. Une fiche sans rien de trouvé n’a pas d’entrée.
  ///
  /// Avec des signatures, seules elles comptent, chacune pour son genre (`mcp` accepte aussi un connecteur claude.ai
  /// de même clé ; `app` interroge `appInstalled` avec l’identifiant de paquet). Sans signature, la clé de l’outil
  /// est comparée à `normalize(id)` et `normalize(name)`, quel que soit son genre.
  public static func match(_ inventory: EnvironmentInventory, targets: [MatchTarget],
                           appInstalled: (String) -> Bool) -> [String: Match] {
    var result: [String: Match] = [:]
    for target in targets {
      var found: [InstalledTool] = []
      if target.signatures.isEmpty {
        let keys: Set<String> = [normalize(target.id), normalize(target.name)]
        found = inventory.tools.filter { keys.contains($0.key) }
      } else {
        for signature in target.signatures {
          if signature.kind == .app {
            if appInstalled(signature.name) {
              found.append(InstalledTool(kind: .app, name: signature.name, key: normalize(signature.name), scope: .user))
            }
            continue
          }
          let key = normalize(signature.name)
          found += inventory.tools.filter { $0.key == key && accepts(signature.kind, $0.kind) }
        }
      }
      var seen = Set<InstalledTool>()
      found = found.filter { seen.insert($0).inserted }
      guard !found.isEmpty else { continue }
      result[target.id] = Match(installed: found.filter { $0.enabled != false }, disabled: found.filter { $0.enabled == false })
    }
    return result
  }

  /// Le genre d’un outil, en français, pour l’interface.
  public static func label(_ tool: InstalledTool) -> String {
    if tool.scope == .everConnected { return "branché un jour sur claude.ai" }
    switch tool.kind {
    case .skill: return "skill"
    case .plugin: return "plugin"
    case .mcp: return "serveur MCP"
    case .claudeAI: return "connecteur claude.ai"
    case .app: return "application"
    }
  }

  // MARK: - Détails

  static func accepts(_ signature: ToolSignature.Kind, _ tool: ToolSignature.Kind) -> Bool {
    signature == tool || (signature == .mcp && tool == .claudeAI)
  }

  static func isOpaqueID(_ word: Substring) -> Bool {
    if UUID(uuidString: String(word)) != nil { return true }
    return word.count >= 8 && word.allSatisfy(\.isHexDigit)
  }

  static func dropping(suffix: String, from key: String) -> String {
    guard key.hasSuffix(suffix), key.count > suffix.count else { return key }
    return String(key.dropLast(suffix.count))
  }
}
