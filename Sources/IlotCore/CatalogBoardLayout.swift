import Foundation

/// Où se pose chaque tuile du mur de classement, pour une largeur donnée. La vue ne fait que dessiner ces cadres : une
/// tuile qui change de place y glisse, et le point sous le pointeur dit la place visée pendant qu’on fait glisser.
public struct CatalogBoardLayout: Equatable, Sendable {
  public enum Metrics {
    public static let tile = CGSize(width: 86, height: 88)
    public static let gapX = 4.0
    public static let gapY = 6.0
    /// Le nom d’une bande, à gauche de ses tuiles.
    public static let label = 104.0
    public static let padding = 10.0
    /// Le titre « À classer », au-dessus des tuiles.
    public static let trayHeader = 22.0
    public static let zoneGap = 10.0
  }

  public struct ZoneFrame: Equatable, Sendable {
    public let zone: CatalogBoard.Zone
    public let frame: CGRect
    /// Là où commencent les tuiles, et combien par rangée.
    public let origin: CGPoint
    public let columns: Int
    public let count: Int
  }

  public let width: Double
  public let zones: [ZoneFrame]
  public let frames: [String: CGRect]
  /// La place de « +N » dans chaque zone où des outils attendent, après ceux qui sont montrés.
  public let moreFrames: [CatalogBoard.Zone: CGRect]
  /// La place de « replier », au bout de la zone ouverte en grand.
  public let lessFrame: CGRect?
  public let height: Double

  public init(board: CatalogBoard, width: Double) {
    self.width = width
    var zones: [ZoneFrame] = []
    var frames: [String: CGRect] = [:]
    var more: [CatalogBoard.Zone: CGRect] = [:]
    var less: CGRect?
    var y = 0.0
    for zone in CatalogBoard.Zone.all {
      let ids = board.ids(in: zone)
      let left = zone == .tray ? Metrics.padding : Metrics.label
      let top = Metrics.padding + (zone == .tray ? Metrics.trayHeader : 0)
      let columns = Self.columns(in: zone, width: width)
      let folds = zone == board.expanded && ids.count > columns
      let extra = board.hidden(in: zone) > 0 || folds ? 1 : 0
      let rows = max(1, (ids.count + extra + columns - 1) / columns)
      let height = top + Double(rows) * Metrics.tile.height + Double(rows - 1) * Metrics.gapY + Metrics.padding
      let origin = CGPoint(x: left, y: y + top)
      for (index, id) in ids.enumerated() {
        frames[id] = Self.slot(index, origin: origin, columns: columns)
      }
      if folds {
        less = Self.slot(ids.count, origin: origin, columns: columns)
      } else if extra == 1 {
        more[zone] = Self.slot(ids.count, origin: origin, columns: columns)
      }
      zones.append(ZoneFrame(zone: zone, frame: CGRect(x: 0, y: y, width: width, height: height), origin: origin,
                             columns: columns, count: ids.count))
      y += height + Metrics.zoneGap
    }
    self.zones = zones
    self.frames = frames
    moreFrames = more
    lessFrame = less
    height = max(0, y - Metrics.zoneGap)
  }

  /// Le mur à cette largeur : chaque zone tient sur une rangée, le reste attend derrière « +N ». La zone ouverte
  /// en grand montre tout.
  public static func board(ids: [String], ranking: CatalogRanking, width: Double,
                           expanded: CatalogBoard.Zone? = nil) -> CatalogBoard {
    let full = CatalogBoard(ids: ids, ranking: ranking)
    var limits: [CatalogBoard.Zone: Int] = [:]
    for zone in CatalogBoard.Zone.all where zone != expanded {
      let columns = columns(in: zone, width: width)
      if full.all(in: zone).count > columns { limits[zone] = max(columns - 1, 1) }
    }
    return CatalogBoard(ids: ids, ranking: ranking, limits: limits, expanded: expanded)
  }

  private static func columns(in zone: CatalogBoard.Zone, width: Double) -> Int {
    let left = zone == .tray ? Metrics.padding : Metrics.label
    let room = max(width - left - Metrics.padding, Metrics.tile.width)
    return max(1, Int((room + Metrics.gapX) / (Metrics.tile.width + Metrics.gapX)))
  }

  private static func slot(_ index: Int, origin: CGPoint, columns: Int) -> CGRect {
    let column = Double(index % columns), row = Double(index / columns)
    return CGRect(x: origin.x + column * (Metrics.tile.width + Metrics.gapX),
                  y: origin.y + row * (Metrics.tile.height + Metrics.gapY),
                  width: Metrics.tile.width, height: Metrics.tile.height)
  }

  /// La zone et la place visées par un point : la zone qui le contient (la plus proche, s’il tombe entre deux), et la
  /// place avant la première tuile dont le milieu est après lui.
  public func target(at point: CGPoint) -> (zone: CatalogBoard.Zone, index: Int)? {
    guard let zone = zones.min(by: { Self.distance(point.y, to: $0.frame) < Self.distance(point.y, to: $1.frame) })
    else { return nil }
    let stepX = Metrics.tile.width + Metrics.gapX, stepY = Metrics.tile.height + Metrics.gapY
    let rows = max(1, (zone.count + zone.columns - 1) / zone.columns)
    let row = min(max(Int((point.y - zone.origin.y) / stepY), 0), rows - 1)
    let column = min(max(Int(((point.x - zone.origin.x) / stepX).rounded()), 0), zone.columns)
    return (zone.zone, min(row * zone.columns + column, zone.count))
  }

  private static func distance(_ y: Double, to frame: CGRect) -> Double {
    y < frame.minY ? frame.minY - y : (y > frame.maxY ? y - frame.maxY : 0)
  }

  /// ↑ ou ↓ : la tuile la plus proche au-dessus ou au-dessous, d’abord par la rangée, puis par l’alignement.
  public func neighbor(of id: String, vertical direction: Int) -> String? {
    guard let from = frames[id], direction != 0 else { return nil }
    let sign = direction < 0 ? -1.0 : 1.0
    var best: (id: String, score: Double)?
    for (other, frame) in frames where other != id {
      let ahead = (frame.midY - from.midY) * sign
      guard ahead > Metrics.tile.height / 2 else { continue }
      let score = ahead * 4 + abs(frame.midX - from.midX)
      if best == nil || score < best!.score || (score == best!.score && other < best!.id) { best = (other, score) }
    }
    return best?.id
  }
}
