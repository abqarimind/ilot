import Foundation
import Testing
@testable import IlotCore

/// Un paquet inventé qui déclenche chaque signal, construit en mémoire.
private func busy() -> PlaybookPackage {
  var playbook = Playbook(id: "atelier", title: "Atelier", stages: [
    PlaybookStage(id: "cadrage", title: "Cadrage", artifacts: ["a.md"], exit: "Le cadrage est signé.", prompt: "Cadre."),
    PlaybookStage(id: "maquette", title: "Maquette", artifacts: ["b.md"], exit: "La maquette est validée.",
                  prompt: "Dessine.", role: "coursier"),
    PlaybookStage(id: "envoi", title: "Envoi", artifacts: ["c.md"], exit: "", prompt: "Envoie.", gate: .none),
  ])
  playbook.description = "Un atelier inventé."
  playbook.version = "1.2.0"
  playbook.authors = ["Atelier Démo", "Studio Brume"]
  playbook.license = "MIT"
  playbook.connectors = [StageTool(name: "Figma MCP server", access: .write),
                         StageTool(name: "Régie", access: .spendsMoney, optional: true)]
  return PlaybookPackage(
    playbook: playbook,
    roles: [PackageRole(slug: "directrice-artistique", name: "Directrice artistique",
                        description: "Tient la direction visuelle.", instructions: "Lis la stratégie.")],
    skills: [PackageSkill(slug: "revue", name: "Revue", description: "Relit une pièce."),
             PackageSkill(slug: "export", name: "Export", hasCode: true,
                          files: ["skills/export/scripts/export.py", "skills/export/reference.md"])],
    rejected: [".mcp.json"],
    brokenReferences: [.stageRole(stage: "Maquette", role: "coursier")],
    documents: ["PLAYBOOK.md": "# Atelier", "skills/revue/SKILL.md": "Relis.\u{200B}"])
}

@Suite("L’écran d’installation d’un paquet")
struct PackageInstallScreenTests {
  @Test func `l’en-tête dit qui, quelle version, quelle licence et d’où`() {
    let screen = PackageInstallScreen(busy(), installed: [], origin: PackageOrigin(agent: "Safari", host: "exemple.fr"))
    #expect(screen.title == "Atelier")
    #expect(screen.description == "Un atelier inventé.")
    #expect(screen.byline == "Atelier Démo et Studio Brume · version 1.2.0 · licence MIT · reçu par Safari depuis exemple.fr")
    var bare = busy()
    bare.playbook.authors = []
    bare.playbook.version = nil
    bare.playbook.license = nil
    #expect(PackageInstallScreen(bare, installed: [], origin: nil).byline == nil)
  }

  @Test func `les signaux vont du plus grave au moins grave`() {
    let screen = PackageInstallScreen(busy(), installed: [], origin: nil)
    #expect(screen.signals == [
      PackageText.signal(.skillHasCode("Export")),
      PackageText.signal(.spendsMoney("Régie")),
      PackageText.signal(.invisibleCharacters("skills/revue/SKILL.md")),
      PackageText.signal(.brokenReference(.stageRole(stage: "Maquette", role: "coursier"))),
      PackageText.signal(.rejectedFiles([".mcp.json"])),
    ])
  }

  @Test func `ce qu’il apporte, en trois lignes qui se lisent sur place`() {
    let screen = PackageInstallScreen(busy(), installed: [], origin: nil)
    #expect(screen.lines.map(\.text) == [
      "3 étapes · 2 se ferment par ta décision",
      "1 poste · Directrice artistique",
      "2 skills · dont 1 avec du code",
    ])
    #expect(screen.lines[0].details == [
      PackageInstallScreen.Detail(title: "Cadrage", text: "Le cadrage est signé."),
      PackageInstallScreen.Detail(title: "Maquette", text: "La maquette est validée."),
      PackageInstallScreen.Detail(title: "Envoi", text: PackageText.noDecision),
    ])
    #expect(screen.lines[1].details == [
      PackageInstallScreen.Detail(title: "Directrice artistique", text: "Tient la direction visuelle.\n\nLis la stratégie."),
    ])
    #expect(screen.lines[2].details == [
      PackageInstallScreen.Detail(title: "Revue", text: "Relit une pièce.", files: ["SKILL.md"]),
      PackageInstallScreen.Detail(title: "Export", text: nil, files: ["SKILL.md", "scripts/export.py", "reference.md"]),
    ])
    #expect(screen.codeSkills.map(\.slug) == ["export"])
  }

  @Test func `les connecteurs disent s’ils sont déjà là`() {
    let screen = PackageInstallScreen(busy(), installed: [ToolMatcher.normalize("figma")], origin: nil)
    #expect(screen.connectors.map(\.presence) == [.present, .missing])
  }

  @Test func `un paquet sobre n’a ni signal ni case à cocher`() {
    var calm = busy()
    calm.skills = [PackageSkill(slug: "revue", name: "Revue")]
    calm.rejected = []
    calm.brokenReferences = []
    calm.documents = [:]
    calm.playbook.connectors = []
    let screen = PackageInstallScreen(calm, installed: [], origin: nil)
    #expect(screen.signals.isEmpty)
    #expect(screen.codeSkills.isEmpty)
    #expect(screen.lines[2].text == "1 skill")
  }

  @Test func `la note du pied suit le code accepté`() {
    #expect(PackageInstallScreen.note(approvedCode: false) == "Installer copie du texte. Rien n’est branché ni lancé.")
    #expect(PackageInstallScreen.note(approvedCode: true)
      == "Installer copie du texte et le code que tu as accepté. Rien n’est branché ni lancé.")
  }

  @Test func `ce qui est déjà chez toi : l’installation lue si tu l’as accepté, et tes marques`() {
    let targets = [
      ToolMatcher.MatchTarget(id: "figma-mcp-server", name: "Figma", signatures: [ToolSignature(kind: .mcp, name: "figma-dev")]),
      ToolMatcher.MatchTarget(id: "carnet", name: "Carnet", signatures: []),
      ToolMatcher.MatchTarget(id: "regie", name: "Régie", signatures: []),
    ]
    var marks = CatalogMarks()
    marks.mark("carnet", as: .have, on: CatalogDay(date: Date()))
    marks.mark("regie", as: .notForMe, on: CatalogDay(date: Date()))
    let read = PackageAudit.installedKeys(readsEnvironment: true, inventory: ["context7"], found: ["figma-mcp-server"],
                                          marks: marks, targets: targets)
    #expect(read == ["context7", "figma", "figma-dev", "carnet"])
    let refused = PackageAudit.installedKeys(readsEnvironment: false, inventory: ["context7"], found: ["figma-mcp-server"],
                                             marks: marks, targets: targets)
    #expect(refused == ["carnet"])
  }
}
