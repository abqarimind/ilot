import Foundation

/// Ce que produit un modèle.
public enum ModelGenre: String, CatalogValue {
  case textCode = "texte-et-code"
  case image
  case video
  case audio
}

/// Ce que l’arrivée d’un modèle change pour un outil.
public enum RelevanceEffect: String, CatalogValue {
  case reinforced = "renforce"
  case unchanged = "inchange"
  /// L’outil reste utile mais s’utilise autrement (par exemple il intègre le modèle).
  case transformed = "transforme"
  case lessUseful = "moins-utile"
  case partlyReplaced = "remplace-en-partie"
  case replaced = "remplace"

  /// Vrai quand l’outil perd de sa place.
  public var isDecline: Bool {
    switch self {
    case .lessUseful, .partlyReplaced, .replaced: true
    case .reinforced, .unchanged, .transformed: false
    }
  }
}

/// Un avis daté et signé sur un outil, section « ## Pertinence » d’une fiche. S’il cite un modèle, c’est la revue de
/// l’outil à l’arrivée de ce modèle.
public struct RelevanceLine: Equatable, Sendable {
  public var date: CatalogDay
  public var author: String
  /// Le slug du modèle cité.
  public var model: String?
  public var effect: RelevanceEffect?
  public var text: String
  /// D’où vient l’avis : toujours en https.
  public var source: URL?
  /// Pourquoi prendre l’outil (`pourquoi:`), en une phrase.
  public var why: String?
  /// Quand s’en passer (`pas si:`), écrit pour suivre « Pas si ».
  public var notIf: String?

  public init(date: CatalogDay, author: String, model: String? = nil, effect: RelevanceEffect? = nil, text: String,
              source: URL? = nil, why: String? = nil, notIf: String? = nil) {
    self.date = date
    self.author = author
    self.model = model
    self.effect = effect
    self.text = text
    self.source = source
    self.why = why
    self.notIf = notIf
  }

  /// La plus récente ; à date égale, la dernière de la liste.
  static func latest(_ lines: [RelevanceLine]) -> RelevanceLine? {
    lines.enumerated().max { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }?.element
  }
}

/// Un modèle marquant (`Catalogue/modeles/<slug>.md`) : son arrivée oblige à revoir les outils de ses domaines.
public struct CatalogModel: Identifiable, Equatable, Sendable {
  public var id: String
  public var name: String
  public var publisher: String
  public var genre: ModelGenre
  public var arrival: CatalogDay
  /// Ce qu’il change, en une phrase.
  public var change: String
  public var categories: [CatalogCategory]
  public var tags: [String]
  public var link: URL?

  public init(id: String, name: String, publisher: String = "", genre: ModelGenre, arrival: CatalogDay,
              change: String = "", categories: [CatalogCategory] = [], tags: [String] = [], link: URL? = nil) {
    self.id = id
    self.name = name
    self.publisher = publisher
    self.genre = genre
    self.arrival = arrival
    self.change = change
    self.categories = categories
    self.tags = tags
    self.link = link
  }
}

/// Où en est un outil face à un modèle.
public enum ModelStanding: Equatable, Sendable {
  /// Quelqu’un a jugé l’outil avec ce modèle : l’avis le plus récent qui le cite.
  case judged(RelevanceLine)
  /// Le modèle concerne l’outil, arrivé après sa dernière vérification, et personne ne l’a encore jugé.
  case pending
  case unaffected
}

/// Ce qu’un modèle change dans le catalogue, groupe par groupe, chaque groupe trié par nom.
public struct ModelDigest: Equatable, Sendable {
  public var model: CatalogModel
  public var reinforced: [CatalogEntry]
  public var transformed: [CatalogEntry]
  /// Moins utiles, remplacés en partie ou remplacés.
  public var receding: [CatalogEntry]
  /// Inchangés, ou jugés sans effet précisé.
  public var unchanged: [CatalogEntry]
  public var pending: [CatalogEntry]
}

/// Les fiches et les modèles marquants, prêts à chercher et à comparer.
public struct Catalog: Equatable, Sendable {
  public var entries: [CatalogEntry]
  /// Du plus récent au plus ancien.
  public var models: [CatalogModel]

  public init(entries: [CatalogEntry], models: [CatalogModel]) {
    self.entries = entries
    self.models = models.sorted {
      $0.arrival != $1.arrival ? $0.arrival > $1.arrival : $0.name.localizedStandardCompare($1.name) == .orderedAscending
    }
  }

  public func model(_ id: String) -> CatalogModel? {
    models.first { $0.id == id }
  }

  public func entry(_ id: String) -> CatalogEntry? {
    entries.first { $0.id == id }
  }

  /// Le modèle touche le domaine de la fiche, ou partage une de ses balises.
  public func concerns(_ model: CatalogModel, _ entry: CatalogEntry) -> Bool {
    if let category = entry.category, model.categories.contains(category) { return true }
    return !Set(model.tags).isDisjoint(with: entry.tags)
  }

  /// Les modèles qui concernent la fiche, arrivés après sa vérification (tous si elle n’a jamais été vérifiée), et
  /// qu’aucun avis de la fiche ne cite ; du plus récent au plus ancien.
  public func pendingReviews(for entry: CatalogEntry) -> [CatalogModel] {
    let cited = Set(entry.relevance.compactMap(\.model))
    return models.filter { model in
      guard concerns(model, entry), !cited.contains(model.id) else { return false }
      guard let verified = entry.verified else { return true }
      return model.arrival > verified
    }
  }

  public func standing(of entry: CatalogEntry, with model: CatalogModel) -> ModelStanding {
    if let line = RelevanceLine.latest(entry.relevance.filter { $0.model == model.id }) { return .judged(line) }
    return pendingReviews(for: entry).contains { $0.id == model.id } ? .pending : .unaffected
  }

  public func digest(_ model: CatalogModel) -> ModelDigest {
    var digest = ModelDigest(model: model, reinforced: [], transformed: [], receding: [], unchanged: [], pending: [])
    for entry in entries {
      switch standing(of: entry, with: model) {
      case .judged(let line):
        switch line.effect {
        case .reinforced?: digest.reinforced.append(entry)
        case .transformed?: digest.transformed.append(entry)
        case let effect? where effect.isDecline: digest.receding.append(entry)
        default: digest.unchanged.append(entry)
        }
      case .pending: digest.pending.append(entry)
      case .unaffected: break
      }
    }
    func byName(_ list: [CatalogEntry]) -> [CatalogEntry] {
      list.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    digest.reinforced = byName(digest.reinforced)
    digest.transformed = byName(digest.transformed)
    digest.receding = byName(digest.receding)
    digest.unchanged = byName(digest.unchanged)
    digest.pending = byName(digest.pending)
    return digest
  }
}
