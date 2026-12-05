import Foundation
import Testing
@testable import IlotCore

private func json(_ data: Data) throws -> [String: Any] {
  try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

private func commands(_ settings: [String: Any], _ event: String) -> [String] {
  let groups = (settings["hooks"] as? [String: Any])?[event] as? [[String: Any]] ?? []
  return groups.flatMap { ($0["hooks"] as? [[String: Any]] ?? []).compactMap { $0["command"] as? String } }
}

private let existing = Data(#"""
  {"language":"fr","hooks":{"Stop":[{"hooks":[{"type":"command","command":"/usr/local/bin/autre-hook"}]}]}}
  """#.utf8)

@Test func `install adds every event and keeps existing settings`() throws {
  let merged = try json(HookInstaller.merged(settings: existing, scriptPath: "/Users/me/Library/Application Support/Ilot/ilot-hook.sh"))
  #expect(merged["language"] as? String == "fr")
  #expect(commands(merged, "Stop") == ["/usr/local/bin/autre-hook", "'/Users/me/Library/Application Support/Ilot/ilot-hook.sh'"])
  for event in ["UserPromptSubmit", "PermissionRequest", "Notification", "PostToolUse", "SessionEnd"] {
    #expect(commands(merged, event).count == 1, "évènement \(event)")
  }
  #expect(commands(merged, "PostToolUse") == ["'/Users/me/Library/Application Support/Ilot/ilot-hook.sh' light"])
  let hooks = try #require(merged["hooks"] as? [String: Any])
  let notification = try #require((hooks["Notification"] as? [[String: Any]])?.first)
  let matcher = try #require(notification["matcher"] as? String)
  #expect(matcher == SessionBoard.handledNotifications.sorted().joined(separator: "|"))
  for type in SessionBoard.handledNotifications { #expect(matcher.split(separator: "|").contains(Substring(type)), "type \(type)") }
  let hook = try #require((notification["hooks"] as? [[String: Any]])?.first)
  #expect(hook["type"] as? String == "command")
  #expect(hook["async"] as? Bool == true)
}

@Test func `install is idempotent and works on an empty file`() throws {
  let once = try HookInstaller.merged(settings: Data(), scriptPath: "/a/ilot-hook.sh")
  let twice = try HookInstaller.merged(settings: once, scriptPath: "/b/ilot-hook.sh")
  #expect(commands(try json(twice), "Stop") == ["'/b/ilot-hook.sh'"])
}

@Test func `uninstall removes only our hooks`() throws {
  let merged = try HookInstaller.merged(settings: existing, scriptPath: "/a/ilot-hook.sh")
  let removed = try json(HookInstaller.removed(settings: merged))
  #expect(commands(removed, "Stop") == ["/usr/local/bin/autre-hook"])
  #expect((removed["hooks"] as? [String: Any])?["UserPromptSubmit"] == nil)
  let bare = try json(HookInstaller.removed(settings: HookInstaller.merged(settings: Data(), scriptPath: "/a/ilot-hook.sh")))
  #expect(bare["hooks"] == nil)
}

@Test func `corrupt settings are refused`() {
  #expect(throws: (any Error).self) { try HookInstaller.merged(settings: Data("pas du json".utf8), scriptPath: "/a/ilot-hook.sh") }
}

@Test func `a script path containing a quote is escaped for the shell`() throws {
  let merged = try json(HookInstaller.merged(settings: Data(), scriptPath: "/Users/l'ami/ilot-hook.sh"))
  #expect(commands(merged, "Stop") == ["'/Users/l'\\''ami/ilot-hook.sh'"])
}

@Test func `uninstall keeps a user hook that shares our group`() throws {
  let shared = Data(#"""
    {"hooks":{"Stop":[{"hooks":[{"type":"command","command":"/usr/local/bin/autre-hook"},{"type":"command","command":"'/a/ilot-hook.sh'"}]}]}}
    """#.utf8)
  let removed = try json(HookInstaller.removed(settings: shared))
  #expect(commands(removed, "Stop") == ["/usr/local/bin/autre-hook"])
}

@Test func `a malformed event value is refused instead of overwritten`() {
  let broken = Data(#"{"hooks":{"Stop":"pas un tableau"}}"#.utf8)
  #expect(throws: (any Error).self) { try HookInstaller.merged(settings: broken, scriptPath: "/a/ilot-hook.sh") }
}

@Test func `the backup keeps the permissions of the original`() throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-backup-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  for mode in [0o600, 0o640] {
    let original = dir.appendingPathComponent("settings-\(mode).json")
    try Data("{}".utf8).write(to: original)
    try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: original.path)
    let backup = dir.appendingPathComponent("settings-\(mode).json.ilot-backup")
    try HookInstaller.writeBackup(Data("{}".utf8), to: backup, mirroring: original)
    let attributes = try FileManager.default.attributesOfItem(atPath: backup.path)
    #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == mode)
    #expect(try Data(contentsOf: backup) == Data("{}".utf8))
  }
}
