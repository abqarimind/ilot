import Foundation

/// Où l’affiche trouve le logo d’un outil ou d’un modèle : un fichier nommé d’après son slug (`fal-ai.png`,
/// `opus-5-5.svg`) dans le dossier `logos/` de la base, puis dans celui du paquet. Les logos sont des marques : ils
/// vivent chez l’utilisateur, jamais dans le dépôt d’Îlot.
public struct LogoShelf: Equatable, Sendable {
  public static let extensions = ["svg", "png", "jpg", "jpeg", "webp", "pdf"]
  public var folders: [URL]

  public init(folders: [URL]) {
    self.folders = folders
  }

  /// Les dossiers à regarder pour un playbook : la base d’abord, puis le paquet installé s’il en a un.
  public init(base: CompanyBase?, playbookFolder: URL?) {
    folders = [base?.logos, playbookFolder?.appendingPathComponent("logos", isDirectory: true)].compactMap { $0 }
  }

  /// Le fichier du logo de ce nom (ou de ce slug) ; `nil` s’il n’y en a pas : l’affiche montre ses initiales.
  ///
  /// Le nom exact d’abord (`canva-mcp.jpeg` pour « Canva MCP »). Sinon, un logo dont le nom commence ou finit par ce
  /// mot entier : « Canva » trouve `canva-mcp`, « Opus 5.5 » trouve `claude-opus-5-5`. Le plus court gagne, le plus
  /// proche du nom cherché.
  public func file(for name: String) -> URL? {
    let slug = Playbook.slug(name)
    guard !slug.isEmpty else { return nil }
    let manager = FileManager.default
    for folder in folders {
      for ext in Self.extensions {
        let url = folder.appendingPathComponent(slug).appendingPathExtension(ext)
        if manager.fileExists(atPath: url.path) { return url }
      }
    }
    guard slug.count >= 3 else { return nil }
    for folder in folders {
      let files = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
      let near = files.filter { url in
        let stem = url.deletingPathExtension().lastPathComponent
        return Self.extensions.contains(url.pathExtension.lowercased())
          && (stem.hasPrefix(slug + "-") || stem.hasSuffix("-" + slug))
      }
      if let best = near.min(by: { ($0.lastPathComponent.count, $0.lastPathComponent) < ($1.lastPathComponent.count, $1.lastPathComponent) }) {
        return best
      }
    }
    return nil
  }

  /// « NB » pour Nano Banana Pro, « FA » pour fal.ai : la pastille d’un outil sans logo.
  public static func initials(_ name: String) -> String {
    let words = Playbook.slug(name).split(separator: "-").filter { $0.first?.isLetter == true }
    let letters = words.prefix(2).compactMap(\.first).map { String($0).uppercased() }.joined()
    return letters.isEmpty ? String(name.prefix(1)).uppercased() : letters
  }
}
