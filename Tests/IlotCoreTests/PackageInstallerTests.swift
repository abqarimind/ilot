import Foundation
import Testing
@testable import IlotCore

private let exportSkill = """
---
name: Export
description: Exporte la maquette en PDF.
---
Lance le script d’export.
"""

/// Un paquet avec une skill à code (`export`) : un dossier `scripts/`, un fichier exécutable et un texte.
private func codePackage() throws -> URL {
  let root = try makePackage([
    "PLAYBOOK.md": packagePlaybook,
    "postes/directrice-artistique/AGENTS.md": packageRole,
    "skills/revue-de-marque/SKILL.md": packageSkill,
    "skills/export/SKILL.md": exportSkill,
    "skills/export/reference.md": "# Référence\n",
    "skills/export/scripts/export.py": "print('pdf')\n",
    "skills/export/outil": "#!/bin/sh\n",
    "modeles/atelier-cadrage.md": "# Cadrage\n",
    "LICENCE": "MIT License\n",
    ".mcp.json": "{}",
  ])
  try FileManager.default.setAttributes([.posixPermissions: 0o755],
                                        ofItemAtPath: root.appendingPathComponent("skills/export/outil").path)
  return root
}

private func exists(_ url: URL, _ path: String) -> Bool {
  FileManager.default.fileExists(atPath: url.appendingPathComponent(path).path)
}

private let day = Date(timeIntervalSince1970: 1_796_601_600)

@Suite("Installer un paquet dans le dossier des playbooks")
struct PackageInstallerTests {
  @Test func `le paquet s’installe en dossier, et se relit identique`() throws {
    let source = try codePackage()
    let package = try PlaybookPackage.read(directory: source)
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    let installed = try library.install(package, from: source, approvedCodeSkills: ["export"], now: day)
    #expect(installed == library.directory.appendingPathComponent("atelier", isDirectory: true))
    for path in ["PLAYBOOK.md", "postes/directrice-artistique/AGENTS.md", "skills/revue-de-marque/SKILL.md",
                 "skills/export/SKILL.md", "skills/export/reference.md", "skills/export/scripts/export.py",
                 "skills/export/outil", "modeles/atelier-cadrage.md", "LICENCE", ".ilot-install.json"] {
      #expect(exists(installed, path), "\(path) manque")
    }
    // Ce que le paquet a écarté ne voyage pas.
    #expect(!exists(installed, ".mcp.json"))
    #expect(FileManager.default.isExecutableFile(atPath: installed.appendingPathComponent("skills/export/outil").path))
    #expect(library.load().first { $0.id == "atelier" } == package.playbook)
    // Aucun dossier de travail ne traîne à côté.
    let names = try FileManager.default.contentsOfDirectory(atPath: library.directory.path)
    #expect(names == ["atelier"])
    #expect(try PlaybookPackage.read(directory: installed).rejected.isEmpty)
  }

  @Test func `une skill à code non approuvée arrive sans son code, et c’est noté`() throws {
    let source = try codePackage()
    let package = try PlaybookPackage.read(directory: source)
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    let origin = PackageOrigin(agent: "Safari", host: "exemple.fr")
    let installed = try library.install(package, from: source, approvedCodeSkills: [], origin: origin, now: day)
    #expect(exists(installed, "skills/export/SKILL.md"))
    #expect(exists(installed, "skills/export/reference.md"))
    #expect(!exists(installed, "skills/export/scripts"))
    #expect(!exists(installed, "skills/export/outil"))
    let record = try #require(PackageInstallRecord.read(from: installed))
    #expect(record.version == "1.0.0")
    #expect(record.origin == origin)
    #expect(record.installedAt == day)
    #expect(record.codeLeftOut == ["export"])
    // Le code laissé de côté n’a pas d’empreinte : il n’a pas été copié.
    #expect(record.files?.keys.contains { $0.hasPrefix("skills/export/scripts") || $0 == "skills/export/outil" } == false)
  }

  @Test func `un playbook du même nom n’est jamais écrasé`() throws {
    let source = try codePackage()
    let package = try PlaybookPackage.read(directory: source)
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    try FileManager.default.createDirectory(at: library.directory, withIntermediateDirectories: true)
    try Data("# Atelier à moi\n\n## Étape\nfichiers: a.md\n".utf8).write(to: library.file("atelier"))
    #expect(throws: PackageInstallError.alreadyExists(title: "Atelier")) {
      try library.install(package, from: source, approvedCodeSkills: [])
    }
    #expect(try String(contentsOf: library.file("atelier"), encoding: .utf8).hasPrefix("# Atelier à moi"))
    #expect(library.isTaken("atelier"))

    let other = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    try other.install(package, from: source, approvedCodeSkills: [])
    #expect(throws: PackageInstallError.alreadyExists(title: "Atelier")) {
      try other.install(package, from: source, approvedCodeSkills: [])
    }
  }

  @Test func `la base intégrée garde son nom`() throws {
    let source = try makePackage(["PLAYBOOK.md": packagePlaybook], name: "developpement")
    let package = try PlaybookPackage.read(directory: source)
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    #expect(library.isTaken("developpement"))
    #expect(throws: PackageInstallError.alreadyExists(title: "Atelier")) {
      try library.install(package, from: source, approvedCodeSkills: [])
    }
  }

  @Test func `les dossiers avec un PLAYBOOK.md se chargent avec les fichiers, triés par titre`() throws {
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    library.installDefaults()
    let folder = library.directory
    try Data("# Zèbre\n\n## Étape\nfichiers: z.md\n".utf8).write(to: folder.appendingPathComponent("zebre.md"))
    let package = folder.appendingPathComponent("atelier", isDirectory: true)
    try FileManager.default.createDirectory(at: package, withIntermediateDirectories: true)
    try Data(packagePlaybook.utf8).write(to: package.appendingPathComponent("PLAYBOOK.md"))
    // Un dossier sans PLAYBOOK.md, un dossier caché, un dossier illisible et un lien : ignorés.
    try FileManager.default.createDirectory(at: folder.appendingPathComponent("notes"), withIntermediateDirectories: true)
    let hidden = folder.appendingPathComponent(".atelier.installation", isDirectory: true)
    try FileManager.default.createDirectory(at: hidden, withIntermediateDirectories: true)
    try Data("# Caché\n\n## Étape\nfichiers: c.md\n".utf8).write(to: hidden.appendingPathComponent("PLAYBOOK.md"))
    let broken = folder.appendingPathComponent("casse", isDirectory: true)
    try FileManager.default.createDirectory(at: broken, withIntermediateDirectories: true)
    try Data([0xFF, 0xFE, 0x00]).write(to: broken.appendingPathComponent("PLAYBOOK.md"))
    try FileManager.default.createSymbolicLink(at: folder.appendingPathComponent("lien"), withDestinationURL: package)

    let loaded = library.load()
    #expect(loaded.map(\.title) == ["Développement", "Atelier", "Zèbre"])
    #expect(library.location(of: "atelier") == package.appendingPathComponent("PLAYBOOK.md"))
    #expect(library.location(of: "zebre") == library.file("zebre"))
    #expect(library.location(of: "absent") == nil)
  }

  @Test func `un fichier .md l’emporte sur un dossier du même nom`() throws {
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    let folder = library.directory.appendingPathComponent("atelier", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data(packagePlaybook.utf8).write(to: folder.appendingPathComponent("PLAYBOOK.md"))
    try Data("# Mon atelier\n\n## Étape\nfichiers: a.md\n".utf8).write(to: library.file("atelier"))
    #expect(library.load().filter { $0.id == "atelier" }.map(\.title) == ["Mon atelier"])
  }

  @Test func `ce qui compte comme du code dans une skill`() {
    #expect(PackageSkill.isCode("skills/export/scripts/lire.md", executable: false))
    #expect(PackageSkill.isCode("skills/export/outil.sh", executable: false))
    #expect(PackageSkill.isCode("skills/export/outil", executable: true))
    #expect(!PackageSkill.isCode("skills/export/reference.md", executable: false))
    #expect(!PackageSkill.isCode("skills/scripts/reference.md", executable: false))
  }
}
