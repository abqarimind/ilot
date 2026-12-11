import Foundation
import Testing
@testable import IlotCore

/// Un paquet inventé, construit en mémoire.
private func atelier(signals: Bool) -> PlaybookPackage {
  var playbook = Playbook(id: "atelier", title: "Atelier", stages: [
    PlaybookStage(id: "cadrage", title: "Cadrage", artifacts: ["a.md"], exit: "Signé.", prompt: "Cadre."),
    PlaybookStage(id: "maquette", title: "Maquette", artifacts: ["b.md"], exit: "Validée.", prompt: "Dessine.",
                  tools: [StageTool(name: "Régie publicitaire", access: .spendsMoney),
                          StageTool(name: "Caisse", access: .spendsMoney), StageTool(name: "context7", access: .read)]),
    PlaybookStage(id: "envoi", title: "Envoi", artifacts: ["c.md"], exit: "", prompt: "Envoie.", gate: .none),
  ])
  playbook.connectors = [StageTool(name: "Figma MCP server", access: .write),
                         StageTool(name: "Régie publicitaire", access: .spendsMoney, optional: true),
                         StageTool(name: "Carnet")]
  if !signals {
    playbook.connectors = [StageTool(name: "Figma MCP server", access: .write)]
    playbook.stages[1].tools = []
  }
  let roles = [PackageRole(slug: "directrice-artistique", name: "Directrice artistique", skills: ["revue"])]
  let skills = [PackageSkill(slug: "revue", name: "revue"),
                PackageSkill(slug: "export", name: "Export", hasCode: signals)]
  return PlaybookPackage(
    playbook: playbook, roles: roles, skills: skills,
    rejected: signals ? [".mcp.json", "hooks/"] : [],
    brokenReferences: signals ? [.stageRole(stage: "Envoi", role: "coursier")] : [],
    documents: [
      "PLAYBOOK.md": "# Atelier\n",
      "postes/directrice-artistique/AGENTS.md": signals ? "Consigne\u{200B} cachée" : "Consigne",
      "skills/revue/SKILL.md": signals ? "Relis.\u{E0041}" : "Relis.",
      "LICENCE": "\u{FEFF}MIT",
    ])
}

@Suite("Ce que l’écran d’installation montre d’un paquet")
struct PackageAuditTests {
  @Test func `ce qu’il apporte : étapes, portes humaines, postes et skills`() {
    let audit = PackageAudit.audit(atelier(signals: true), installed: [])
    #expect(audit.stageCount == 3)
    #expect(audit.humanGateCount == 2)
    #expect(audit.roles.map(\.slug) == ["directrice-artistique"])
    #expect(audit.skills.map(\.slug) == ["revue", "export"])
    #expect(audit.skillsWithCode == ["Export"])
  }

  @Test func `chaque connecteur demandé dit s’il est déjà là`() {
    let installed: Set<String> = [ToolMatcher.normalize("figma-mcp-server"), ToolMatcher.normalize("claude.ai Carnet")]
    let audit = PackageAudit.audit(atelier(signals: true), installed: installed)
    #expect(audit.connectors == [
      PackageConnector(name: "Figma MCP server", access: .write, optional: false, presence: .present),
      PackageConnector(name: "Régie publicitaire", access: .spendsMoney, optional: true, presence: .missing),
      PackageConnector(name: "Carnet", access: nil, optional: false, presence: .present),
    ])
    #expect(PackageAudit.audit(atelier(signals: true), installed: []).connectors.allSatisfy { $0.presence == .missing })
  }

  @Test func `les signaux sont des faits, dans l’ordre de l’écran`() {
    let audit = PackageAudit.audit(atelier(signals: true), installed: [])
    #expect(audit.signals == [
      .skillHasCode("Export"),
      .spendsMoney("Régie publicitaire"),
      .spendsMoney("Caisse"),
      .invisibleCharacters("postes/directrice-artistique/AGENTS.md"),
      .invisibleCharacters("skills/revue/SKILL.md"),
      .rejectedFiles([".mcp.json", "hooks/"]),
      .brokenReference(.stageRole(stage: "Envoi", role: "coursier")),
    ])
  }

  @Test func `un paquet sans rien de notable n’a aucun signal`() {
    let audit = PackageAudit.audit(atelier(signals: false), installed: [])
    #expect(audit.signals.isEmpty)
    #expect(audit.skillsWithCode.isEmpty)
  }

  @Test func `les caractères invisibles sont cherchés dans toutes leurs plages`() {
    let hidden: [Unicode.Scalar] = ["\u{200B}", "\u{200F}", "\u{2060}", "\u{2064}", "\u{FEFF}", "\u{202A}", "\u{202E}",
                                    "\u{2066}", "\u{2069}", "\u{E0000}", "\u{E007F}"]
    for scalar in hidden {
      #expect(PackageAudit.hasInvisibleCharacters("avant" + String(Character(scalar)) + "après"), "\(scalar.value)")
    }
    // Une typographie soignée n’est pas suspecte : accents, apostrophe, espaces fines, tirets.
    #expect(!PackageAudit.hasInvisibleCharacters("L’été, «\u{202F}Marque\u{202F}» — 20\u{00A0}Mo\u{2009}; ok"))
    #expect(!PackageAudit.hasInvisibleCharacters("\u{2065}\u{202F}\u{2070}\u{E0080}"))
    // La marque d’ordre en tête d’un fichier est ordinaire ; ailleurs, elle est signalée.
    #expect(!PackageAudit.hasInvisibleCharacters("\u{FEFF}# Titre"))
    #expect(PackageAudit.hasInvisibleCharacters("\u{FEFF}# Titre\u{FEFF}"))
    #expect(!PackageAudit.hasInvisibleCharacters(""))
  }

  @Test func `l’audit d’un paquet lu sur disque`() throws {
    let root = try makePackage([
      "PLAYBOOK.md": packagePlaybook,
      "postes/directrice-artistique/AGENTS.md": packageRole,
      "skills/revue-de-marque/SKILL.md": packageSkill,
      "skills/revue-de-marque/scripts/verifier.sh": "#!/bin/sh\n",
      "settings.json": "{}",
    ])
    let audit = PackageAudit.audit(try PlaybookPackage.read(directory: root),
                                   installed: [ToolMatcher.normalize("Figma MCP server")])
    #expect(audit.stageCount == 2 && audit.humanGateCount == 2)
    #expect(audit.connectors.map(\.presence) == [.present, .missing])
    #expect(audit.signals == [.skillHasCode("revue-de-marque"), .spendsMoney("Régie"), .rejectedFiles(["settings.json"])])
  }
}
