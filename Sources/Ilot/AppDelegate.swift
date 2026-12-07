import AppKit

/// Relancer Îlot (Finder, Spotlight, Dock) rouvre l’Atelier ; ouvrir une archive `.plbk` (double-clic) l’ouvre sur
/// l’écran d’installation.
final class AppDelegate: NSObject, NSApplicationDelegate {
  private let reopen: () -> Void
  private let open: ([URL]) -> Void
  private let terminate: () -> Void

  init(reopen: @escaping () -> Void, open: @escaping ([URL]) -> Void, terminate: @escaping () -> Void) {
    self.reopen = reopen
    self.open = open
    self.terminate = terminate
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    reopen()
    return false
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    open(urls)
  }

  func applicationWillTerminate(_ notification: Notification) {
    terminate()
  }
}
