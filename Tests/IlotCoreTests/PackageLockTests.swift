import Foundation
import Testing
@testable import IlotCore

private let day = Date(timeIntervalSince1970: 1_796_601_600)

private func installedAtelier() throws -> (library: PlaybookLibrary, folder: URL, package: PlaybookPackage) {
  let source = try makePackage([
    "PLAYBOOK.md": packagePlaybook,
    "postes/directrice-artistique/AGENTS.md": packageRole,
    "skills/revue-de-marque/SKILL.md": packageSkill,
    "modeles/atelier-cadrage.md": "# Cadrage\n",
  ])
  let package = try PlaybookPackage.read(directory: source)
  let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
  let folder = try library.install(package, from: source, approvedCodeSkills: [], now: day)
  return (library, folder, package)
}

@Suite("Les empreintes et la copie d’origine d’un paquet installé")
struct PackageLockTests {
  @Test func `l’empreinte d’un fichier est son SHA-256 en hexadécimal`() throws {
    let file = temporaryFolder("ilot-empreinte").appendingPathExtension("txt")
    try Data("abc".utf8).write(to: file)
    #expect(PackageLock.digest(of: file) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    #expect(PackageLock.digest(of: file.appendingPathExtension("absent")) == nil)
  }

  @Test func `l’installation note l’empreinte de chaque fichier copié et les auteurs`() throws {
    let (_, folder, _) = try installedAtelier()
    let record = try #require(PackageInstallRecord.read(from: folder))
    let files = try #require(record.files)
    #expect(files.keys.sorted() == ["PLAYBOOK.md", "modeles/atelier-cadrage.md",
                                    "postes/directrice-artistique/AGENTS.md", "skills/revue-de-marque/SKILL.md"])
    #expect(files["modeles/atelier-cadrage.md"] == PackageLock.digest(of: folder.appendingPathComponent(
      "modeles/atelier-cadrage.md")))
    #expect(record.authors == ["Atelier Démo"])
  }

  @Test func `une copie intacte des fichiers installés attend dans .ilot-origine`() throws {
    let (_, folder, _) = try installedAtelier()
    let origin = folder.appendingPathComponent(PackageLock.originFolder)
    for path in ["PLAYBOOK.md", "modeles/atelier-cadrage.md", "skills/revue-de-marque/SKILL.md"] {
      #expect(try Data(contentsOf: origin.appendingPathComponent(path))
        == Data(contentsOf: folder.appendingPathComponent(path)))
    }
    #expect(!FileManager.default.fileExists(atPath: origin.appendingPathComponent(PackageInstallRecord.fileName).path))
  }

  @Test func `un .ilot-install.json écrit avant les empreintes se lit toujours`() throws {
    let folder = temporaryFolder("ilot-ancien")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let old = """
    {
      "codeLeftOut" : ["export"],
      "installedAt" : "2026-12-07T10:00:00Z",
      "origin" : { "agent" : "Safari", "host" : "exemple.fr" },
      "version" : "1.0.0"
    }
    """
    try Data(old.utf8).write(to: folder.appendingPathComponent(PackageInstallRecord.fileName))
    let record = try #require(PackageInstallRecord.read(from: folder))
    #expect(record.version == "1.0.0")
    #expect(record.codeLeftOut == ["export"])
    #expect(record.files == nil)
    #expect(record.authors == nil)
  }

  @Test func `les dossiers cachés d’Îlot ne comptent ni au chargement ni à la lecture du paquet installé`() throws {
    let (library, folder, package) = try installedAtelier()
    // Une proposition posée par une mise à jour, en plus de la copie d’origine.
    let proposed = folder.appendingPathComponent(PackageLock.proposedFolder + "/PLAYBOOK.md")
    try FileManager.default.createDirectory(at: proposed.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("# Proposé\n\n## Étape\nfiles: p.md\n".utf8).write(to: proposed)
    #expect(library.load().filter { $0.id == "atelier" } == [package.playbook])
    let reread = try PlaybookPackage.read(directory: folder)
    #expect(reread.rejected.isEmpty)
    #expect(reread.skills.map(\.slug) == ["revue-de-marque"])
    #expect(reread.documents.keys.allSatisfy { !$0.hasPrefix(".") })
  }
}
