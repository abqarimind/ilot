import Foundation
import Testing
@testable import IlotCore

private let textX = sampleModel("modele-texte-x", "Modèle Texte X", arrival: "2026-12-03")

/// Tous les libellés du catalogue, pour vérifier la typographie d’un coup.
private var allLabels: [String] {
  var labels = CatalogKind.allCases.flatMap { [CatalogText.kind($0), CatalogText.kinds($0)] }
  labels += CatalogCategory.allCases.map(CatalogText.category)
  labels += CatalogPrice.allCases.map(CatalogText.price)
  labels += CatalogPublisher.allCases.map(CatalogText.publisher)
  labels += CatalogStatus.allCases.map(CatalogText.status)
  labels += RelevanceEffect.allCases.map(CatalogText.effect)
  labels += ModelGenre.allCases.map(CatalogText.genre)
  labels += ToolAccess.allCases.map(CatalogText.access)
  labels += Hosting.allCases.map(CatalogText.hosting)
  labels += ModelSensitivity.allCases.map(CatalogText.sensitivity)
  labels += [CatalogText.title, CatalogText.headline, CatalogText.noResultHint, CatalogText.lead, CatalogText.models, CatalogText.searchPrompt, CatalogText.allTools,
             CatalogText.emptyCatalog, CatalogText.noResult(query: "pinceau"), CatalogText.noResult(query: " "),
             CatalogText.openSite, CatalogText.sourceLabel, CatalogText.count(0), CatalogText.count(1), CatalogText.count(12),
             CatalogText.pending(textX)]
  return labels
}

@Test func `catalogue labels use typographic apostrophes and narrow spaces`() {
  for label in allLabels {
    #expect(!label.isEmpty)
    #expect(!label.contains("'"), "apostrophe droite : \(label)")
    #expect(!label.contains("  "), "double espace : \(label)")
  }
  #expect(CatalogText.access(.spendsMoney) == "Engage de l’argent")
  #expect(CatalogText.lead.contains("n’installe jamais rien"))
}

@Test func `every closed value has its own label`() {
  #expect(Set(CatalogKind.allCases.map(CatalogText.kind)).count == CatalogKind.allCases.count)
  #expect(Set(CatalogCategory.allCases.map(CatalogText.category)).count == CatalogCategory.allCases.count)
  #expect(Set(CatalogStatus.allCases.map(CatalogText.status)).count == CatalogStatus.allCases.count)
  #expect(Set(RelevanceEffect.allCases.map(CatalogText.effect)).count == RelevanceEffect.allCases.count)
  #expect(CatalogKind.allCases.map(CatalogText.kinds) == ["Skills", "Connecteurs", "Plugins", "Logiciels", "Playbooks"])
  #expect(CatalogText.kind(.connector) == "Connecteur")
  #expect(CatalogText.status(.toTry) == "À essayer")
  #expect(CatalogText.category(.design) == "Design et marque")
}

@Test func `counts and dates read naturally, with “1er” for the first day`() throws {
  #expect(CatalogText.count(0) == "Aucun outil")
  #expect(CatalogText.count(1) == "1 outil")
  #expect(CatalogText.count(12) == "12 outils")
  #expect(CatalogText.day(try #require(CatalogDay(iso: "2026-12-04"))) == "4 décembre 2026")
  #expect(CatalogText.day(try #require(CatalogDay(iso: "2026-12-01"))) == "1er décembre 2026")
  #expect(CatalogText.month(try #require(CatalogDay(iso: "2026-11-20"))) == "novembre 2026")
  let line = RelevanceLine(date: try #require(CatalogDay(iso: "2026-12-04")), author: "Le Rouage", model: nil,
                           effect: nil, text: "Utile.")
  #expect(CatalogText.signature(line) == "Selon Le Rouage, le 4 décembre 2026")
}

@Test func `the price line adds the amount and its date only when known, with a narrow space before the euro`() {
  #expect(CatalogText.priceLine(sampleEntry("a", "Alpha", extra: "prix: gratuit")) == "Gratuit")
  #expect(CatalogText.priceLine(sampleEntry("a", "Alpha", extra: "prix: gratuit avec limite")) == "Gratuit avec limite")
  #expect(CatalogText.priceLine(sampleEntry("a", "Alpha", extra: "prix: payant\nmontant: 12 € par mois\nrelevé: 2026-11-20"))
    == "Payant · 12\u{202F}€ par mois, relevé en novembre 2026")
  #expect(CatalogText.priceLine(sampleEntry("a", "Alpha", extra: "prix: payant\nmontant: 12 €"))
    == "Payant · 12\u{202F}€")
  #expect(CatalogText.priceLine(sampleEntry("a", "Alpha")) == nil)
}

@Test func `a model’s mark on an entry is said in one short sentence`() throws {
  #expect(CatalogText.pending(textX) == "Pas revu depuis l’arrivée de Modèle Texte X")
  let line = RelevanceLine(date: try #require(CatalogDay(iso: "2026-12-04")), author: "Le Rouage",
                           model: "modele-texte-x", effect: .lessUseful, text: "Moins utile.")
  #expect(CatalogText.standing(.judged(line), model: textX) == "Moins utile avec Modèle Texte X")
  #expect(CatalogText.standing(.pending, model: textX) == "Pas encore jugé avec Modèle Texte X")
  #expect(CatalogText.standing(.unaffected, model: textX) == "Non concerné par Modèle Texte X")
  #expect(CatalogText.noResult(query: "pinceau").contains("pinceau"))
}

// MARK: Pages

/// Les libellés des pages du catalogue, pour la typographie.
private var pageLabels: [String] {
  var labels = [CatalogText.allKinds, CatalogText.categoryFilter, CatalogText.allCategories, CatalogText.priceFilter,
                CatalogText.allPrices, CatalogText.openSource, CatalogText.lensMenu, CatalogText.noLens,
                CatalogText.showChanges, CatalogText.showCatalogWithModel, CatalogText.modelUnchanged,
                CatalogText.missingModel, CatalogText.history, CatalogText.detailsTitle, CatalogText.tagsLabel,
                CatalogText.missingEntry, CatalogText.lensLabel(textX), CatalogText.modelFacts(textX)]
  labels += DigestGroup.allCases.map(CatalogText.group)
  labels += DigestGroup.allCases.flatMap { [CatalogText.groupCount($0, 1), CatalogText.groupCount($0, 3)] }
  return labels
}

@Test func `page labels use typographic apostrophes and no double space`() {
  for label in pageLabels {
    #expect(!label.isEmpty)
    #expect(!label.contains("'"), "apostrophe droite : \(label)")
    #expect(!label.contains("  "), "double espace : \(label)")
  }
  #expect(CatalogText.showChanges == "Voir ce qu’il a changé")
}

@Test func `the lens menu names the chosen model, and tags read as words`() {
  #expect(CatalogText.lensLabel(nil) == "Vu avec")
  #expect(CatalogText.lensLabel(textX) == "Vu avec Modèle Texte X")
  #expect(CatalogText.tag("mise-en-page") == "mise en page")
  #expect(CatalogText.tag("macos") == "macos")
}

@Test func `digest counts agree in number and leave out empty groups`() {
  #expect(CatalogText.groupCount(.reinforced, 1) == "1 renforcé")
  #expect(CatalogText.groupCount(.reinforced, 2) == "2 renforcés")
  #expect(CatalogText.groupCount(.transformed, 3) == "3 transformés")
  #expect(CatalogText.groupCount(.receding, 3) == "3 en recul")
  #expect(CatalogText.groupCount(.pending, 4) == "4 à revoir")
  let judged = { (effect: String) in
    "## Pertinence\ndate: 2026-12-04\nauteur: Le Rouage\nmodèle: modele-texte-x\neffet: \(effect)\navis: Jugé."
  }
  let catalog = Catalog(entries: [
    sampleEntry("a", "Alpha", verified: "2026-12-01", relevance: judged("renforcé")),
    sampleEntry("b", "Bêta", verified: "2026-12-01", relevance: judged("renforcé")),
    sampleEntry("c", "Gamma", verified: "2026-12-01", relevance: judged("moins utile")),
    sampleEntry("d", "Delta", verified: "2026-12-01"),
  ], models: [textX])
  #expect(CatalogText.digestCounts(catalog.digest(textX)) == "2 renforcés · 1 en recul · 1 à revoir")
  #expect(CatalogText.digestCounts(Catalog(entries: [], models: [textX]).digest(textX)) == "Aucun outil concerné")
}

@Test func `a model reads as publisher, genre and arrival day`() throws {
  let model = try #require(CatalogModel.parse(markdown: """
  # Modèle Image Z
  éditeur: Éditeur inventé
  genre: image
  arrivée: 2026-12-01
  """, id: "modele-image-z"))
  #expect(CatalogText.modelFacts(model) == "Éditeur inventé · Image · 1er décembre 2026")
  #expect(CatalogText.modelFacts(textX) == "Texte et code · 3 décembre 2026")
}

@Test func `the header facts keep only what is known, the publisher name before its kind`() {
  let full = sampleEntry("ardoise", "Ardoise MCP", extra: """
  prix: gratuit
  open source: oui
  licence: MIT
  éditeur: entreprise
  éditeur nom: Ardoise SAS
  """)
  #expect(CatalogText.facts(full) == "Connecteur · Pilotage · Gratuit · Open source · MIT · Ardoise SAS")
  let bare = sampleEntry("plume", "Plume", kind: "skill", category: nil, extra: "open source: non\néditeur: communauté")
  #expect(CatalogText.facts(bare) == "Skill · Communauté")
  #expect(CatalogText.openness(bare) == nil)
  #expect(CatalogText.openness(sampleEntry("a", "A", extra: "open source: oui")) == "Open source")
}

@Test func `details list the type’s properties, then status, sensitivity and verification`() throws {
  let connector = sampleEntry("ardoise", "Ardoise MCP", verified: "2026-12-01", extra: """
  accès: écriture
  hébergement: distant
  compte: oui
  quota: 3 tableaux
  statut: recommandé
  sensibilité: tous
  """)
  let rows = CatalogText.detailRows(connector, catalog: Catalog(entries: [], models: []))
  #expect(rows.map(\.label) == ["Accès", "Hébergement", "Compte", "Quota", "Statut", "Sensibilité au modèle", "Vérifié le"])
  #expect(rows.map(\.value) == ["Écriture", "Distant", "Nécessaire", "3 tableaux", "Recommandé", "Tous les modèles",
                                "1er décembre 2026"])

  let skill = sampleEntry("vieux", "Vieux pinceau", kind: "skill", extra: "remplacé par: pinceau")
  let catalog = Catalog(entries: [sampleEntry("pinceau", "Pinceau", kind: "skill")], models: [])
  let skillRows = CatalogText.detailRows(skill, catalog: catalog)
  #expect(skillRows.first { $0.label == "Remplacé par" }?.value == "Pinceau")
  #expect(skillRows.map(\.label) == ["Remplacé par", "Statut"])
}

@Test func `a digest line is the opinion citing the model, else what the tool does`() throws {
  let entry = sampleEntry("a", "Alpha", extra: "résumé: Fait une chose.")
  let line = RelevanceLine(date: try #require(CatalogDay(iso: "2026-12-04")), author: "Le Rouage",
                           model: "modele-texte-x", effect: .reinforced, text: "Encore mieux.")
  #expect(CatalogText.digestNote(.judged(line), entry: entry) == "Encore mieux.")
  #expect(CatalogText.digestNote(.pending, entry: entry) == "Fait une chose.")
  #expect(CatalogText.effectWith(line) == "Renforcé avec")
}
