import CoreGraphics
import Foundation
import Synchronization
import Testing
@testable import IlotCore

private let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)

private func window(pid: Int32, layer: Int, x: Double = 0, y: Double = 0, width: Double, height: Double) -> [String: Any] {
  ["kCGWindowOwnerPID": NSNumber(value: pid), "kCGWindowLayer": NSNumber(value: layer),
   "kCGWindowBounds": ["X": x, "Y": y, "Width": width, "Height": height]]
}

@Test func `window list entries are read without names`() {
  let list: [[String: Any]] = [
    window(pid: 42, layer: 0, width: 1512, height: 982),
    ["kCGWindowOwnerPID": NSNumber(value: 7)],
    window(pid: 9, layer: 25, x: 10, y: 0, width: 30, height: 24),
  ]
  #expect(FullScreenDetector.windows(from: list) == [
    WindowInfo(pid: 42, layer: 0, bounds: CGRect(x: 0, y: 0, width: 1512, height: 982)),
    WindowInfo(pid: 9, layer: 25, bounds: CGRect(x: 10, y: 0, width: 30, height: 24)),
  ])
}

@Test func `the menu bar is hidden by any window covering the notched screen`() {
  let full = WindowInfo(pid: 42, layer: 0, bounds: screen)
  let zoomed = WindowInfo(pid: 42, layer: 0, bounds: CGRect(x: 0, y: 32, width: 1512, height: 870))
  let overlay = WindowInfo(pid: 42, layer: 25, bounds: screen)
  // Une app en plein écran qui n’est pas au premier plan (un panneau flottant a pris la main) cache toujours la barre.
  let other = WindowInfo(pid: 7, layer: 0, bounds: screen)
  #expect(FullScreenDetector.covers(windows: [zoomed, full], screen: screen))
  #expect(!FullScreenDetector.covers(windows: [zoomed], screen: screen))
  #expect(!FullScreenDetector.covers(windows: [overlay], screen: screen))
  #expect(FullScreenDetector.covers(windows: [other], screen: screen))
  #expect(!FullScreenDetector.covers(windows: [], screen: screen))
  // Arrondis de la conversion : un demi-point d’écart reste plein écran.
  let rounded = WindowInfo(pid: 42, layer: 0, bounds: CGRect(x: 0, y: 0.5, width: 1512, height: 981.5))
  #expect(FullScreenDetector.covers(windows: [rounded], screen: screen))
}

// Relevés réels (MacBook à encoche, 4 déc. 2026) : la barre des menus fait 33 pt de haut ; en plein écran, la fenêtre de
// l’app commence sous la bande de l’encoche et les icônes de la barre des menus (couche 25) quittent l’écran.
private let menuBarWindow = WindowInfo(pid: 1, layer: 24, bounds: CGRect(x: 0, y: 0, width: 1512, height: 33))
private let statusItem = WindowInfo(pid: 2, layer: 25, bounds: CGRect(x: 1376, y: 0, width: 138, height: 33))
private let fullScreenApp = WindowInfo(pid: 42, layer: 0, bounds: CGRect(x: 0, y: 33, width: 1512, height: 949))

@Test func `a full screen app below the notch band hides the menu bar`() {
  let reading = FullScreenDetector.read(windows: [menuBarWindow, fullScreenApp], screen: screen, band: 32)
  #expect(reading == MenuBarReading(fullScreen: true, barShown: false))
  #expect(reading.menuBarHidden)
}

@Test func `the menu bar shown over a full screen app keeps the island below it`() {
  // Pointeur en haut de l’écran : la barre descend, ses icônes reviennent.
  let shown = FullScreenDetector.read(windows: [menuBarWindow, statusItem, fullScreenApp], screen: screen, band: 32)
  #expect(shown == MenuBarReading(fullScreen: true, barShown: true))
  #expect(!shown.menuBarHidden)
  // Un menu ouvert garde aussi la barre.
  let menu = WindowInfo(pid: 3, layer: 101, bounds: CGRect(x: 40, y: 33, width: 220, height: 300))
  #expect(!FullScreenDetector.read(windows: [menuBarWindow, menu, fullScreenApp], screen: screen, band: 32).menuBarHidden)
}

@Test func `a zoomed window is not full screen while the menu bar shows`() {
  // Fenêtre agrandie, Dock masqué : mêmes limites qu’un plein écran, mais les icônes de la barre sont là.
  let zoomed = WindowInfo(pid: 42, layer: 0, bounds: CGRect(x: 0, y: 33, width: 1512, height: 949))
  #expect(!FullScreenDetector.read(windows: [menuBarWindow, statusItem, zoomed], screen: screen, band: 32).menuBarHidden)
  // Fenêtre agrandie au-dessus du Dock : pas de plein écran du tout.
  let docked = WindowInfo(pid: 42, layer: 0, bounds: CGRect(x: 0, y: 33, width: 1512, height: 872))
  #expect(FullScreenDetector.read(windows: [menuBarWindow, docked], screen: screen, band: 32)
    == MenuBarReading(fullScreen: false, barShown: false))
  // Fenêtre qui descend de plus haut que la bande : ce n’est pas la forme d’un plein écran.
  let tall = WindowInfo(pid: 42, layer: 0, bounds: CGRect(x: 0, y: 80, width: 1512, height: 902))
  #expect(!FullScreenDetector.read(windows: [menuBarWindow, tall], screen: screen, band: 32).fullScreen)
}

@Test func `the band falls back to the notch height without a menu bar window`() {
  let below = WindowInfo(pid: 42, layer: 0, bounds: CGRect(x: 0, y: 32, width: 1512, height: 950))
  #expect(FullScreenDetector.read(windows: [below], screen: screen, band: 32).menuBarHidden)
  // Une app qui couvre tout l’écran, encoche comprise, reste un plein écran.
  #expect(FullScreenDetector.read(windows: [WindowInfo(pid: 42, layer: 0, bounds: screen)], screen: screen, band: 32).menuBarHidden)
}

@Test func `status items of another screen do not count`() {
  let elsewhere = WindowInfo(pid: 2, layer: 25, bounds: CGRect(x: 1600, y: 0, width: 40, height: 24))
  #expect(FullScreenDetector.read(windows: [menuBarWindow, elsewhere, fullScreenApp], screen: screen, band: 32).menuBarHidden)
}

@Test func `screen frames convert to window list coordinates`() {
  // Écran principal : même rectangle.
  #expect(FullScreenDetector.windowListBounds(of: screen, primaryHeight: 982) == screen)
  // Second écran au-dessus du principal, décalé à droite.
  let above = CGRect(x: 200, y: 982, width: 1920, height: 1080)
  #expect(FullScreenDetector.windowListBounds(of: above, primaryHeight: 982) == CGRect(x: 200, y: -1080, width: 1920, height: 1080))
}

@Test func `the notifier calls osascript with escaped text`() {
  let calls = Mutex<[(String, [String])]>([])
  let notifier = OsascriptNotifier { url, arguments in calls.withLock { $0.append((url.path, arguments)) } }
  notifier.notify(title: "Limites réinitialisées", body: "Dis \"bonjour\" \\ vite\nà tous")
  let recorded = calls.withLock { $0 }
  #expect(recorded.count == 1)
  #expect(recorded.first?.0 == "/usr/bin/osascript")
  #expect(recorded.first?.1 == ["-e", #"display notification "Dis \"bonjour\" \\ vite à tous" with title "Limites réinitialisées""#])
}
