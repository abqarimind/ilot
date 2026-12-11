import Foundation
import Testing
@testable import IlotCore

@Suite("Où s’écrit un export")
struct ExportPlacementTests {
  @Test func `un dossier exporté deux fois devient « atelier-2 », et son README le dit`() throws {
    let (library, _) = try richLibrary()
    let folder = temporaryFolder("ilot-exports")
    for format in [PlaybookExportFormat.claudePlugin, .agentCompanies] {
      let first = try library.export("atelier", as: format, to: folder)
      let second = try library.export("atelier", as: format, to: folder)
      #expect(first.lastPathComponent == "atelier")
      #expect(second.lastPathComponent == "atelier-2")
      try FileManager.default.removeItem(at: first)
      try FileManager.default.removeItem(at: second)
    }
    let plugin = try library.export("atelier", as: .claudePlugin, to: folder)
    try FileManager.default.createDirectory(at: folder.appendingPathComponent("rien"), withIntermediateDirectories: true)
    let again = try library.export("atelier", as: .claudePlugin, to: folder)
    let readme = try String(contentsOf: again.appendingPathComponent("README.md"), encoding: .utf8)
    #expect(readme.contains("claude --plugin-dir ./atelier-2"))
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
      == [plugin.lastPathComponent, again.lastPathComponent, "rien"].sorted())
  }

  @Test func `un export raté ne laisse rien, pas même son dossier caché`() throws {
    let folder = temporaryFolder("ilot-exports")
    #expect(throws: PlaybookExportError.failed) {
      try ExportPlacement.place(in: folder, name: "atelier") { hidden, _ in
        try FileManager.default.createDirectory(at: hidden, withIntermediateDirectories: true)
        try Data("moitié".utf8).write(to: hidden.appendingPathComponent("a.md"))
        throw CocoaError(.fileWriteUnknown)
      }
    }
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
  }

  @Test func `un chemin qui sort du dossier n’est jamais écrit`() throws {
    let folder = temporaryFolder("ilot-exports")
    #expect(throws: PlaybookExportError.failed) {
      try ExportPlacement.write(["../dehors.md": .text("non")], from: folder, into: folder.appendingPathComponent("x"))
    }
  }
}
