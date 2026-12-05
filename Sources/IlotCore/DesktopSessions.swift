import Foundation

/// Lien entre une session Claude Code (identifiant reçu par les hooks) et sa conversation dans Claude Desktop.
/// Claude Desktop range ses sessions dans `claude-code-sessions/<…>/<…>/local_*.json`, chacune avec `sessionId`
/// (« local_… ») et `cliSessionId` (l’identifiant des hooks).
public enum DesktopSessions {
  /// Dossier de Claude Desktop pour l’utilisateur courant.
  public static var defaultDirectory: URL {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Claude/claude-code-sessions", isDirectory: true)
  }

  /// Seuls ces identifiants partent dans un lien : rien qui puisse sortir du paramètre.
  public static func isDesktopID(_ id: String) -> Bool {
    id.wholeMatch(of: /local_[A-Za-z0-9-]{1,64}/) != nil
  }

  /// Session Desktop la plus récente liée à `cliID`, en parcourant deux niveaux de sous-dossiers.
  /// Fichiers illisibles ou mal formés ignorés.
  public static func desktopID(forCLISession cliID: String, in directory: URL) -> String? {
    let files = FileManager.default
    func children(_ url: URL) -> [URL] {
      (try? files.contentsOfDirectory(at: url, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
    }
    var best: (id: String, modified: Date)?
    for first in children(directory) {
      for second in children(first) {
        for file in children(second) where file.lastPathComponent.hasPrefix("local_") && file.pathExtension == "json" {
          guard let data = try? Data(contentsOf: file),
                let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                object["cliSessionId"] as? String == cliID,
                let id = object["sessionId"] as? String, isDesktopID(id)
          else { continue }
          let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
          if best.map({ modified > $0.modified }) ?? true { best = (id, modified) }
        }
      }
    }
    return best?.id
  }

  /// Lien qui rouvre la conversation précise dans Claude Desktop.
  public static func resumeURL(desktopID: String) -> URL? {
    guard isDesktopID(desktopID) else { return nil }
    return URL(string: "claude://code/continue?session=\(desktopID)&source=desktop_action")
  }
}
