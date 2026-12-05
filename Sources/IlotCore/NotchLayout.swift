import CoreGraphics

public enum NotchLayout {
  /// Rectangle de l'encoche en coordonnées écran AppKit (origine en bas à gauche).
  /// Les zones auxiliaires se mesurent depuis le bord de l'écran : on ne lit que leurs largeurs,
  /// donc le résultat ne dépend pas de l'origine de l'écran (second écran placé à droite, par exemple).
  public static func notch(screenFrame: CGRect, auxLeft: CGRect?, auxRight: CGRect?, safeTop: CGFloat) -> CGRect {
    if let left = auxLeft, let right = auxRight, safeTop > 0 {
      let width = screenFrame.width - left.width - right.width
      if width > 0 {
        return CGRect(x: screenFrame.minX + left.width, y: screenFrame.maxY - safeTop, width: width, height: safeTop)
      }
    }
    let height: CGFloat = safeTop > 0 ? safeTop : 24
    let width: CGFloat = 185
    return CGRect(x: screenFrame.midX - width / 2, y: screenFrame.maxY - height, width: width, height: height)
  }

  /// Cadre du panneau : centré sur l'encoche, bord supérieur aligné sur le haut de l'écran.
  public static func panelFrame(notch: CGRect, canvas: CGSize) -> CGRect {
    CGRect(x: notch.midX - canvas.width / 2, y: notch.maxY - canvas.height, width: canvas.width, height: canvas.height)
  }

  /// Zones actives de l’îlot en coordonnées écran : la tige, de la largeur de l’encoche, du haut de l’écran jusqu’à la carte
  /// (à travers les épaules), puis la carte. Le reste de la barre des menus laisse toujours passer les clics.
  public static func hitRects(panelFrame: CGRect, metrics: IslandMetrics, notchHeight: CGFloat) -> [CGRect] {
    let top = panelFrame.maxY
    let stemHeight = min(notchHeight + metrics.shoulder, metrics.height)
    var rects = [CGRect(x: panelFrame.midX - metrics.stemWidth / 2, y: top - stemHeight, width: metrics.stemWidth, height: stemHeight)]
    let cardTop = notchHeight + metrics.shoulder
    if metrics.height > cardTop {
      rects.append(CGRect(x: panelFrame.midX - metrics.width / 2, y: top - metrics.height,
                          width: metrics.width, height: metrics.height - cardTop))
    }
    return rects
  }
}
