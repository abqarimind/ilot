import Foundation
@testable import IlotCore

/// Un faux environnement Claude Code dans un dossier temporaire : jamais le vrai `~/.claude`, ni `~/.claude.json`,
/// ni le dossier de Claude Desktop.
struct FakeClaude {
  let root: URL

  init() throws {
    root = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-env-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  }

  var home: URL { root.appendingPathComponent("home", isDirectory: true) }
  var config: URL { home.appendingPathComponent(".claude", isDirectory: true) }
  var claudeJSON: URL { home.appendingPathComponent(".claude.json") }
  var desktop: URL { root.appendingPathComponent("desktop", isDirectory: true) }

  /// Écrit `text` à `path`, relatif au dossier temporaire, avec une date de modification au besoin.
  @discardableResult
  func write(_ text: String, _ path: String, modified: Date? = nil) throws -> URL {
    let url = root.appendingPathComponent(path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
    if let modified { try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path) }
    return url
  }

  func folder(_ path: String) throws -> URL {
    let url = root.appendingPathComponent(path, isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
  }

  func roots(projects: [URL] = []) -> EnvironmentRoots {
    EnvironmentRoots(claudeConfig: config, claudeJSON: claudeJSON, desktopSessions: desktop, projects: projects)
  }

  func read(projects: [URL] = []) -> EnvironmentInventory {
    EnvironmentReader.read(roots(projects: projects))
  }

  func remove() {
    try? FileManager.default.removeItem(at: root)
  }
}

extension EnvironmentInventory {
  func tools(_ kind: ToolSignature.Kind) -> [InstalledTool] {
    tools.filter { $0.kind == kind }
  }

  func tool(_ kind: ToolSignature.Kind, _ key: String) -> InstalledTool? {
    tools.first { $0.kind == kind && $0.key == key }
  }
}
