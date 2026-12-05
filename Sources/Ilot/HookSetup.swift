import Foundation
import IlotCore

enum HookSetup {
  /// Dossier de configuration de Claude Code : `$CLAUDE_CONFIG_DIR` s'il est défini et non vide, sinon `~/.claude`.
  static func claudeConfigDirectory(environment: [String: String] = ProcessInfo.processInfo.environment) -> URL {
    if let custom = environment["CLAUDE_CONFIG_DIR"], !custom.isEmpty {
      return URL(fileURLWithPath: custom, isDirectory: true)
    }
    return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")
  }

  /// Écrit le script, sauvegarde settings.json puis y fusionne (ou en retire) nos hooks. Renvoie le code de sortie.
  static func run(install: Bool, support: URL) -> Int32 {
    let files = FileManager.default
    let script = support.appendingPathComponent(HookScript.fileName)
    let claudeDir = claudeConfigDirectory()
    // settings.json peut être un lien symbolique (dotfiles) : on lit, sauvegarde et écrit la cible, sans remplacer le lien.
    let settings = claudeDir.appendingPathComponent("settings.json")
    let target = settings.resolvingSymlinksInPath()
    let backup = claudeDir.appendingPathComponent("settings.json.ilot-backup")
    do {
      try files.createDirectory(at: support, withIntermediateDirectories: true)
      if install {
        // Fichier temporaire exécutable puis renommage : jamais de script non exécutable à l'emplacement final.
        let temporary = support.appendingPathComponent(".\(HookScript.fileName).\(UUID().uuidString)")
        try HookScript.source.write(to: temporary, atomically: false, encoding: .utf8)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: temporary.path)
        if files.fileExists(atPath: script.path) {
          _ = try files.replaceItemAt(script, withItemAt: temporary)
          // replaceItemAt garde les droits de l'ancien fichier : on réimpose l'exécution.
          try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        } else {
          try files.moveItem(at: temporary, to: script)
        }
      }
      let current = (try? Data(contentsOf: target)) ?? Data()
      // La sauvegarde d’origine est conservée : une seconde exécution ne l’écrase pas. Mêmes droits que l’original.
      if !current.isEmpty, !files.fileExists(atPath: backup.path) {
        try HookInstaller.writeBackup(current, to: backup, mirroring: target)
      }
      let next = install
        ? try HookInstaller.merged(settings: current, scriptPath: script.path)
        : try HookInstaller.removed(settings: current)
      try next.write(to: target, options: .atomic)
      let backupDate = (try? files.attributesOfItem(atPath: backup.path)[.creationDate] as? Date)
        .map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "inconnue"
      print(install ? "Hooks installés." : "Hooks retirés.")
      print("Sauvegarde d’origine (du \(backupDate)) : \(backup.path)")
      return 0
    } catch {
      print("Échec, settings.json n’a pas été modifié : \(error.localizedDescription)")
      return 1
    }
  }
}
