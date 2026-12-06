import IlotCore

/// Le catalogue vu depuis l’état de l’Atelier : le projet et le modèle regardés, le contexte, les étagères. Les règles
/// sont dans `CatalogFocus`, `CatalogShelves` et `CatalogRelevance`.
extension AtelierState {
  /// Le modèle choisi par la personne, qui sert aussi de regard à la liste complète.
  var catalogLens: CatalogModel? {
    preferences.catalogModel.flatMap(catalog.model)
  }

  /// Les projets qu’on peut regarder : suivis, avec un playbook, le plus récemment actif d’abord.
  var catalogCandidates: [ProjectCard] {
    let activity = Dictionary(projects.compactMap { item in item.lastActivity.map { (item.card.root, $0) } },
                              uniquingKeysWith: max)
    return CatalogFocus.candidates(projects.map(\.card), playbooks: playbooks, lastActivity: activity)
  }

  /// Le projet regardé : choisi dans la barre, sinon la fiche ouverte, sinon le plus récemment actif.
  var catalogProject: ProjectCard? {
    CatalogFocus.project(chosen: catalogProjectID, open: projectPath.last, candidates: catalogCandidates)
  }

  /// Ce qu’Îlot sait pour conseiller : le projet et son étape, le modèle, ce qui est déjà là.
  var catalogContext: CatalogContext {
    let project = catalogProject
    return CatalogFocus.context(
      project: project, followed: project.flatMap(followed), catalog: catalog,
      chosenModel: preferences.catalogModel, detectedModel: detectedModel,
      readsEnvironment: preferences.readsEnvironment, installed: inventoryMatches, marks: catalogMarks,
      today: CatalogDay(date: now, calendar: calendar))
  }

  /// Les étagères, « Ta trousse » gardée à sa place tant que la lecture de l’installation n’est pas acceptée.
  func catalogShelves(_ context: CatalogContext) -> [CatalogShelf] {
    CatalogShelves.keepingKit(CatalogShelves.shelves(catalog, playbooks: playbooks, context: context),
                              readsEnvironment: preferences.readsEnvironment)
  }

  /// Une fiche jugée pour le contexte courant.
  func catalogPick(_ entry: CatalogEntry, context: CatalogContext) -> CatalogPick {
    CatalogRelevance.pick(entry, in: catalog, playbooks: playbooks, context: context)
  }

  /// Va au catalogue : sur une fiche ou un modèle, ou sur les étagères avec `nil`.
  func open(catalog route: CatalogRoute?) {
    place = .catalogue
    catalogPath = route.map { [$0] } ?? []
  }

  /// Une balise d’une fiche : la liste complète, filtrée sur elle seule.
  func showCatalog(tag: String) {
    catalogQuery.focus(tag: tag)
    catalogShowsAll = true
    catalogPath = []
  }

  /// « Voir le catalogue avec ce modèle » : le modèle devient celui que la personne a choisi, retour aux étagères.
  func showCatalog(lens model: String) {
    preferences.catalogModel = model
    catalogPath = []
    actions?.setCatalogModel(model)
  }
}
