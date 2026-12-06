import Foundation

/// Ce que la personne cherche dans le catalogue.
public struct CatalogQuery: Equatable, Sendable {
  public var text: String
  public var kind: CatalogKind?
  public var category: CatalogCategory?
  /// En slug ; une fiche doit les avoir toutes.
  public var tags: Set<String>
  public var price: CatalogPrice?
  /// Le slug d’un modèle à travers lequel regarder le catalogue : chaque ligne dit alors où en est l’outil face à lui.
  public var lens: String?

  public init(text: String = "", kind: CatalogKind? = nil, category: CatalogCategory? = nil, tags: Set<String> = [],
              price: CatalogPrice? = nil, lens: String? = nil) {
    self.text = text
    self.kind = kind
    self.category = category
    self.tags = tags
    self.price = price
    self.lens = lens
  }

  /// Aucun filtre ni texte (le modèle choisi comme regard ne compte pas).
  public var isEmpty: Bool {
    text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && kind == nil && category == nil && tags.isEmpty
      && price == nil
  }

  /// « Tout voir » : vide le texte et les filtres, garde le regard.
  public mutating func clear() {
    self = CatalogQuery(lens: lens)
  }

  /// Les mots du texte, sans accents ni majuscules.
  var tokens: [String] {
    Playbook.slug(text).split(separator: "-").map(String.init)
  }
}

/// Une ligne de la liste du catalogue.
public struct CatalogRow: Identifiable, Equatable, Sendable {
  public var entry: CatalogEntry
  /// 0 sans texte cherché.
  public var score: Int
  /// Le modèle le plus récent depuis lequel la fiche n’a pas été revue.
  public var pending: CatalogModel?
  /// Où en est l’outil face au modèle choisi comme regard ; `nil` sans regard ou si le modèle est inconnu.
  public var standing: ModelStanding?

  public var id: String { entry.id }
}

/// Recherche et tri du catalogue.
public enum CatalogSearch {
  public static func rows(_ catalog: Catalog, _ query: CatalogQuery) -> [CatalogRow] {
    let tokens = query.tokens
    let lens = query.lens.flatMap(catalog.model)
    let wanted = Set(query.tags.map(Playbook.slug))
    var rows: [CatalogRow] = []
    for entry in catalog.entries where passes(entry, query) && wanted.isSubset(of: entry.tags) {
      guard let score = score(entry, tokens: tokens) else { continue }
      rows.append(CatalogRow(entry: entry, score: score, pending: catalog.pendingReviews(for: entry).first,
                             standing: lens.map { catalog.standing(of: entry, with: $0) }))
    }
    return rows.sorted { lhs, rhs in
      if lhs.score != rhs.score { return lhs.score > rhs.score }
      return comesFirst(lhs.entry, rhs.entry)
    }
  }

  /// Les points d’une fiche pour les mots cherchés ; `nil` si un mot ne correspond à rien. Pour chaque mot, la
  /// meilleure correspondance compte : le nom d’abord, puis les balises, le résumé, et l’avis le plus récent.
  public static func score(_ entry: CatalogEntry, tokens: [String]) -> Int? {
    let name = Playbook.slug(entry.name)
    let nameWords = name.split(separator: "-")
    let summary = Playbook.slug(entry.summary)
    let summaryWords = summary.split(separator: "-")
    let opinion = entry.currentRelevance.map { Playbook.slug($0.text) } ?? ""
    var total = 0
    for token in tokens where !token.isEmpty {
      let points: Int
      if name == token { points = 100 }
      else if name.hasPrefix(token) { points = 80 }
      else if nameWords.contains(where: { $0.hasPrefix(token) }) { points = 70 }
      else if name.contains(token) { points = 60 }
      else if entry.tags.contains(token) { points = 40 }
      else if entry.tags.contains(where: { $0.hasPrefix(token) }) { points = 30 }
      else if summaryWords.contains(where: { $0.hasPrefix(token) }) { points = 15 }
      else if summary.contains(token) { points = 10 }
      else if opinion.contains(token) { points = 5 }
      else { return nil }
      total += points
    }
    return total
  }

  /// Les balises des fiches qui passent les autres filtres (texte, type, catégorie, prix), de la plus fréquente à la
  /// moins fréquente, puis par nom.
  public static func tags(_ catalog: Catalog, _ query: CatalogQuery) -> [(tag: String, count: Int)] {
    let tokens = query.tokens
    var counts: [String: Int] = [:]
    for entry in catalog.entries where passes(entry, query) && score(entry, tokens: tokens) != nil {
      for tag in entry.tags { counts[tag, default: 0] += 1 }
    }
    return counts.map { (tag: $0.key, count: $0.value) }
      .sorted { $0.count != $1.count ? $0.count > $1.count : $0.tag < $1.tag }
  }

  /// Type, catégorie et prix.
  private static func passes(_ entry: CatalogEntry, _ query: CatalogQuery) -> Bool {
    (query.kind == nil || entry.kind == query.kind)
      && (query.category == nil || entry.category == query.category)
      && (query.price == nil || entry.price == query.price)
  }

  /// Départage : le statut, puis l’open source d’abord, puis le nom. Le prix ne trie jamais.
  private static func comesFirst(_ lhs: CatalogEntry, _ rhs: CatalogEntry) -> Bool {
    if lhs.status != rhs.status { return lhs.status < rhs.status }
    let openness = { (entry: CatalogEntry) -> Int in
      switch entry.openSource {
      case true?: 0
      case false?: 1
      case nil: 2
      }
    }
    if openness(lhs) != openness(rhs) { return openness(lhs) < openness(rhs) }
    let order = lhs.name.localizedStandardCompare(rhs.name)
    return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
  }
}
