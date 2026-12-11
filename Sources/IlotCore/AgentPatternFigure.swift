import Foundation

/// Le dessin animé d’un geste d’agents, sur une grille de 48 × 48 : des points (les agents), des traits (le chemin du
/// travail) et un déroulé. `frame(at:)` dit ce qui se voit à un instant ; la vue le dessine sans rien décider.
public struct AgentPatternFigure: Sendable {
  public struct Node: Equatable, Sendable {
    public var id: String
    public var x: Double
    public var y: Double
    /// L’agent qui orchestre : un anneau autour du point.
    public var isLead: Bool
  }

  /// Un morceau de chemin, dans le même vocabulaire qu’un `d` SVG.
  public enum Segment: Equatable, Sendable {
    case move(Double, Double)
    case line(Double, Double)
    case curve(Double, Double, Double, Double, Double, Double)
  }

  public struct Track: Equatable, Sendable {
    public var id: String
    public var segments: [Segment]
    /// La voie non suivie d’un aiguillage : en pointillé, jamais parcourue.
    public var isAlternative = false
    /// Un retour qui ne se dessine pas : seul le grain qui y passe se voit.
    public var isHidden = false
  }

  public enum Event: Equatable, Sendable {
    /// Un agent réfléchit : un anneau tourne autour de lui.
    case think(node: String, at: Double, duration: Double)
    /// Le travail passe d’un agent à l’autre : un grain suit le chemin.
    case move(track: String, at: Double, duration: Double)
    /// L’aiguillage choisit sa voie.
    case decide(at: Double, duration: Double)

    var end: Double {
      switch self {
      case .think(_, let at, let duration), .move(_, let at, let duration), .decide(let at, let duration): at + duration
      }
    }
  }

  /// Ce qui se voit à un instant.
  public struct Frame: Equatable, Sendable {
    /// Les agents qui réfléchissent.
    public var thinking: Set<String>
    /// Les agents qui ont déjà travaillé : le point se remplit.
    public var lit: Set<String>
    /// Les chemins déjà empruntés.
    public var travelled: Set<String>
    /// Les grains en route : le chemin et l’avancée (0 à 1), déjà adoucie.
    public var packets: [Packet]
    /// L’aiguillage tourne ; puis il reste plein.
    public var deciding: Bool
    public var decided: Bool
  }

  public struct Packet: Equatable, Sendable {
    public var track: String
    public var progress: Double
  }

  public var pattern: AgentPattern
  public var nodes: [Node]
  public var tracks: [Track]
  /// Le losange de l’aiguillage, s’il y en a un.
  public var diamond: (x: Double, y: Double)? = nil
  public var events: [Event]

  /// La durée d’un tour, en millisecondes, temps de pause compris.
  public var duration: Double { (events.map(\.end).max() ?? 0) + 260 }

  public func frame(at time: Double) -> Frame {
    var thinking = Set<String>(), lit = Set<String>(), travelled = Set<String>()
    var packets: [Packet] = []
    var deciding = false, decided = false
    for event in events {
      switch event {
      case .think(let node, let at, let duration):
        if time >= at && time < at + duration { thinking.insert(node) }
        if time >= at + duration * 0.35 { lit.insert(node) }
      case .move(let track, let at, let duration):
        if time >= at { travelled.insert(track) }
        if time >= at && time <= at + duration {
          packets.append(Packet(track: track, progress: Self.ease((time - at) / duration)))
        }
      case .decide(let at, let duration):
        deciding = deciding || (time >= at && time < at + duration)
        decided = decided || time >= at + duration * 0.6
      }
    }
    return Frame(thinking: thinking, lit: lit, travelled: travelled, packets: packets, deciding: deciding, decided: decided)
  }

  /// L’image de fin : tout a travaillé, rien ne bouge. C’est aussi l’image figée de « Réduire les animations ».
  public var restingFrame: Frame { frame(at: duration) }

  /// Accélère puis freine : un grain part et arrive en douceur.
  static func ease(_ x: Double) -> Double {
    let x = min(max(x, 0), 1)
    return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
  }
}
