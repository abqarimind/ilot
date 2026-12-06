import Foundation
import Testing
@testable import IlotCore

/// Un modèle inventé, de n’importe quel genre.
func fixtureModel(_ id: String, _ name: String, genre: String = "texte et code", arrival: String,
                  domains: String = "pilotage", tags: String = "") -> CatalogModel {
  CatalogModel.parse(markdown: """
  # \(name)
  genre: \(genre)
  arrivée: \(arrival)
  domaines: \(domains)
  balises: \(tags)
  """, id: id)!
}

/// Une section « ## Pertinence » qui juge l’outil avec un modèle.
func judgedWith(_ model: String, _ effect: String, date: String, author: String = "Le Rouage") -> String {
  "## Pertinence\ndate: \(date)\nauteur: \(author)\nmodèle: \(model)\neffet: \(effect)\navis: Jugé."
}

let texte5 = fixtureModel("modele-texte-5", "Modèle Texte 5", arrival: "2026-10-01")
let texte55 = fixtureModel("modele-texte-5-5", "Modèle Texte 5.5", arrival: "2026-12-01")
let texte6 = fixtureModel("modele-texte-6", "Modèle Texte 6", arrival: "2027-01-15")
let imageY = fixtureModel("modele-image-y", "Modèle Image Y", genre: "image", arrival: "2026-11-15")

@Suite("Effet d’un modèle sur un outil, hérité des modèles plus anciens")
struct CatalogEffectTests {
  private func catalog(_ entries: [CatalogEntry]) -> Catalog {
    Catalog(entries: entries, models: [texte5, imageY, texte6, texte55])
  }

  @Test func `l’effet jugé avec un modèle plus ancien du même genre est hérité`() throws {
    let card = sampleEntry("ardoise", "Ardoise", relevance: judgedWith("modele-texte-5", "renforcé", date: "2026-10-05"))
    let effect = try #require(catalog([card]).effect(of: card, for: texte55))
    #expect(effect.effect == .reinforced)
    #expect(effect.judgedWith == texte5)
    #expect(effect.line.date == CatalogDay(iso: "2026-10-05"))
    #expect(!effect.isDirect)
    #expect(catalog([card]).effect(of: card, for: texte5)?.isDirect == true)
  }

  @Test func `le modèle cité le plus récent l’emporte, et jamais un modèle arrivé après`() throws {
    let card = sampleEntry("ardoise", "Ardoise", relevance: [
      judgedWith("modele-texte-5-5", "moins utile", date: "2026-12-02"),
      judgedWith("modele-texte-5", "renforcé", date: "2026-12-04"),
    ].joined(separator: "\n"))
    let catalog = catalog([card])
    #expect(catalog.effect(of: card, for: texte55)?.effect == .lessUseful)
    #expect(catalog.effect(of: card, for: texte55)?.isDirect == true)
    #expect(catalog.effect(of: card, for: texte5)?.effect == .reinforced)
    let later = try #require(catalog.effect(of: card, for: texte6))
    #expect(later.judgedWith == texte55)
    #expect(!later.isDirect)
  }

  @Test func `pour un même modèle, l’avis le plus récent l’emporte`() {
    let card = sampleEntry("ardoise", "Ardoise", relevance: [
      judgedWith("modele-texte-5", "remplacé", date: "2026-11-20"),
      judgedWith("modele-texte-5", "transformé", date: "2026-10-05"),
    ].joined(separator: "\n"))
    #expect(catalog([card]).effect(of: card, for: texte55)?.effect == .replaced)
  }

  @Test func `un modèle d’image ne transmet rien à un modèle de texte`() {
    let card = sampleEntry("ardoise", "Ardoise", relevance: judgedWith("modele-image-y", "remplacé", date: "2026-11-20"))
    let catalog = catalog([card])
    #expect(catalog.effect(of: card, for: texte55) == nil)
    #expect(catalog.effect(of: card, for: imageY)?.effect == .replaced)
  }

  @Test func `un modèle inconnu ou un avis sans effet ne comptent pas`() {
    let unknown = judgedWith("modele-fantome", "remplacé", date: "2026-11-20")
    let noEffect = "## Pertinence\ndate: 2026-11-21\nauteur: Le Rouage\nmodèle: modele-texte-5\navis: Sans effet."
    let card = sampleEntry("ardoise", "Ardoise", relevance: unknown + "\n" + noEffect)
    #expect(catalog([card]).effect(of: card, for: texte55) == nil)
  }

  @Test func `les modèles de texte vont du plus récent au plus ancien, sans les autres genres`() {
    #expect(catalog([]).textModels == [texte6, texte55, texte5])
  }
}
