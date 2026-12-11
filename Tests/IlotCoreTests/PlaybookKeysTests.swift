import Foundation
import Testing
@testable import IlotCore

/// Un playbook inventé qui se sert de toutes les clés, anciennes et nouvelles.
private let atelier = Playbook(
  id: "atelier", title: "Atelier", source: "Atelier Démo",
  method: "Chaque étape finit par un fichier.\nUne personne décide.",
  stages: [
    PlaybookStage(id: "cadrage", title: "Cadrage", artifacts: ["atelier-cadrage.md"], exit: "Le cadrage est signé.",
                  prompt: "Cadre la demande.\nNote les interdits.", inShortLane: true),
    PlaybookStage(id: "maquette", title: "Maquette", artifacts: ["atelier-maquette.md", "tokens.json"],
                  exit: "La maquette est validée.", prompt: "Dessine la maquette.", decider: "La directrice artistique",
                  verdicts: [Verdict(label: "Validé", advances: true), Verdict(label: "Validé avec réserves", advances: true),
                             Verdict(label: "À corriger", advances: false)],
                  inShortLane: true,
                  tools: [StageTool(name: "context7", access: .read), StageTool(name: "figma-mcp-server", access: .write),
                          StageTool(name: "Régie publicitaire", access: .spendsMoney, optional: true),
                          StageTool(name: "Carnet")],
                  role: "directrice-artistique"),
    PlaybookStage(id: "envoi", title: "Envoi", artifacts: ["atelier-envoi.md"], exit: "", prompt: "Envoie.",
                  gate: .none),
  ],
  formatVersion: "playbook/1", description: "Un atelier inventé pour les tests.", version: "1.2.0",
  authors: ["Atelier Démo", "La Ruche"], license: "MIT",
  connectors: [StageTool(name: "Figma MCP server", access: .write), StageTool(name: "Exa MCP", access: .read),
               StageTool(name: "Régie publicitaire", access: .spendsMoney, optional: true),
               StageTool(name: "Carnet partagé", optional: true)])

@Suite("Les clés d’un playbook, en français et en anglais")
struct PlaybookKeysTests {
  @Test func `un playbook écrit en anglais se relit identique`() {
    let english = atelier.markdown(language: .english)
    #expect(Playbook.parse(markdown: english, id: "atelier") == atelier)
    #expect(Playbook.parse(markdown: atelier.markdown, id: "atelier") == atelier)
  }

  @Test func `l’écriture anglaise met le format en tête et les nouvelles clés sous la source`() throws {
    let lines = atelier.markdown(language: .english).components(separatedBy: "\n")
    #expect(Array(lines.prefix(8)) == [
      "# Atelier",
      "format: playbook/1",
      "source: Atelier Démo",
      "description: Un atelier inventé pour les tests.",
      "version: 1.2.0",
      "authors: Atelier Démo, La Ruche",
      "license: MIT",
      "connectors: Figma MCP server (write), Exa MCP (read), Régie publicitaire (spends money, optional), "
        + "Carnet partagé (optional)",
    ])
    let mockup = try #require(lines.firstIndex(of: "## Maquette"))
    #expect(Array(lines[mockup...].prefix(9)) == [
      "## Maquette",
      "role: directrice-artistique",
      "decider: La directrice artistique",
      "verdicts: Validé, Validé avec réserves (advances), À corriger",
      "lane: short",
      "tools: context7 (read), figma-mcp-server (write), Régie publicitaire (spends money, optional), Carnet",
      "files: atelier-maquette.md, tokens.json",
      "exit: La maquette est validée.",
      "prompt: Dessine la maquette.",
    ])
    let send = try #require(lines.firstIndex(of: "## Envoi"))
    #expect(Array(lines[send...].prefix(4)) == ["## Envoi", "gate: none", "files: atelier-envoi.md", "prompt: Envoie."])
    // Pas une seule clé française.
    for key in ["fichiers:", "sortie:", "porte:", "décideur:", "voie:", "outils:", "poste:", "connecteurs:", "auteurs:"] {
      #expect(!lines.contains { $0.hasPrefix(key) }, "\(key)")
    }
  }

  @Test func `l’écriture française garde ses clés et ajoute les nouvelles en français`() throws {
    let lines = atelier.markdown.components(separatedBy: "\n")
    #expect(Array(lines.prefix(8)) == [
      "# Atelier",
      "format: playbook/1",
      "source: Atelier Démo",
      "description: Un atelier inventé pour les tests.",
      "version: 1.2.0",
      "auteurs: Atelier Démo, La Ruche",
      "licence: MIT",
      "connecteurs: Figma MCP server (écriture), Exa MCP (lecture), "
        + "Régie publicitaire (engage de l’argent, facultatif), Carnet partagé (facultatif)",
    ])
    let mockup = try #require(lines.firstIndex(of: "## Maquette"))
    #expect(lines[mockup + 1] == "poste: directrice-artistique")
    #expect(lines[mockup + 2] == "décideur: La directrice artistique")
    // Un playbook sans les nouvelles clés s’écrit exactement comme avant.
    var plain = atelier
    plain.formatVersion = nil
    plain.description = nil
    plain.version = nil
    plain.authors = []
    plain.license = nil
    plain.connectors = []
    plain.stages[1].role = nil
    #expect(Array(plain.markdown.components(separatedBy: "\n").prefix(2)) == ["# Atelier", "source: Atelier Démo"])
    #expect(!plain.markdown.contains("poste:"))
  }

  @Test func `un playbook français relu puis réécrit en anglais garde le sens`() {
    for playbook in Playbook.defaults + Playbook.examples + [.template(title: "Audit")] {
      let english = playbook.markdown(language: .english)
      var reread = Playbook.parse(markdown: english, id: playbook.id)
      #expect(reread?.formatVersion == "playbook/1")
      reread?.formatVersion = nil
      #expect(reread == playbook, "\(playbook.title)")
      // Et le chemin inverse rend le fichier français d’origine, au caractère près.
      #expect(reread?.markdown == playbook.markdown)
    }
  }

  @Test func `les deux langues se mélangent dans un même fichier`() throws {
    let text = """
    # Mélange
    Source: Atelier Démo
    Description: Deux langues.
    auteurs: Atelier Démo
    License: MIT
    connectors: Exa MCP (lecture, optional), Figma MCP server (write)

    ## Cadrage
    Poste: cheffe-de-projet
    gate: aucune
    voie: short
    files: cadrage.md
    prompt: Cadre.

    ## Contrôle
    role: relectrice
    décideur: La relectrice
    Verdicts: Validé, Avec réserves (advances), Repris (suite), Refusé
    Lane: courte
    outils: context7 (read), Régie (spends money), Figma (engage de l’argent, facultatif)
    fichiers: controle.md
    exit: Tout est relu.
    sortie et suite
    """
    let playbook = try #require(Playbook.parse(markdown: text, id: "melange"))
    #expect(playbook.source == "Atelier Démo")
    #expect(playbook.description == "Deux langues.")
    #expect(playbook.authors == ["Atelier Démo"])
    #expect(playbook.license == "MIT")
    #expect(playbook.connectors == [StageTool(name: "Exa MCP", access: .read, optional: true),
                                    StageTool(name: "Figma MCP server", access: .write)])
    #expect(playbook.method == nil)
    let first = playbook.stages[0]
    #expect(first.role == "cheffe-de-projet" && first.gate == GateKind.none && first.inShortLane)
    #expect(first.artifacts == ["cadrage.md"] && first.prompt == "Cadre.")
    let second = playbook.stages[1]
    #expect(second.role == "relectrice" && second.decider == "La relectrice" && second.inShortLane)
    #expect(second.verdicts.map(\.advances) == [true, true, true, false])
    #expect(second.verdicts.map(\.label) == ["Validé", "Avec réserves", "Repris", "Refusé"])
    #expect(second.tools == [StageTool(name: "context7", access: .read), StageTool(name: "Régie", access: .spendsMoney),
                             StageTool(name: "Figma", access: .spendsMoney, optional: true)])
    #expect(second.exit == "Tout est relu.\nsortie et suite")
  }

  @Test func `les valeurs anglaises sont reconnues, les françaises restent valables`() {
    func stage(_ lines: String) -> PlaybookStage? {
      Playbook.parse(markdown: "# Essai\n## Étape\n" + lines + "\nfichiers: a.md\n", id: "essai")?.stages.first
    }
    #expect(stage("gate: none")?.gate == GateKind.none)
    #expect(stage("porte: aucune")?.gate == GateKind.none)
    #expect(stage("gate: human")?.gate == .human)
    #expect(stage("porte: humaine")?.gate == .human)
    #expect(stage("gate: plus tard")?.gate == .human)
    #expect(stage("lane: short")?.inShortLane == true)
    #expect(stage("lane: Short")?.inShortLane == true)
    #expect(stage("voie: courte")?.inShortLane == true)
    #expect(stage("lane: long")?.inShortLane == false)
    #expect(stage("tools: a (read), b (Write), c (spends money), d (engage de l'argent), e (Optional)")?.tools == [
      StageTool(name: "a", access: .read), StageTool(name: "b", access: .write),
      StageTool(name: "c", access: .spendsMoney), StageTool(name: "d", access: .spendsMoney),
      StageTool(name: "e", optional: true),
    ])
  }

  @Test func `une étiquette inconnue reste dans le nom, même à côté d’une connue`() {
    let tools = Playbook.tools("Figma (bureau), Régie (engage de l’argent, plus tard), Atelier (, ), carnet (lecture")
    #expect(tools == [StageTool(name: "Figma (bureau)"), StageTool(name: "Régie (engage de l’argent, plus tard)"),
                      StageTool(name: "Atelier (, )"), StageTool(name: "carnet (lecture")])
    // Une parenthèse jamais fermée ne mange pas les outils qui suivent.
    #expect(Playbook.tools("carnet (lecture, context7 (read)").map(\.name) == ["carnet (lecture", "context7"])
    #expect(Playbook.tools(" , ,").isEmpty)
  }

  @Test func `les clés d’en-tête ne valent qu’en tête, la clé de poste qu’en étape`() throws {
    let text = """
    # Atelier
    poste: hors-etape
    ## Cadrage
    fichiers: cadrage.md
    prompt: Cadre la demande.
      version: ce n’est pas une clé ici
    """
    let playbook = try #require(Playbook.parse(markdown: text, id: "atelier"))
    #expect(playbook.version == nil && playbook.method == nil)
    #expect(playbook.stages[0].prompt == "Cadre la demande.\nversion: ce n’est pas une clé ici")
    #expect(playbook.stages[0].role == nil)
  }

  @Test func `un poste vide ou des auteurs vides ne comptent pas`() throws {
    let text = "# Atelier\nauteurs: , Atelier Démo ,\nlicence:\n## Cadrage\nposte:   \nfichiers: a.md\n"
    let playbook = try #require(Playbook.parse(markdown: text, id: "atelier"))
    #expect(playbook.authors == ["Atelier Démo"])
    #expect(playbook.license == nil)
    #expect(playbook.stages[0].role == nil)
  }

  @Test func `une ancienne lecture ignore le poste sans polluer l’étape`() {
    let stages = olderStages(atelier.markdown)
    for (old, stage) in zip(stages, atelier.stages) {
      #expect(old.files == stage.artifacts.joined(separator: ", "))
      #expect(old.exit == stage.exit)
      #expect(old.prompt == stage.prompt)
    }
  }
}
