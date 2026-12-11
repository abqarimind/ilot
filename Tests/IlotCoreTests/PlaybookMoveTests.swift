import Foundation
import Testing
@testable import IlotCore

private let marque = """
  # Marque
  description: Une identité de marque, du cadrage aux maquettes.

  ## Plateforme
  fichiers: plateforme.md
  sortie: Le territoire tient sur trois écrans.
  prompt: Écris plateforme.md.
  """

private let marqueBase = marque.replacingOccurrences(of: "trois écrans", with: "cinq écrans")

/// L’ancien dossier d’Îlot (un playbook, un paquet installé, un fichier caché) et une base neuve.
private struct MoveSandbox {
  let support: URL
  let old: URL
  let base: CompanyBase

  init() throws {
    support = try scratchFolder("support")
    old = support.appendingPathComponent("playbooks", isDirectory: true)
    base = CompanyBase(root: try scratchFolder("base").appendingPathComponent("La Ruche", isDirectory: true))
    try base.prepare()
    try write(old, "marque.md", marque)
    try write(old, "atelier-fanal/PLAYBOOK.md", marque.replacingOccurrences(of: "# Marque", with: "# Atelier Fanal"))
    try write(old, "atelier-fanal/.ilot-install.json", "{}")
    try write(old, ".DS_Store", "")
  }

  func write(_ folder: URL, _ path: String, _ text: String) throws {
    let url = folder.appendingPathComponent(path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
  }

  func read(_ folder: URL, _ path: String) throws -> String {
    try String(contentsOf: folder.appendingPathComponent(path), encoding: .utf8)
  }

  var aside: URL { support.appendingPathComponent(PlaybookMove.asideName, isDirectory: true) }
}

@Suite("Le déménagement des playbooks dans la base : copié, vérifié, rien de supprimé")
struct PlaybookMoveTests {
  @Test func `les playbooks sont copiés, se relisent à l’identique, puis l’ancien dossier est renommé`() throws {
    let sandbox = try MoveSandbox()
    let before = PlaybookLibrary(directory: sandbox.old).load()
    let report = try PlaybookMove.move(from: sandbox.old, to: sandbox.base)
    #expect(report.moved == ["atelier-fanal", "marque.md"])
    #expect(report.kept.isEmpty)
    #expect(report.aside.lastPathComponent == PlaybookMove.asideName)
    #expect(PlaybookLibrary(directory: sandbox.base.playbooks).load() == before)
    #expect(try sandbox.read(sandbox.base.playbooks, "atelier-fanal/.ilot-install.json") == "{}")
    // Rien n’est supprimé : l’ancien dossier est là, sous son nouveau nom, en entier.
    #expect(!FileManager.default.fileExists(atPath: sandbox.old.path))
    #expect(try sandbox.read(sandbox.aside, "marque.md") == marque)
    #expect(FileManager.default.fileExists(atPath: sandbox.aside.appendingPathComponent(".DS_Store").path))
    #expect(!FileManager.default.fileExists(atPath: sandbox.base.playbooks.appendingPathComponent(".DS_Store").path))
  }

  @Test func `en cas de conflit de nom, le fichier de la base gagne et c’est signalé`() throws {
    let sandbox = try MoveSandbox()
    try sandbox.write(sandbox.base.playbooks, "marque.md", marqueBase)
    let report = try PlaybookMove.move(from: sandbox.old, to: sandbox.base)
    #expect(report.moved == ["atelier-fanal"])
    #expect(report.kept == ["marque.md"])
    #expect(try sandbox.read(sandbox.base.playbooks, "marque.md") == marqueBase)
    #expect(try sandbox.read(sandbox.aside, "marque.md") == marque)
  }

  @Test func `un fichier déjà identique dans la base n’est ni copié ni signalé`() throws {
    let sandbox = try MoveSandbox()
    try sandbox.write(sandbox.base.playbooks, "marque.md", marque)
    #expect(PlaybookMove.pending(from: sandbox.old, to: sandbox.base) == ["atelier-fanal"])
    let report = try PlaybookMove.move(from: sandbox.old, to: sandbox.base)
    #expect(report.moved == ["atelier-fanal", "marque.md"])
    #expect(report.kept.isEmpty)
  }

  @Test func `ce qui attend le déménagement : les fichiers visibles, rien sans ancien dossier`() throws {
    let sandbox = try MoveSandbox()
    // Le playbook de départ jamais modifié n’a rien à déménager : la base l’a déjà, intégré.
    try sandbox.write(sandbox.old, "developpement.md", Playbook.development.markdown)
    #expect(PlaybookMove.pending(from: sandbox.old, to: sandbox.base) == ["atelier-fanal", "marque.md"])
    try sandbox.write(sandbox.old, "developpement.md", Playbook.development.markdown + "\n## Recette\n")
    #expect(PlaybookMove.pending(from: sandbox.old, to: sandbox.base) == ["atelier-fanal", "developpement.md", "marque.md"])
    try FileManager.default.removeItem(at: sandbox.old.appendingPathComponent("developpement.md"))
    let empty = try scratchFolder("vide")
    try sandbox.write(empty, ".DS_Store", "")
    #expect(PlaybookMove.pending(from: empty, to: sandbox.base).isEmpty)
    #expect(PlaybookMove.pending(from: empty.appendingPathComponent("absent"), to: sandbox.base).isEmpty)
    #expect(throws: PlaybookMoveError.nothingToMove) {
      try PlaybookMove.move(from: empty.appendingPathComponent("absent"), to: sandbox.base)
    }
  }

  @Test func `un ancien déménagement n’est jamais écrasé : le nouveau prend un autre nom`() throws {
    let sandbox = try MoveSandbox()
    try sandbox.write(sandbox.aside, "vieux.md", "vieux\n")
    let report = try PlaybookMove.move(from: sandbox.old, to: sandbox.base)
    #expect(report.aside.lastPathComponent == PlaybookMove.asideName + " 2")
    #expect(try sandbox.read(sandbox.aside, "vieux.md") == "vieux\n")
  }

  @Test func `un playbook qui ne se relit pas pareil dans la base arrête tout, l’ancien dossier reste en place`() throws {
    let sandbox = try MoveSandbox()
    let copy = try scratchFolder("copie")
    try sandbox.write(copy, "marque.md", marqueBase)
    #expect(PlaybookMove.mismatches(["marque.md", "atelier-fanal"], old: sandbox.old, new: copy) == ["marque.md", "atelier-fanal"])
    #expect(PlaybookMove.mismatches(["marque.md"], old: sandbox.old, new: sandbox.old).isEmpty)
  }

  @Test func `le déménagement est commité dans la base`() throws {
    let sandbox = try GitSandbox(repository: false)
    let base = CompanyBase(root: sandbox.root)
    try base.setUp(git: sandbox.base)
    let old = try scratchFolder("support").appendingPathComponent("playbooks", isDirectory: true)
    try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
    try Data(marque.utf8).write(to: old.appendingPathComponent("marque.md"))
    let (report, outcome) = try PlaybookMove.run(from: old, to: base, git: sandbox.base)
    #expect(report.moved == ["marque.md"])
    #expect(outcome == .committed)
    #expect(try sandbox.git("log", "-1", "--format=%s") == "Playbooks déménagés dans la base")
    #expect(try sandbox.git("show", "--name-only", "--format=", "HEAD") == "playbooks/marque.md")
  }
}
