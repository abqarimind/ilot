import CoreGraphics
import Foundation

/// Une fenêtre telle que la liste de CoreGraphics la décrit : propriétaire, couche et limites (pas de nom, donc aucune
/// permission d’enregistrement de l’écran n’est nécessaire).
public struct WindowInfo: Equatable, Sendable {
  public var pid: Int32
  public var layer: Int
  /// En coordonnées de la liste des fenêtres : origine en haut à gauche de l’écran principal, y vers le bas.
  public var bounds: CGRect

  public init(pid: Int32, layer: Int, bounds: CGRect) {
    self.pid = pid
    self.layer = layer
    self.bounds = bounds
  }
}

/// Ce que la liste des fenêtres dit de la barre des menus de l’écran à encoche.
public struct MenuBarReading: Equatable, Sendable {
  /// Une app est en plein écran sur ce bureau.
  public var fullScreen: Bool
  /// La barre des menus est descendue (ses icônes sont à l’écran, ou un menu est ouvert).
  public var barShown: Bool

  public init(fullScreen: Bool, barShown: Bool) {
    self.fullScreen = fullScreen
    self.barShown = barShown
  }

  /// Plein écran au repos : la bande de l’encoche est vide, l’îlot peut s’y étendre.
  public var menuBarHidden: Bool { fullScreen && !barShown }
}

/// Barre des menus masquée = une fenêtre de couche 0 couvre tout l’écran à encoche (une app en plein écran sur ce bureau,
/// même quand un panneau flottant d’une autre app a pris le premier plan).
public enum FullScreenDetector {
  /// Lit la sortie de `CGWindowListCopyWindowInfo` ; les entrées incomplètes sont ignorées.
  public static func windows(from list: [[String: Any]]) -> [WindowInfo] {
    list.compactMap { entry in
      guard let pid = (entry[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
            let layer = (entry[kCGWindowLayer as String] as? NSNumber)?.intValue,
            let raw = entry[kCGWindowBounds as String] as? [String: Any],
            let bounds = rect(raw)
      else { return nil }
      return WindowInfo(pid: pid, layer: layer, bounds: bounds)
    }
  }

  /// Vrai si une fenêtre de couche 0 a les limites de l’écran (au point près).
  public static func covers(windows: [WindowInfo], screen: CGRect) -> Bool {
    windows.contains { window in
      window.layer == 0
        && abs(window.bounds.minX - screen.minX) <= 1 && abs(window.bounds.minY - screen.minY) <= 1
        && abs(window.bounds.width - screen.width) <= 1 && abs(window.bounds.height - screen.height) <= 1
    }
  }

  /// Plein écran sur un Mac à encoche : la fenêtre de l’app commence sous la bande de l’encoche (hauteur de la fenêtre
  /// de la barre des menus, couche 24, ou `band` sans elle) et descend jusqu’en bas ; ou elle couvre l’écran entier.
  /// La barre est montrée tant que ses icônes (couche 25) sont dans la bande, ou qu’un menu (couche 101) est ouvert :
  /// en plein écran elles quittent l’écran, et reviennent quand le pointeur fait descendre la barre.
  public static func read(windows: [WindowInfo], screen: CGRect, band: CGFloat) -> MenuBarReading {
    let menuBar = windows.first { window in
      window.layer == 24 && abs(window.bounds.minY - screen.minY) <= 1 && abs(window.bounds.minX - screen.minX) <= 1
        && abs(window.bounds.width - screen.width) <= 1
    }
    let top = max(band, menuBar?.bounds.height ?? band)
    let belowBand = windows.contains { window in
      let bounds = window.bounds
      return window.layer == 0
        && abs(bounds.minX - screen.minX) <= 1 && abs(bounds.width - screen.width) <= 1
        && abs(bounds.maxY - screen.maxY) <= 1
        && bounds.minY >= screen.minY - 1 && bounds.minY - screen.minY <= top + 1
    }
    let bandRect = CGRect(x: screen.minX, y: screen.minY, width: screen.width, height: top + 1)
    let barShown = windows.contains { window in
      (window.layer == 25 && window.bounds.intersects(bandRect) && window.bounds.height <= top + 2)
        || (window.layer == 101 && window.bounds.intersects(screen))
    }
    return MenuBarReading(fullScreen: belowBand || covers(windows: windows, screen: screen), barShown: barShown)
  }

  /// Cadre d’un écran AppKit (origine en bas à gauche de l’écran principal) en coordonnées de la liste des fenêtres.
  public static func windowListBounds(of screenFrame: CGRect, primaryHeight: CGFloat) -> CGRect {
    CGRect(x: screenFrame.minX, y: primaryHeight - screenFrame.maxY, width: screenFrame.width, height: screenFrame.height)
  }

  private static func rect(_ raw: [String: Any]) -> CGRect? {
    func number(_ key: String) -> CGFloat? { (raw[key] as? NSNumber).map { CGFloat($0.doubleValue) } }
    guard let x = number("X"), let y = number("Y"), let width = number("Width"), let height = number("Height") else { return nil }
    return CGRect(x: x, y: y, width: width, height: height)
  }
}
