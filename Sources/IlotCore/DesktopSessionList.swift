import Foundation

/// Une conversation Claude Code de Claude Desktop, telle que son fichier `local_*.json` la décrit.
public struct DesktopSession: Equatable, Sendable, Identifiable {
  /// `sessionId` (« local_… ») : ce qui rouvre la conversation.
  public var id: String
  /// `cliSessionId` : l’identifiant reçu par les hooks.
  public var cliID: String?
  /// `originCwd`, sinon `cwd` : le dossier du projet (pas l’arbre de travail temporaire).
  public var folder: String
  public var title: String?
  public var createdAt: Date?
  public var lastActivityAt: Date?
  public var archived: Bool

  public init(id: String, cliID: String?, folder: String, title: String?, createdAt: Date?, lastActivityAt: Date?,
              archived: Bool) {
    self.id = id
    self.cliID = cliID
    self.folder = folder
    self.title = title
    self.createdAt = createdAt
    self.lastActivityAt = lastActivityAt
    self.archived = archived
  }

  public var resumeURL: URL? { DesktopSessions.resumeURL(desktopID: id) }
}

extension DesktopSessions {
  /// `nil` si le fichier n’est pas une session Desktop exploitable (identifiant ou dossier absent).
  public static func session(fromJSON data: Data) -> DesktopSession? {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let id = object["sessionId"] as? String, isDesktopID(id)
    else { return nil }
    func text(_ key: String) -> String? {
      guard let value = object[key] as? String, !value.isEmpty else { return nil }
      return value
    }
    func date(_ key: String) -> Date? {
      (object[key] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) }
    }
    guard let folder = text("originCwd") ?? text("cwd") else { return nil }
    return DesktopSession(id: id, cliID: text("cliSessionId"), folder: folder, title: text("title"),
                          createdAt: date("createdAt"), lastActivityAt: date("lastActivityAt"),
                          archived: object["isArchived"] as? Bool ?? false)
  }

  /// Toutes les sessions, deux niveaux de sous-dossiers plus bas, de la plus récente à la plus ancienne.
  public static func all(in directory: URL) -> [DesktopSession] {
    let files = FileManager.default
    func children(_ url: URL) -> [URL] {
      (try? files.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
    }
    var sessions: [DesktopSession] = []
    for first in children(directory) {
      for second in children(first) {
        for file in children(second) where file.lastPathComponent.hasPrefix("local_") && file.pathExtension == "json" {
          if let data = try? Data(contentsOf: file), let session = session(fromJSON: data) { sessions.append(session) }
        }
      }
    }
    return sessions.sorted { ($0.lastActivityAt ?? .distantPast, $1.id) > ($1.lastActivityAt ?? .distantPast, $0.id) }
  }
}
