import Foundation
import Testing
@testable import IlotCore

@Suite("Textes des cartes, de la fiche et de la trousse du catalogue")
struct CatalogCardTextTests {
  private func line(author: String, why: String? = "Rapide.") -> RelevanceLine {
    RelevanceLine(date: CatalogDay(iso: "2026-12-04")!, author: author, text: "Avis.", why: why)
  }

  @Test func `la signature d’une carte : « Claude (à valider) » tel quel, sinon l’avis signé et daté`() {
    #expect(CatalogReasonText.signature(line(author: "Claude (à valider)")) == "Claude (à valider)")
    #expect(CatalogReasonText.signature(line(author: "Le Rouage")) == "Selon Le Rouage, le 4 décembre 2026")
  }

  @Test func `VoiceOver lit le nom, le verdict et pourquoi`() {
    let catalog = Catalog(entries: [
      fiche("pinceau", "Pinceau", stages: "developpement/design",
            relevance: "## Pertinence\ndate: 2026-12-01\nauteur: Le Rouage\npourquoi: Garde la charte.\navis: Bien."),
      fiche("galet", "Galet"),
    ], models: [texte55])
    func label(_ id: String) -> String {
      let pick = CatalogRelevance.pick(catalog.entry(id)!, in: catalog, playbooks: fixturePlaybooks,
                                       context: designContext())
      return CatalogReasonText.cardLabel(pick, model: texte55)
    }
    #expect(label("pinceau") == "Pinceau, À considérer. Garde la charte.")
    #expect(label("galet") == "Galet, À considérer")
  }

  @Test func `une carte ne redit pas le verdict attendu sur son étagère`() {
    let catalog = Catalog(entries: [
      fiche("pinceau", "Pinceau", stages: "developpement/design", extra: "rôle: maquette"),
      fiche("calque", "Calque", stages: "developpement/design", extra: "rôle: maquette"),
      fiche("plume", "Plume", stages: "developpement/design", extra: "rôle: maquette",
            relevance: judgedWith("modele-texte-5-5", "remplacé", date: "2026-12-03")),
    ], models: [texte55])
    let context = designContext(installed: ["pinceau": "skill"])
    func chip(_ id: String, on kind: CatalogShelf.Kind) -> String? {
      let pick = CatalogRelevance.pick(catalog.entry(id)!, in: catalog, playbooks: fixturePlaybooks, context: context)
      return CatalogShelfText.cardVerdict(pick, on: kind, model: texte55)
    }
    #expect(chip("pinceau", on: .kit) == nil)
    #expect(chip("pinceau", on: .forProject) == "Déjà chez toi")
    #expect(chip("calque", on: .forProject) == "Fait doublon")
    #expect(chip("plume", on: .kit) == "Plus besoin avec Modèle Texte 5.5")
    let fresh = CatalogRelevance.pick(fiche("galet", "Galet"), in: catalog, playbooks: fixturePlaybooks,
                                      context: designContext())
    for kind in [CatalogShelf.Kind.forProject, .playbook("marque"), .everywhere] {
      #expect(CatalogShelfText.cardVerdict(fresh, on: kind, model: texte55) == nil)
    }
  }

  @Test func `le pied d’une carte dit sa place, sinon ce qui est déjà là ; dans la trousse, l’effet du modèle puis ce qui est là`() {
    let catalog = Catalog(entries: [
      fiche("pinceau", "Pinceau", stages: "developpement/design",
            relevance: "## Pertinence\ndate: 2026-12-01\nauteur: Le Rouage\npourquoi: Garde la charte.\navis: Bien."),
      fiche("galet", "Galet", relevance: "## Pertinence\ndate: 2026-12-01\nauteur: Le Rouage\npourquoi: Solide.\navis: Bien."),
      fiche("sable", "Sable"),
      fiche("ancre", "Ancre", relevance: judgedWith("modele-texte-5-5", "moins utile", date: "2026-12-02")),
      fiche("plume", "Plume", relevance: judgedWith("modele-texte-5-5", "remplacé", date: "2026-12-02")),
    ], models: [texte55])
    func footnote(_ id: String, on kind: CatalogShelf.Kind = .forProject) -> CatalogReason? {
      CatalogRelevance.pick(catalog.entry(id)!, in: catalog, playbooks: fixturePlaybooks,
                            context: designContext(installed: ["galet": "plugin", "pinceau": "skill", "ancre": "skill",
                                                                  "plume": "plugin"])).footnote(on: kind)
    }
    #expect(footnote("pinceau") == .fitsStage(stage: "Design"))
    #expect(footnote("galet") == .present(.installed(label: "plugin")))
    #expect(footnote("sable") == nil)
    // Dans la trousse, ce qui est déjà là passe devant la place.
    #expect(footnote("pinceau", on: .kit) == .present(.installed(label: "skill")))
    #expect(footnote("sable", on: .kit) == nil)
    // L’effet du modèle regardé passe devant, sauf quand la puce « Plus besoin » le dit déjà.
    guard case .effect(let effect, _)? = footnote("ancre", on: .kit) else {
      Issue.record("l’effet attendu au pied de la carte")
      return
    }
    #expect(effect.effect == .lessUseful)
    #expect(footnote("plume", on: .kit) == .present(.installed(label: "plugin")))
  }

  @Test func `les noms déjà chez toi se lisent comme la phrase, chacun menant à sa fiche`() {
    let items = [(id: "a", name: "Ardoise"), (id: "b", name: "Boussole"), (id: "c", name: "Calque")]
    let pieces = CatalogShelfText.alreadyHavePieces(items)
    let text = pieces.map { piece in
      switch piece {
      case .text(let text): text
      case .entry(_, let name): name
      }
    }.joined()
    #expect(text == CatalogShelfText.alreadyHave(items.map(\.name)))
    #expect(pieces.compactMap { if case .entry(let id, _) = $0 { id } else { nil } } == ["a", "b", "c"])
    #expect(CatalogShelfText.alreadyHavePieces([]).isEmpty)
  }

  @Test func `la barre de contexte sépare les noms à choisir de leurs mots d’amorce`() {
    var context = CatalogContext(project: "La Ruche", playbook: "developpement", stage: "design", model: texte55,
                                 modelIsAssumed: true)
    let bar = CatalogShelfText.contextBar(context, playbooks: fixturePlaybooks)
    #expect(bar.projectName == "La Ruche")
    #expect(bar.modelName == "Modèle Texte 5.5")
    #expect(CatalogShelfText.projectLead + " " + (bar.projectName ?? "") == bar.project)
    #expect(CatalogShelfText.modelLead + " " + (bar.modelName ?? "") == bar.model)
    #expect(bar.assumptionNote == "(supposé)")
    #expect(bar.modelLead == "avec")
    #expect(CatalogShelfText.contextBar(CatalogContext(model: texte55), playbooks: fixturePlaybooks).modelLead == "Avec")
    context.modelIsAssumed = false
    #expect(CatalogShelfText.contextBar(context, playbooks: fixturePlaybooks).assumptionNote == nil)
  }

  @Test func `les textes de la trousse, de la fiche et de la page`() {
    #expect(CatalogShelfText.kitInvite
      == "Îlot peut lire les noms de tes skills, plugins et connecteurs, jamais leur contenu ni tes clés. Rien ne quitte ton Mac.")
    #expect(CatalogShelfText.readInstallation == "Lire mon installation")
    #expect(CatalogShelfText.later == "Plus tard")
    #expect(CatalogShelfText.unreadable == "Certaines listes n’ont pas pu être lues")
    #expect(CatalogShelfText.forYouHere == "Pour toi, ici")
    #expect(CatalogShelfText.haveIt == "Je l’ai")
    #expect(CatalogShelfText.notForMe == "Pas pour moi")
    #expect(CatalogShelfText.allCatalog == "Tout le catalogue")
    #expect(CatalogShelfText.collapse == "Replier")
    #expect(CatalogShelfText.forProjectEmpty == "Rien de conseillé pour cette étape pour l’instant.")
    #expect(CatalogShelfText.modelAutomatic == "Laisser Îlot choisir")
    #expect(CatalogShelfText.backToShelves == "Retour aux conseils")
    for text in [CatalogShelfText.kitInvite, CatalogShelfText.unreadable, CatalogShelfText.haveIt,
                 CatalogShelfText.kitEmpty, CatalogShelfText.noProjectDetail] {
      #expect(!text.contains("'"), "apostrophe typographique attendue : \(text)")
    }
  }
}

@Suite("La place de « Ta trousse »")
struct CatalogKitSlotTests {
  private let forProject = CatalogShelf(kind: .forProject, shown: [], hidden: [], alreadyHave: [])
  private let everywhere = CatalogShelf(kind: .everywhere, shown: [], hidden: [], alreadyHave: [])

  @Test func `sans lecture acceptée, la trousse garde sa place, vide au besoin, après « Pour ce projet »`() {
    for reads in [nil, false] as [Bool?] {
      #expect(CatalogShelves.keepingKit([forProject, everywhere], readsEnvironment: reads).map(\.kind)
        == [.forProject, .kit, .everywhere])
      #expect(CatalogShelves.keepingKit([everywhere], readsEnvironment: reads).map(\.kind) == [.kit, .everywhere])
    }
  }

  @Test func `une trousse déjà là ne bouge pas ; avec la lecture acceptée, une trousse vide n’apparaît pas`() {
    let kit = CatalogShelf(kind: .kit, shown: [], hidden: [], alreadyHave: [])
    #expect(CatalogShelves.keepingKit([forProject, kit, everywhere], readsEnvironment: nil).map(\.kind)
      == [.forProject, .kit, .everywhere])
    #expect(CatalogShelves.keepingKit([forProject, everywhere], readsEnvironment: true).map(\.kind)
      == [.forProject, .everywhere])
  }
}
