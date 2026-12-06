import Foundation
import Testing
@testable import IlotCore

@Suite("Marques posées sur les fiches : déjà chez moi, pas pour moi")
struct CatalogMarksTests {
  private func tempURL() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-marks-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder.appendingPathComponent("catalogue-marks.json")
  }

  private let day = CatalogDay(iso: "2026-12-06")!

  @Test func `une marque se pose, se lit avec son jour et s’efface`() {
    var marks = CatalogMarks()
    #expect(marks.mark(for: "pinceau") == nil)
    marks.mark("pinceau", as: .have, on: day)
    marks.mark("ardoise", as: .notForMe, on: day)
    #expect(marks.mark(for: "pinceau") == .have)
    #expect(marks.day(for: "pinceau") == day)
    #expect(marks.mark(for: "ardoise") == .notForMe)
    marks.mark("pinceau", as: .notForMe, on: day)
    #expect(marks.mark(for: "pinceau") == .notForMe)
    marks.clear("pinceau")
    #expect(marks.mark(for: "pinceau") == nil)
    #expect(marks.records.keys.sorted() == ["ardoise"])
  }

  @Test func `les marques s’enregistrent et se relisent à l’identique`() throws {
    let url = try tempURL()
    var marks = CatalogMarks()
    marks.mark("pinceau", as: .have, on: day)
    marks.mark("ardoise", as: .notForMe, on: day)
    try marks.save(to: url)
    #expect(CatalogMarks.load(from: url) == marks)
    let text = try String(contentsOf: url, encoding: .utf8)
    #expect(text.contains("2026-12-06"))
  }

  @Test func `un fichier absent donne aucune marque`() throws {
    #expect(CatalogMarks.load(from: try tempURL()) == CatalogMarks())
  }

  @Test func `un fichier illisible est mis de côté, jamais écrasé`() throws {
    let url = try tempURL()
    try Data("pas du json".utf8).write(to: url)
    #expect(CatalogMarks.load(from: url) == CatalogMarks())
    #expect(!FileManager.default.fileExists(atPath: url.path))
    let names = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
    #expect(names.contains { $0.hasPrefix("catalogue-marks.json.illisible-") })
  }

  @Test func `une marque inconnue est ignorée sans perdre les autres, un jour manquant reste vide`() throws {
    let url = try tempURL()
    try Data("""
    {"marks": {
      "pinceau": {"mark": "have", "day": "2026-12-06"},
      "plume": {"mark": "adore", "day": "2026-12-06"},
      "ardoise": {"mark": "notForMe"},
      "tampon": {"mark": "have", "day": "hier"}
    }, "version": 2}
    """.utf8).write(to: url)
    let marks = CatalogMarks.load(from: url)
    #expect(marks.mark(for: "pinceau") == .have)
    #expect(marks.mark(for: "plume") == nil)
    #expect(marks.mark(for: "ardoise") == .notForMe)
    #expect(marks.day(for: "ardoise") == nil)
    #expect(marks.mark(for: "tampon") == .have)
    #expect(marks.day(for: "tampon") == nil)
    #expect(FileManager.default.fileExists(atPath: url.path))
  }

  @Test func `les marques vivent dans le dossier de support`() {
    let files = IlotFiles(support: URL(fileURLWithPath: "/tmp/ilot-essai", isDirectory: true))
    #expect(files.catalogueMarks.lastPathComponent == "catalogue-marks.json")
    #expect(files.catalogueMarks.deletingLastPathComponent().lastPathComponent == "ilot-essai")
  }
}
