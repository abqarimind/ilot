import Foundation

/// Une bande du mur de classement, de ce qu’on veut le plus à ce qui laisse froid.
public enum CatalogTier: String, Codable, CaseIterable, Sendable {
  case want
  case useful
  case maybe
  case meh
}

/// Pourquoi ce choix, d’un mot.
public enum RankingReason: String, Codable, CaseIterable, Sendable {
  case now
  case later
  case client
  case hype
}

/// Le classement que la personne fait des outils du catalogue : une bande par outil, et un ordre dans la bande (en
/// tête, ce qu’elle veut le plus). C’est son avis : il reste chez elle, dans `catalogue-tri.json`, jamais dans un
/// registre public.
///
/// ```json
/// { "bandes": { "want": ["context7", "pinceau"] }, "raisons": { "pinceau": "client" } }
/// ```
///
/// Lecture tolérante : une bande ou une raison inconnue est ignorée, un outil cité deux fois ne compte qu’une fois,
/// un fichier illisible est mis de côté.
public struct CatalogRanking: Equatable, Sendable {
  private var order: [CatalogTier: [String]]
  public private(set) var reasons: [String: RankingReason]

  public init(tiers: [CatalogTier: [String]] = [:], reasons: [String: RankingReason] = [:]) {
    var seen = Set<String>()
    var order: [CatalogTier: [String]] = [:]
    for tier in CatalogTier.allCases {
      order[tier] = (tiers[tier] ?? []).filter { seen.insert($0).inserted }
    }
    self.order = order
    self.reasons = reasons
  }

  public func ids(in tier: CatalogTier) -> [String] { order[tier] ?? [] }

  public func tier(of id: String) -> CatalogTier? {
    CatalogTier.allCases.first { ids(in: $0).contains(id) }
  }

  public var isEmpty: Bool { order.values.allSatisfy(\.isEmpty) }

  /// Range un outil dans une bande, à une place (à la fin sans `index`) ; `nil` le remet « à classer ».
  public mutating func place(_ id: String, in tier: CatalogTier?, at index: Int? = nil) {
    for key in CatalogTier.allCases { order[key]?.removeAll { $0 == id } }
    guard let tier else { return }
    var list = ids(in: tier)
    list.insert(id, at: min(max(index ?? list.count, 0), list.count))
    order[tier] = list
  }

  public mutating func setReason(_ reason: RankingReason?, for id: String) {
    reasons[id] = reason
  }
}

extension CatalogRanking: Codable {
  private enum CodingKeys: String, CodingKey {
    case tiers = "bandes"
    case reasons = "raisons"
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let rawTiers = (try? container.decodeIfPresent([String: [String]].self, forKey: .tiers)) ?? [:]
    let rawReasons = (try? container.decodeIfPresent([String: String].self, forKey: .reasons)) ?? [:]
    var tiers: [CatalogTier: [String]] = [:]
    for (key, ids) in rawTiers { if let tier = CatalogTier(rawValue: key) { tiers[tier] = ids } }
    self.init(tiers: tiers, reasons: rawReasons.compactMapValues(RankingReason.init(rawValue:)))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    var tiers: [String: [String]] = [:]
    for tier in CatalogTier.allCases where !ids(in: tier).isEmpty { tiers[tier.rawValue] = ids(in: tier) }
    try container.encode(tiers, forKey: .tiers)
    var kept: [String: String] = [:]
    for (id, reason) in reasons { kept[id] = reason.rawValue }
    try container.encode(kept, forKey: .reasons)
  }

  /// Aucun classement si le fichier manque ; un fichier illisible est mis de côté, jamais écrasé.
  public static func load(from url: URL) -> CatalogRanking {
    guard let data = try? Data(contentsOf: url) else { return CatalogRanking() }
    do {
      return try JSONDecoder().decode(CatalogRanking.self, from: data)
    } catch {
      IlotFiles.moveAside(url)
      return CatalogRanking()
    }
  }

  public func save(to url: URL) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try encoder.encode(self).write(to: url, options: .atomic)
  }
}
