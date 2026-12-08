import Foundation
import Testing
@testable import IlotCore

private let home = URL(fileURLWithPath: "/Users/delta", isDirectory: true)

@Suite("Les textes des exports")
struct ExportTextTests {
  @Test func `le menu propose les trois formats, avec des points de suspension`() {
    #expect(ExportText.menu == "Exporter")
    #expect(PlaybookExportFormat.allCases.map(ExportText.choice)
      == ["En paquet .plbk…", "En plugin Claude Code…", "En paquet Agent Companies…"])
    #expect(ExportText.suggestedName("Café Noir") == "cafe-noir.plbk")
  }

  @Test func `la ligne de retour dit où, en chemin court`() {
    let archive = home.appendingPathComponent("Downloads/marque.plbk")
    let outcome = ExportOutcome(playbook: "marque", format: .package, result: .success(archive), home: home)
    #expect(outcome.line == "Exporté : ~/Downloads/marque.plbk")
    #expect(outcome.written == archive)
    #expect(outcome.command == nil)
    #expect(!outcome.failed)
    #expect(ExportText.reveal == "Montrer dans le Finder")
  }

  @Test func `le plugin rappelle comment l’essayer`() {
    let plugin = home.appendingPathComponent("Downloads/marque")
    let outcome = ExportOutcome(playbook: "marque", format: .claudePlugin, result: .success(plugin), home: home)
    #expect(outcome.line == "Exporté : ~/Downloads/marque")
    #expect(ExportText.tryIt == "Pour l’essayer :")
    #expect(outcome.command == "claude --plugin-dir ~/Downloads/marque")
    let spaced = URL(fileURLWithPath: "/Volumes/Mon disque/marque")
    #expect(ExportOutcome(playbook: "marque", format: .claudePlugin, result: .success(spaced), home: home).command
      == "claude --plugin-dir '/Volumes/Mon disque/marque'")
  }

  @Test func `une erreur se dit en clair`() {
    let outcome = ExportOutcome(playbook: "marque", format: .agentCompanies, result: .failure(.failed), home: home)
    #expect(outcome.failed)
    #expect(outcome.written == nil)
    #expect(outcome.line == "L’export n’a pas pu s’écrire : rien n’a été laissé à moitié. Vérifie que tu peux écrire dans ce dossier.")
    #expect(ExportText.error(.missing) == "L’export n’a pas pu se faire : ce playbook n’est plus dans le dossier.")
    #expect(ExportText.error(.unreadable) == "L’export n’a pas pu se faire : ce playbook ne se lit plus. Ouvre-le pour le corriger.")
  }
}
