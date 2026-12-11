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
        // `ILOT_SNAPSHOT_PANE=base` : un seul volet des réglages.
        let pane = ProcessInfo.processInfo.environment["ILOT_SNAPSHOT_PANE"].flatMap(SettingsPane.init(rawValue:))
        let panes: [SettingsPane?] = scene == .settings ? pane.map { [$0] } ?? SettingsPane.allCases : [nil]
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

  static func run(_ tool: String, _ arguments: [String]) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = arguments
    try? process.run()
    process.waitUntilExit()
  }

  private static func capture(_ scene: Scene, _ variant: Variant, pane: SettingsPane?, into folder: URL) async {
    guard let defaults = UserDefaults(suiteName: suite) else { return }
    defaults.removePersistentDomain(forName: suite)
    if let pane { defaults.set(pane.rawValue, forKey: SettingsPage.paneKey) }
    if scene.isSettings, pane == nil { defaults.set(SettingsPane.base.rawValue, forKey: SettingsPage.paneKey) }
    let state = makeState(scene, defaults: defaults)
    // Le volet Claude Code se regarde dans son pire état ordinaire : hooks incomplets.
    if pane == .claudeCode { state.hooks = .partial }
    let forced = variant == .contrast
    Signal.forcesHighContrast = forced
    let root: AnyView = scene.isSettings
      ? AnyView(SettingsPage(state: state).defaultAppStorage(defaults).environment(\.forcesIncreasedContrast, forced))
      : AnyView(AtelierRoot(state: state).environment(\.forcesIncreasedContrast, forced))
    let hosting = NSHostingController(rootView: root)
    hosting.sizingOptions = []
    let size = scene.isSettings ? AtelierWindow.settingsSize
      : [.todayCompact, .todayCrowdedCompact, .projectsCompact, .detailCompact, .guidesCompact, .guidePlaybooksCompact, .catalogueCompact,
         .catalogueNoProject].contains(scene)
        ? NSSize(width: 900, height: 600)
      : NSSize(width: 1180, height: 760)
    // Comme `AtelierWindow` : fenêtre vide d’abord, contrôleur ensuite (voir CLAUDE.md, pièges).
    let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
    window.contentViewController = hosting
    window.toolbarStyle = .unified
    window.title = "Atelier"
    if scene.isSettings { AtelierWindow.styleAsSettings(window) }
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
    if scene == .todayOpenProject, case .openProject(let root) = state.attention.entries.first?.action {
      state.open(project: root)
      try? await Task.sleep(for: .milliseconds(900))
    }
    if scene == .detailClosing {
      state.showsInspector = false
      try? await Task.sleep(for: .milliseconds(900))
    }
    let name = scene.rawValue + (pane.map { "-" + $0.rawValue } ?? "") + "-\(variant.rawValue)"
    if scene.isSheet {
      await captureSheet(of: window, name: name, into: folder)
      window.close()
      return
    }
    run("/usr/sbin/screencapture", ["-x", "-o", "-l", String(window.windowNumber), folder.appendingPathComponent(name + ".png").path])
    // `ILOT_SNAPSHOT_SCROLL=1` : la suite d’une page longue (un guide), une capture par hauteur de fenêtre.
    if ProcessInfo.processInfo.environment["ILOT_SNAPSHOT_SCROLL"] != nil, let scroll = largestScrollView(in: window.contentView) {
      let visible = scroll.contentView.bounds.height
      let total = scroll.documentView?.frame.height ?? 0
      var page = 2
      var offset = visible - 80
      while offset < total - 1, page <= 6 {
        scroll.contentView.scroll(to: NSPoint(x: 0, y: min(offset, total - visible)))
        scroll.reflectScrolledClipView(scroll.contentView)
        try? await Task.sleep(for: .milliseconds(400))
        run("/usr/sbin/screencapture", ["-x", "-o", "-l", String(window.windowNumber),
                                        folder.appendingPathComponent(name + "-\(page).png").path])
        offset += visible - 80
        page += 1
      }
    }
    window.close()
  }

  /// La zone de défilement de la page (la plus grande de la fenêtre).
  private static func largestScrollView(in view: NSView?) -> NSScrollView? {
    guard let view else { return nil }
    var found = (view as? NSScrollView).map { [$0] } ?? []
    for child in view.subviews { if let inner = largestScrollView(in: child) { found.append(inner) } }
    return found.max { $0.frame.height * $0.frame.width < $1.frame.height * $1.frame.width }
  }

  private static func makeState(_ scene: Scene, defaults: UserDefaults) -> AtelierState {
    let fixtures = ReviewFixtures.self
    let state = AtelierState(now: fixtures.now, plannedEnd: fixtures.now.addingTimeInterval(3600), defaults: defaults)
    state.apply([.todayReport, .todayOpenProject].contains(scene) ? fixtures.attentionLoopInputs()
      : scene == .todayNoLoop ? fixtures.attentionInputs()
      : scene.showsLoops ? fixtures.loopInputs()
      : fixtures.inputs(busy: scene != .todayEmpty, running: scene != .todayWaiting, waiting: scene != .todayCalm,
                        crowded: scene.isCrowded, cards: cards(scene)))
    state.appNames = fixtures.appNames
    state.hooks = .installed
    state.login = .enabled
    state.catalog = fixtures.catalog
    // Les logos sont des marques : aucun dans le dépôt. `ILOT_SNAPSHOT_LOGOS` désigne un dossier de logos nommés
    // d’après l’identifiant des fiches inventées (`pinceau.png`) ; sans lui, les fiches gardent leur symbole.
    if let folder = ProcessInfo.processInfo.environment["ILOT_SNAPSHOT_LOGOS"] {
      let shelf = LogoShelf(folders: [URL(fileURLWithPath: folder, isDirectory: true)])
      state.catalogLogos = fixtures.catalog.entries.reduce(into: [:]) { logos, entry in
        if let url = shelf.file(for: entry.id), let image = NSImage(contentsOf: url) { logos[entry.id] = image }
      }
    }
    state.playbooks = Playbook.defaults + [fixtures.edition, fixtures.letter, fixtures.routine]
    switch scene {
    case .today:
      state.dayReview = .ready(fixtures.dayReview, at: fixtures.now.addingTimeInterval(-600))
    case .settings:
      // Réglages › Playbooks : un paquet installé et ses skills, l’une déjà copiée dans Claude Code.
      state.playbooks.append(fixtures.packageCalm.playbook)
      state.packageSkills = fixtures.packageSkills
      state.skillCopies = fixtures.skillCopies
      state.base.summary = fixtures.baseSummary
      // Et la ligne de retour d’un export en plugin, sous ce paquet.
      state.exportOutcome = fixtures.exportOutcome
    case .settingsNoBase:
      break
    case .settingsBasePaused:
      state.base.summary = fixtures.basePaused
    case .todayEmpty, .todayCalm, .todayWaiting, .todayCompact, .todayNoLoop, .todayCrowded, .todayCrowdedCompact:
      break
    case .todayProbe:
      state.threadProbe = fixtures.at(fixtures.today, 14, 25)
    case .todayUnfolded:
      state.openEpisodes = Set(state.episodes.filter { $0.project == fixtures.site && $0.events.count > 1 }.prefix(1).map(\.id))
    case .todayReport, .todayOpenProject:
      state.morningReport = fixtures.morningReport(state)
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
    case .detailVerdicts, .detailToFix, .detailTools:
      state.place = .projects
      state.projectPath = [scene == .detailToFix ? fixtures.sel : fixtures.lune]
    case .week:
      state.place = .week
    case .weekPast:
      state.place = .week
      state.weekOffset = -1
    case .guides, .guidesCompact:
      state.open(guide: nil)
    case .guideStart: state.open(guide: .start)
    case .guideIsland: state.open(guide: .island)
    case .guidePlaybooks, .guidePlaybooksCompact: state.open(guide: .playbooks)
    case .guideProjects: state.open(guide: .projects)
    case .guideWriting: state.open(guide: .writing)
    case .guideSharing: state.open(guide: .sharing)
    case .guideBase: state.open(guide: .base)
    case .guideLoops: state.open(guide: .loops)
    case .catalogue, .catalogueCompact: state.open(catalog: nil)
    case .catalogueLens:
      state.open(catalog: nil)
      state.preferences.catalogModel = fixtures.catalogModel
      state.catalogShowsAll = true
    case .catalogueSearch:
      state.open(catalog: nil)
      state.catalogQuery.text = "aquarelle"
    case .catalogueEntry: state.open(catalog: .entry("ardoise-mcp"))
    case .catalogueSort:
      state.open(catalog: .sort)
      let ids = state.catalog.entries.map(\.id)
      state.catalogRanking = CatalogRanking(tiers: [.want: Array(ids.prefix(8)), .useful: Array(ids.dropFirst(8).prefix(1))],
                                            reasons: ids.first.map { [$0: .now] } ?? [:])
    case .catalogueModel: state.open(catalog: .model("modele-texte-x"))
    case .catalogueShelf, .catalogueCard, .catalogueKit:
      state.open(catalog: scene == .catalogueCard ? .entry("pinceau") : nil)
      // La trousse se regarde depuis Herbier, au déploiement : rien n’y est conseillé, elle vient juste dessous.
      state.catalogProjectID = scene == .catalogueKit ? fixtures.herbier : fixtures.ruche
      state.preferences.catalogModel = fixtures.catalogModel
      state.preferences.readsEnvironment = true
      state.catalogMarks = fixtures.catalogMarks
      state.inventoryMatches = scene == .catalogueKit ? fixtures.inventory : ["ardoise-mcp": "serveur MCP"]
      state.inventoryUnreadable = scene == .catalogueKit
    case .package, .packageCalm, .packageError, .packageUpdate, .packageUpToDate:
      preparePackage(scene, state: state)
    case .poster, .posterStage, .posterWide:
      preparePoster(scene, state: state)
    case .loopBlocked, .loopLate, .loopSilent, .loopNoLesson, .loopFine, .loopLesson, .loopProjects, .loopCycles:
      prepareLoops(scene, state: state)
    case .catalogueNoProject, .catalogueInvite:
      state.open(catalog: nil)
      state.preferences.readsEnvironment = scene == .catalogueNoProject ? false : nil
      state.catalogMarks = fixtures.catalogMarks
    }
    return state
  }

  /// Les fiches de la scène : la revue Lune à l’impression pour ses outils ; aucun playbook sans projet à conseiller.
  private static func cards(_ scene: Scene) -> [ProjectCard] {
    switch scene {
    case .detailTools: ReviewFixtures.cardsAtPrint
    case .catalogueNoProject: ReviewFixtures.cards.map { card in
      var bare = card
      bare.playbook = nil
      bare.step = nil
      return bare
    }
    default: ReviewFixtures.cards
    }
  }
}
#endif
