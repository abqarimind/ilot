import Foundation
import Testing
@testable import IlotCore

private func tool(_ kind: ToolSignature.Kind, _ name: String, scope: InstalledTool.Scope = .user,
                  enabled: Bool? = nil) -> InstalledTool {
  InstalledTool(kind: kind, name: name, key: ToolMatcher.normalize(name), scope: scope, enabled: enabled)
}

private func inventory(_ tools: [InstalledTool]) -> EnvironmentInventory {
  EnvironmentInventory(tools: tools, unreadable: [], model: nil)
}

@Suite("Rapprocher les outils installés des fiches")
struct ToolMatcherTests {
  @Test func `un nom se normalise en clé comparable`() {
    #expect(ToolMatcher.normalize("claude.ai Gmail 605c09ab") == "gmail")
    #expect(ToolMatcher.normalize("Claude.AI Notion") == "notion")
    #expect(ToolMatcher.normalize("superpowers@superpowers-dev") == "superpowers")
    #expect(ToolMatcher.normalize("figma-mcp-server") == "figma")
    #expect(ToolMatcher.normalize("mcp-notion") == "notion")
    #expect(ToolMatcher.normalize("notion-mcp") == "notion")
    #expect(ToolMatcher.normalize("linear-server") == "linear")
    #expect(ToolMatcher.normalize("Linear 3f2a1b4c-1d2e-4f00-9abc-0123456789ab") == "linear")
    #expect(ToolMatcher.normalize("Frontend Design") == "frontend-design")
    #expect(ToolMatcher.normalize("context7") == "context7")
  }

  @Test func `la normalisation ne vide jamais un nom`() {
    #expect(ToolMatcher.normalize("deadbeef") == "deadbeef")
    #expect(ToolMatcher.normalize("mcp") == "mcp")
    #expect(ToolMatcher.normalize("Rouage 1234") == "rouage-1234")
  }

  @Test func `une signature explicite l’emporte sur l’identifiant`() {
    let target = ToolMatcher.MatchTarget(id: "figma", name: "Figma",
                                         signatures: [ToolSignature(kind: .skill, name: "figma-design")])
    let found = ToolMatcher.match(inventory([tool(.mcp, "figma"), tool(.skill, "figma-design")]), targets: [target],
                                  appInstalled: { _ in false })
    #expect(found["figma"]?.installed == [tool(.skill, "figma-design")])
  }

  @Test func `une signature mcp reconnaît aussi un connecteur claude.ai, pas l’inverse`() {
    let notion = ToolMatcher.MatchTarget(id: "notion", name: "Notion", signatures: [ToolSignature(kind: .mcp, name: "notion")])
    let gmail = ToolMatcher.MatchTarget(id: "gmail", name: "Gmail", signatures: [ToolSignature(kind: .claudeAI, name: "Gmail")])
    let tools = [tool(.claudeAI, "Notion", scope: .desktop), tool(.mcp, "gmail")]
    let found = ToolMatcher.match(inventory(tools), targets: [notion, gmail], appInstalled: { _ in false })
    #expect(found["notion"]?.installed == [tool(.claudeAI, "Notion", scope: .desktop)])
    #expect(found["gmail"] == nil)
  }

  @Test func `sans signature, la fiche se reconnaît par son identifiant ou son nom`() {
    let targets = [
      ToolMatcher.MatchTarget(id: "superpowers", name: "Superpowers", signatures: []),
      ToolMatcher.MatchTarget(id: "ctx", name: "Context7", signatures: []),
      ToolMatcher.MatchTarget(id: "absent", name: "Absent", signatures: []),
    ]
    let tools = [tool(.plugin, "superpowers@superpowers-dev"), tool(.mcp, "context7-mcp")]
    let found = ToolMatcher.match(inventory(tools), targets: targets, appInstalled: { _ in false })
    #expect(found["superpowers"]?.installed == [tool(.plugin, "superpowers@superpowers-dev")])
    #expect(found["ctx"]?.installed == [tool(.mcp, "context7-mcp")])
    #expect(found["absent"] == nil)
    #expect(found.count == 2)
  }

  @Test func `une application se vérifie par la fermeture`() {
    let target = ToolMatcher.MatchTarget(id: "figma", name: "Figma",
                                         signatures: [ToolSignature(kind: .app, name: "com.figma.Desktop")])
    let yes = ToolMatcher.match(inventory([]), targets: [target], appInstalled: { $0 == "com.figma.Desktop" })
    #expect(yes["figma"]?.installed == [InstalledTool(kind: .app, name: "com.figma.Desktop", key: "com-figma-desktop",
                                                      scope: .user, enabled: nil)])
    let no = ToolMatcher.match(inventory([]), targets: [target], appInstalled: { _ in false })
    #expect(no["figma"] == nil)
  }

  @Test func `un outil désactivé ne compte pas comme installé mais reste listé à part`() {
    let target = ToolMatcher.MatchTarget(id: "figma", name: "Figma", signatures: [])
    let off = tool(.plugin, "figma@officiel", enabled: false)
    let on = tool(.mcp, "figma", enabled: nil)
    let onlyOff = ToolMatcher.match(inventory([off]), targets: [target], appInstalled: { _ in false })
    #expect(onlyOff["figma"] == ToolMatcher.Match(installed: [], disabled: [off]))
    #expect(onlyOff["figma"]?.isInstalled == false)
    let both = ToolMatcher.match(inventory([off, on]), targets: [target], appInstalled: { _ in false })
    #expect(both["figma"] == ToolMatcher.Match(installed: [on], disabled: [off]))
    #expect(both["figma"]?.isInstalled == true)
  }

  @Test func `chaque outil a un libellé en français`() {
    #expect(ToolMatcher.label(tool(.skill, "a")) == "skill")
    #expect(ToolMatcher.label(tool(.plugin, "a")) == "plugin")
    #expect(ToolMatcher.label(tool(.mcp, "a")) == "serveur MCP")
    #expect(ToolMatcher.label(tool(.claudeAI, "a", scope: .desktop)) == "connecteur claude.ai")
    #expect(ToolMatcher.label(tool(.claudeAI, "a", scope: .everConnected)) == "branché un jour sur claude.ai")
    #expect(ToolMatcher.label(tool(.app, "com.a")) == "application")
  }
}
