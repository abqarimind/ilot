import Foundation
import Testing
@testable import IlotCore

@Test func `hook status reads what settings.json holds`() throws {
  #expect(HookInstaller.status(settings: Data()) == .absent)
  #expect(HookInstaller.status(settings: Data(#"{"language":"fr"}"#.utf8)) == .absent)
  let full = try HookInstaller.merged(settings: Data(), scriptPath: "/a/ilot-hook.sh")
  #expect(HookInstaller.status(settings: full) == .installed)
  // Un seul évènement retiré à la main : installation incomplète.
  var root = try #require(try JSONSerialization.jsonObject(with: full) as? [String: Any])
  var hooks = try #require(root["hooks"] as? [String: Any])
  hooks["StopFailure"] = nil
  root["hooks"] = hooks
  #expect(HookInstaller.status(settings: try JSONSerialization.data(withJSONObject: root)) == .partial)
  #expect(HookInstaller.status(settings: try HookInstaller.removed(settings: full)) == .absent)
  #expect(HookInstaller.status(settings: Data("pas du json".utf8)) == .unreadable)
}

@Test func `an install that still filters StopFailure needs a reinstall`() throws {
  let full = try HookInstaller.merged(settings: Data(), scriptPath: "/a/ilot-hook.sh")
  var root = try #require(try JSONSerialization.jsonObject(with: full) as? [String: Any])
  var hooks = try #require(root["hooks"] as? [String: Any])
  var groups = try #require(hooks["StopFailure"] as? [[String: Any]])
  groups[0]["matcher"] = "rate_limit"
  hooks["StopFailure"] = groups
  root["hooks"] = hooks
  let old = try JSONSerialization.data(withJSONObject: root)
  #expect(HookInstaller.status(settings: old) == .partial)
  // Réinstaller remplace l’ancien groupe.
  let reinstalled = try HookInstaller.merged(settings: old, scriptPath: "/a/ilot-hook.sh")
  #expect(HookInstaller.status(settings: reinstalled) == .installed)
}
