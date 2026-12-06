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
  labels += [CatalogText.title, CatalogText.lead, CatalogText.models, CatalogText.searchPrompt, CatalogText.allTools,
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
