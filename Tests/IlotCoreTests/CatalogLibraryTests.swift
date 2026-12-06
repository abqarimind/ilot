import Foundation
import Testing
@testable import IlotCore

/// Un dossier temporaire, supprimé à la fin du test.
private func temporaryFolder() throws -> URL {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-catalogue-" + UUID().uuidString)
  try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  return url
}

private func write(_ text: String, _ path: String, in root: URL) throws {
  let url = root.appendingPathComponent(path)
  try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  try Data(text.utf8).write(to: url)
}

/// Tous les fichiers d’un dossier, sous-dossiers compris, avec leur date de modification.
private func snapshot(_ root: URL) -> [String: Date] {
  var files: [String: Date] = [:]
  let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.contentModificationDateKey])
  while let url = enumerator?.nextObject() as? URL {
    files[url.path] = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
  }
  return files
}

@Test func `the library reads bundled entries and models, and a personal entry wins`() throws {
  let root = try temporaryFolder()
  defer { try? FileManager.default.removeItem(at: root) }
  let bundled = root.appendingPathComponent("Catalogue")
  let personal = root.appendingPathComponent("perso")
  try write(ardoiseMarkdown, "ardoise-mcp.md", in: bundled)
  try write("# Pinceau\ntype: skill\nrésumé: Version fournie.", "pinceau.md", in: bundled)
  try write("# Catalogue\nCe fichier explique le format.", "README.md", in: bundled)
  try write(modelMarkdown, "modeles/modele-texte-x.md", in: bundled)
  try write("# Pinceau\ntype: skill\nrésumé: Ma version.", "pinceau.md", in: personal)
  try write("# Plume\ntype: plugin", "plume.md", in: personal)
  try write("# Modèle Perso\ngenre: image\narrivée: 2026-12-01", "modeles/modele-perso.md", in: personal)
  try write("# Pas une fiche\ntype: skill", "notes.txt", in: personal)
  try write("# Cachée\ntype: skill", "sous-dossier/cachee.md", in: personal)

  let before = snapshot(root)
  let load = CatalogLibrary(bundled: bundled, personal: personal).load()
  #expect(snapshot(root) == before, "la lecture ne doit rien écrire")

  #expect(load.rejected.isEmpty)
  #expect(load.catalog.entries.map(\.id) == ["ardoise-mcp", "pinceau", "plume"])
  #expect(load.catalog.entry("pinceau")?.summary == "Ma version.")
  #expect(load.catalog.entry("pinceau")?.origin == .personal)
  #expect(load.catalog.entry("ardoise-mcp")?.origin == .bundled)
  #expect(load.catalog.models.map(\.id) == ["modele-texte-x"])
}

@Test func `a missing folder gives an empty catalogue, without error`() throws {
  let root = try temporaryFolder()
  defer { try? FileManager.default.removeItem(at: root) }
  let load = CatalogLibrary(bundled: root.appendingPathComponent("absent"), personal: nil).load()
  #expect(load.catalog.entries.isEmpty)
  #expect(load.catalog.models.isEmpty)
  #expect(load.rejected.isEmpty)
  #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("absent").path))
  #expect(CatalogLibrary(bundled: nil, personal: nil).load().catalog.entries.isEmpty)
}

@Test func `a rejected or unreadable file is reported by name`() throws {
  let root = try temporaryFolder()
  defer { try? FileManager.default.removeItem(at: root) }
  try write("# Sans type\nrésumé: rien", "sans-type.md", in: root)
  try Data([0xFF, 0xFE, 0x00, 0xC3]).write(to: root.appendingPathComponent("binaire.md"))
  try write("# Modèle Flou\ngenre: inconnu\narrivée: 2026-12-01", "modeles/modele-flou.md", in: root)
  try write("# Pinceau\ntype: skill", "pinceau.md", in: root)
  let load = CatalogLibrary(bundled: root, personal: nil).load()
  #expect(load.catalog.entries.map(\.id) == ["pinceau"])
  #expect(load.rejected == ["binaire.md", "modeles/modele-flou.md", "sans-type.md"])
  #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("sans-type.md").path))
}

@Test func `the personal catalogue folder lives beside Îlot’s other files`() {
  let files = IlotFiles(support: URL(fileURLWithPath: "/tmp/ilot-test"))
  #expect(files.catalogue.path == "/tmp/ilot-test/catalogue")
}
