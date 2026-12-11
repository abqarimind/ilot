import Foundation
import Testing
@testable import IlotCore

/// Un dossier temporaire neuf, jamais le dossier de l’utilisateur.
func scratchFolder(_ name: String) throws -> URL {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-\(name)-\(UUID().uuidString)",
                                                                                isDirectory: true)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  return folder
}

@Suite("La base de l’entreprise : son dossier, créé sans rien écraser")
struct CompanyBaseTests {
  @Test func `une base neuve reçoit ses dossiers, son LISEZ-MOI et son .gitignore`() throws {
    let root = try scratchFolder("base").appendingPathComponent("La Ruche", isDirectory: true)
    let base = CompanyBase(root: root)
    let written = try base.prepare()
    for folder in ["playbooks", "skills", "postes", "decisions", "lecons", "rapports"] {
      var isFolder: ObjCBool = false
      #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent(folder).path, isDirectory: &isFolder))
      #expect(isFolder.boolValue, "\(folder) manque")
    }
    #expect(written == ["LISEZ-MOI.md", ".gitignore"])
    let readme = try String(contentsOf: base.readme, encoding: .utf8)
    #expect(readme == CompanyBase.readmeText)
    #expect(try String(contentsOf: base.gitignore, encoding: .utf8) == ".DS_Store\n")
    #expect(base.playbooks == root.appendingPathComponent("playbooks", isDirectory: true))
    #expect(base.decisions == root.appendingPathComponent("decisions", isDirectory: true))
  }

  @Test func `un dossier déjà rempli garde tout, Îlot n’ajoute que ce qui manque`() throws {
    let root = try scratchFolder("base")
    let manager = FileManager.default
    try manager.createDirectory(at: root.appendingPathComponent("decisions"), withIntermediateDirectories: true)
    try Data("# Mes décisions\n".utf8).write(to: root.appendingPathComponent("decisions/2026-11.md"))
    try Data("Mon texte à moi\n".utf8).write(to: root.appendingPathComponent("LISEZ-MOI.md"))
    try Data("*.tmp\n".utf8).write(to: root.appendingPathComponent(".gitignore"))
    try Data("notes\n".utf8).write(to: root.appendingPathComponent("notes.txt"))
    let written = try CompanyBase(root: root).prepare()
    #expect(written.isEmpty)
    #expect(try String(contentsOf: root.appendingPathComponent("LISEZ-MOI.md"), encoding: .utf8) == "Mon texte à moi\n")
    #expect(try String(contentsOf: root.appendingPathComponent(".gitignore"), encoding: .utf8) == "*.tmp\n")
    #expect(try String(contentsOf: root.appendingPathComponent("decisions/2026-11.md"), encoding: .utf8) == "# Mes décisions\n")
    #expect(manager.fileExists(atPath: root.appendingPathComponent("notes.txt").path))
    #expect(manager.fileExists(atPath: root.appendingPathComponent("rapports").path))
  }

  @Test func `un fichier à la place d’un dossier attendu n’est pas touché, et c’est une erreur`() throws {
    let root = try scratchFolder("base")
    try Data("pas un dossier\n".utf8).write(to: root.appendingPathComponent("playbooks"))
    #expect(throws: CompanyBase.PrepareError.self) { try CompanyBase(root: root).prepare() }
    #expect(try String(contentsOf: root.appendingPathComponent("playbooks"), encoding: .utf8) == "pas un dossier\n")
  }

  @Test func `le LISEZ-MOI dit ce qu’est le dossier, ce qu’Îlot y écrit, et qu’il ne pousse jamais`() {
    let text = CompanyBase.readmeText
    #expect(text.hasPrefix("# "))
    for word in ["playbooks/", "postes/", "decisions/", "lecons/", "rapports/", "commit", "pousse"] {
      #expect(text.contains(word), "le LISEZ-MOI ne parle pas de \(word)")
    }
    #expect(!text.contains("'"))
  }

  @Test func `une base se retrouve d’après son chemin, si le dossier existe encore`() throws {
    let root = try scratchFolder("base")
    #expect(CompanyBase.existing(path: root.path)?.root.standardizedFileURL == root.standardizedFileURL)
    #expect(CompanyBase.existing(path: root.appendingPathComponent("disparu").path) == nil)
    #expect(CompanyBase.existing(path: nil) == nil)
    #expect(CompanyBase.existing(path: "") == nil)
    let file = root.appendingPathComponent("fichier.txt")
    try Data().write(to: file)
    #expect(CompanyBase.existing(path: file.path) == nil)
  }

  @Test func `la base proposée s’appelle Mon entreprise, dans Documents`() {
    let documents = URL(fileURLWithPath: "/Users/exemple/Documents", isDirectory: true)
    #expect(CompanyBase.proposed(in: documents).root.path == "/Users/exemple/Documents/Mon entreprise")
  }

  @Test func `les playbooks se lisent dans la base quand elle existe, sinon dans le dossier d’Îlot`() throws {
    let files = IlotFiles(support: try scratchFolder("support"))
    let root = try scratchFolder("base")
    #expect(files.playbookFolder(base: nil) == files.playbooks)
    #expect(files.playbookFolder(base: CompanyBase(root: root)) == CompanyBase(root: root).playbooks)
  }

  @Test func `la mise en place crée le dépôt et commite seulement ce qu’Îlot a écrit`() throws {
    let sandbox = try GitSandbox(repository: false)
    try sandbox.write("notes.md", "à moi\n")
    let base = CompanyBase(root: sandbox.root)
    #expect(try base.setUp(git: sandbox.base) == .committed)
    #expect(try sandbox.git("log", "--format=%s") == CompanyBase.creationMessage)
    #expect(try sandbox.git("ls-files") == ".gitignore\nLISEZ-MOI.md")
    #expect(try base.setUp(git: sandbox.base) == .unchanged)
    #expect(try sandbox.git("rev-list", "--count", "HEAD") == "1")
  }

  @Test func `sans git, la base se met en place sans historique`() throws {
    let root = try scratchFolder("base")
    let git = BaseGit(root: root, executable: URL(fileURLWithPath: "/chemin/introuvable/git"))
    #expect(try CompanyBase(root: root).setUp(git: git) == .writtenWithoutHistory(.unavailable))
    #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("LISEZ-MOI.md").path))
  }
}
