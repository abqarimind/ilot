import AppKit
import IlotCore
import SwiftUI

/// La fenêtre de l’Atelier, et sa fenêtre « Réglages » (⌘,). Ouverte, l’app passe en `.regular` (icône dans le Dock,
/// menus de l’app) ; toutes deux fermées, elle redevient discrète (`.accessory`) et l’îlot continue.
final class AtelierWindow: NSObject, NSWindowDelegate, NSMenuItemValidation {
  let controller: AtelierController
  private var window: NSWindow?
  private var settingsWindow: NSWindow?

  init(controller: AtelierController) {
    self.controller = controller
    super.init()
    controller.presentAtelier = { [weak self] in self?.show() }
    controller.presentSettings = { [weak self] in self?.showSettings() }
  }

  var isOpen: Bool { window?.isVisible ?? false }
  private var state: AtelierState { controller.state }

  /// Au lancement : les projets sont cherchés tout de suite, fenêtre ouverte ou non ; les réponses de l’IA de plus de
  /// 30 jours sont effacées.
  func prepare() {
    controller.discover()
    controller.pruneAICache()
  }

  /// Ouvre la fenêtre et la met devant. Sans animation : geste fréquent, souvent au clavier.
  func show() {
    let window = self.window ?? makeWindow()
    self.window = window
    bringForward(window)
    controller.activate()
  }

  /// Des fichiers ouverts depuis le Finder : l’Atelier vient devant, sur l’écran d’installation du premier paquet.
  /// L’app est discrète (`LSUIElement`) : `show()` la passe en `.regular` et l’active.
  func openPackages(_ urls: [URL]) {
    guard let url = urls.first(where: { $0.pathExtension.lowercased() == "plbk" }) ?? urls.first else { return }
    show()
    controller.openPackage(url)
  }

  /// ⌃⌥A : ouvre l’Atelier, ou le ferme s’il est déjà devant (lui, une de ses feuilles ou un de ses popovers).
  func toggle() {
    if let window, isInFront(window) {
      // `performClose` serait refusé (bip) avec une feuille ouverte : on la termine, puis on ferme.
      if let sheet = window.attachedSheet { window.endSheet(sheet) }
      window.close()
    } else {
      show()
    }
  }

  /// ⌘, : la fenêtre « Réglages ».
  @objc func showSettings() {
    let window = settingsWindow ?? makeSettingsWindow()
    settingsWindow = window
    // Les feuilles des réglages (choisir une app de travail) s’attachent à cette fenêtre.
    controller.window = window
    bringForward(window)
  }

  private func bringForward(_ window: NSWindow) {
    NSApp.setActivationPolicy(.regular)
    if NSApp.isHidden { NSApp.unhide(nil) }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate()
  }

  private func isInFront(_ window: NSWindow) -> Bool {
    guard NSApp.isActive, window.isVisible else { return false }
    var candidate = NSApp.keyWindow
    while let current = candidate {
      if current === window { return true }
      candidate = current.sheetParent ?? current.parent
    }
    return false
  }

  /// Saisies en cours enregistrées (l’app quitte, fenêtre ouverte).
  func commitEdits() {
    state.commitPendingEdits()
  }

  func windowDidBecomeKey(_ notification: Notification) {
    guard (notification.object as? NSWindow) === window else { return }
    controller.windowDidActivate()
  }

  func windowWillClose(_ notification: Notification) {
    let closing = notification.object as? NSWindow
    if closing === window {
      state.commitPendingEdits()
      controller.deactivate()
    }
    if closing === settingsWindow { controller.window = nil }
    let others = [window, settingsWindow].compactMap { $0 }.filter { $0 !== closing && $0.isVisible }
    guard others.isEmpty else { return }
    NSApp.setActivationPolicy(.accessory)
    // Sans fenêtre, une app `.accessory` resterait active et les frappes n’iraient nulle part : au tour suivant de
    // la boucle, on la masque pour rendre le clavier à l’app d’avant (l’îlot, lui, ne se masque pas).
    DispatchQueue.main.async {
      let visible = [self.window, self.settingsWindow].contains { $0?.isVisible ?? false }
      if NSApp.isActive, !visible { NSApp.hide(nil) }
    }
  }

  private func makeWindow() -> NSWindow {
    // Le contrôleur SwiftUI gère le titre et la barre d’outils de la fenêtre (`navigationTitle`, `.toolbar`).
    let hosting = NSHostingController(rootView: AtelierRoot(state: state))
    hosting.sizingOptions = []
    let window = makeEmptyWindow()
    // Attaché après coup : `NSWindow(contentViewController:)` lierait le titre de la fenêtre à celui du contrôleur
    // (vide), et le titre de chaque page (`navigationTitle`) n’apparaîtrait jamais.
    window.contentViewController = hosting
    window.toolbarStyle = .unified
    window.title = "Atelier"
    window.isReleasedWhenClosed = false
    window.setContentSize(NSSize(width: 1180, height: 760))
    window.minSize = NSSize(width: 900, height: 600)
    window.delegate = self
    window.center()
    window.setFrameAutosaveName("Atelier")
    return window
  }

  private func makeSettingsWindow() -> NSWindow {
    let hosting = NSHostingController(rootView: SettingsPage(state: state))
    hosting.sizingOptions = []
    let window = makeEmptyWindow()
    window.contentViewController = hosting
    Self.styleAsSettings(window)
    window.isReleasedWhenClosed = false
    window.delegate = self
    window.center()
    window.setFrameAutosaveName("Réglages")
    return window
  }

  /// Taille et boutons de la fenêtre « Réglages », partagés avec les captures de revue. Comme toute fenêtre de réglages
  /// (`settings.md` › Desktop) : ⌘, la rouvre, elle n’a besoin ni du Dock ni du plein écran.
  static let settingsSize = NSSize(width: 760, height: 560)

  static func styleAsSettings(_ window: NSWindow) {
    window.toolbarStyle = .unified
    window.title = "Réglages"
    window.styleMask.remove(.miniaturizable)
    window.collectionBehavior.insert(.fullScreenNone)
    window.setContentSize(settingsSize)
    window.minSize = NSSize(width: 680, height: 440)
    window.standardWindowButton(.zoomButton)?.isEnabled = false
  }

  private func makeEmptyWindow() -> NSWindow {
    NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 760),
             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
             backing: .buffered, defer: false)
  }

  // MARK: Menus

  /// Menus de l’app quand elle est au premier plan, comme une app Apple : Îlot (Réglages…, Quitter), Édition,
  /// Présentation (pages ⌘1 à ⌘3, barre latérale, panneau), Aller (précédent), Séance, Fenêtre, Aide (les guides).
  func installMenu() {
    let main = NSMenu()

    let appMenu = submenu("Îlot", in: main)
    item("Ouvrir l’Atelier", #selector(openAtelier), "", in: appMenu)
    appMenu.addItem(.separator())
    item("Réglages…", #selector(showSettings), ",", in: appMenu)
    appMenu.addItem(.separator())
    appMenu.addItem(withTitle: "Masquer Îlot", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    let others = appMenu.addItem(withTitle: "Masquer les autres", action: #selector(NSApplication.hideOtherApplications(_:)),
                                 keyEquivalent: "h")
    others.keyEquivalentModifierMask = [.command, .option]
    appMenu.addItem(.separator())
    appMenu.addItem(withTitle: "Quitter Îlot", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

    let edit = submenu("Édition", in: main)
    edit.addItem(withTitle: "Annuler", action: Selector(("undo:")), keyEquivalent: "z")
    let redo = edit.addItem(withTitle: "Rétablir", action: Selector(("redo:")), keyEquivalent: "z")
    redo.keyEquivalentModifierMask = [.command, .shift]
    edit.addItem(.separator())
    edit.addItem(withTitle: "Couper", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    edit.addItem(withTitle: "Copier", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    edit.addItem(withTitle: "Coller", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    edit.addItem(withTitle: "Tout sélectionner", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
    edit.addItem(.separator())
    item("Rechercher un projet", #selector(findProject), "f", in: edit)

    let view = submenu("Présentation", in: main)
    for (index, place) in AtelierPlace.pages.enumerated() {
      let entry = item(place.title, #selector(showPage(_:)), "\(index + 1)", in: view)
      entry.tag = index
    }
    view.addItem(.separator())
    // « Pour qui » reste à portée barre latérale masquée (`toolbars.md` › « Make every toolbar item available as a command »).
    for (index, scope) in ProjectAudience.allCases.enumerated() {
      let entry = item(scope == .agency ? "Agence" : "Clients", #selector(showScope(_:)), "", in: view)
      entry.tag = index
    }
    view.addItem(.separator())
    // La barre latérale de l’Atelier seulement : celle des Réglages reste visible, c’est leur seule navigation.
    let sidebar = item("Afficher ou masquer la barre latérale", #selector(toggleSidebar), "s", in: view)
    sidebar.keyEquivalentModifierMask = [.command, .control]
    let inspector = item("Afficher ou masquer le panneau", #selector(toggleInspector), "i", in: view)
    inspector.keyEquivalentModifierMask = [.command, .option]

    let go = submenu("Aller", in: main)
    item("Précédent", #selector(goBack), "[", in: go)

    let seance = submenu("Séance", in: main)
    item("Démarrer la séance", #selector(startSeance), "\r", in: seance)
    let end = item("Terminer la séance", #selector(endSeance), "\r", in: seance)
    end.keyEquivalentModifierMask = [.command, .shift]

    let windowMenu = submenu("Fenêtre", in: main)
    windowMenu.addItem(withTitle: "Réduire", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
    windowMenu.addItem(withTitle: "Fermer", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

    NSApp.mainMenu = main
    NSApp.windowsMenu = windowMenu
    NSApp.helpMenu = installHelpMenu(in: main)
  }

  private func submenu(_ title: String, in main: NSMenu) -> NSMenu {
    let holder = NSMenuItem()
    let menu = NSMenu(title: title)
    holder.submenu = menu
    main.addItem(holder)
    return menu
  }

  @discardableResult
  private func item(_ title: String, _ action: Selector, _ key: String, in menu: NSMenu) -> NSMenuItem {
    let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
    entry.target = self
    return entry
  }

  func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
    switch menuItem.action {
    case #selector(startSeance): return state.seance == nil
    case #selector(endSeance): return state.seance != nil
    case #selector(goBack): return isOpen && state.canGoBack
    case #selector(findProject):
      // ⌘F cherche dans le catalogue quand on y est, sinon dans les projets.
      menuItem.title = state.place == .catalogue ? CatalogText.searchPrompt : "Rechercher un projet"
      return true
    case #selector(toggleInspector): return isOpen && state.openProject != nil
    case #selector(toggleSidebar): return isOpen && NSApp.keyWindow === window
    case #selector(showScope(_:)):
      menuItem.state = ProjectAudience.allCases.indices.contains(menuItem.tag)
        && state.scope == ProjectAudience.allCases[menuItem.tag] ? .on : .off
      return true
    case #selector(showPage(_:)):
      // Coche la page affichée, comme le menu Présentation des apps Apple.
      menuItem.state = AtelierPlace.pages.indices.contains(menuItem.tag) && state.place == AtelierPlace.pages[menuItem.tag]
        ? .on : .off
      return true
    default: return true
    }
  }

  @objc private func openAtelier() {
    show()
  }

  @objc private func showPage(_ sender: NSMenuItem) {
    guard AtelierPlace.pages.indices.contains(sender.tag) else { return }
    state.go(to: AtelierPlace.pages[sender.tag])
    show()
  }

  @objc private func showScope(_ sender: NSMenuItem) {
    guard ProjectAudience.allCases.indices.contains(sender.tag) else { return }
    state.choose(scope: ProjectAudience.allCases[sender.tag])
  }

  @objc private func findProject() {
    switch state.place {
    case .catalogue:
      state.catalogPath = []
    case .projects, .client:
      state.projectPath = []
    default:
      state.go(to: .projects)
      state.projectPath = []
    }
    show()
    state.searchRequests += 1
  }

  /// Par l’état, comme le bouton : le libellé et l’aide du bouton suivent, quel que soit le geste.
  @objc private func toggleSidebar() {
    withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .default) {
      state.sidebarCollapsed.toggle()
    }
  }

  @objc private func toggleInspector() {
    state.showsInspector.toggle()
  }

  @objc private func goBack() {
    state.goBack()
  }

  @objc private func startSeance() {
    state.actions?.startSeance(until: Date().addingTimeInterval(TimeInterval(state.seanceMinutes * 60)))
  }

  @objc private func endSeance() {
    state.actions?.endSeance()
  }
}
