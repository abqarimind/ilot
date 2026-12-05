import AppKit
import IlotCore
import os
import ServiceManagement
import UniformTypeIdentifiers

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "atelier")

/// « Réglages » : préférences, apps de travail, hooks, ouverture à la connexion. L’état des hooks et de l’ouverture
/// n’est relu qu’à l’activation de la fenêtre, quand « Réglages » s’affiche et après un geste qui le change.
final class SettingsActions {
  private let state: AtelierState
  private let files: IlotFiles
  private let model: AppModel
  /// Fenêtre de l’Atelier : le choix d’une app s’y ouvre en feuille.
  weak var window: NSWindow?
  /// Après un enregistrement des préférences : l’Atelier se relit.
  var onSave: () -> Void = {}
  /// Apps dont le nom a été lu (le nom ne se relit que si la liste change).
  private var namedApps: [String]?

  init(state: AtelierState, files: IlotFiles, model: AppModel) {
    self.state = state
    self.files = files
    self.model = model
  }

  // MARK: Lecture

  func readStatus() {
    state.hooks = hookStatus()
    state.settingsPath = abbreviated(settingsURL.path)
    state.login = loginStatus()
  }

  /// Noms affichés des apps de travail, relus seulement quand la liste change.
  func readAppNames(_ bundles: [String]) {
    guard bundles != namedApps else { return }
    namedApps = bundles
    var names: [String: String] = [:]
    var icons: [String: NSImage] = [:]
    for bundle in bundles {
      guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { continue }
      names[bundle] = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
      icons[bundle] = NSWorkspace.shared.icon(forFile: url.path)
    }
    state.appNames = names
    state.appIcons = icons
  }

  // MARK: Gestes

  func save(_ preferences: Preferences) {
    do {
      try preferences.save(to: files.preferences)
    } catch {
      log.error("Écriture de preferences.json impossible : \(error.localizedDescription, privacy: .public)")
      return
    }
    model.reloadPreferences()
    readAppNames(preferences.workApps)
    onSave()
  }

  /// Choisir une app dans Applications, dans une feuille de la fenêtre (l’îlot continue de battre) ; son identifiant
  /// rejoint les apps de travail.
  func addWorkApp() {
    let panel = NSOpenPanel()
    panel.title = "Ajouter une app de travail"
    panel.prompt = "Ajouter"
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    panel.allowedContentTypes = [.applicationBundle]
    panel.allowsMultipleSelection = true
    let finish: (NSApplication.ModalResponse) -> Void = { [weak self] response in
      guard response == .OK, let self else { return }
      var preferences = Preferences.load(from: self.files.preferences)
      for url in panel.urls {
        guard let id = Bundle(url: url)?.bundleIdentifier, !preferences.workApps.contains(id) else { continue }
        preferences.workApps.append(id)
      }
      self.save(preferences)
    }
    if let window {
      panel.beginSheetModal(for: window, completionHandler: finish)
    } else {
      panel.begin(completionHandler: finish)
    }
  }

  func installHooks() {
    _ = HookSetup.run(install: true, support: files.support)
    state.hooks = hookStatus()
  }

  func removeHooks() {
    _ = HookSetup.run(install: false, support: files.support)
    state.hooks = hookStatus()
  }

  func setLaunchAtLogin(_ enabled: Bool) {
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      // Un échec précédent ne colle plus : on relit l’état réel.
      state.login = .disabled
      state.login = loginStatus()
    } catch {
      // Copie signée localement, ou lancée hors d’un bundle : on le dit tel quel.
      state.login = .unavailable(error.localizedDescription)
    }
  }

  func openLoginItemsSettings() {
    SMAppService.openSystemSettingsLoginItems()
  }

  // MARK: Privé

  private var settingsURL: URL {
    HookSetup.claudeConfigDirectory().appendingPathComponent("settings.json")
  }

  /// Lecture seule de `settings.json` ; un script absent rend l’installation incomplète.
  private func hookStatus() -> HookState {
    let data = (try? Data(contentsOf: settingsURL.resolvingSymlinksInPath())) ?? Data()
    switch HookInstaller.status(settings: data) {
    case .installed:
      let script = files.support.appendingPathComponent(HookScript.fileName).path
      return FileManager.default.isExecutableFile(atPath: script) ? .installed : .partial
    case .partial: return .partial
    case .absent: return .absent
    case .unreadable: return .unreadable
    }
  }

  private func loginStatus() -> LoginState {
    if case .unavailable = state.login { return state.login }
    switch SMAppService.mainApp.status {
    case .enabled: return .enabled
    case .requiresApproval: return .requiresApproval
    case .notRegistered: return .disabled
    case .notFound: return .unavailable("lance Îlot depuis son app (Ilot.app) pour l’activer.")
    @unknown default: return .disabled
    }
  }
}
