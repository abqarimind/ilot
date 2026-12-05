import Foundation

public enum HookInstaller {
  /// `light` : le script ne garde que l'identifiant de session (PostToolUse transporte la sortie des outils).
  static let events: [(name: String, matcher: String?, light: Bool)] = [
    ("UserPromptSubmit", nil, false),
    ("Stop", nil, false),
    // Toute erreur d’API finit le tour : `rate_limit` ouvre une limite d’usage, les autres valent un Stop.
    ("StopFailure", nil, false),
    ("PermissionRequest", nil, false),
    ("Notification", SessionBoard.handledNotifications.sorted().joined(separator: "|"), false),
    ("PostToolUse", nil, true),
    ("SessionEnd", nil, false),
  ]

  /// Écrit la sauvegarde avec les droits POSIX de l’original (souvent 0600) : elle contient les mêmes réglages.
  /// Le fichier est créé directement avec ces droits, puis les droits sont réimposés (le masque de création peut en retirer).
  public static func writeBackup(_ data: Data, to backup: URL, mirroring original: URL) throws {
    let files = FileManager.default
    let mode = (try files.attributesOfItem(atPath: original.path)[.posixPermissions] as? NSNumber)?.intValue ?? 0o600
    guard files.createFile(atPath: backup.path, contents: data, attributes: [.posixPermissions: mode]) else {
      throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: backup.path])
    }
    try files.setAttributes([.posixPermissions: mode], ofItemAtPath: backup.path)
  }

  public static func merged(settings: Data, scriptPath: String) throws -> Data {
    var root = try object(settings)
    var hooks = try hooksObject(root)
    strip(&hooks)
    for (name, matcher, light) in events {
      // Une valeur présente mais mal formée est l'œuvre de l'utilisateur : on refuse plutôt que de l'écraser.
      var groups: [[String: Any]] = []
      if let value = hooks[name] {
        guard let existing = value as? [[String: Any]] else { throw CocoaError(.fileReadCorruptFile) }
        groups = existing
      }
      let command = shellQuoted(scriptPath) + (light ? " light" : "")
      var group: [String: Any] = [
        "hooks": [["type": "command", "command": command, "async": true, "timeout": 5] as [String: Any]]
      ]
      if let matcher { group["matcher"] = matcher }
      groups.append(group)
      hooks[name] = groups
    }
    root["hooks"] = hooks
    return try serialize(root)
  }

  public static func removed(settings: Data) throws -> Data {
    var root = try object(settings)
    var hooks = try hooksObject(root)
    strip(&hooks)
    if hooks.isEmpty {
      root.removeValue(forKey: "hooks")
    } else {
      root["hooks"] = hooks
    }
    return try serialize(root)
  }

  /// Retire uniquement nos entrées : un hook de l'utilisateur placé dans le même groupe survit.
  private static func strip(_ hooks: inout [String: Any]) {
    for (name, value) in hooks {
      guard let groups = value as? [[String: Any]] else { continue }
      var kept: [[String: Any]] = []
      for var group in groups {
        guard let entries = group["hooks"] as? [[String: Any]] else {
          kept.append(group)
          continue
        }
        let others = entries.filter { !(($0["command"] as? String)?.contains(HookScript.fileName) ?? false) }
        if others.count == entries.count {
          kept.append(group)
        } else if !others.isEmpty {
          group["hooks"] = others
          kept.append(group)
        }
      }
      if kept.isEmpty {
        hooks.removeValue(forKey: name)
      } else {
        hooks[name] = kept
      }
    }
  }

  private static func hooksObject(_ root: [String: Any]) throws -> [String: Any] {
    guard let value = root["hooks"] else { return [:] }
    guard let hooks = value as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
    return hooks
  }

  /// Entre apostrophes pour `/bin/sh` : chaque `'` devient `'\''`.
  static func shellQuoted(_ path: String) -> String {
    "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
  }

  private static func object(_ data: Data) throws -> [String: Any] {
    if data.isEmpty { return [:] }
    guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return root
  }

  private static func serialize(_ root: [String: Any]) throws -> Data {
    try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
  }
}

extension HookInstaller {
  /// Ce que `settings.json` contient de nos hooks.
  public enum Status: Equatable, Sendable {
    /// Chaque évènement attendu a notre entrée.
    case installed
    /// Une partie seulement (fichier retouché à la main, ancienne version).
    case partial
    case absent
    /// `settings.json` n’est pas un objet JSON lisible.
    case unreadable
  }

  /// Une entrée dont le filtre n’est plus celui de cette version (ancienne installation) ne compte pas : la réinstallation
  /// la remplace.
  public static func status(settings: Data) -> Status {
    guard let root = try? object(settings), let hooks = try? hooksObject(root) else { return .unreadable }
    let present = events.filter { event in
      let groups = hooks[event.name] as? [[String: Any]] ?? []
      return groups.contains { group in
        group["matcher"] as? String == event.matcher
          && (group["hooks"] as? [[String: Any]] ?? []).contains {
            ($0["command"] as? String)?.contains(HookScript.fileName) ?? false
          }
      }
    }
    if present.isEmpty { return .absent }
    return present.count == events.count ? .installed : .partial
  }
}
