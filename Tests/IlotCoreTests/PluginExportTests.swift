import Foundation
import Testing
@testable import IlotCore

/// Un paquet plus complet : un décideur, des verdicts, la voie courte, des outils, un poste et une étape sans porte.
let richPlaybook = """
# Atelier
format: playbook/1
source: Atelier Démo
description: Un atelier inventé : du cadrage à la maquette.
version: 1.2.0
authors: Atelier Démo, La Ruche
license: MIT
connectors: Figma MCP server (write), Régie (spends money, optional)

Une personne décide, l’agent prépare.

## Cadrage
decider: La cheffe de projet
verdicts: Signé, Signé avec réserves (advances), À reprendre
lane: short
tools: context7 (read)
files: atelier-cadrage.md, atelier-perimetre.md
exit: Le cadrage est signé.
prompt: Cadre la demande.

## Maquette
role: directrice-artistique
files: atelier-maquette.md
exit: La maquette est validée.
prompt: Dessine la maquette.

## Livraison
gate: none
files: atelier-livraison.md
prompt: Rassemble les pièces.
"""

/// La bibliothèque où « atelier » (le paquet complet) est installé, la skill `export` sans son code.
func richLibrary() throws -> (library: PlaybookLibrary, installed: URL) {
  let source = try makePackage([
    "PLAYBOOK.md": richPlaybook,
    "postes/directrice-artistique/AGENTS.md": packageRole.replacingOccurrences(
      of: "skills:", with: "reportsTo: cheffe-de-projet\nskills:"),
    "skills/revue-de-marque/SKILL.md": packageSkill,
    "skills/export/SKILL.md": "---\nname: export\ndescription: Exporte la maquette.\n---\nLance le script.\n",
    "skills/export/scripts/export.py": "print('pdf')\n",
    "LICENCE": "MIT License\n",
  ])
  let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
  let installed = try library.install(try PlaybookPackage.read(directory: source), from: source, approvedCodeSkills: [])
  return (library, installed)
}

/// Ce que `plugin.json` doit dire, décodé.
private struct Manifest: Decodable {
  struct Author: Decodable { var name: String }
  struct Verdict: Decodable {
    var label: String
    var advances: Bool
  }
  struct Stage: Decodable {
    var order: Int
    var title: String
    var files: [String]
    var exit: String?
    var gate: String
    var decider: String?
    var verdicts: [Verdict]?
    var lane: String?
    var tools: [String]?
    var role: String?
    var skill: String?
  }
  struct Ilot: Decodable {
    var format: String
    var connectors: [String]?
    var stages: [Stage]
  }
  struct Metadata: Decodable { var ilot: Ilot }

  var name: String
  var displayName: String
  var version: String
  var description: String
  var author: Author?
  var license: String?
  var keywords: [String]
  var metadata: Metadata
}

private func exportPlugin() throws -> URL {
  let (library, _) = try richLibrary()
  return try library.export("atelier", as: .claudePlugin, to: temporaryFolder("ilot-exports"))
}

private func read(_ plugin: URL, _ path: String) throws -> String {
  try String(contentsOf: plugin.appendingPathComponent(path), encoding: .utf8)
}

@Suite("Exporter en plugin Claude Code")
struct PluginExportTests {
  @Test func `le plugin a la forme qu’attend Claude Code`() throws {
    let plugin = try exportPlugin()
    #expect(plugin.lastPathComponent == "atelier")
    #expect(Set(regularFiles(in: plugin).keys) == [
      ".claude-plugin/plugin.json", "README.md", "agents/directrice-artistique.md",
      "skills/atelier/SKILL.md", "skills/atelier-cadrage/SKILL.md", "skills/atelier-maquette/SKILL.md",
      "skills/atelier-livraison/SKILL.md", "skills/revue-de-marque/SKILL.md", "skills/export/SKILL.md",
    ])
  }

  @Test func `plugin.json se décode et garde les portes dans metadata.ilot`() throws {
    let data = try Data(contentsOf: try exportPlugin().appendingPathComponent(".claude-plugin/plugin.json"))
    let manifest = try JSONDecoder().decode(Manifest.self, from: data)
    #expect(manifest.name == "atelier")
    #expect(manifest.displayName == "Atelier")
    #expect(manifest.version == "1.2.0")
    #expect(manifest.description == "Un atelier inventé : du cadrage à la maquette.")
    #expect(manifest.author?.name == "Atelier Démo")
    #expect(manifest.license == "MIT")
    #expect(manifest.keywords.contains("playbook"))
    let ilot = manifest.metadata.ilot
    #expect(ilot.format == "playbook/1")
    #expect(ilot.connectors == ["Figma MCP server (write)", "Régie (spends money, optional)"])
    #expect(ilot.stages.map(\.order) == [1, 2, 3])
    #expect(ilot.stages.map(\.title) == ["Cadrage", "Maquette", "Livraison"])
    let framing = ilot.stages[0]
    #expect(framing.files == ["atelier-cadrage.md", "atelier-perimetre.md"])
    #expect(framing.exit == "Le cadrage est signé.")
    #expect(framing.gate == "human")
    #expect(framing.decider == "La cheffe de projet")
    #expect(framing.verdicts?.map(\.label) == ["Signé", "Signé avec réserves", "À reprendre"])
    #expect(framing.verdicts?.map(\.advances) == [true, true, false])
    #expect(framing.lane == "short")
    #expect(framing.tools == ["context7 (read)"])
    #expect(framing.skill == "atelier-cadrage")
    #expect(ilot.stages[1].role == "directrice-artistique")
    #expect(ilot.stages[2].gate == "none")
    #expect(ilot.stages[2].exit == nil)
    // Du JSON propre : pas de « \/ ».
    #expect(!String(decoding: data, as: UTF8.self).contains("\\/"))
  }

  @Test func `chaque en-tête se relit, avec un nom et une description`() throws {
    let plugin = try exportPlugin()
    let headers = regularFiles(in: plugin).keys.filter { $0.hasSuffix("SKILL.md") || $0.hasPrefix("agents/") }
    #expect(headers.count == 7)
    for path in headers {
      let header = Frontmatter.parse(try read(plugin, path))
      #expect(header.hasHeader, "\(path) n’a pas d’en-tête")
      #expect(header.text("name")?.isEmpty == false, "\(path) n’a pas de nom")
      #expect(header.text("description")?.isEmpty == false, "\(path) n’a pas de description")
      if path.hasPrefix("agents/") { #expect(header.text("name")?.contains(":") == false) }
    }
  }

  @Test func `la skill de la méthode porte les étapes et la règle des portes`() throws {
    let text = try read(try exportPlugin(), "skills/atelier/SKILL.md")
    let header = Frontmatter.parse(text)
    #expect(header.text("name") == "atelier")
    #expect(header.text("description")?.hasPrefix("Suivre la méthode Atelier : ") == true)
    #expect(header.text("disable-model-invocation") == nil)
    for expected in ["Une personne décide, l’agent prépare.", "atelier-cadrage.md", "Le cadrage est signé.", "atelier-maquette.md", "La maquette est validée.",
                     "/atelier:atelier-cadrage", "n’avance jamais seul"] {
      #expect(header.body.contains(expected), "il manque « \(expected) »")
    }
  }

  @Test func `une skill par étape, à appeler à la main, qui s’arrête à la porte`() throws {
    let plugin = try exportPlugin()
    let framing = Frontmatter.parse(try read(plugin, "skills/atelier-cadrage/SKILL.md"))
    #expect(framing.text("name") == "atelier-cadrage")
    #expect(framing.text("disable-model-invocation") == "true")
    for expected in ["Cadre la demande.", "atelier-cadrage.md", "Le cadrage est signé.", "la cheffe de projet",
                     "Signé, Signé avec réserves, À reprendre", "arrête-toi", "context7 (lecture)"] {
      #expect(framing.body.contains(expected), "il manque « \(expected) »")
    }
    let mockup = Frontmatter.parse(try read(plugin, "skills/atelier-maquette/SKILL.md"))
    #expect(mockup.body.contains("directrice-artistique"))
    let delivery = Frontmatter.parse(try read(plugin, "skills/atelier-livraison/SKILL.md"))
    #expect(delivery.body.contains("Rassemble les pièces."))
    #expect(!delivery.body.contains("arrête-toi"))
  }

  @Test func `un poste devient un sous-agent`() throws {
    let text = try read(try exportPlugin(), "agents/directrice-artistique.md")
    let header = Frontmatter.parse(text)
    #expect(header.text("name") == "directrice-artistique")
    #expect(header.text("description") == "Tient la direction visuelle.")
    #expect(header.list("skills") == ["atelier:revue-de-marque"], "une skill du plugin porte son préfixe")
    #expect(header.fields["title"] == nil)
    #expect(header.fields["reportsTo"] == nil)
    #expect(header.body.contains("Lis la stratégie avant tout."))
    #expect(header.body.contains("<!--"))
    #expect(header.body.contains("cheffe-de-projet"))
  }

  @Test func `les skills du paquet partent telles quelles, sans le code laissé de côté`() throws {
    let (library, installed) = try richLibrary()
    let plugin = try library.export("atelier", as: .claudePlugin, to: temporaryFolder("ilot-exports"))
    #expect(try read(plugin, "skills/revue-de-marque/SKILL.md")
      == String(contentsOf: installed.appendingPathComponent("skills/revue-de-marque/SKILL.md"), encoding: .utf8))
    #expect(!FileManager.default.fileExists(atPath: plugin.appendingPathComponent("skills/export/scripts").path))
    #expect(!FileManager.default.fileExists(atPath: plugin.appendingPathComponent(".mcp.json").path))
  }

  @Test func `le README dit d’où il vient, quoi brancher, comment l’essayer`() throws {
    let plugin = try exportPlugin()
    let readme = try read(plugin, "README.md")
    for expected in ["Îlot", "« Atelier »", "Figma MCP server", "Régie", ".mcp.json", "claude --plugin-dir",
                     "claude plugin validate", "/atelier:atelier-cadrage"] {
      #expect(readme.contains(expected), "il manque « \(expected) »")
    }
    // Aucun chemin propre à la machine, dans aucun fichier.
    for (path, data) in regularFiles(in: plugin) {
      let text = String(decoding: data, as: UTF8.self)
      #expect(!text.contains("/Users/") && !text.contains(NSTemporaryDirectory()), "\(path) contient un chemin")
    }
  }

  @Test func `un playbook .md sans auteur ni version : nom sans accent, version 0.1.0`() throws {
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    try FileManager.default.createDirectory(at: library.directory, withIntermediateDirectories: true)
    try Data(letterMarkdown.utf8).write(to: library.directory.appendingPathComponent("Café Noir.md"))
    let plugin = try library.export("Café Noir", as: .claudePlugin, to: temporaryFolder("ilot-exports"))
    #expect(plugin.lastPathComponent == "cafe-noir")
    let data = try Data(contentsOf: plugin.appendingPathComponent(".claude-plugin/plugin.json"))
    let manifest = try JSONDecoder().decode(Manifest.self, from: data)
    #expect(manifest.name == "cafe-noir")
    #expect(manifest.version == "0.1.0")
    #expect(manifest.author == nil)
    #expect(manifest.license == nil)
    #expect(!String(decoding: data, as: UTF8.self).contains("\"author\""))
    #expect(regularFiles(in: plugin).keys.contains("skills/cafe-noir-sujet/SKILL.md"))
    let method = Frontmatter.parse(try read(plugin, "skills/cafe-noir/SKILL.md"))
    #expect(method.body.contains("la rédactrice en chef"))
  }
}
