import AppKit
import CoreGraphics
import IlotCore

/// Lecture de la liste des fenêtres visibles : une app est-elle en plein écran sur l’écran à encoche, et la barre des menus
/// est-elle descendue ? Seules les limites et les couches des fenêtres sont lues, jamais leurs noms : aucune permission
/// n’est demandée.
enum MenuBarProbe {
  static func read() -> MenuBarReading {
    guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main,
          let primary = NSScreen.screens.first
    else { return MenuBarReading(fullScreen: false, barShown: false) }
    let raw = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
    let list = (raw as? [[String: Any]]) ?? []
    let bounds = FullScreenDetector.windowListBounds(of: screen.frame, primaryHeight: primary.frame.height)
    return FullScreenDetector.read(windows: FullScreenDetector.windows(from: list), screen: bounds,
                                   band: max(screen.safeAreaInsets.top, 24))
  }
}
