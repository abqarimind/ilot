import Foundation

/// Les cinq dessins, et leur déroulé en millisecondes. Les durées varient d’un agent à l’autre : en parallèle, ils ne
/// finissent pas ensemble ; l’orchestrateur reprend la main quand le dernier a rendu son travail.
public extension AgentPatternFigure {
  static func figure(for pattern: AgentPattern) -> AgentPatternFigure {
    switch pattern {
    case .chain: return chain
    case .parallel: return parallel
    case .route: return route
    case .orchestrate: return orchestrate
    case .confront: return confront
    }
  }

  private static func node(_ id: String, _ x: Double, _ y: Double, lead: Bool = false) -> Node {
    Node(id: id, x: x, y: y, isLead: lead)
  }

  private static let chain = AgentPatternFigure(
    pattern: .chain,
    nodes: [node("a", 7, 24), node("b", 24, 24), node("c", 41, 24)],
    tracks: [Track(id: "ab", segments: [.move(10.5, 24), .line(20.5, 24)]),
             Track(id: "bc", segments: [.move(27.5, 24), .line(37.5, 24)])],
    events: [.think(node: "a", at: 0, duration: 520), .move(track: "ab", at: 520, duration: 320),
             .think(node: "b", at: 840, duration: 520), .move(track: "bc", at: 1360, duration: 320),
             .think(node: "c", at: 1680, duration: 520)])

  private static let parallel = AgentPatternFigure(
    pattern: .parallel,
    nodes: [node("i", 5, 24), node("w1", 24, 10), node("w2", 24, 24), node("w3", 24, 38), node("o", 43, 24)],
    tracks: [Track(id: "i1", segments: [.move(8.5, 24), .curve(15, 24, 14, 10, 20.5, 10)]),
             Track(id: "i2", segments: [.move(8.5, 24), .line(20.5, 24)]),
             Track(id: "i3", segments: [.move(8.5, 24), .curve(15, 24, 14, 38, 20.5, 38)]),
             Track(id: "o1", segments: [.move(27.5, 10), .curve(34, 10, 33, 24, 39.5, 24)]),
             Track(id: "o2", segments: [.move(27.5, 24), .line(39.5, 24)]),
             Track(id: "o3", segments: [.move(27.5, 38), .curve(34, 38, 33, 24, 39.5, 24)])],
    events: [.think(node: "i", at: 0, duration: 380),
             .move(track: "i1", at: 380, duration: 320), .move(track: "i2", at: 380, duration: 320),
             .move(track: "i3", at: 380, duration: 320),
             .think(node: "w1", at: 700, duration: 760), .think(node: "w2", at: 700, duration: 480),
             .think(node: "w3", at: 700, duration: 980),
             .move(track: "o2", at: 1180, duration: 320), .move(track: "o1", at: 1460, duration: 320),
             .move(track: "o3", at: 1680, duration: 320),
             .think(node: "o", at: 2000, duration: 460)])

  private static let route = AgentPatternFigure(
    pattern: .route,
    nodes: [node("i", 5, 24), node("a", 42, 11), node("b", 42, 37)],
    tracks: [Track(id: "id", segments: [.move(8.5, 24), .line(14, 24)]),
             Track(id: "da", segments: [.move(24, 24), .curve(31, 24, 31, 11, 38.5, 11)]),
             Track(id: "db", segments: [.move(24, 24), .curve(31, 24, 31, 37, 38.5, 37)], isAlternative: true)],
    diamond: (x: 19, y: 24),
    events: [.think(node: "i", at: 0, duration: 460), .move(track: "id", at: 460, duration: 240),
             .decide(at: 700, duration: 520), .move(track: "da", at: 1220, duration: 380),
             .think(node: "a", at: 1600, duration: 520)])

  private static let orchestrate = AgentPatternFigure(
    pattern: .orchestrate,
    nodes: [node("o", 24, 7, lead: true), node("w1", 8, 40), node("w2", 24, 40), node("w3", 40, 40)],
    tracks: [Track(id: "d1", segments: [.move(24, 11), .line(24, 23), .line(8, 23), .line(8, 36.5)]),
             Track(id: "d2", segments: [.move(24, 11), .line(24, 36.5)]),
             Track(id: "d3", segments: [.move(24, 11), .line(24, 23), .line(40, 23), .line(40, 36.5)]),
             Track(id: "u1", segments: [.move(8, 36.5), .line(8, 23), .line(24, 23), .line(24, 11)], isHidden: true),
             Track(id: "u2", segments: [.move(24, 36.5), .line(24, 11)], isHidden: true),
             Track(id: "u3", segments: [.move(40, 36.5), .line(40, 23), .line(24, 23), .line(24, 11)], isHidden: true)],
    events: [.think(node: "o", at: 0, duration: 520),
             .move(track: "d1", at: 520, duration: 360), .move(track: "d2", at: 580, duration: 360),
             .move(track: "d3", at: 640, duration: 360),
             .think(node: "w1", at: 1000, duration: 560), .think(node: "w2", at: 1000, duration: 780),
             .think(node: "w3", at: 1000, duration: 420),
             .move(track: "u3", at: 1420, duration: 360), .move(track: "u1", at: 1560, duration: 360),
             .move(track: "u2", at: 1780, duration: 360),
             .think(node: "o", at: 2140, duration: 480)])

  private static let confront = AgentPatternFigure(
    pattern: .confront,
    nodes: [node("l", 7, 24), node("r", 41, 24)],
    tracks: [Track(id: "top", segments: [.move(10, 21), .curve(16, 11, 32, 11, 38, 21)]),
             Track(id: "bot", segments: [.move(38, 27), .curve(32, 37, 16, 37, 10, 27)])],
    events: [.think(node: "l", at: 0, duration: 480), .move(track: "top", at: 480, duration: 380),
             .think(node: "r", at: 860, duration: 560), .move(track: "bot", at: 1420, duration: 380),
             .think(node: "l", at: 1800, duration: 420), .move(track: "top", at: 2220, duration: 380),
             .think(node: "r", at: 2600, duration: 420)])
}
