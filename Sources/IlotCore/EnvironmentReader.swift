import Foundation

/// Un outil trouvé dans l’environnement de Claude Code : seulement un genre, un nom et où il a été vu.
public struct InstalledTool: Hashable, Sendable {
  public enum Scope: Hashable, Sendable {
    /// Installé pour l’utilisateur (dossier de configuration, `.claude.json`, manifeste synchronisé).
    case user
    /// Installé dans un projet : le nom de son dossier seulement, jamais le chemin.
    case project(String)
    /// Apporté par un plugin, désigné par son nom avant `@`.
    case plugin(String)
    /// Connecteur claude.ai de la session de bureau la plus récente.
    case desktop
    /// Connecteur claude.ai branché un jour (`claudeAiMcpEverConnected`), peut-être plus actif.
    case everConnected
  }

  public var kind: ToolSignature.Kind
  /// Le nom tel que lu.
  public var name: String
  /// Le nom normalisé par `ToolMatcher.normalize`, pour comparer.
  public var key: String
  public var scope: Scope
  /// `false` : installé mais désactivé (plugin éteint dans `enabledPlugins`, ou contenu d’un tel plugin).
  /// `nil` : rien ne le dit.
  public var enabled: Bool?

  public init(kind: ToolSignature.Kind, name: String, key: String, scope: Scope, enabled: Bool? = nil) {
    self.kind = kind
    self.name = name
    self.key = key
    self.scope = scope
    self.enabled = enabled
  }
}

/// Ce qu’Îlot a pu lire de l’environnement : les outils, les sources présentes mais illisibles, le modèle.
public struct EnvironmentInventory: Sendable, Equatable {
  public var tools: [InstalledTool]
  /// Sources présentes mais cassées, dans l’ordre de `EnvironmentSource.allCases`. Une source absente n’y est pas.
  public var unreadable: [EnvironmentSource]
  public var model: DetectedModel?

  public init(tools: [InstalledTool], unreadable: [EnvironmentSource], model: DetectedModel?) {
    self.tools = tools
    self.unreadable = unreadable
    self.model = model
  }
}

public enum EnvironmentReader {
  /// Lit toutes les sources. Aucune ne peut en casser une autre ; un même outil (genre, clé, scope) n’apparaît
  /// qu’une fois, à sa première lecture. Lit le disque : à appeler hors de l’acteur principal.
  public static func read(_ roots: EnvironmentRoots, fileManager: FileManager = .default) -> EnvironmentInventory {
    let registry = Result { try EnvironmentSources.pluginRegistry(config: roots.claudeConfig, fileManager: fileManager) }
    let claudeJSON = Result { try ClaudeJSONNames.read(roots.claudeJSON, fileManager: fileManager) }
    var tools: [InstalledTool] = []
    var unreadable: [EnvironmentSource] = []
    for source in EnvironmentSource.allCases {
      do {
        tools += try read(source, roots: roots, registry: registry, claudeJSON: claudeJSON, fileManager: fileManager)
      } catch let partial as PartialRead {
        tools += partial.tools
        unreadable.append(source)
      } catch {
        unreadable.append(source)
      }
    }
    var seen = Set<Identity>()
    let unique = tools.filter { seen.insert(Identity(kind: $0.kind, key: $0.key, scope: $0.scope)).inserted }
    return EnvironmentInventory(tools: unique, unreadable: unreadable,
                                model: ModelDetector.detect(roots, fileManager: fileManager))
  }

  private struct Identity: Hashable {
    var kind: ToolSignature.Kind
    var key: String
    var scope: InstalledTool.Scope
  }

  private static func read(_ source: EnvironmentSource, roots: EnvironmentRoots, registry: Result<PluginRegistry?, any Error>,
                           claudeJSON: Result<ClaudeJSONNames?, any Error>,
                           fileManager: FileManager) throws -> [InstalledTool] {
    switch source {
    case .userSkills: try EnvironmentSources.userSkills(config: roots.claudeConfig, fileManager: fileManager)
    case .syncedSkills: try EnvironmentSources.syncedSkills(config: roots.claudeConfig, fileManager: fileManager)
    case .projectSkills: try EnvironmentSources.projectSkills(projects: roots.projects, fileManager: fileManager)
    case .plugins: try EnvironmentSources.plugins(registry.get())
    case .syncedPlugins: try EnvironmentSources.syncedPlugins(config: roots.claudeConfig, fileManager: fileManager)
    // Un registre cassé est déjà signalé par `plugins` : son contenu est simplement vide.
    case .pluginContents: try EnvironmentSources.pluginContents((try? registry.get()) ?? nil, fileManager: fileManager)
    case .mcpServers: EnvironmentSources.mcpServers(try claudeJSON.get())
    case .projectMCP: try EnvironmentSources.projectMCP(projects: roots.projects, fileManager: fileManager)
    // Un `.claude.json` cassé est déjà signalé par `mcpServers` : les connecteurs du bureau se lisent quand même.
    case .claudeAI:
      EnvironmentSources.claudeAI(desktopSessions: roots.desktopSessions,
                                  everConnected: ((try? claudeJSON.get()) ?? nil)?.everConnected ?? [],
                                  fileManager: fileManager)
    }
  }
}
