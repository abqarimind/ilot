#if DEBUG
import AppKit
import IlotCore

/// Les scènes de l’écran d’installation d’un paquet : la feuille posée sur l’Atelier, capturée seule, puis avec la
/// fenêtre dessous.
extension ReviewSnapshots {
  static func preparePackage(_ scene: Scene, state: AtelierState) {
    let fixtures = ReviewFixtures.self
    state.preferences.readsEnvironment = true
    state.inventoryKeys = fixtures.packageInstalled
    switch scene {
    case .package:
      state.packageInstall = PackageRequest(file: "atelier-fanal.plbk",
                                            content: .ready(fixtures.packageBusy, origin: fixtures.packageOrigin))
    case .packageCalm:
      state.packageInstall = PackageRequest(file: "lettre-du-jeudi.plbk", content: .ready(fixtures.packageCalm, origin: nil))
    case .packageUpdate:
      state.packageInstall = PackageRequest(file: "atelier-fanal.plbk", content: .ready(fixtures.packageBusyNext, origin: nil),
                                            plan: fixtures.packageUpdatePlan)
    case .packageUpToDate:
      state.packageInstall = PackageRequest(file: "lettre-du-jeudi.plbk", content: .ready(fixtures.packageCalm, origin: nil),
                                            plan: fixtures.packageUpToDatePlan)
    default:
      state.packageInstall = PackageRequest(file: "piege.plbk", content: .failed(fixtures.packageRefusal))
    }
  }

  /// La feuille (sur macOS 26, l’image comprend la fenêtre dessous), puis sa suite quand elle défile (`-bas`).
  static func captureSheet(of window: NSWindow, name: String, into folder: URL) async {
    guard let sheet = window.attachedSheet else {
      print("Pas de feuille pour \(name)")
      return
    }
    let capture = { (suffix: String) in
      run("/usr/sbin/screencapture", ["-x", "-o", "-l", String(sheet.windowNumber),
                                      folder.appendingPathComponent(name + suffix + ".png").path])
    }
    capture("")
    guard let scroll = scrollViews(in: sheet.contentView).max(by: { $0.frame.height < $1.frame.height }),
          let total = scroll.documentView?.frame.height, total > scroll.contentView.bounds.height + 1 else { return }
    scroll.contentView.scroll(to: NSPoint(x: 0, y: total - scroll.contentView.bounds.height))
    scroll.reflectScrolledClipView(scroll.contentView)
    try? await Task.sleep(for: .milliseconds(400))
    capture("-bas")
  }

  private static func scrollViews(in view: NSView?) -> [NSScrollView] {
    guard let view else { return [] }
    return ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap { scrollViews(in: $0) }
  }
}
#endif
