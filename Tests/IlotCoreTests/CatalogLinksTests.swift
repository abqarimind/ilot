import Testing
@testable import IlotCore

@Suite("Liens d’une fiche : étapes conseillées et détection")
struct CatalogLinksTests {
  @Test func `une étape se lit en playbook et étape, avec tolérance`() {
    #expect(StageRef(text: "Développement/Design") == StageRef(playbook: "developpement", stage: "design"))
    #expect(StageRef(text: " marque ") == StageRef(playbook: "marque"))
    #expect(StageRef(text: "*") == .everywhere)
    #expect(StageRef(text: "  ") == nil)
    #expect(StageRef(text: "campagne/") == StageRef(playbook: "campagne"))
  }

  @Test func `une étape couvre ce qu’elle désigne et rien d’autre`() {
    let design = StageRef(playbook: "developpement", stage: "design")
    #expect(design.covers(playbook: "developpement", stage: "design"))
    #expect(!design.covers(playbook: "developpement", stage: "build"))
    #expect(StageRef(playbook: "marque").covers(playbook: "marque", stage: "diagnostic"))
    #expect(!StageRef(playbook: "marque").covers(playbook: "campagne", stage: nil))
    #expect(StageRef.everywhere.covers(playbook: "campagne", stage: "brief"))
  }

  @Test func `une étape se réécrit comme dans la fiche`() {
    #expect(StageRef(playbook: "developpement", stage: "design").text == "developpement/design")
    #expect(StageRef(playbook: "marque").text == "marque")
    #expect(StageRef.everywhere.text == "*")
  }

  @Test func `une trace de détection se lit par son genre`() {
    #expect(ToolSignature(text: "skill:frontend-design") == ToolSignature(kind: .skill, name: "frontend-design"))
    #expect(ToolSignature(text: "Claude AI : Notion") == ToolSignature(kind: .claudeAI, name: "Notion"))
    #expect(ToolSignature(text: "app:com.adobe.Photoshop")?.name == "com.adobe.Photoshop")
    #expect(ToolSignature(text: "mcp:serveur:avec:deux-points")?.name == "serveur:avec:deux-points")
  }

  @Test func `une trace sans genre connu ou sans nom est écartée`() {
    #expect(ToolSignature(text: "figma") == nil)
    #expect(ToolSignature(text: "extension:figma") == nil)
    #expect(ToolSignature(text: "mcp:  ") == nil)
  }
}
