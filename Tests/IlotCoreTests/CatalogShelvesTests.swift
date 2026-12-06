import Foundation
import Testing
@testable import IlotCore

@Suite("Étagères du catalogue")
struct CatalogShelvesTests {
  /// Dix outils pour l’étape Design, nommés « Outil 0 » à « Outil 9 ».
  private let tenForDesign = (0..<10).map { fiche("outil-\($0)", "Outil \($0)", stages: "developpement/design") }

  private func shelves(_ entries: [CatalogEntry], context: CatalogContext, cap: Int = 7) -> [CatalogShelf] {
    CatalogShelves.shelves(Catalog(entries: entries, models: [texte5, texte55, imageY]), playbooks: fixturePlaybooks,
                           context: context, cap: cap)
  }

  private func shelf(_ kind: CatalogShelf.Kind, in shelves: [CatalogShelf]) -> CatalogShelf? {
    shelves.first { $0.kind == kind }
  }

  @Test func `sept outils au plus, et ce que tu as déjà ne compte pas dans le quota`() throws {
    let context = designContext(installed: ["outil-1": "skill", "outil-0": "plugin"])
    let project = try #require(shelf(.forProject, in: shelves(tenForDesign, context: context)))
    #expect(project.alreadyHave.map(\.id) == ["outil-0", "outil-1"])
    #expect(project.shown.count == 7)
    #expect(project.shown.map(\.id) == (2...8).map { "outil-\($0)" })
    #expect(project.hidden.map(\.id) == ["outil-9"])
    let three = try #require(shelf(.forProject, in: shelves(tenForDesign, context: context, cap: 3)))
    #expect(three.shown.count == 3)
    #expect(three.hidden.count == 5)
    #expect(three.alreadyHave.count == 2)
  }

  @Test func `pour ce projet : ni « partout » seul, ni pas pour moi ; doublons et plus besoin cachés`() throws {
    var marks = CatalogMarks()
    marks.mark("refus", as: .notForMe, on: CatalogDay(iso: "2026-12-06")!)
    let entries = [
      fiche("figma-mcp", "Figma MCP", extra: "rôle: maquette"),
      fiche("pinceau", "Pinceau", stages: "developpement/design", extra: "rôle: maquette"),
      fiche("plume", "Plume", stages: "developpement/design",
            relevance: judgedWith("modele-texte-5-5", "remplacé", date: "2026-12-03")),
      fiche("refus", "Refus", stages: "developpement/design"),
      fiche("boussole", "Boussole", stages: "*"),
      fiche("ardoise", "Ardoise"),
      fiche("malle", "Malle", stages: "developpement"),
    ]
    let all = shelves(entries, context: designContext(marks: marks, installed: ["figma-mcp": "serveur MCP"]))
    let project = try #require(shelf(.forProject, in: all))
    #expect(project.shown.map(\.id) == ["ardoise", "malle"])
    #expect(Set(project.hidden.map(\.id)) == ["pinceau", "plume"])
    #expect(project.alreadyHave.isEmpty)
    #expect(!all.flatMap { $0.shown + $0.hidden + $0.alreadyHave }.contains { $0.id == "refus" })
    #expect(shelf(.everywhere, in: all)?.shown.map(\.id) == ["boussole"])
  }

  @Test func `ta trousse range d’abord ce qui recule`() throws {
    let entries = [
      fiche("ancre", "Ancre", stages: "developpement/design"),
      fiche("plume", "Plume", relevance: judgedWith("modele-texte-5-5", "remplacé", date: "2026-12-03")),
      fiche("galet", "Galet", relevance: judgedWith("modele-texte-5-5", "moins utile", date: "2026-12-03")),
      fiche("sable", "Sable", relevance: judgedWith("modele-texte-5-5", "remplacé en partie", date: "2026-12-03")),
      fiche("absent", "Absent"),
    ]
    var marks = CatalogMarks()
    marks.mark("ancre", as: .have, on: CatalogDay(iso: "2026-12-06")!)
    let installed = ["plume": "skill", "galet": "skill", "sable": "plugin"]
    let kit = try #require(shelf(.kit, in: shelves(entries, context: designContext(marks: marks, installed: installed))))
    #expect(kit.shown.map(\.id) == ["plume", "sable", "galet", "ancre"])
    #expect(kit.alreadyHave.isEmpty)
    let small = try #require(shelf(.kit, in: shelves(entries, context: designContext(marks: marks, installed: installed),
                                                     cap: 2)))
    #expect(small.shown.map(\.id) == ["plume", "sable"])
    #expect(small.hidden.map(\.id) == ["galet", "ancre"])
  }

  @Test func `une étagère vide est omise`() {
    let entries = [fiche("pinceau", "Pinceau", stages: "developpement/design")]
    let kinds = shelves(entries, context: designContext()).map(\.kind)
    #expect(kinds == [.forProject, .playbook("developpement")])
  }

  @Test func `sans projet, pas d’étagère « pour ce projet »`() {
    let entries = [
      fiche("pinceau", "Pinceau", stages: "developpement/design"),
      fiche("tampon", "Tampon", stages: "marque"),
      fiche("boussole", "Boussole", stages: "*"),
    ]
    let all = shelves(entries, context: CatalogContext(model: texte55, presence: ["pinceau": .marked]))
    #expect(all.map(\.kind) == [.kit, .playbook("developpement"), .playbook("marque"), .everywhere])
  }

  @Test func `une étagère de playbook prend ses étapes et le playbook entier, pas « partout » seul`() throws {
    let entries = [
      fiche("pinceau", "Pinceau", stages: "developpement/design"),
      fiche("plume", "Plume", stages: "developpement/build"),
      fiche("malle", "Malle", stages: "developpement"),
      fiche("boussole", "Boussole", stages: "*"),
      fiche("tampon", "Tampon", stages: "marque/diagnostic"),
    ]
    let dev = try #require(shelf(.playbook("developpement"), in: shelves(entries, context: CatalogContext())))
    #expect(dev.shown.map(\.id) == ["pinceau", "plume", "malle"])
    #expect(dev.id == .playbook("developpement"))
  }
}
