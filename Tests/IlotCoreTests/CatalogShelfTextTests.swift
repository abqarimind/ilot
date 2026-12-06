import Foundation
import Testing
@testable import IlotCore

@Suite("Titres et phrases des étagères du catalogue")
struct CatalogShelfTextTests {
  private let context = CatalogContext(project: "La Ruche", playbook: "developpement", stage: "design", model: texte55)

  @Test func `chaque étagère a son titre`() {
    #expect(CatalogShelfText.title(.forProject, playbooks: fixturePlaybooks) == "Pour ce projet")
    #expect(CatalogShelfText.title(.kit, playbooks: fixturePlaybooks) == "Ta trousse")
    #expect(CatalogShelfText.title(.playbook("developpement"), playbooks: fixturePlaybooks) == "Développement")
    #expect(CatalogShelfText.title(.playbook("inconnu"), playbooks: fixturePlaybooks) == "inconnu")
    #expect(CatalogShelfText.title(.everywhere, playbooks: fixturePlaybooks) == "Partout")
  }

  @Test func `chaque étagère a sa ligne d’explication`() {
    func subtitle(_ kind: CatalogShelf.Kind, _ context: CatalogContext) -> String {
      CatalogShelfText.subtitle(kind, context: context, playbooks: fixturePlaybooks)
    }
    // La barre de contexte nomme déjà le projet : la ligne dit comment les cartes sont rangées.
    #expect(subtitle(.forProject, context) == "Du plus utile au moins utile à l’étape Design")
    #expect(subtitle(.forProject, CatalogContext(project: "La Ruche", playbook: "developpement"))
      == "Du plus utile au moins utile dans ce playbook")
    #expect(subtitle(.kit, context) == "Ce que tu as déjà, vu avec Modèle Texte 5.5")
    #expect(subtitle(.kit, CatalogContext()) == "Ce que tu as déjà")
    #expect(subtitle(.playbook("marque"), context) == "Conseillé à ses étapes")
    #expect(subtitle(.everywhere, context) == "Utile quel que soit le projet")
  }

  @Test func `les outils cachés se comptent au singulier et au pluriel`() {
    #expect(CatalogShelfText.hidden(0) == nil)
    #expect(CatalogShelfText.hidden(1) == "1 autre, moins utile ici")
    #expect(CatalogShelfText.hidden(4) == "4 autres, moins utiles ici")
  }

  @Test func `ce que tu as déjà se lit comme une phrase`() {
    #expect(CatalogShelfText.alreadyHave([]) == nil)
    #expect(CatalogShelfText.alreadyHave(["Ardoise"]) == "Déjà chez toi\u{202F}: Ardoise")
    #expect(CatalogShelfText.alreadyHave(["Ardoise", "Pinceau"]) == "Déjà chez toi\u{202F}: Ardoise et Pinceau")
    #expect(CatalogShelfText.alreadyHave(["A", "B", "C"]) == "Déjà chez toi\u{202F}: A, B et C")
  }

  @Test func `la barre de contexte dit le projet, l’étape et le modèle, supposé ou non`() {
    let bar = CatalogShelfText.contextBar(context, playbooks: fixturePlaybooks)
    #expect(bar.project == "Pour La Ruche")
    #expect(bar.place == "Développement › Design")
    #expect(bar.model == "avec Modèle Texte 5.5")
    #expect(bar.assumption == nil)
    #expect(bar.parts == ["Pour La Ruche", "Développement › Design", "avec Modèle Texte 5.5"])
    var assumed = context
    assumed.modelIsAssumed = true
    assumed.stage = nil
    let second = CatalogShelfText.contextBar(assumed, playbooks: fixturePlaybooks)
    #expect(second.place == "Développement")
    #expect(second.assumption == "supposé")
    #expect(second.parts == ["Pour La Ruche", "Développement", "avec Modèle Texte 5.5", "supposé"])
    let empty = CatalogShelfText.contextBar(CatalogContext(), playbooks: fixturePlaybooks)
    #expect(empty.parts.isEmpty)
    #expect(CatalogShelfText.noProject == "Ouvre un projet pour des conseils à son étape")
  }

  @Test func `la typographie est soignée`() {
    let texts = [CatalogShelfText.noProject, CatalogShelfText.hidden(1)!, CatalogShelfText.hidden(3)!,
                 CatalogShelfText.alreadyHave(["A", "B"])!]
      + [CatalogShelf.Kind.forProject, .kit, .playbook("marque"), .everywhere].flatMap {
        [CatalogShelfText.title($0, playbooks: fixturePlaybooks),
         CatalogShelfText.subtitle($0, context: context, playbooks: fixturePlaybooks)]
      }
      + CatalogShelfText.contextBar(context, playbooks: fixturePlaybooks).parts
    for text in texts {
      #expect(!text.isEmpty)
      #expect(!text.contains("'"), "apostrophe droite : \(text)")
      #expect(!text.contains("  "), "double espace : \(text)")
      #expect(!text.contains(" :"), "espace ordinaire avant deux-points : \(text)")
    }
  }
}
