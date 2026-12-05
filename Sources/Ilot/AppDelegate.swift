import AppKit

/// Relancer Îlot (Finder, Spotlight, Dock) rouvre l’Atelier.
final class AppDelegate: NSObject, NSApplicationDelegate {
  private let reopen: () -> Void
  private let terminate: () -> Void

  init(reopen: @escaping () -> Void, terminate: @escaping () -> Void) {
    self.reopen = reopen
    self.terminate = terminate
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    reopen()
    return false
  }

  func applicationWillTerminate(_ notification: Notification) {
    terminate()
  }
}
