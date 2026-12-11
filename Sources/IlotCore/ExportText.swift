import Foundation

/// Les textes des exports : le menu « Exporter » de Réglages › Playbooks, la ligne de retour, et (dans les extensions)
/// ce qu’Îlot écrit dans un plugin Claude Code ou un paquet Agent Companies.
public enum ExportText {
  public static let menu = "Exporter"
  public static let menuHelp = "Exporte ce playbook dans un format que d’autres outils savent lire"
  public static let panelPrompt = "Exporter"
  public static let reveal = "Montrer dans le Finder"
  /// Avant la commande qui charge un plugin exporté.
  public static let tryIt = "Pour l’essayer :"

  /// Un choix du menu.
  public static func choice(_ format: PlaybookExportFormat) -> String {
    switch format {
    case .package: "En paquet .plbk…"
    case .claudePlugin: "En plugin Claude Code…"
    case .agentCompanies: "En paquet Agent Companies…"
    }
  }

  /// Le titre du choix de l’emplacement.
  public static func panelTitle(_ format: PlaybookExportFormat, playbook title: String) -> String {
    switch format {
    case .package: "Exporter « \(title) » en paquet .plbk"
    case .claudePlugin: "Exporter « \(title) » en plugin Claude Code"
    case .agentCompanies: "Exporter « \(title) » en paquet Agent Companies"
    }
  }

  /// La phrase sous le titre, pour un export en dossier.
  public static func panelMessage(_ format: PlaybookExportFormat, folder: String) -> String {
    let kind = format == .claudePlugin ? "le plugin" : "le paquet"
    return "Choisis où poser \(kind) : Îlot y crée le dossier « \(folder) ». Rien n’est écrasé."
  }

  /// Le nom proposé pour l’archive : « cafe-noir.plbk ».
  public static func suggestedName(_ id: String) -> String {
    let slug = Playbook.slug(id)
    return (slug.isEmpty ? "playbook" : slug) + ".plbk"
  }

  /// Le nom du dossier d’un export en dossier, avant de savoir s’il est libre.
  public static func folderName(_ id: String) -> String {
    let slug = Playbook.slug(id)
    return slug.isEmpty ? "playbook" : slug
  }

  /// « ~/Downloads/marque.plbk » : le dossier personnel abrégé.
  public static func shortPath(_ url: URL, home: URL) -> String {
    let path = url.standardizedFileURL.path
    let root = home.standardizedFileURL.path
    if path == root { return "~" }
    return path.hasPrefix(root + "/") ? "~" + path.dropFirst(root.count) : path
  }

  static func exported(_ url: URL, home: URL) -> String {
    "Exporté : " + shortPath(url, home: home)
  }

  /// « claude --plugin-dir ~/Downloads/marque » ; un chemin avec une espace est entre apostrophes, en entier (le tilde
  /// ne s’y développerait pas).
  static func pluginCommand(_ url: URL, home: URL) -> String {
    let short = shortPath(url, home: home)
    let written = short.contains(where: { $0 == " " || $0 == "'" })
      ? "'" + url.standardizedFileURL.path.replacingOccurrences(of: "'", with: "'\\''") + "'" : short
    return "claude --plugin-dir " + written
  }

  public static func error(_ error: PlaybookExportError) -> String {
    switch error {
    case .missing: "L’export n’a pas pu se faire : ce playbook n’est plus dans le dossier."
    case .unreadable: "L’export n’a pas pu se faire : ce playbook ne se lit plus. Ouvre-le pour le corriger."
    case .failed:
      "L’export n’a pas pu s’écrire : rien n’a été laissé à moitié. Vérifie que tu peux écrire dans ce dossier."
    }
  }
}

/// Ce qu’un export a donné, pour la ligne de retour sous le playbook : « Exporté : ~/Downloads/marque.plbk » avec
/// « Montrer dans le Finder », ou l’erreur en clair.
public struct ExportOutcome: Equatable, Sendable {
  /// L’identifiant du playbook exporté : la ligne se montre sous lui.
  public var playbook: String
  /// Ce qui a été écrit ; `nil` après une erreur.
  public var written: URL?
  public var line: String
  /// Pour un plugin : la commande qui l’essaie, après « Pour l’essayer : ».
  public var command: String?

  public var failed: Bool { written == nil }

  public init(playbook: String, format: PlaybookExportFormat, result: Result<URL, PlaybookExportError>, home: URL) {
    self.playbook = playbook
    switch result {
    case .success(let url):
      written = url
      line = ExportText.exported(url, home: home)
      command = format == .claudePlugin ? ExportText.pluginCommand(url, home: home) : nil
    case .failure(let error):
      written = nil
      line = ExportText.error(error)
      command = nil
    }
  }
}
