import Foundation
import Testing
@testable import IlotCore

@Suite("Ce que Claude Code a d’installé")
struct EnvironmentReaderTests {
  @Test func `les racines suivent CLAUDE_CONFIG_DIR quand il existe`() {
    let home = URL(fileURLWithPath: "/Users/camille", isDirectory: true)
    let standard = EnvironmentRoots.standard(environment: [:], home: home)
    #expect(standard.claudeConfig.path == "/Users/camille/.claude")
    #expect(standard.claudeJSON.path == "/Users/camille/.claude.json")
    #expect(standard.desktopSessions?.path == "/Users/camille/Library/Application Support/Claude/claude-code-sessions")
    #expect(standard.projects.isEmpty)

    let custom = EnvironmentRoots.standard(environment: ["CLAUDE_CONFIG_DIR": "/Volumes/DELTA/conf"], home: home)
    #expect(custom.claudeConfig.path == "/Volumes/DELTA/conf")
    #expect(custom.claudeJSON.path == "/Volumes/DELTA/conf/.claude.json")

    let tilde = EnvironmentRoots.standard(environment: ["CLAUDE_CONFIG_DIR": "~/autre"], home: home)
    #expect(tilde.claudeConfig.path == "/Users/camille/autre")
    let empty = EnvironmentRoots.standard(environment: ["CLAUDE_CONFIG_DIR": "  "], home: home)
    #expect(empty.claudeConfig.path == "/Users/camille/.claude")
  }

  @Test func `CLAUDE_CONFIG_DIR mène aux skills du bon dossier`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write("# Brief", "conf/skills/brief/SKILL.md")
    try fake.write("# Ailleurs", "home/.claude/skills/ailleurs/SKILL.md")
    let roots = EnvironmentRoots.standard(environment: ["CLAUDE_CONFIG_DIR": fake.root.appendingPathComponent("conf").path],
                                          home: fake.home)
    let inventory = EnvironmentReader.read(roots)
    #expect(inventory.tools(.skill).map(\.key) == ["brief"])
  }

  @Test func `les skills se lisent par dossier, sans learned ni synced comme skills`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write("# Alpha", "home/.claude/skills/alpha/SKILL.md")
    try fake.write("# Appris", "home/.claude/skills/learned/SKILL.md")
    try fake.write("# Appris", "home/.claude/skills/learned/reflexe/SKILL.md")
    try fake.write(#"{"skills":[{"name":"Bravo"},{"name":"alpha"},{"pas":"de nom"}]}"#,
                   "home/.claude/skills/synced/abc/manifest.json")
    _ = try fake.folder("home/.claude/skills/sans-fichier")
    let inventory = fake.read()
    #expect(inventory.tools(.skill) == [
      InstalledTool(kind: .skill, name: "alpha", key: "alpha", scope: .user, enabled: nil),
      InstalledTool(kind: .skill, name: "Bravo", key: "bravo", scope: .user, enabled: nil),
    ])
    #expect(inventory.unreadable.isEmpty)
  }

  @Test func `un environnement absent ne rend ni outil ni source illisible`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    let inventory = fake.read(projects: [fake.root.appendingPathComponent("projet-absent")])
    #expect(inventory == EnvironmentInventory(tools: [], unreadable: [], model: nil))
  }

  @Test func `les secrets du fichier .claude.json ne sortent jamais`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write("""
      {
        "userID": "user-hash-777",
        "oauthAccount": { "emailAddress": "camille@la-ruche.invalid", "accountUuid": "acc-uuid-888" },
        "mcpServers": {
          "figma-mcp-server": { "type": "http", "url": "https://secret.example/mcp",
                                "headers": { "Authorization": "Bearer sk-ant-FAUX" } },
          "notion": { "command": "npx", "args": ["--token", "secret-arg-42"], "env": { "TOKEN": "secret-123" } }
        },
        "projects": {
          "/Users/inventee/chemin-secret/La Ruche": {
            "mcpServers": { "delta-db": { "env": { "PASSWORD": "pw-999" } } },
            "history": [ { "display": "prompt-prive" } ]
          }
        },
        "claudeAiMcpEverConnected": ["claude.ai Gmail 605c09ab"]
      }
      """, "home/.claude.json")
    let inventory = fake.read()
    #expect(inventory.tools.contains(InstalledTool(kind: .mcp, name: "figma-mcp-server", key: "figma", scope: .user, enabled: nil)))
    #expect(inventory.tools.contains(InstalledTool(kind: .mcp, name: "notion", key: "notion", scope: .user, enabled: nil)))
    #expect(inventory.tools.contains(InstalledTool(kind: .mcp, name: "delta-db", key: "delta-db", scope: .project("La Ruche"),
                                                   enabled: nil)))
    #expect(inventory.tools.contains(InstalledTool(kind: .claudeAI, name: "claude.ai Gmail 605c09ab", key: "gmail",
                                                   scope: .everConnected, enabled: nil)))
    for text in [String(describing: inventory), String(reflecting: inventory)] {
      for secret in ["sk-ant-FAUX", "Bearer", "secret-123", "secret-arg-42", "secret.example", "camille@la-ruche.invalid",
                     "user-hash-777", "acc-uuid-888", "pw-999", "chemin-secret", "inventee", "prompt-prive"] {
        #expect(!text.contains(secret), "\(secret)")
      }
    }
  }

  @Test func `un JSON cassé rend sa source illisible sans gêner les autres`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write("{pas du json", "home/.claude.json")
    try fake.write("[]", "home/.claude/plugins/installed_plugins.json")
    try fake.write("# Alpha", "home/.claude/skills/alpha/SKILL.md")
    try fake.write(#"{"plugins":[{"name":"Le Rouage"}]}"#, "home/.claude/plugins/synced/x/manifest.json")
    let inventory = fake.read()
    #expect(inventory.unreadable == [.plugins, .mcpServers])
    #expect(inventory.tool(.skill, "alpha") != nil)
    #expect(inventory.tool(.plugin, "le-rouage") == InstalledTool(kind: .plugin, name: "Le Rouage", key: "le-rouage",
                                                                  scope: .user, enabled: nil))
  }

  @Test func `un fichier cassé parmi d’autres garde ce qui a pu être lu`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    let ruche = try fake.folder("clients/La Ruche")
    let delta = try fake.folder("clients/DELTA")
    try fake.write("{cassé", "clients/La Ruche/.mcp.json")
    try fake.write(#"{"mcpServers":{"mcp-notion":{"url":"https://x"}}}"#, "clients/DELTA/.mcp.json")
    let inventory = fake.read(projects: [ruche, delta])
    #expect(inventory.unreadable == [.projectMCP])
    #expect(inventory.tools == [InstalledTool(kind: .mcp, name: "mcp-notion", key: "notion", scope: .project("DELTA"),
                                              enabled: nil)])
  }

  @Test func `un plugin désactivé reste listé, marqué désactivé`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    let superpowers = try fake.folder("home/.claude/plugins/cache/superpowers")
    let figma = try fake.folder("home/.claude/plugins/cache/figma")
    try fake.write("""
      {"version": 2, "plugins": {
        "superpowers@superpowers-dev": [{"scope": "user", "installPath": "\(superpowers.path)", "version": "5.0.0"}],
        "figma@officiel": [{"scope": "user", "installPath": "\(figma.path)"}],
        "inconnu@ailleurs": [{"scope": "user", "installPath": "/nulle/part"}]
      }}
      """, "home/.claude/plugins/installed_plugins.json")
    try fake.write(#"{"enabledPlugins":{"superpowers@superpowers-dev":true,"figma@officiel":false},"env":{"K":"secret"}}"#,
                   "home/.claude/settings.json")
    let inventory = fake.read()
    #expect(inventory.tools(.plugin) == [
      InstalledTool(kind: .plugin, name: "figma@officiel", key: "figma", scope: .user, enabled: false),
      InstalledTool(kind: .plugin, name: "inconnu@ailleurs", key: "inconnu", scope: .user, enabled: nil),
      InstalledTool(kind: .plugin, name: "superpowers@superpowers-dev", key: "superpowers", scope: .user, enabled: true),
    ])
    #expect(inventory.unreadable.isEmpty)
  }

  @Test func `un settings.json cassé garde les plugins, d’état inconnu, et rend la source illisible`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write(#"{"plugins":{"superpowers@superpowers-dev":[{"installPath":"/nulle/part"}]}}"#,
                   "home/.claude/plugins/installed_plugins.json")
    try fake.write("{cassé", "home/.claude/settings.json")
    let inventory = fake.read()
    #expect(inventory.unreadable == [.plugins])
    #expect(inventory.tools(.plugin) == [InstalledTool(kind: .plugin, name: "superpowers@superpowers-dev", key: "superpowers",
                                                       scope: .user, enabled: nil)])
  }

  @Test func `les skills et serveurs MCP d’un plugin installé sont lus`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    let superpowers = try fake.folder("plugins/superpowers/5.0.0")
    let figma = try fake.folder("plugins/figma/1.0.0")
    try fake.write("# Brainstorming", "plugins/superpowers/5.0.0/skills/brainstorming/SKILL.md")
    try fake.write(#"{"mcpServers":{"context7":{"url":"https://secret-plugin.example"}}}"#, "plugins/superpowers/5.0.0/.mcp.json")
    try fake.write("# Maquette", "plugins/figma/1.0.0/skills/maquette/SKILL.md")
    try fake.write("""
      {"plugins": {
        "superpowers@superpowers-dev": [{"installPath": "\(superpowers.path)"}],
        "figma@officiel": [{"installPath": "\(figma.path)"}]
      }}
      """, "home/.claude/plugins/installed_plugins.json")
    try fake.write(#"{"enabledPlugins":{"superpowers@superpowers-dev":true,"figma@officiel":false}}"#, "home/.claude/settings.json")
    let inventory = fake.read()
    #expect(inventory.tool(.skill, "brainstorming") == InstalledTool(
      kind: .skill, name: "brainstorming", key: "brainstorming", scope: .plugin("superpowers"), enabled: true))
    #expect(inventory.tool(.mcp, "context7") == InstalledTool(
      kind: .mcp, name: "context7", key: "context7", scope: .plugin("superpowers"), enabled: true))
    #expect(inventory.tool(.skill, "maquette")?.enabled == false)
    #expect(!String(describing: inventory).contains("secret-plugin"))
  }

  @Test func `les outils d’un projet ne gardent que le nom de son dossier`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    let ruche = try fake.folder("clients-prives/La Ruche")
    try fake.write("# Brief", "clients-prives/La Ruche/.claude/skills/brief/SKILL.md")
    try fake.write(#"{"mcpServers":{"mcp-notion":{"env":{"TOKEN":"secret-projet"}}}}"#, "clients-prives/La Ruche/.mcp.json")
    let inventory = fake.read(projects: [ruche])
    #expect(inventory.tools == [
      InstalledTool(kind: .skill, name: "brief", key: "brief", scope: .project("La Ruche"), enabled: nil),
      InstalledTool(kind: .mcp, name: "mcp-notion", key: "notion", scope: .project("La Ruche"), enabled: nil),
    ])
    let text = String(reflecting: inventory)
    #expect(!text.contains("clients-prives") && !text.contains("secret-projet"))
  }

  @Test func `les connecteurs claude.ai viennent de la session de bureau la plus récente`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write(#"{"sessionId":"local_old","remoteMcpServersConfig":[{"name":"Ancien"}]}"#,
                   "desktop/u1/o1/local_old.json", modified: Date(timeIntervalSince1970: 1_000))
    try fake.write("""
      {"sessionId":"local_new","remoteMcpServersConfig":[
        {"name":"Notion","url":"https://secret-connector.example","headers":{"Authorization":"Bearer x"}},
        {"name":"Gmail"}, {"url":"sans-nom"}
      ]}
      """, "desktop/u1/o2/local_new.json", modified: Date(timeIntervalSince1970: 2_000))
    try fake.write("pas du json", "desktop/u2/o1/local_casse.json", modified: Date(timeIntervalSince1970: 3_000))
    try fake.write(#"{"claudeAiMcpEverConnected":["claude.ai Notion","claude.ai Canva 1234abcd"]}"#, "home/.claude.json")
    let inventory = fake.read()
    #expect(inventory.tools(.claudeAI) == [
      InstalledTool(kind: .claudeAI, name: "Notion", key: "notion", scope: .desktop, enabled: nil),
      InstalledTool(kind: .claudeAI, name: "Gmail", key: "gmail", scope: .desktop, enabled: nil),
      InstalledTool(kind: .claudeAI, name: "claude.ai Canva 1234abcd", key: "canva", scope: .everConnected, enabled: nil),
    ])
    #expect(inventory.unreadable.isEmpty)
    #expect(!String(describing: inventory).contains("secret-connector"))
  }

  @Test func `un même outil lu deux fois n’apparaît qu’une fois`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write("# Alpha", "home/.claude/skills/alpha/SKILL.md")
    try fake.write(#"{"skills":[{"name":"Alpha"}]}"#, "home/.claude/skills/synced/a/manifest.json")
    try fake.write(#"{"skills":[{"name":"alpha"}]}"#, "home/.claude/skills/synced/b/manifest.json")
    let ruche = try fake.folder("La Ruche")
    try fake.write("# Alpha", "La Ruche/.claude/skills/alpha/SKILL.md")
    let inventory = fake.read(projects: [ruche])
    #expect(inventory.tools.map(\.scope) == [.user, .project("La Ruche")])
  }
}
