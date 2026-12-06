import Foundation
import Testing
@testable import IlotCore

@Suite("Ce que regarde le catalogue : projet, modèle, ce qui est déjà là")
struct CatalogFocusTests {
  private let day = Date(timeIntervalSince1970: 1_796_000_000)

  private func card(_ root: String, _ name: String, playbook: String? = "developpement", step: String? = "design",
                    archived: Bool = false) -> ProjectCard {
    var card = ProjectCard(root: root, name: name, client: nil, playbook: playbook, step: step)
    card.archived = archived
    return card
  }

  // MARK: Projet

  @Test func `seuls les projets suivis avec un playbook connu, le plus récemment actif d’abord`() {
    let cards = [
      card("/a", "Atelier", playbook: nil),
      card("/b", "Bulle"),
      card("/c", "Cerf", archived: true),
      card("/d", "Dune", playbook: "inconnu"),
      card("/e", "Écume"),
      card("/f", "Faon", playbook: "marque", step: nil),
    ]
    let activity: [String: Date] = ["/b": day, "/e": day.addingTimeInterval(60), "/c": day.addingTimeInterval(120)]
    let candidates = CatalogFocus.candidates(cards, playbooks: fixturePlaybooks, lastActivity: activity)
    // Sans activité, à la fin, par nom.
    #expect(candidates.map(\.root) == ["/e", "/b", "/f"])
  }

  @Test func `le projet regardé : choisi, sinon ouvert, sinon le plus récemment actif`() {
    let candidates = [card("/e", "Écume"), card("/b", "Bulle")]
    #expect(CatalogFocus.project(chosen: "/b", open: "/e", candidates: candidates)?.root == "/b")
    #expect(CatalogFocus.project(chosen: nil, open: "/b", candidates: candidates)?.root == "/b")
    // Un choix ou une fiche ouverte qui ne sont pas candidats ne comptent pas.
    #expect(CatalogFocus.project(chosen: "/x", open: "/y", candidates: candidates)?.root == "/e")
    #expect(CatalogFocus.project(chosen: nil, open: nil, candidates: []) == nil)
  }

  // MARK: Modèle

  private let models = Catalog(entries: [], models: [texte5, texte55, imageY])

  @Test func `le modèle choisi l’emporte, même s’il n’est pas de texte`() {
    let choice = CatalogFocus.model(chosen: "modele-texte-5", detected: "modele-texte-5-5", in: models)
    #expect(choice.model == texte5)
    #expect(!choice.isAssumed)
    #expect(CatalogFocus.model(chosen: "modele-image-y", detected: nil, in: models).model == imageY)
  }

  @Test func `sans choix, le modèle vu en dernier, rapproché des modèles de texte`() {
    let choice = CatalogFocus.model(chosen: nil, detected: "modele-texte-5-20261001", in: models)
    #expect(choice.model == texte5)
    #expect(!choice.isAssumed)
  }

  @Test func `sinon le plus récent modèle de texte, supposé`() {
    for detected in [nil, "modele-inconnu"] as [String?] {
      let choice = CatalogFocus.model(chosen: "disparu", detected: detected, in: models)
      #expect(choice.model == texte55)
      #expect(choice.isAssumed)
    }
    let empty = CatalogFocus.model(chosen: nil, detected: nil, in: Catalog(entries: [], models: [imageY]))
    #expect(empty.model == nil)
    #expect(!empty.isAssumed)
  }

  // MARK: Contexte

  private let catalog = Catalog(entries: [
    fiche("ardoise", "Ardoise", stages: "developpement/design"),
    fiche("pinceau", "Pinceau", stages: "developpement/design"),
  ], models: [texte5, texte55])

  @Test func `le contexte part de ce que suit la fiche`() throws {
    var marks = CatalogMarks()
    marks.mark("pinceau", as: .have, on: CatalogDay(iso: "2026-12-05")!)
    let project = card("/b", "Bulle")
    let followed = project.following(devPlaybook)
    let context = CatalogFocus.context(project: project, followed: followed, catalog: catalog, chosenModel: nil,
                                       detectedModel: nil, readsEnvironment: true, installed: ["ardoise": "skill"],
                                       marks: marks, today: CatalogDay(iso: "2026-12-06")!)
    #expect(context.project == "Bulle")
    #expect(context.playbook == "developpement")
    #expect(context.stage == "design")
    // L’étape Design prévoit « Ardoise » : son slug est l’identifiant d’une fiche.
    #expect(context.planned == ["ardoise"])
    #expect(context.model == texte55)
    #expect(context.modelIsAssumed)
    #expect(context.presence["ardoise"] == .installed(label: "skill"))
    #expect(context.presence["pinceau"] == .marked)
    #expect(context.marks == marks)
    #expect(context.today == CatalogDay(iso: "2026-12-06"))
  }

  @Test func `sans lecture acceptée, l’inventaire ne compte pas ; sans projet, ni playbook ni étape`() {
    let context = CatalogFocus.context(project: nil, followed: nil, catalog: catalog, chosenModel: "modele-texte-5",
                                       detectedModel: nil, readsEnvironment: false,
                                       installed: ["ardoise": "skill"], marks: CatalogMarks(),
                                       today: CatalogDay(iso: "2026-12-06")!)
    #expect(context.project == nil)
    #expect(context.playbook == nil)
    #expect(context.stage == nil)
    #expect(context.planned.isEmpty)
    #expect(context.presence.isEmpty)
    #expect(context.model == texte5)
    #expect(!context.modelIsAssumed)
  }

  // MARK: Installation

  @Test func `les cibles du rapprochement viennent des fiches, les applications de leurs traces`() {
    let catalog = Catalog(entries: [
      fiche("retouche", "Retouche", extra: "détection: app:com.exemple.Retouche, skill:retouche"),
      fiche("calque", "Calque", extra: "détection: app:com.exemple.Retouche, app:com.exemple.Calque"),
      fiche("galet", "Galet"),
    ], models: [])
    #expect(catalog.matchTargets.map(\.id) == ["retouche", "calque", "galet"])
    #expect(catalog.matchTargets.first?.signatures.count == 2)
    #expect(catalog.matchTargets.last?.signatures.isEmpty == true)
    #expect(catalog.appBundleIDs == ["com.exemple.Calque", "com.exemple.Retouche"])
  }

  @Test func `une fiche trouvée prend le libellé de son premier outil installé, jamais d’un outil éteint`() {
    let skill = InstalledTool(kind: .skill, name: "pinceau", key: "pinceau", scope: .user)
    let plugin = InstalledTool(kind: .plugin, name: "pinceau", key: "pinceau", scope: .user, enabled: false)
    let matches: [String: ToolMatcher.Match] = [
      "pinceau": .init(installed: [skill], disabled: [plugin]),
      "eteint": .init(installed: [], disabled: [plugin]),
    ]
    #expect(ToolMatcher.installedLabels(matches) == ["pinceau": "skill"])
  }
}
