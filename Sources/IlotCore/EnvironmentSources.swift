import Foundation

/// Les endroits où Claude Code range ce qui est installé. L’ordre est celui de l’inventaire.
public enum EnvironmentSource: String, CaseIterable, Sendable {
  /// `<config>/skills/<nom>/SKILL.md`.
  case userSkills
  /// `<config>/skills/synced/*/manifest.json`.
  case syncedSkills
  /// `<projet>/.claude/skills/<nom>/SKILL.md`.
  case projectSkills
  /// `<config>/plugins/installed_plugins.json`, avec `enabledPlugins` de `<config>/settings.json`.
  case plugins
  /// `<config>/plugins/synced/*/manifest.json`.
  case syncedPlugins
  /// Les skills et le `.mcp.json` de chaque plugin installé.
  case pluginContents
  /// `mcpServers` de `.claude.json`, au premier niveau et par projet.
  case mcpServers
  /// `<projet>/.mcp.json`.
  case projectMCP
  /// Connecteurs claude.ai : session de bureau la plus récente, à défaut `claudeAiMcpEverConnected`.
  case claudeAI
}

/// Une source lue en partie : un fichier cassé parmi d’autres. Porte les outils lus quand même (des noms seulement).
struct PartialRead: Error {
  var tools: [InstalledTool]
}

/// Un plugin d’`installed_plugins.json` : son identifiant (`nom@marketplace`), ses dossiers, son état.
struct InstalledPlugin: Sendable {
  var id: String
  var installPaths: [URL]
  /// `enabledPlugins[id]` ; `nil` si le réglage ne le mentionne pas.
  var enabled: Bool?

  /// Le nom avant `@` : ce qui désigne le plugin dans le scope de ses skills et serveurs.
  var shortName: String {
    String(id.split(separator: "@", maxSplits: 1).first ?? Substring(id))
  }
}

/// La liste des plugins installés, lue une fois pour deux sources (`plugins`, `pluginContents`).
struct PluginRegistry: Sendable {
  var plugins: [InstalledPlugin]
  /// `settings.json` présent mais illisible : l’état activé ou non est inconnu.
  var settingsBroken: Bool
}

/// Une fonction par source. Chacune renvoie des noms, jamais une valeur de configuration.
/// Absent : `[]`. Présent mais cassé : une erreur (`PartialRead` si une partie a pu être lue).
enum EnvironmentSources {
  static let reservedSkillFolders: Set<String> = ["learned", "synced"]

  static func userSkills(config: URL, fileManager: FileManager) throws -> [InstalledTool] {
    try skillNames(in: config.appendingPathComponent("skills"), excluding: reservedSkillFolders, fileManager: fileManager)
      .map { tool(.skill, $0, scope: .user) }
  }

  static func syncedSkills(config: URL, fileManager: FileManager) throws -> [InstalledTool] {
    try manifests(in: config.appendingPathComponent("skills/synced"), key: "skills", kind: .skill, fileManager: fileManager)
  }

  static func projectSkills(projects: [URL], fileManager: FileManager) throws -> [InstalledTool] {
    try eachProject(projects) { project in
      try skillNames(in: project.appendingPathComponent(".claude/skills"), excluding: [], fileManager: fileManager)
        .map { tool(.skill, $0, scope: .project(project.lastPathComponent)) }
    }
  }

  /// `nil` si `installed_plugins.json` est absent ; lance une erreur s’il est cassé.
  static func pluginRegistry(config: URL, fileManager: FileManager) throws -> PluginRegistry? {
    let file = config.appendingPathComponent("plugins/installed_plugins.json")
    guard let object = try EnvironmentFiles.object(at: file, fileManager: fileManager) else { return nil }
    var settingsBroken = false
    var enabled: [String: Bool] = [:]
    do {
      let settings = try EnvironmentFiles.object(at: config.appendingPathComponent("settings.json"), fileManager: fileManager)
      enabled = (settings?["enabledPlugins"] as? [String: Any] ?? [:]).compactMapValues { $0 as? Bool }
    } catch {
      settingsBroken = true
    }
    let entries = object["plugins"] as? [String: Any] ?? [:]
    let plugins = entries.keys.sorted().map { id in
      // Format actuel : un tableau d’installations ; ancien format : un seul objet.
      let installs = entries[id] as? [Any] ?? [entries[id] as Any]
      let paths = installs.compactMap { ($0 as? [String: Any])?["installPath"] as? String }.filter { !$0.isEmpty }
      var unique: [URL] = []
      for path in paths where !unique.contains(where: { $0.path == path }) {
        unique.append(URL(fileURLWithPath: path, isDirectory: true))
      }
      return InstalledPlugin(id: id, installPaths: unique, enabled: enabled[id])
    }
    return PluginRegistry(plugins: plugins, settingsBroken: settingsBroken)
  }

  /// Un `settings.json` cassé laisse les plugins listés, d’état inconnu, et rend la source illisible.
  static func plugins(_ registry: PluginRegistry?) throws -> [InstalledTool] {
    guard let registry else { return [] }
    let tools = registry.plugins.map { plugin in
      tool(.plugin, plugin.id, scope: .user, enabled: registry.settingsBroken ? nil : plugin.enabled)
    }
    if registry.settingsBroken { throw PartialRead(tools: tools) }
    return tools
  }

  static func syncedPlugins(config: URL, fileManager: FileManager) throws -> [InstalledTool] {
    try manifests(in: config.appendingPathComponent("plugins/synced"), key: "plugins", kind: .plugin, fileManager: fileManager)
  }

  /// Skills (`skills/<nom>/SKILL.md`) et serveurs (`.mcp.json`) de chaque plugin : ils héritent de son état.
  static func pluginContents(_ registry: PluginRegistry?, fileManager: FileManager) throws -> [InstalledTool] {
    var tools: [InstalledTool] = []
    var broken = false
    for plugin in registry?.plugins ?? [] {
      let scope = InstalledTool.Scope.plugin(plugin.shortName)
      let enabled = registry?.settingsBroken == true ? nil : plugin.enabled
      for path in plugin.installPaths {
        do {
          tools += try skillNames(in: path.appendingPathComponent("skills"), excluding: [], fileManager: fileManager)
            .map { tool(.skill, $0, scope: scope, enabled: enabled) }
        } catch { broken = true }
        do {
          let object = try EnvironmentFiles.object(at: path.appendingPathComponent(".mcp.json"), fileManager: fileManager)
          tools += object.map(EnvironmentFiles.serverNames).map { $0.map { tool(.mcp, $0, scope: scope, enabled: enabled) } } ?? []
        } catch { broken = true }
      }
    }
    if broken { throw PartialRead(tools: tools) }
    return tools
  }

  // MARK: - Outils communs

  static func tool(_ kind: ToolSignature.Kind, _ name: String, scope: InstalledTool.Scope,
                   enabled: Bool? = nil) -> InstalledTool {
    InstalledTool(kind: kind, name: name, key: ToolMatcher.normalize(name), scope: scope, enabled: enabled)
  }

  /// Les dossiers qui contiennent un `SKILL.md`, par nom.
  static func skillNames(in folder: URL, excluding: Set<String>, fileManager: FileManager) throws -> [String] {
    try EnvironmentFiles.subfolders(of: folder, fileManager: fileManager)
      .filter { !excluding.contains($0.lastPathComponent) }
      .filter { fileManager.fileExists(atPath: $0.appendingPathComponent("SKILL.md").path) }
      .map(\.lastPathComponent)
  }

  /// Les noms listés sous `key` dans chaque `*/manifest.json` de `folder`, au niveau de l’utilisateur.
  static func manifests(in folder: URL, key: String, kind: ToolSignature.Kind,
                        fileManager: FileManager) throws -> [InstalledTool] {
    var tools: [InstalledTool] = []
    var broken = false
    for sub in try EnvironmentFiles.subfolders(of: folder, fileManager: fileManager) {
      do {
        let object = try EnvironmentFiles.object(at: sub.appendingPathComponent("manifest.json"), fileManager: fileManager)
        tools += EnvironmentFiles.names(in: object?[key]).map { tool(kind, $0, scope: .user) }
      } catch { broken = true }
    }
    if broken { throw PartialRead(tools: tools) }
    return tools
  }

  /// Lit chaque projet ; un projet cassé n’empêche pas les autres, mais rend la source illisible.
  static func eachProject(_ projects: [URL], _ body: (URL) throws -> [InstalledTool]) throws -> [InstalledTool] {
    var tools: [InstalledTool] = []
    var broken = false
    for project in projects {
      do { tools += try body(project) } catch { broken = true }
    }
    if broken { throw PartialRead(tools: tools) }
    return tools
  }
}
