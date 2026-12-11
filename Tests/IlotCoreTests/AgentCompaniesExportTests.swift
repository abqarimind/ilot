import Foundation
import Testing
@testable import IlotCore

private func exportCompany() throws -> (company: URL, installed: URL) {
  let (library, installed) = try richLibrary()
  return (try library.export("atelier", as: .agentCompanies, to: temporaryFolder("ilot-exports")), installed)
}

private func header(_ folder: URL, _ path: String) throws -> Frontmatter {
  Frontmatter.parse(try String(contentsOf: folder.appendingPathComponent(path), encoding: .utf8))
}

@Suite("Exporter en paquet Agent Companies")
struct AgentCompaniesExportTests {
  @Test func `le paquet a la forme Agent Companies`() throws {
    let (company, _) = try exportCompany()
    #expect(company.lastPathComponent == "atelier")
    #expect(Set(regularFiles(in: company).keys) == [
      "COMPANY.md", "LICENCE", "agents/directrice-artistique/AGENTS.md", "skills/revue-de-marque/SKILL.md",
      "skills/export/SKILL.md", "projects/atelier/PROJECT.md", "tasks/01-cadrage/TASK.md",
      "tasks/02-maquette/TASK.md", "tasks/03-livraison/TASK.md",
    ])
  }

  @Test func `COMPANY.md dit qui, quoi, et garde les portes dans metadata`() throws {
    let (company, _) = try exportCompany()
    let root = try header(company, "COMPANY.md")
    #expect(root.text("schema") == "agentcompanies/v1")
    #expect(root.text("kind") == "company")
    #expect(root.text("slug") == "atelier")
    #expect(root.text("name") == "Atelier")
    #expect(root.text("description") == "Un atelier inventé : du cadrage à la maquette.")
    #expect(root.text("version") == "1.2.0")
    #expect(root.text("license") == "MIT")
    #expect(root.list("authors") == ["Atelier Démo", "La Ruche"])
    let metadata = try #require(root.text("metadata"))
    for expected in ["ilot:", "decider: \"La cheffe de projet\"", "gate: \"none\"", "order: 3",
                     "\"Figma MCP server (write)\""] {
      #expect(metadata.contains(expected), "metadata sans « \(expected) »")
    }
    #expect(root.body.contains("Une personne décide, l’agent prépare."))
  }

  @Test func `postes et skills partent tels quels, sans le code laissé de côté`() throws {
    let (company, installed) = try exportCompany()
    let files = regularFiles(in: company)
    let source = regularFiles(in: installed)
    #expect(files["agents/directrice-artistique/AGENTS.md"] == source["postes/directrice-artistique/AGENTS.md"])
    #expect(files["skills/revue-de-marque/SKILL.md"] == source["skills/revue-de-marque/SKILL.md"])
    #expect(!files.keys.contains { $0.contains("scripts") })
  }

  @Test func `une tâche par étape, assignée au poste, avec sa porte`() throws {
    let (company, _) = try exportCompany()
    let framing = try header(company, "tasks/01-cadrage/TASK.md")
    #expect(framing.text("kind") == "task")
    #expect(framing.text("name") == "Cadrage")
    #expect(framing.text("description")?.isEmpty == false)
    #expect(framing.text("project") == "atelier")
    #expect(framing.text("assignee") == nil)
    #expect(framing.body.contains("Cadre la demande."))
    #expect(framing.body.contains("la cheffe de projet"))
    let metadata = try #require(framing.text("metadata"))
    for expected in ["order: 1", "\"atelier-perimetre.md\"", "exit: \"Le cadrage est signé.\"", "gate: \"human\"",
                     "label: \"Signé avec réserves\""] {
      #expect(metadata.contains(expected), "metadata sans « \(expected) »")
    }
    let mockup = try header(company, "tasks/02-maquette/TASK.md")
    #expect(mockup.text("assignee") == "directrice-artistique")
    let project = try header(company, "projects/atelier/PROJECT.md")
    #expect(project.text("kind") == "project")
    #expect(project.text("name") == "Atelier")
    #expect(project.body.contains("n’avance jamais seul"))
  }

  @Test func `aucun chemin de la machine`() throws {
    let (company, _) = try exportCompany()
    for (path, data) in regularFiles(in: company) {
      let text = String(decoding: data, as: UTF8.self)
      #expect(!text.contains("/Users/") && !text.contains(NSTemporaryDirectory()), "\(path) contient un chemin")
    }
  }
}
