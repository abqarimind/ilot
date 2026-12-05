import CoreGraphics
import Foundation

/// Zone de survol qui garde l’ancienne forme le temps que l’îlot se referme à l’écran : on peut le rattraper en vol.
public struct HitZone: Sendable {
  /// Durée du ressort de fermeture, arrondie au-dessus.
  public static let hold: TimeInterval = 0.35
  private var last: [CGRect]?
  private var held: [CGRect] = []
  private var heldUntil: TimeInterval = -.infinity

  public init() {}

  public mutating func zone(for target: [CGRect], now: TimeInterval) -> [CGRect] {
    if let last, !last.allSatisfy({ old in target.contains { $0.contains(old) } }) {
      held = (now < heldUntil ? held : []) + last.filter { !held.contains($0) }
      heldUntil = now + Self.hold
    }
    last = target
    return now < heldUntil ? target + held.filter { !target.contains($0) } : target
  }
}

/// Vitesse du pointeur, en points par seconde, entre les deux derniers échantillons.
public struct PointerSpeed: Sendable {
  private var previous: (point: CGPoint, time: TimeInterval)?

  public init() {}

  public mutating func record(_ point: CGPoint, at time: TimeInterval) -> CGFloat {
    defer { previous = (point, time) }
    guard let previous, time > previous.time else { return 0 }
    return hypot(point.x - previous.point.x, point.y - previous.point.y) / CGFloat(time - previous.time)
  }
}
