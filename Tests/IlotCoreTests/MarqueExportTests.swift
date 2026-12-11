import Foundation
import Testing
@testable import IlotCore

/// Le paquet d’exemple de la galerie : `Playbooks/paquets/marque/`.
private let marque = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .appendingPathComponent("Playbooks/paquets/marque", isDirectory: true)

/// Le paquet « Marque », installé dans une bibliothèque neuve, comme après un double-clic.
private func installedMarque() throws -> PlaybookLibrary {
  let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
  try library.install(try PlaybookPackage.read(directory: marque), from: marque, approvedCodeSkills: [])
  return library
}

/// `ILOT_WRITE_EXPORTS=<dossier>` : écrit aussi les trois exports de « Marque » dans ce dossier (`marque.plbk`,
/// `plugin-claude-code/marque/`, `agent-companies/marque/`), pour les essayer à la main (`claude --plugin-dir`). Sans
/// la variable, ils ne s’écrivent que dans un dossier temporaire.
@Test func `le paquet « Marque » s’exporte dans les trois formats`() throws {
  let library = try installedMarque()
  let folder = ProcessInfo.processInfo.environment["ILOT_WRITE_EXPORTS"]
    .map { URL(fileURLWithPath: $0, isDirectory: true) } ?? temporaryFolder("ilot-exports")
  let archive = try library.export("marque", as: .package, to: folder.appendingPathComponent("marque.plbk"))
  let plugin = try library.export("marque", as: .claudePlugin, to: folder.appendingPathComponent("plugin-claude-code"))
  let company = try library.export("marque", as: .agentCompanies, to: folder.appendingPathComponent("agent-companies"))

  let opened = try PackageArchive.load(archive, into: temporaryFolder())
  #expect(opened.package.playbook == library.load().first { $0.id == "marque" })
  #expect(Set(regularFiles(in: plugin).keys) == [
    ".claude-plugin/plugin.json", "README.md", "agents/directrice-artistique.md", "skills/marque/SKILL.md",
    "skills/marque-diagnostic/SKILL.md", "skills/marque-plateforme/SKILL.md",
    "skills/marque-direction-artistique/SKILL.md", "skills/marque-identite-verbale/SKILL.md",
    "skills/marque-crash-test/SKILL.md", "skills/marque-livraison/SKILL.md", "skills/revue-de-marque/SKILL.md",
  ])
  #expect(regularFiles(in: company).keys.contains("tasks/03-direction-artistique/TASK.md"))
}
