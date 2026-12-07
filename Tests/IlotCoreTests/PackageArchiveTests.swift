import Foundation
import Testing
@testable import IlotCore

/// Un dossier temporaire neuf, pour une archive ou pour l’ouvrir.
func temporaryFolder(_ name: String = "ilot-archive") -> URL {
  FileManager.default.temporaryDirectory.appendingPathComponent(name + "-" + UUID().uuidString, isDirectory: true)
}

/// Lance un outil de macOS (`zip`, `ditto`) depuis un dossier ; vrai s’il a réussi.
@discardableResult
func runTool(_ tool: String, _ arguments: [String], in folder: URL) -> Bool {
  let process = Process()
  process.executableURL = URL(fileURLWithPath: tool)
  process.arguments = arguments
  process.currentDirectoryURL = folder
  process.standardOutput = FileHandle.nullDevice
  process.standardError = FileHandle.nullDevice
  guard (try? process.run()) != nil else { return false }
  process.waitUntilExit()
  return process.terminationStatus == 0
}

private let files: [String: String] = [
  "PLAYBOOK.md": packagePlaybook,
  "postes/directrice-artistique/AGENTS.md": packageRole,
  "skills/revue-de-marque/SKILL.md": packageSkill,
  "modeles/atelier-cadrage.md": "# Cadrage\n",
  "LICENCE": "MIT License\n",
]

/// Ouvre l’archive et rend l’erreur, ou `nil` si elle s’est ouverte.
private func refusal(_ archive: URL, limits: PlaybookPackage.Limits = .standard) -> PackageArchiveError? {
  do {
    _ = try PackageArchive.open(archive, into: temporaryFolder(), limits: limits)
    return nil
  } catch {
    return error
  }
}

@Suite("L’archive d’un paquet")
struct PackageArchiveTests {
  private let zip = "/usr/bin/zip"

  @Test func `un paquet fait l’aller-retour par une archive`() throws {
    let source = try makePackage(files)
    try Data().write(to: source.appendingPathComponent(".DS_Store"))
    let archive = temporaryFolder().appendingPathExtension("plbk")
    try PackageArchive.create(from: source, at: archive)
    let root = try PackageArchive.open(archive, into: temporaryFolder())
    #expect(root.lastPathComponent == "atelier")
    #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent(".DS_Store").path))
    let opened = try PlaybookPackage.read(directory: root)
    let original = try PlaybookPackage.read(directory: source)
    #expect(opened == original)
    #expect(opened.rejected.isEmpty)
  }

  @Test func `fabriquer une archive n’écrase jamais un fichier`() throws {
    let source = try makePackage(files)
    let archive = temporaryFolder().appendingPathExtension("plbk")
    try FileManager.default.createDirectory(at: archive.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("à garder".utf8).write(to: archive)
    #expect(throws: PackageArchiveError.destinationExists) { try PackageArchive.create(from: source, at: archive) }
    #expect(try String(contentsOf: archive, encoding: .utf8) == "à garder")
  }

  @Test func `un lien symbolique du dossier n’entre pas dans l’archive`() throws {
    let source = try makePackage(files)
    try FileManager.default.createSymbolicLink(at: source.appendingPathComponent("skills/revue-de-marque/lien"),
                                               withDestinationURL: URL(fileURLWithPath: "/etc/hosts"))
    let archive = temporaryFolder().appendingPathExtension("plbk")
    try PackageArchive.create(from: source, at: archive)
    let root = try PackageArchive.open(archive, into: temporaryFolder())
    #expect(try PlaybookPackage.read(directory: root).skills[0].files.isEmpty)
  }

  @Test func `un PLAYBOOK.md à la racine de l’archive prend le nom de l’archive`() throws {
    let source = try makePackage(files)
    let folder = temporaryFolder()
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let archive = folder.appendingPathComponent("Mon Paquet.plbk")
    #expect(runTool(zip, ["-qr", archive.path, "."], in: source))
    let root = try PackageArchive.open(archive, into: temporaryFolder())
    #expect(try PlaybookPackage.read(directory: root).playbook.id == "mon-paquet")
  }

  @Test func `les ressources du Finder (__MACOSX) sont oubliées, pas signalées`() throws {
    let source = try makePackage(files)
    let archive = temporaryFolder().appendingPathExtension("plbk")
    try FileManager.default.createDirectory(at: archive.deletingLastPathComponent(), withIntermediateDirectories: true)
    #expect(runTool("/usr/bin/ditto", ["-c", "-k", "--sequesterRsrc", "--keepParent", source.path, archive.path],
                    in: source))
    let root = try PackageArchive.open(archive, into: temporaryFolder())
    #expect(try PlaybookPackage.read(directory: root).rejected.isEmpty)
  }

  @Test func `une archive qui remonte hors de son dossier est refusée`() throws {
    let base = temporaryFolder()
    let inner = base.appendingPathComponent("paquet", isDirectory: true)
    try FileManager.default.createDirectory(at: inner, withIntermediateDirectories: true)
    try Data(packagePlaybook.utf8).write(to: inner.appendingPathComponent("PLAYBOOK.md"))
    try Data("piège".utf8).write(to: base.appendingPathComponent("evil"))
    let archive = base.appendingPathComponent("piege.plbk")
    #expect(runTool(zip, ["-q", archive.path, "PLAYBOOK.md", "../evil"], in: inner))
    #expect(refusal(archive) == .unsafePath("../evil"))
  }

  @Test func `une archive avec un lien symbolique est refusée`() throws {
    let source = try makePackage(files)
    try FileManager.default.createSymbolicLink(atPath: source.appendingPathComponent("lien").path,
                                               withDestinationPath: "/etc/hosts")
    let archive = temporaryFolder().appendingPathExtension("plbk")
    #expect(runTool(zip, ["-qry", archive.path, "."], in: source))
    #expect(refusal(archive) == .symbolicLink("lien"))
  }

  @Test func `une archive de plus de 500 éléments est refusée`() throws {
    var many = files
    for index in 0..<500 { many["modeles/m\(index).md"] = "#\n" }
    let source = try makePackage(many)
    let archive = temporaryFolder().appendingPathExtension("plbk")
    try PackageArchive.create(from: source, at: archive)
    #expect(refusal(archive) == .tooManyEntries(limit: 500))
  }

  @Test func `une archive trop lourde une fois ouverte est refusée avant d’être ouverte`() throws {
    var heavy = files
    heavy["modeles/gros.md"] = String(repeating: "a", count: 4_000)
    let archive = temporaryFolder().appendingPathExtension("plbk")
    try PackageArchive.create(from: try makePackage(heavy), at: archive)
    #expect(refusal(archive, limits: .init(maxFiles: 500, maxBytes: 2_000)) == .tooLarge(limit: 2_000))
  }

  @Test func `un fichier qui n’est pas une archive est refusé clairement`() throws {
    let folder = temporaryFolder()
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let fake = folder.appendingPathComponent("faux.plbk")
    try Data("Ceci n’est pas un zip.".utf8).write(to: fake)
    #expect(refusal(fake) == .notAnArchive)
    #expect(refusal(folder.appendingPathComponent("absent.plbk")) == .notAnArchive)
  }

  @Test func `une archive sans PLAYBOOK.md ni dossier unique est refusée`() throws {
    let base = temporaryFolder()
    for name in ["un", "deux"] {
      let folder = base.appendingPathComponent(name, isDirectory: true)
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try Data("#\n".utf8).write(to: folder.appendingPathComponent("note.md"))
    }
    let archive = base.appendingPathComponent("vide.plbk")
    #expect(runTool(zip, ["-qr", archive.path, "un", "deux"], in: base))
    #expect(refusal(archive) == .noPackage)
  }

  @Test func `le paquet lu depuis l’archive garde ses contrôles`() throws {
    var odd = files
    odd[".mcp.json"] = "{}"
    let archive = temporaryFolder().appendingPathExtension("plbk")
    try PackageArchive.create(from: try makePackage(odd), at: archive)
    let opened = try PackageArchive.load(archive, into: temporaryFolder())
    #expect(opened.package.rejected == [".mcp.json"])
    #expect(opened.root.lastPathComponent == "atelier")
  }

  @Test func `les chemins dangereux sont reconnus`() {
    #expect(PackageArchive.isUnsafe("/etc/passwd"))
    #expect(PackageArchive.isUnsafe("a/../../b"))
    #expect(PackageArchive.isUnsafe("..\\evil"))
    #expect(PackageArchive.isUnsafe("C:/evil"))
    #expect(!PackageArchive.isUnsafe("paquet/PLAYBOOK.md"))
    #expect(!PackageArchive.isUnsafe("paquet/..notes.md"))
  }
}
