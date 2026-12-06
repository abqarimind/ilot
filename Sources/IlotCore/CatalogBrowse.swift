import Foundation

// Ce que les pages du catalogue montrent, décidé ici pour que les vues n’aient qu’à l’afficher : les groupes d’un
// modèle, les balises proposées, les gestes sur la recherche et les symboles neutres.

/// Les quatre groupes de la page d’un modèle, dans leur ordre d’affichage. Les outils inchangés n’y figurent pas :
/// la page dit ce que le modèle a changé.
public enum DigestGroup: CaseIterable, Sendable {
  case reinforced
  case transformed
  case receding
  case pending
}

public extension ModelDigest {
  func entries(in group: DigestGroup) -> [CatalogEntry] {
    switch group {
    case .reinforced: reinforced
    case .transformed: transformed
    case .receding: receding
    case .pending: pending
    }
  }

  /// Les groupes non vides, dans l’ordre.
  var groups: [(group: DigestGroup, entries: [CatalogEntry])] {
    DigestGroup.allCases.map { (group: $0, entries: entries(in: $0)) }.filter { !$0.entries.isEmpty }
  }

  /// Rien de renforcé, transformé, en recul ni à revoir.
  var isEmpty: Bool { groups.isEmpty }
}

public extension CatalogEntry {
  /// Les avis autres que le courant, du plus récent au plus ancien ; à date égale, le dernier écrit d’abord.
  var earlierRelevance: [RelevanceLine] {
    relevance.enumerated()
      .sorted { ($0.element.date, $0.offset) > ($1.element.date, $1.offset) }
      .dropFirst()
      .map(\.element)
  }
}

public extension CatalogQuery {
  /// Un clic sur une balise : la retire si elle est choisie, l’ajoute sinon.
  mutating func toggle(tag: String) {
    let slug = Playbook.slug(tag)
    guard !slug.isEmpty else { return }
    if tags.contains(slug) { tags.remove(slug) } else { tags.insert(slug) }
  }

  /// Depuis une fiche, une balise ramène à la liste filtrée sur elle seule ; le modèle choisi comme regard reste.
  mutating func focus(tag: String) {
    self = CatalogQuery(tags: [Playbook.slug(tag)], lens: lens)
  }
}

public extension CatalogSearch {
  /// Les balises proposées sous les filtres : les `limit` plus fréquentes, puis celles déjà choisies qui n’y sont pas
  /// (on doit toujours pouvoir retirer une balise choisie).
  static func shownTags(_ catalog: Catalog, _ query: CatalogQuery, limit: Int = 8) -> [String] {
    let top = tags(catalog, query).prefix(max(limit, 0)).map(\.tag)
    let chosen = query.tags.map(Playbook.slug).filter { !top.contains($0) }.sorted()
    return top + chosen
  }
}

/// Les symboles SF du catalogue : neutres, ils disent une nature ou une direction, jamais une alerte.
public enum CatalogSymbol {
  public static func kind(_ kind: CatalogKind) -> String {
    switch kind {
    case .skill: "wand.and.stars"
    case .connector: "point.3.connected.trianglepath.dotted"
    case .plugin: "puzzlepiece.extension"
    case .software: "macwindow"
    case .playbook: "list.bullet.rectangle"
    }
  }

  /// Un avis sans effet précisé se lit « inchangé », comme dans le bilan du modèle.
  public static func effect(_ effect: RelevanceEffect?) -> String {
    switch effect ?? .unchanged {
    case .reinforced: "arrow.up.right"
    case .transformed: "arrow.triangle.2.circlepath"
    case .unchanged: "equal"
    case .lessUseful, .partlyReplaced, .replaced: "arrow.down.right"
    }
  }

  /// À revoir.
  public static let pending = "clock"

  /// Rien pour un outil que le modèle ne concerne pas.
  public static func standing(_ standing: ModelStanding) -> String? {
    switch standing {
    case .judged(let line): effect(line.effect)
    case .pending: pending
    case .unaffected: nil
    }
  }

  public static func group(_ group: DigestGroup) -> String {
    switch group {
    case .reinforced: effect(.reinforced)
    case .transformed: effect(.transformed)
    case .receding: effect(.lessUseful)
    case .pending: pending
    }
  }
}
