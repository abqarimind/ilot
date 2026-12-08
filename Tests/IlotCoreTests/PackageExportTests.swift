import Foundation
import Testing
@testable import IlotCore

/// Un playbook `.md` en français, comme ceux de la galerie.
let letterMarkdown = """
# Lettre du jeudi
source: La Ruche
rythme: chaque jeudi

Une lettre courte, une idée par semaine.

## Sujet
décideur: La rédactrice en chef
verdicts: Retenu, À creuser
fichiers: lettre-sujet.md
sortie: La rédactrice en chef a retenu le sujet.
prompt: Propose trois sujets.

## Envoi
porte: aucune
fichiers: lettre-envoi.md
prompt: Prépare l’envoi.
"""

/// Une bibliothèque neuve, avec la lettre en `.md`.
func letterLibrary() throws -> PlaybookLibrary {
  let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
  try FileManager.default.createDirectory(at: library.directory, withIntermediateDirectories: true)
  try Data(letterMarkdown.utf8).write(to: library.file("lettre"))
  return library
}

/// Une bibliothèque où le paquet « atelier » est installé : la skill `export` sans son code.
func atelierLibrary() throws -> (library: PlaybookLibrary, installed: URL) {
  let source = try makePackage([
    "PLAYBOOK.md": packagePlaybook,
    "postes/directrice-artistique/AGENTS.md": packageRole,
    "skills/revue-de-marque/SKILL.md": packageSkill,
    "skills/export/SKILL.md": "---\nname: export\ndescription: Exporte la maquette.\n---\nLance le script.\n",
    "skills/export/reference.md": "# Référence\n",
    "skills/export/scripts/export.py": "print('pdf')\n",
    "modeles/atelier-cadrage.md": "# Cadrage\n",
    "LICENCE": "MIT License\n",
  ])
  let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
  let installed = try library.install(try PlaybookPackage.read(directory: source), from: source, approvedCodeSkills: [])
  return (library, installed)
}

/// Les fichiers ordinaires d’un dossier, chemin relatif → contenu ; les dossiers `.ilot-*` sont laissés de côté.
func regularFiles(in folder: URL) -> [String: Data] {
  var result: [String: Data] = [:]
  let walker = FileManager.default.enumerator(atPath: folder.path)
  while let relative = walker?.nextObject() as? String {
    if relative.split(separator: "/").contains(where: { $0.hasPrefix(".ilot-") }) { continue }
    let url = folder.appendingPathComponent(relative)
    guard (try? FileManager.default.attributesOfItem(atPath: url.path))?[.type] as? FileAttributeType == .typeRegular,
          let data = try? Data(contentsOf: url) else { continue }
    result[relative] = data
  }
  return result
}

@Suite("Exporter en paquet .plbk")
struct PackageExportTests {
  @Test func `un playbook .md devient un paquet écrit en anglais`() throws {
    let library = try letterLibrary()
    let folder = temporaryFolder("ilot-exports")
    let archive = try library.export("lettre", as: .package, to: folder.appendingPathComponent("lettre.plbk"))
    #expect(archive.lastPathComponent == "lettre.plbk")
    let opened = try PackageArchive.load(archive, into: temporaryFolder())
    let text = try String(contentsOf: opened.root.appendingPathComponent("PLAYBOOK.md"), encoding: .utf8)
    #expect(text.contains("format: playbook/1"))
    #expect(text.contains("files: lettre-sujet.md"))
    #expect(text.contains("gate: none"))
    #expect(text.contains("rhythm: every thursday"))
    var expected = try #require(library.load().first { $0.id == "lettre" })
    expected.formatVersion = "playbook/1"
    #expect(opened.package.playbook == expected)
  }

  @Test func `un paquet installé fait l’aller-retour, avec tes modifications`() throws {
    let (library, installed) = try atelierLibrary()
    let edited = installed.appendingPathComponent("postes/directrice-artistique/AGENTS.md")
    try Data((packageRole + "\nRelis aussi la charte.\n").utf8).write(to: edited)
    let archive = try library.export("atelier", as: .package, to: temporaryFolder("ilot-exports")
      .appendingPathComponent("atelier.plbk"))

    let opened = try PackageArchive.load(archive, into: temporaryFolder())
    #expect(opened.package.rejected.isEmpty)
    let other = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    let reinstalled = try other.install(opened.package, from: opened.root, approvedCodeSkills: ["export"])
    #expect(regularFiles(in: reinstalled) == regularFiles(in: installed))
    #expect(other.load().first { $0.id == "atelier" } == library.load().first { $0.id == "atelier" })
  }

  @Test func `ni .ilot-*, ni lien, ni code laissé de côté ne partent`() throws {
    let (library, installed) = try atelierLibrary()
    let manager = FileManager.default
    try manager.createSymbolicLink(atPath: installed.appendingPathComponent("skills/revue-de-marque/lien.md").path,
                                   withDestinationPath: "/etc/hosts")
    try manager.createDirectory(at: installed.appendingPathComponent("skills/export/scripts"),
                                withIntermediateDirectories: true)
    try Data("print('ajout')\n".utf8).write(to: installed.appendingPathComponent("skills/export/scripts/ajout.py"))
    let archive = try library.export("atelier", as: .package, to: temporaryFolder("ilot-exports")
      .appendingPathComponent("atelier.plbk"))

    let names = PackageArchive.run("/usr/bin/zipinfo", ["-1", archive.path]).output
    #expect(!names.contains(".ilot-"))
    #expect(!names.contains("lien.md"))
    #expect(!names.contains("scripts"))
    #expect(names.contains("atelier/skills/export/SKILL.md"))
    #expect(names.contains("atelier/skills/export/reference.md"))
  }

  @Test func `la base intégrée s’exporte aussi, même absente du dossier`() throws {
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    let archive = try library.export("developpement", as: .package, to: temporaryFolder("ilot-exports")
      .appendingPathComponent("developpement.plbk"))
    let opened = try PackageArchive.load(archive, into: temporaryFolder())
    #expect(opened.package.playbook.title == Playbook.development.title)
    #expect(opened.package.playbook.stages == Playbook.development.stages)
  }

  @Test func `rien n’est écrasé : « lettre-2.plbk », puis « lettre-3.plbk »`() throws {
    let library = try letterLibrary()
    let folder = temporaryFolder("ilot-exports")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let target = folder.appendingPathComponent("lettre.plbk")
    try Data("à moi".utf8).write(to: target)
    let second = try library.export("lettre", as: .package, to: target)
    let third = try library.export("lettre", as: .package, to: target)
    #expect(second.lastPathComponent == "lettre-2.plbk")
    #expect(third.lastPathComponent == "lettre-3.plbk")
    #expect(try String(contentsOf: target, encoding: .utf8) == "à moi")
    // Aucun dossier de travail caché ne traîne à côté.
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    #expect(names == ["lettre-2.plbk", "lettre-3.plbk", "lettre.plbk"])
  }

  @Test func `un playbook inconnu ne s’exporte pas`() throws {
    let library = try letterLibrary()
    #expect(throws: PlaybookExportError.missing) {
      try library.export("inconnu", as: .package, to: temporaryFolder("ilot-exports").appendingPathComponent("x.plbk"))
    }
  }
}
