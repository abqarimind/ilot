#if DEBUG
import AppKit

/// Les outils du banc de captures : passer l’app devant, lancer un outil du système, trouver la zone de défilement.
extension ReviewSnapshots {
  /// Lancée depuis un terminal, l’app n’obtient pas le premier plan (`activate()` est refusé) : Stage Manager range alors
  /// ses fenêtres sur le côté, inclinées. System Events la passe devant.
  static func bringToFront() {
    let pid = ProcessInfo.processInfo.processIdentifier
    run("/usr/bin/osascript",
        ["-e", "tell application \"System Events\" to set frontmost of (first process whose unix id is \(pid)) to true"])
  }

  static func run(_ tool: String, _ arguments: [String]) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = arguments
    try? process.run()
    process.waitUntilExit()
  }

  /// La zone de défilement de la page (la plus grande de la fenêtre).
  static func largestScrollView(in view: NSView?) -> NSScrollView? {
    guard let view else { return nil }
    var found = (view as? NSScrollView).map { [$0] } ?? []
    for child in view.subviews { if let inner = largestScrollView(in: child) { found.append(inner) } }
    return found.max { $0.frame.height * $0.frame.width < $1.frame.height * $1.frame.width }
  }
}
#endif
