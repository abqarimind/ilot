import Foundation

/// Le mur de classement : en haut ce qui reste « à classer », puis une bande par niveau d’envie. Il range les outils
/// du catalogue d’après le classement de la personne, et dit ce que donne chaque geste (glisser, ⇧ + flèches).
public struct CatalogBoard: Equatable, Sendable {
  public enum Zone: Hashable, Sendable {
    case tray
    case tier(CatalogTier)

    public static let all: [Zone] = [.tray] + CatalogTier.allCases.map(Zone.tier)
    public var tier: CatalogTier? { if case .tier(let tier) = self { tier } else { nil } }
  }

  /// Les outils du catalogue, dans son ordre.
  public let ids: [String]
  public let ranking: CatalogRanking
  /// Combien d’outils une zone montre à la fois ; les autres attendent derrière « +N » et arrivent quand une place
  /// se libère. Sans limite : tous. `CatalogBoardLayout.board` les calcule pour qu’une zone tienne sur une rangée.
  public let limits: [Zone: Int]
  /// La zone ouverte en grand (un clic sur son « +N ») : elle montre tout, on y range à loisir.
  public let expanded: Zone?

  public init(ids: [String], ranking: CatalogRanking, limits: [Zone: Int] = [:], expanded: Zone? = nil) {
    self.ids = ids
    self.ranking = ranking
    self.limits = limits
    self.expanded = expanded
  }

  /// Les outils d’une zone, dans l’ordre affiché. Un outil classé que le catalogue ne connaît plus n’est pas montré,
  /// mais son rang est gardé.
  public func ids(in zone: Zone) -> [String] {
    let all = all(in: zone)
    guard zone != expanded, let limit = limits[zone] else { return all }
    return Array(all.prefix(max(limit, 0)))
  }

  /// Tous les outils d’une zone, montrés ou derrière « +N ».
  public func all(in zone: Zone) -> [String] {
    switch zone {
    case .tray: ids.filter { ranking.tier(of: $0) == nil }
    case .tier(let tier): ranking.ids(in: tier).filter(ids.contains)
    }
  }

  /// Ceux d’une zone qui attendent derrière « +N ».
  public func hidden(in zone: Zone) -> Int { all(in: zone).count - ids(in: zone).count }

  public func zone(of id: String) -> Zone? {
    guard ids.contains(id) else { return nil }
    return ranking.tier(of: id).map(Zone.tier) ?? .tray
  }

  /// Ce qu’il reste à classer, montré ou non.
  public var pending: Int { all(in: .tray).count }

  /// Le classement une fois l’outil posé dans une zone, à une place parmi les outils affichés. Dans « à classer »,
  /// l’ordre est celui du catalogue : la place n’y compte pas. Dans une bande pleine et repliée, il prend au plus la
  /// dernière place montrée : il ne disparaît jamais derrière « +N » sous la main.
  public func placing(_ id: String, in zone: Zone, at index: Int? = nil) -> CatalogRanking {
    var next = ranking
    guard let tier = zone.tier else {
      next.place(id, in: nil)
      return next
    }
    let known = all(in: zone).filter { $0 != id }
    let stored = ranking.ids(in: tier).filter { $0 != id }
    var index = index
    if zone != expanded, let limit = limits[zone], known.count + 1 > limit {
      index = min(index ?? limit, max(limit - 1, 0))
    }
    let shown = known
    let slot: Int
    if let index, index < shown.count, let anchor = stored.firstIndex(of: shown[max(index, 0)]) {
      slot = anchor
    } else {
      slot = stored.count
    }
    next.place(id, in: tier, at: slot)
    return next
  }

  /// ⇧↑ ou ⇧↓ : l’outil change de zone. En descendant, il arrive en tête de la bande du dessous ; en montant, en
  /// queue de celle du dessus : il garde son rang. Depuis « à classer », il se range à la suite. `nil` au bout.
  public func movingZone(_ id: String, by direction: Int) -> CatalogRanking? {
    guard let zone = zone(of: id), let index = Zone.all.firstIndex(of: zone) else { return nil }
    let target = index + direction
    guard Zone.all.indices.contains(target), direction != 0 else { return nil }
    let head = direction > 0 && zone != .tray
    return placing(id, in: Zone.all[target], at: head ? 0 : nil)
  }

  /// ⇧← ou ⇧→ : l’outil avance ou recule dans sa bande. `nil` au bout, et dans « à classer ».
  public func movingRank(_ id: String, by direction: Int) -> CatalogRanking? {
    guard let zone = zone(of: id), zone != .tray, direction != 0 else { return nil }
    let shown = ids(in: zone)
    guard let index = shown.firstIndex(of: id) else { return nil }
    let target = index + (direction < 0 ? -1 : 1)
    guard shown.indices.contains(target) else { return nil }
    return placing(id, in: zone, at: target)
  }

  /// ← ou → : le voisin dans la zone, dans l’ordre affiché.
  public func sibling(of id: String, by direction: Int) -> String? {
    guard let zone = zone(of: id) else { return nil }
    let shown = ids(in: zone)
    guard let index = shown.firstIndex(of: id) else { return nil }
    let target = index + (direction < 0 ? -1 : 1)
    return shown.indices.contains(target) ? shown[target] : nil
  }

  /// La tuile à sélectionner quand celle-ci quitte « à classer » : la suivante, sinon la précédente.
  public func nextPending(after id: String) -> String? {
    let tray = ids(in: .tray)
    guard let index = tray.firstIndex(of: id) else { return nil }
    return index + 1 < tray.count ? tray[index + 1] : (index > 0 ? tray[index - 1] : nil)
  }
}
