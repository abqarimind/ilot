import Foundation
import Testing
@testable import IlotCore

private func ids(_ rows: [CatalogRow]) -> [String] { rows.map(\.id) }

@Test func `the name counts more than tags, and tags more than the summary`() {
  let catalog = Catalog(entries: [
    sampleEntry("resume", "Plume", extra: "résumé: Prépare une maquette rapide."),
    sampleEntry("balise", "Compas", tags: "maquette"),
    sampleEntry("nom", "Maquette Express"),
  ], models: [])
  var query = CatalogQuery()
  query.text = "maquette"
  #expect(ids(CatalogSearch.rows(catalog, query)) == ["nom", "balise", "resume"])
  let entry = catalog.entry("nom")!
  #expect(CatalogSearch.score(entry, tokens: ["maquette-express"]) == 100)
  #expect(CatalogSearch.score(entry, tokens: ["maq"]) == 80)
  #expect(CatalogSearch.score(entry, tokens: ["expr"]) == 70)
  #expect(CatalogSearch.score(entry, tokens: ["quette"]) == 60)
  #expect(CatalogSearch.score(catalog.entry("balise")!, tokens: ["maquette"]) == 40)
  #expect(CatalogSearch.score(catalog.entry("balise")!, tokens: ["maq"]) == 30)
  #expect(CatalogSearch.score(catalog.entry("resume")!, tokens: ["rapide"]) == 15)
  #expect(CatalogSearch.score(catalog.entry("resume")!, tokens: ["apide"]) == 10)
}

@Test func `the current relevance is searched last`() {
  let entry = sampleEntry("ardoise", "Ardoise MCP", relevance: """
  ## Pertinence
  date: 2026-12-01
  auteur: Le Rouage
  avis: Inutile en solo.
  """)
  #expect(CatalogSearch.score(entry, tokens: ["solo"]) == 5)
}

@Test func `every word must match, and accents do not matter`() {
  let catalog = Catalog(entries: [
    sampleEntry("ardoise", "Ardoise MCP", tags: "suivi"),
    sampleEntry("carnet", "Carnet", tags: "suivi"),
  ], models: [])
  var query = CatalogQuery()
  query.text = "Ardoise SUIVI"
  #expect(ids(CatalogSearch.rows(catalog, query)) == ["ardoise"])
  query.text = "ardoise inexistant"
  #expect(CatalogSearch.rows(catalog, query).isEmpty)
  query.text = "suivî"
  #expect(Set(ids(CatalogSearch.rows(catalog, query))) == ["ardoise", "carnet"])
  #expect(CatalogSearch.score(catalog.entry("carnet")!, tokens: ["zzz"]) == nil)
}

@Test func `without text, entries are sorted by status, then open source, then name`() {
  let catalog = Catalog(entries: [
    sampleEntry("d", "Dépassé", extra: "statut: dépassé\nopen source: oui"),
    sampleEntry("b", "Bêta", extra: "statut: recommandé"),
    sampleEntry("a", "Alpha", extra: "statut: recommandé\nopen source: non"),
    sampleEntry("c", "Gamma", extra: "statut: recommandé\nopen source: oui"),
    sampleEntry("e", "Essai"),
    sampleEntry("f", "Fané", extra: "statut: en perte de vitesse"),
  ], models: [])
  #expect(ids(CatalogSearch.rows(catalog, CatalogQuery())) == ["c", "a", "b", "e", "f", "d"])
}

@Test func `the price never changes the order`() {
  var query = CatalogQuery()
  query.text = "alp"
  for (first, second) in [("payant", "gratuit"), ("gratuit", "payant"), ("gratuit avec limite", "gratuit")] {
    let catalog = Catalog(entries: [
      sampleEntry("b", "Alpine", extra: "prix: " + second),
      sampleEntry("a", "Alpha", extra: "prix: " + first),
    ], models: [])
    #expect(ids(CatalogSearch.rows(catalog, CatalogQuery())) == ["a", "b"])
    #expect(ids(CatalogSearch.rows(catalog, query)) == ["a", "b"])
  }
}

@Test func `filters combine, and “see all” clears them but keeps the lens`() {
  let catalog = Catalog(entries: [
    sampleEntry("ardoise", "Ardoise MCP", tags: "suivi, web", extra: "prix: gratuit"),
    sampleEntry("carnet", "Carnet", tags: "suivi", extra: "prix: gratuit"),
    sampleEntry("tablier", "Tablier", kind: "logiciel", tags: "suivi, web", extra: "prix: gratuit"),
    sampleEntry("pinceau", "Pinceau", category: "design et marque", tags: "suivi, web", extra: "prix: gratuit"),
    sampleEntry("boussole", "Boussole", tags: "suivi, web", extra: "prix: payant"),
  ], models: [])
  var query = CatalogQuery()
  query.kind = .connector
  query.category = .steering
  query.price = .free
  query.tags = ["suivi", "web"]
  query.lens = "modele-texte-x"
  #expect(!query.isEmpty)
  #expect(ids(CatalogSearch.rows(catalog, query)) == ["ardoise"])
  let tags = CatalogSearch.tags(catalog, query)
  #expect(tags.map(\.tag) == ["suivi", "web"])
  #expect(tags.map(\.count) == [2, 1])
  query.clear()
  #expect(query.isEmpty)
  #expect(query.lens == "modele-texte-x")
  #expect(CatalogSearch.rows(catalog, query).count == 5)
  #expect(CatalogSearch.tags(catalog, query).map(\.tag) == ["suivi", "web"])
  #expect(CatalogSearch.tags(catalog, query).map(\.count) == [5, 4])
  var lensOnly = CatalogQuery()
  lensOnly.lens = "modele-texte-x"
  #expect(lensOnly.isEmpty)
}

@Test func `a lens on a known model gives each row its standing`() {
  let textX = sampleModel("modele-texte-x", "Modèle Texte X", arrival: "2026-12-03")
  let catalog = Catalog(entries: [
    sampleEntry("ardoise", "Ardoise MCP", verified: "2026-11-01"),
    sampleEntry("pinceau", "Pinceau", category: "design et marque", verified: "2026-11-01"),
  ], models: [textX])
  var query = CatalogQuery()
  #expect(CatalogSearch.rows(catalog, query).allSatisfy { $0.standing == nil })
  #expect(CatalogSearch.rows(catalog, query).first { $0.id == "ardoise" }?.pending == textX)
  #expect(CatalogSearch.rows(catalog, query).first { $0.id == "pinceau" }?.pending == nil)
  query.lens = "modele-texte-x"
  let rows = CatalogSearch.rows(catalog, query)
  #expect(rows.first { $0.id == "ardoise" }?.standing == .pending)
  #expect(rows.first { $0.id == "pinceau" }?.standing == .unaffected)
  query.lens = "modele-inconnu"
  #expect(CatalogSearch.rows(catalog, query).allSatisfy { $0.standing == nil })
}
