import Foundation
import Testing
@testable import IlotCore

private let textX = sampleModel("modele-texte-x", "Modèle Texte X", arrival: "2026-12-03")

private func judged(_ effect: String) -> String {
  "## Pertinence\ndate: 2026-12-04\nauteur: Le Rouage\nmodèle: modele-texte-x\neffet: \(effect)\navis: Jugé."
}

@Test func `a model digest lists its four groups in order, without the empty ones nor the unchanged`() {
  let catalog = Catalog(entries: [
    sampleEntry("a", "Alpha", verified: "2026-12-01", relevance: judged("renforcé")),
    sampleEntry("b", "Bêta", verified: "2026-12-01", relevance: judged("remplacé")),
    sampleEntry("c", "Gamma", verified: "2026-12-01", relevance: judged("inchangé")),
    sampleEntry("d", "Delta", verified: "2026-12-01"),
  ], models: [textX])
  let digest = catalog.digest(textX)
  #expect(digest.groups.map(\.group) == [.reinforced, .receding, .pending])
  #expect(digest.groups.map { $0.entries.map(\.id) } == [["a"], ["b"], ["d"]])
  #expect(!digest.isEmpty)
  #expect(digest.entries(in: .transformed).isEmpty)

  let quiet = Catalog(entries: [sampleEntry("c", "Gamma", verified: "2026-12-01", relevance: judged("inchangé"))],
                      models: [textX])
  #expect(quiet.digest(textX).isEmpty)
}

@Test func `a tag click toggles it, and a tag from an entry narrows the list to it alone`() {
  var query = CatalogQuery(text: "suivi", kind: .connector, tags: ["web"], lens: "modele-texte-x")
  query.toggle(tag: "macOS")
  #expect(query.tags == ["web", "macos"])
  query.toggle(tag: "web")
  #expect(query.tags == ["macos"])
  query.toggle(tag: "  ")
  #expect(query.tags == ["macos"])

  query.focus(tag: "Suivi")
  #expect(query == CatalogQuery(tags: ["suivi"], lens: "modele-texte-x"))
}

@Test func `the shown tags are the most frequent, plus the chosen ones that fall outside`() {
  let catalog = Catalog(entries: [
    sampleEntry("a", "Alpha", tags: "web, suivi"),
    sampleEntry("b", "Bêta", tags: "web, rare"),
    sampleEntry("c", "Gamma", tags: "web, suivi"),
  ], models: [])
  #expect(CatalogSearch.shownTags(catalog, CatalogQuery(), limit: 2) == ["web", "suivi"])
  #expect(CatalogSearch.shownTags(catalog, CatalogQuery(tags: ["rare"]), limit: 2) == ["web", "suivi", "rare"])
  // Une balise choisie qu’aucune fiche visible ne porte reste proposée, pour pouvoir la retirer.
  #expect(CatalogSearch.shownTags(catalog, CatalogQuery(kind: .skill, tags: ["web"]), limit: 8) == ["web"])
  #expect(CatalogSearch.shownTags(catalog, CatalogQuery()).count == 3)
}

@Test func `symbols are neutral directions, and nothing marks an unaffected tool`() throws {
  #expect(CatalogSymbol.kind(.connector) == "point.3.connected.trianglepath.dotted")
  #expect(Set(CatalogKind.allCases.map(CatalogSymbol.kind)).count == CatalogKind.allCases.count)
  #expect(CatalogSymbol.effect(.reinforced) == "arrow.up.right")
  #expect(CatalogSymbol.effect(.transformed) == "arrow.triangle.2.circlepath")
  #expect(CatalogSymbol.effect(.replaced) == "arrow.down.right")
  #expect(CatalogSymbol.effect(.partlyReplaced) == "arrow.down.right")
  #expect(CatalogSymbol.effect(nil) == "equal")
  let line = RelevanceLine(date: try #require(CatalogDay(iso: "2026-12-04")), author: "Le Rouage",
                           model: "modele-texte-x", effect: .lessUseful, text: "Jugé.")
  #expect(CatalogSymbol.standing(.judged(line)) == "arrow.down.right")
  #expect(CatalogSymbol.standing(.pending) == "clock")
  #expect(CatalogSymbol.standing(.unaffected) == nil)
  #expect(DigestGroup.allCases.map(CatalogSymbol.group)
    == ["arrow.up.right", "arrow.triangle.2.circlepath", "arrow.down.right", "clock"])
}

@Test func `earlier opinions run from the most recent to the oldest, without the current one`() {
  let entry = sampleEntry("a", "Alpha", relevance: """
  ## Pertinence
  date: 2026-10-01
  auteur: Le Rouage
  avis: Premier.
  ## Pertinence
  date: 2026-12-04
  auteur: Le Rouage
  avis: Courant.
  ## Pertinence
  date: 2026-11-02
  auteur: Le Rouage
  avis: Deuxième.
  ## Pertinence
  date: 2026-11-02
  auteur: Le Rouage
  avis: Deuxième bis.
  """)
  #expect(entry.currentRelevance?.text == "Courant.")
  #expect(entry.earlierRelevance.map(\.text) == ["Deuxième bis.", "Deuxième.", "Premier."])
  #expect(sampleEntry("b", "Bêta").earlierRelevance.isEmpty)
}
