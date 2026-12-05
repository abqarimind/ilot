import SwiftUI

/// Forme de l’îlot : une tige de la largeur de l’encoche traverse la barre des menus, puis la carte s’évase en dessous
/// par deux épaules concaves. Dans la bande de la barre des menus, la forme n’est jamais plus large que la tige.
struct NotchShape: Shape {
  var stemWidth: CGFloat
  /// Hauteur de la barre des menus (celle de l’encoche).
  var stemHeight: CGFloat
  var shoulder: CGFloat
  var radius: CGFloat

  /// Coins du haut de la carte, côté extérieur.
  private nonisolated static let cardCorner: CGFloat = 12

  var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
    get { AnimatablePair(AnimatablePair(shoulder, radius), stemWidth) }
    set {
      shoulder = newValue.first.first
      radius = newValue.first.second
      stemWidth = newValue.second
    }
  }

  nonisolated func path(in rect: CGRect) -> Path {
    let stem = min(stemWidth, rect.width)
    let overhang = (rect.width - stem) / 2
    let stemBottom = min(stemHeight, rect.height)
    var path = Path()
    // Pas de carte plus large que la tige (repos, calme) : une simple encoche prolongée.
    guard overhang >= 0.5, rect.height > stemBottom else {
      let bottom = max(0, min(radius, rect.width / 2, rect.height))
      path.move(to: CGPoint(x: rect.minX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
      path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: bottom)
      path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: bottom)
      path.closeSubpath()
      return path
    }
    // L’épaule reste entièrement sous la barre des menus : la carte commence `top` points plus bas.
    let top = max(0, min(shoulder, overhang / 2, (rect.height - stemBottom) / 2))
    let cardTop = rect.minY + stemBottom + top
    let corner = max(0, min(Self.cardCorner, overhang - top))
    let bottom = max(0, min(radius, rect.width / 2, rect.maxY - cardTop - corner))
    let left = rect.midX - stem / 2
    let right = rect.midX + stem / 2
    path.move(to: CGPoint(x: left, y: rect.minY))
    path.addLine(to: CGPoint(x: right, y: rect.minY))
    path.addArc(tangent1End: CGPoint(x: right, y: cardTop), tangent2End: CGPoint(x: rect.maxX, y: cardTop), radius: top)
    path.addArc(tangent1End: CGPoint(x: rect.maxX, y: cardTop), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: corner)
    path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: bottom)
    path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: cardTop), radius: bottom)
    path.addArc(tangent1End: CGPoint(x: rect.minX, y: cardTop), tangent2End: CGPoint(x: left, y: cardTop), radius: corner)
    path.addArc(tangent1End: CGPoint(x: left, y: cardTop), tangent2End: CGPoint(x: left, y: rect.minY), radius: top)
    path.closeSubpath()
    return path
  }
}
