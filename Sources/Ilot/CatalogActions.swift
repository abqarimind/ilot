import AppKit
import IlotCore
import os

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "catalogue")

/// Le catalogue de l’Atelier : fiches et marques relues hors de l’acteur principal, marques écrites, lecture de
/// l’installation quand la personne l’a acceptée. L’inventaire reste en mémoire : il n’est jamais écrit ni envoyé.
final class CatalogActions {
  private let state: AtelierState
  private let files: IlotFiles
  /// Enregistre les préférences et relit l’Atelier (`SettingsActions.save`).
  private let savePreferences: (Preferences) -> Void
  /// Les dossiers des projets suivis : leurs skills et serveurs MCP propres comptent dans l’inventaire.
  private let projectFolders: () -> [URL]
  private var catalogTask: Task<Void, Never>?
  private var inventoryTask: Task<Void, Never>?

  init(state: AtelierState, files: IlotFiles, savePreferences: @escaping (Preferences) -> Void,
       projectFolders: @escaping () -> [URL]) {
    self.state = state
    self.files = files
    self.savePreferences = savePreferences
    self.projectFolders = projectFolders
  }

  // MARK: Lecture

  /// Le catalogue et les marques relus (une fiche personnelle a pu être écrite entre-temps) ; l’état ne change que si
  /// le contenu a changé. Puis l’installation, si la personne l’a acceptée.
  func load() {
    guard catalogTask == nil else { return }
    let bundled = AtelierRefresh.bundledCatalog()
    let personal = files.catalogue
    let marksURL = files.catalogueMarks
    let rankingURL = files.catalogueRanking
    catalogTask = Task { [weak self] in
      async let load = AtelierRefresh.loadCatalog(bundled: bundled, personal: personal)
      async let marks = AtelierRefresh.loadMarks(from: marksURL)
      async let ranks = AtelierRefresh.loadRanking(from: rankingURL)
      let (catalog, read, ranking) = await (load, marks, ranks)
      guard let self else { return }
      self.catalogTask = nil
      if catalog.catalog != self.state.catalog { self.state.catalog = catalog.catalog }
      if read != self.state.catalogMarks { self.state.catalogMarks = read }
      if ranking != self.state.catalogRanking { self.state.catalogRanking = ranking }
      if catalog.rejected != self.state.catalogRejected {
        self.state.catalogRejected = catalog.rejected
        if !catalog.rejected.isEmpty {
          log.error("Fiches du catalogue laissées de côté : \(catalog.rejected.joined(separator: ", "), privacy: .private)")
        }
      }
      self.loadInventory()
      self.loadLogos()
    }
  }

  /// Les logos des fiches, cherchés dans `logos/` de la base par identifiant puis par nom, lus hors de l’acteur
  /// principal. Sans base, aucun : les fiches gardent le symbole de leur type.
  private func loadLogos() {
    let base = CompanyBase.existing(path: state.preferences.basePath)
    let names = state.catalog.entries.map { ($0.id, $0.name) } + state.catalog.models.map { ($0.id, $0.name) }
    Task { [weak self] in
      let images = await PosterImages.catalog(base: base, names: names)
      guard let self, images.keys.sorted() != self.state.catalogLogos.keys.sorted() || images.isEmpty else { return }
      self.state.catalogLogos = images
    }
  }

  /// Ce qui est installé pour Claude, lu hors de l’acteur principal, seulement si la personne l’a accepté. Les
  /// applications des traces `app:` sont cherchées avant de partir : `NSWorkspace` reste sur l’acteur principal.
  private func loadInventory() {
    #if DEBUG
    // Les captures de revue ne lisent jamais l’installation (elles ne créent d’ailleurs pas de contrôleur).
    if ProcessInfo.processInfo.environment["ILOT_SNAPSHOTS"] != nil { return }
    #endif
    guard inventoryTask == nil, Preferences.load(from: files.preferences).readsEnvironment == true else { return }
    let catalog = state.catalog
    let apps = Set(catalog.appBundleIDs.filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil })
    var roots = EnvironmentRoots.standard(environment: ProcessInfo.processInfo.environment,
                                          home: FileManager.default.homeDirectoryForCurrentUser,
                                          projects: projectFolders())
    roots.desktopSessions = DesktopSessions.defaultDirectory
    let targets = catalog.matchTargets
    inventoryTask = Task { [weak self] in
      let load = await AtelierRefresh.loadInventory(roots, targets: targets, apps: apps)
      guard let self else { return }
      self.inventoryTask = nil
      // Refusée entre-temps : rien n’est gardé.
      guard self.state.preferences.readsEnvironment != false else { return }
      if load.installed != self.state.inventoryMatches { self.state.inventoryMatches = load.installed }
      if load.keys != self.state.inventoryKeys { self.state.inventoryKeys = load.keys }
      if load.unreadable != self.state.inventoryUnreadable { self.state.inventoryUnreadable = load.unreadable }
      if load.model != self.state.detectedModel { self.state.detectedModel = load.model }
    }
  }

  // MARK: Gestes

  func mark(entry id: String, as mark: CatalogMark?) {
    // Relu juste avant d’écrire : une marque posée ailleurs n’est pas perdue, un fichier illisible est mis de côté.
    var marks = CatalogMarks.load(from: files.catalogueMarks)
    if let mark {
      marks.mark(id, as: mark, on: CatalogDay(date: Date()))
    } else {
      marks.clear(id)
    }
    state.catalogMarks = marks
    do {
      try marks.save(to: files.catalogueMarks)
    } catch {
      log.error("Écriture des marques du catalogue impossible : \(error.localizedDescription, privacy: .public)")
    }
  }

  /// Le mur écrit tout le classement d’un coup : c’est lui qui le tient, d’un geste à l’autre.
  func saveRanking(_ ranking: CatalogRanking) {
    state.catalogRanking = ranking
    do {
      try ranking.save(to: files.catalogueRanking)
    } catch {
      log.error("Écriture du classement impossible : \(error.localizedDescription, privacy: .public)")
    }
  }

  func setCatalogModel(_ id: String?) {
    state.preferences.catalogModel = id
    var preferences = Preferences.load(from: files.preferences)
    guard preferences.catalogModel != id else { return }
    preferences.catalogModel = id
    savePreferences(preferences)
  }

  func allowEnvironment(_ allowed: Bool) {
    state.preferences.readsEnvironment = allowed
    var preferences = Preferences.load(from: files.preferences)
    if preferences.readsEnvironment != allowed {
      preferences.readsEnvironment = allowed
      savePreferences(preferences)
    }
    if allowed {
      loadInventory()
    } else {
      state.inventoryMatches = [:]
      state.inventoryKeys = []
      state.inventoryUnreadable = false
      state.detectedModel = nil
    }
  }
}
