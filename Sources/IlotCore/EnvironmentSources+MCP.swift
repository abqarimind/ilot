import Foundation

/// Ce qu’Îlot garde de `.claude.json` : des noms, rien d’autre. Ce fichier contient des secrets (url, en-têtes,
/// variables d’environnement, arguments, compte) : il est décodé, ses noms sont copiés, puis tout le reste est lâché.
struct ClaudeJSONNames: Sendable {
  /// Clés de `mcpServers` au premier niveau.
  var userServers: [String]
  /// Clés de `projects.<chemin>.mcpServers`, avec le nom du dossier du projet seulement (jamais le chemin).
  var projectServers: [(project: String, names: [String])]
  /// `claudeAiMcpEverConnected` : « claude.ai Notion », « claude.ai Gmail 605c09ab »…
  var everConnected: [String]

  /// `nil` si le fichier est absent ; lance une erreur s’il est cassé.
  static func read(_ url: URL, fileManager: FileManager) throws -> ClaudeJSONNames? {
    guard let object = try EnvironmentFiles.object(at: url, fileManager: fileManager) else { return nil }
    let projects = object["projects"] as? [String: Any] ?? [:]
    let projectServers: [(project: String, names: [String])] = projects.keys.sorted().compactMap { path in
      guard let entry = projects[path] as? [String: Any] else { return nil }
      let names = EnvironmentFiles.serverNames(in: entry)
      return names.isEmpty ? nil : (URL(fileURLWithPath: path).lastPathComponent, names)
    }
    let everConnected = (object["claudeAiMcpEverConnected"] as? [Any] ?? []).compactMap { $0 as? String }
      .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    return ClaudeJSONNames(userServers: EnvironmentFiles.serverNames(in: object), projectServers: projectServers,
                           everConnected: everConnected)
  }
}

extension EnvironmentSources {
  static func mcpServers(_ names: ClaudeJSONNames?) -> [InstalledTool] {
    guard let names else { return [] }
    return names.userServers.map { tool(.mcp, $0, scope: .user) }
      + names.projectServers.flatMap { entry in entry.names.map { tool(.mcp, $0, scope: .project(entry.project)) } }
  }

  static func projectMCP(projects: [URL], fileManager: FileManager) throws -> [InstalledTool] {
    try eachProject(projects) { project in
      let object = try EnvironmentFiles.object(at: project.appendingPathComponent(".mcp.json"), fileManager: fileManager)
      return object.map(EnvironmentFiles.serverNames)?.map { tool(.mcp, $0, scope: .project(project.lastPathComponent)) } ?? []
    }
  }

  /// Connecteurs de la session de bureau la plus récente qui en déclare (`remoteMcpServersConfig`, seulement `name`),
  /// puis, à défaut pour chaque connecteur, ceux de `claudeAiMcpEverConnected` (« branché un jour »).
  /// Une session illisible est sautée : Claude Desktop peut être en train de l’écrire.
  static func claudeAI(desktopSessions: URL?, everConnected: [String], fileManager: FileManager) -> [InstalledTool] {
    var tools: [InstalledTool] = []
    for file in EnvironmentFiles.desktopSessionFiles(in: desktopSessions, fileManager: fileManager).prefix(50) {
      guard let object = try? EnvironmentFiles.object(at: file.url, fileManager: fileManager),
            let config = object["remoteMcpServersConfig"] as? [Any]
      else { continue }
      tools = EnvironmentFiles.names(in: config).map { tool(.claudeAI, $0, scope: .desktop) }
      break
    }
    let present = Set(tools.map(\.key))
    tools += everConnected.map { tool(.claudeAI, $0, scope: .everConnected) }.filter { !present.contains($0.key) }
    return tools
  }
}
