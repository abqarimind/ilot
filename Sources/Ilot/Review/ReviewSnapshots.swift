#if DEBUG
import AppKit
import IlotCore
import SwiftUI

/// `ILOT_SNAPSHOTS=<dossier>` : ouvre chaque page de l’Atelier avec des données inventées, en clair, en sombre et avec
/// Contraste accru, la capture (`screencapture -l`) dans le dossier, puis quitte. Réglages éphémères ; aucun fichier de
/// l’utilisateur n’est lu ni écrit (DESIGN_SPEC.md § 8).
enum ReviewSnapshots {
  private static let suite = "fr.lerouage.ilot.review-snapshots"

  enum Variant: String, CaseIterable {
    case light = "clair"
    case dark = "sombre"
    case contrast = "contraste"

    var appearance: NSAppearance? {
      switch self {
      case .light: NSAppearance(named: .aqua)
      case .dark: NSAppearance(named: .darkAqua)
      // Les apparences à fort contraste ne se créent pas : clair, et `Signal.forcesHighContrast`.
      case .contrast: NSAppearance(named: .aqua)
      }
    }
  }

  enum Scene: String, CaseIterable {
    case today = "aujourdhui"
    case todayEmpty = "aujourdhui-vide"
    /// En séance, personne n’attend.
    case todayCalm = "aujourdhui-seance"
    /// Deux sessions attendent, hors séance.
    case todayWaiting = "aujourdhui-attente"
    /// La taille minimale de la fenêtre.
    case todayCompact = "aujourdhui-min"
    /// Barre latérale masquée.
    case todayCollapsed = "aujourdhui-replie"
    /// Barre latérale masquée après l’ouverture, comme d’un clic sur son bouton.
    case todayHidden = "aujourdhui-masquee"
    /// Barre latérale rouverte après l’ouverture.
    case todayShown = "aujourdhui-rouverte"
    case projects = "projets"
    case cycles = "projets-cycles"
    case projectsCompact = "projets-min"
    /// Les projets archivés.
    case projectsArchived = "projets-archives"
    case detail = "fiche"
    case detailCompact = "fiche-min"
    /// La fiche, panneau fermé.
    case detailBare = "fiche-sans-panneau"
    /// Le panneau fermé après l’ouverture, comme d’un clic sur son bouton.
    case detailClosing = "fiche-panneau-ferme"
    case week = "semaine"
    /// Une semaine passée : « Cette semaine » apparaît.
    case weekPast = "semaine-passee"
    case settings = "reglages"
  }

  static func run(into folder: String) -> Never {
    let output = URL(fileURLWithPath: folder, isDirectory: true)
    try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    Task { @MainActor in
      // Le temps que l’app s’active : une fenêtre inactive se dessine en gris.
      try? await Task.sleep(for: .milliseconds(300))
      bringToFront()
      try? await Task.sleep(for: .milliseconds(600))
      // `ILOT_SNAPSHOT_ONLY=fiche,semaine` : seulement ces scènes, pour itérer vite.
      let only = ProcessInfo.processInfo.environment["ILOT_SNAPSHOT_ONLY"]?.split(separator: ",").map(String.init)
      for scene in Scene.allCases where only?.contains(scene.rawValue) ?? true {
        // Les réglages : chaque volet, comme si on l’avait regardé en dernier.
        let panes: [SettingsPane?] = scene == .settings ? SettingsPane.allCases : [nil]
        for pane in panes {
          for variant in Variant.allCases {
            await capture(scene, variant, pane: pane, into: output)
          }
        }
      }
      UserDefaults.standard.removePersistentDomain(forName: suite)
      exit(0)
    }
    app.activate()
    app.run()
    exit(0)
  }

  /// Lancée depuis un terminal, l’app n’obtient pas le premier plan (`activate()` est refusé) : Stage Manager range alors
  /// ses fenêtres sur le côté, inclinées. System Events la passe devant.
  private static func bringToFront() {
    let pid = ProcessInfo.processInfo.processIdentifier
    run("/usr/bin/osascript",
        ["-e", "tell application \"System Events\" to set frontmost of (first process whose unix id is \(pid)) to true"])
  }

  private static func run(_ tool: String, _ arguments: [String]) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = arguments
    try? process.run()
    process.waitUntilExit()
  }

  private static func capture(_ scene: Scene, _ variant: Variant, pane: SettingsPane?, into folder: URL) async {
    guard let defaults = UserDefaults(suiteName: suite) else { return }
    defaults.removePersistentDomain(forName: suite)
    if let pane { defaults.set(pane.rawValue, forKey: "settingsPane") }
    let state = makeState(scene, defaults: defaults)
    // Le volet Claude Code se regarde dans son pire état ordinaire : hooks incomplets.
    if pane == .claudeCode { state.hooks = .partial }
    let forced = variant == .contrast
    Signal.forcesHighContrast = forced
    let root: AnyView = scene == .settings
      ? AnyView(SettingsPage(state: state).defaultAppStorage(defaults).environment(\.forcesIncreasedContrast, forced))
      : AnyView(AtelierRoot(state: state).environment(\.forcesIncreasedContrast, forced))
    let hosting = NSHostingController(rootView: root)
    hosting.sizingOptions = []
    let size = scene == .settings ? AtelierWindow.settingsSize
      : [.todayCompact, .projectsCompact, .detailCompact].contains(scene) ? NSSize(width: 900, height: 600)
      : NSSize(width: 1180, height: 760)
    // Comme `AtelierWindow` : fenêtre vide d’abord, contrôleur ensuite (voir CLAUDE.md, pièges).
    let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
    window.contentViewController = hosting
    window.toolbarStyle = .unified
    window.title = "Atelier"
    if scene == .settings { AtelierWindow.styleAsSettings(window) }
    window.isReleasedWhenClosed = false
    window.appearance = variant.appearance
    // Sans l’animation d’ouverture : la capture la prendrait en plein zoom.
    window.animationBehavior = .none
    window.setContentSize(size)
    window.center()
    window.makeKeyAndOrderFront(nil)
    // Repassée devant à chaque capture : une app qui perd le premier plan est rangée de biais par Stage Manager.
    bringToFront()
    try? await Task.sleep(for: .milliseconds(1200))
    // Le geste après l’affichage : le chemin réel du bouton, pas un état posé avant la mise en page.
    if scene == .todayHidden || scene == .todayShown {
      state.sidebarCollapsed.toggle()
      try? await Task.sleep(for: .milliseconds(900))
    }
    if scene == .detailClosing {
      state.showsInspector = false
      try? await Task.sleep(for: .milliseconds(900))
    }
    let file = folder.appendingPathComponent(scene.rawValue + (pane.map { "-" + $0.rawValue } ?? "") + "-\(variant.rawValue).png")
    run("/usr/sbin/screencapture", ["-x", "-o", "-l", String(window.windowNumber), file.path])
    window.close()
  }

  private static func makeState(_ scene: Scene, defaults: UserDefaults) -> AtelierState {
    let fixtures = ReviewFixtures.self
    let state = AtelierState(now: fixtures.now, plannedEnd: fixtures.now.addingTimeInterval(3600), defaults: defaults)
    state.apply(fixtures.inputs(busy: scene != .todayEmpty, running: scene != .todayWaiting,
                                waiting: scene != .todayCalm))
    state.appNames = fixtures.appNames
    state.hooks = .installed
    state.login = .enabled
    switch scene {
    case .today:
      state.dayReview = .ready(fixtures.dayReview, at: fixtures.now.addingTimeInterval(-600))
    case .todayEmpty, .todayCalm, .todayWaiting, .todayCompact, .settings:
      break
    case .todayCollapsed, .todayShown:
      state.sidebarCollapsed = true
    case .todayHidden:
      break
    case .projects, .projectsCompact, .projectsArchived:
      state.place = .projects
      state.showArchived = scene == .projectsArchived
    case .cycles:
      state.place = .projects
      state.projectsLayout = .cycles
    case .detail, .detailCompact, .detailBare, .detailClosing:
      state.showsInspector = scene != .detailBare
      state.place = .projects
      state.projectPath = [fixtures.ruche]
      state.projectReviews[fixtures.ruche] = .ready(fixtures.projectReview, at: fixtures.now.addingTimeInterval(-1200))
    case .week:
      state.place = .week
    case .weekPast:
      state.place = .week
      state.weekOffset = -1
    }
    return state
  }
}
#endif
