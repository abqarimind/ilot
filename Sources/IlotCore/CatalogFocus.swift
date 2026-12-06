import Foundation

/// Ce que regarde le catalogue : quel projet, quel modèle, et le contexte qui en découle pour `CatalogRelevance`.
public enum CatalogFocus {
  // MARK: Projet

  /// Les projets qu’on peut regarder dans le catalogue : non archivés, avec un playbook connu ; le plus récemment actif
  /// d’abord, ceux sans activité à la fin, par nom.
  public static func candidates(_ cards: [ProjectCard], playbooks: [Playbook],
                                lastActivity: [String: Date]) -> [ProjectCard] {
    let known = Set(playbooks.map(\.id))
    return cards
      .filter { !$0.archived && $0.playbook.map(known.contains) == true }
      .sorted { lhs, rhs in
        let left = lastActivity[lhs.root] ?? .distantPast, right = lastActivity[rhs.root] ?? .distantPast
        if left != right { return left > right }
        return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
      }
  }

  /// Le projet regardé : celui choisi dans la barre de contexte, sinon la fiche ouverte, sinon le plus récemment actif ;
  /// toujours parmi les candidats.
  public static func project(chosen: String?, open: String?, candidates: [ProjectCard]) -> ProjectCard? {
    for root in [chosen, open].compactMap(\.self) {
      if let card = candidates.first(where: { $0.root == root }) { return card }
    }
    return candidates.first
  }

  // MARK: Modèle

  /// Le modèle à travers lequel regarder : celui choisi s’il est au catalogue ; sinon le modèle vu en dernier,
  /// rapproché des modèles de texte ; sinon le plus récent modèle de texte, alors supposé.
  public static func model(chosen: String?, detected: String?,
                           in catalog: Catalog) -> (model: CatalogModel?, isAssumed: Bool) {
    if let model = chosen.flatMap(catalog.model) { return (model, false) }
    let texts = catalog.textModels
    if let detected, let id = ModelDetector.resolve(detected, among: texts.map(\.id)), let model = catalog.model(id) {
      return (model, false)
    }
    guard let newest = texts.first else { return (nil, false) }
    return (newest, true)
  }

  // MARK: Contexte

  /// Le contexte du catalogue : le projet et ce que suit sa fiche (playbook, étape, outils prévus), le modèle, ce qui
  /// est déjà là. L’inventaire ne compte que si la personne a accepté qu’Îlot lise son installation.
  public static func context(project: ProjectCard?, followed: FollowedPlaybook?, catalog: Catalog,
                             chosenModel: String?, detectedModel: String?, readsEnvironment: Bool?,
                             installed: [String: String], marks: CatalogMarks, today: CatalogDay) -> CatalogContext {
    let model = model(chosen: chosenModel, detected: detectedModel, in: catalog)
    return CatalogContext(
      project: project?.name, playbook: followed?.playbook.id, stage: followed?.card.step,
      planned: followed?.stage.map { CatalogContext.plannedIDs(stage: $0, catalog: catalog) } ?? [],
      model: model.model, modelIsAssumed: model.isAssumed,
      presence: CatalogContext.presence(marks: marks, installed: readsEnvironment == true ? installed : [:]),
      marks: marks, today: today)
  }
}

public extension Catalog {
  /// Ce qu’il faut à `ToolMatcher` pour reconnaître chaque fiche.
  var matchTargets: [ToolMatcher.MatchTarget] {
    entries.map { ToolMatcher.MatchTarget(id: $0.id, name: $0.name, signatures: $0.detection) }
  }

  /// Les identifiants de paquet des traces `app:`, sans doublon, triés : les seules applications dont Îlot demande si
  /// elles sont installées.
  var appBundleIDs: [String] {
    Set(entries.flatMap(\.detection).filter { $0.kind == .app }.map(\.name)).sorted()
  }
}

public extension ToolMatcher {
  /// Identifiant de fiche → libellé du premier outil installé (« skill », « plugin »…). Une fiche dont tout est éteint
  /// n’y est pas.
  static func installedLabels(_ matches: [String: Match]) -> [String: String] {
    matches.compactMapValues { $0.installed.first.map(label) }
  }
}
