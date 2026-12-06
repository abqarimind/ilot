import Foundation
import Testing
@testable import IlotCore

@Suite("Phrases des raisons et des verdicts du catalogue")
struct CatalogReasonTextTests {
  private func line(why: String? = nil, notIf: String? = nil) -> RelevanceLine {
    RelevanceLine(date: CatalogDay(iso: "2026-12-04")!, author: "Le Rouage", text: "Un avis.", why: why, notIf: notIf)
  }

  private func effect(_ effect: RelevanceEffect, with model: CatalogModel, direct: Bool) -> InheritedEffect {
    InheritedEffect(effect: effect, judgedWith: model, line: line(), isDirect: direct)
  }

  private var allReasons: [CatalogReason] {
    [.planned(stage: "Design"), .fitsStage(stage: "Build"), .fitsPlaybook("Marque"), .everywhere,
     .why(line(why: "Tient les maquettes à jour.")), .notIf(line(notIf: "tu travailles seul.")),
     .effect(effect(.reinforced, with: texte55, direct: true), model: texte55),
     .effect(effect(.reinforced, with: texte5, direct: false), model: texte55),
     .notYetJudged(texte55), .present(.installed(label: "skill")), .present(.marked), .overlaps("Figma MCP"),
     .status(.recommended), .unverified]
  }

  @Test func `une phrase par raison`() {
    #expect(allReasons.map(CatalogReasonText.reason) == [
      "Prévu par ton playbook à l’étape Design",
      "Conseillé pour l’étape Build",
      "Conseillé pour le playbook Marque",
      "Utile à toutes les étapes",
      "Tient les maquettes à jour.",
      "Pas si tu travailles seul.",
      "Renforcé par Modèle Texte 5.5",
      "Jugé avec Modèle Texte 5, pas encore avec Modèle Texte 5.5",
      "Pas encore jugé avec Modèle Texte 5.5",
      "Déjà chez toi\u{202F}: skill",
      "Tu l’as marqué comme installé",
      "Fait doublon avec Figma MCP, que tu as déjà",
      "Recommandé",
      "Avis proposé par Claude, à valider",
    ])
  }

  @Test func `un effet direct se dit avec « par » ou « avec » selon ce qui sonne juste`() {
    let phrases = RelevanceEffect.allCases.map {
      CatalogReasonText.reason(.effect(effect($0, with: texte55, direct: true), model: texte55))
    }
    #expect(phrases == [
      "Renforcé par Modèle Texte 5.5", "Inchangé avec Modèle Texte 5.5", "Transformé par Modèle Texte 5.5",
      "Moins utile avec Modèle Texte 5.5", "Remplacé en partie par Modèle Texte 5.5", "Remplacé par Modèle Texte 5.5",
    ])
  }

  @Test func `« pas si » met la première lettre en minuscule, sauf un sigle`() {
    #expect(CatalogReasonText.reason(.notIf(line(notIf: "Tu travailles seul."))) == "Pas si tu travailles seul.")
    #expect(CatalogReasonText.reason(.notIf(line(notIf: "MCP déjà branché."))) == "Pas si MCP déjà branché.")
  }

  @Test func `un libellé court par verdict`() {
    #expect(CatalogReasonText.verdict(.consider, model: texte55) == "À considérer")
    #expect(CatalogReasonText.verdict(.alreadyHave, model: texte55) == "Déjà chez toi")
    #expect(CatalogReasonText.verdict(.overlaps("Figma MCP"), model: texte55) == "Fait doublon")
    #expect(CatalogReasonText.verdict(.noLongerNeeded, model: texte55) == "Plus besoin avec Modèle Texte 5.5")
    #expect(CatalogReasonText.verdict(.noLongerNeeded, model: nil) == "Plus besoin")
    #expect(CatalogReasonText.verdict(.notForMe, model: nil) == "Pas pour moi")
  }

  @Test func `la typographie est soignée`() {
    let verdicts: [PickVerdict] = [.consider, .alreadyHave, .overlaps("A"), .noLongerNeeded, .notForMe]
    let texts = allReasons.map(CatalogReasonText.reason) + verdicts.map { CatalogReasonText.verdict($0, model: texte55) }
    for text in texts {
      #expect(!text.isEmpty)
      #expect(!text.contains("'"), "apostrophe droite : \(text)")
      #expect(!text.contains("  "), "double espace : \(text)")
      #expect(!text.contains(" :"), "espace ordinaire avant deux-points : \(text)")
    }
  }
}
