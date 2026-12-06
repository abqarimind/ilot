import Foundation

/// Où lire ce que Claude Code a d’installé. Toujours injecté : les tests fabriquent leurs propres dossiers.
public struct EnvironmentRoots: Sendable, Equatable {
  /// Dossier de configuration de Claude Code (`~/.claude`, ou `$CLAUDE_CONFIG_DIR`).
  public var claudeConfig: URL
  /// Le fichier `.claude.json` : serveurs MCP et connecteurs déjà branchés. Il contient des secrets.
  public var claudeJSON: URL
  /// Sessions de Claude Desktop (`claude-code-sessions`), `nil` pour ne pas les lire.
  public var desktopSessions: URL?
  /// Dossiers des projets connus d’Îlot, fournis par l’appelant.
  public var projects: [URL]

  public init(claudeConfig: URL, claudeJSON: URL, desktopSessions: URL?, projects: [URL] = []) {
    self.claudeConfig = claudeConfig
    self.claudeJSON = claudeJSON
    self.desktopSessions = desktopSessions
    self.projects = projects
  }

  /// Les chemins de Claude Code pour `home`, en respectant `CLAUDE_CONFIG_DIR` quand la variable a une valeur :
  /// la configuration et `.claude.json` vivent alors tous deux dans ce dossier.
  public static func standard(environment: [String: String], home: URL, projects: [URL] = []) -> EnvironmentRoots {
    let desktop = home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions", isDirectory: true)
    let custom = environment["CLAUDE_CONFIG_DIR"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    guard !custom.isEmpty else {
      return EnvironmentRoots(claudeConfig: home.appendingPathComponent(".claude", isDirectory: true),
                              claudeJSON: home.appendingPathComponent(".claude.json"),
                              desktopSessions: desktop, projects: projects)
    }
    let config: URL
    if custom == "~" {
      config = home
    } else if custom.hasPrefix("~/") {
      config = home.appendingPathComponent(String(custom.dropFirst(2)), isDirectory: true)
    } else {
      config = URL(fileURLWithPath: custom, isDirectory: true)
    }
    return EnvironmentRoots(claudeConfig: config, claudeJSON: config.appendingPathComponent(".claude.json"),
                            desktopSessions: desktop, projects: projects)
  }
}
