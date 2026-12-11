import AppKit
import IlotCore
import os

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "atelier")

/// Relie l’Atelier à l’îlot, aux fichiers d’Îlot et au pont IA. Pendant que la fenêtre est ouverte, l’Atelier se relit
/// à chaque changement des sessions ou des séances (au plus une fois par seconde) et toutes les 10 s. Lecture du
/// journal, découverte et calculs se font hors de l’acteur principal ; seul le résultat le plus récent est appliqué.
final class AtelierController: AtelierActions {
  let state: AtelierState

  private let model: AppModel
  let files: IlotFiles
  private let journal: ActivityLog
  private let ai: AtelierAIRequests
  let settings: SettingsActions
  lazy var catalogue = CatalogActions(
    state: state, files: files, savePreferences: { [weak self] in self?.settings.save($0) },
    projectFolders: { [weak self] in self?.store.cards.map { URL(fileURLWithPath: $0.root, isDirectory: true) } ?? [] })
  lazy var packages = PackageActions(
    state: state, folder: { [weak self] in self?.playbooksFolder }, present: { [weak self] in self?.presentAtelier?() },
    reload: { [weak self] in self?.playbooksChanged() },
    written: { [weak self] in self?.base.commitPlaybook(at: $0, message: $1) }, window: { [weak self] in self?.window })
  lazy var exports = ExportActions(state: state, folder: { [weak self] in self?.playbooksFolder },
                                   window: { [weak self] in self?.window })
  lazy var base = BaseActions(state: state, files: files, savePath: { [weak self] in self?.saveBasePath($0) },
                              reload: { [weak self] in self?.playbooksChanged() })
  private var store: ProjectStore
  private var discovered: [DiscoveredProject] = []
  private let rules = ProjectDiscovery.live
  /// Dossier → racine, repris de la découverte (remis à zéro à chaque découverte) et complété par les relectures.
  private var resolutions: [String: String?] = [:]
  private var journalCache = JournalCache()
  private var ticker: Timer?
  private var active = false
  private var discoveryTask: Task<Void, Never>?
  /// Numéro de la dernière relecture lancée : un résultat plus ancien est ignoré.
  private var generation = 0
  /// Numéro de la dernière observation du modèle : un rappel d’une observation plus ancienne est ignoré.
  private var observation = 0
  private var lastRefresh: ContinuousClock.Instant?
  private var pendingRefresh: Task<Void, Never>?

  private static let refreshInterval: TimeInterval = 10
  private static let minimumGap: Duration = .seconds(1)

  init(model: AppModel, files: IlotFiles) {
    self.model = model
    self.files = files
    journal = ActivityLog(directory: files.history)
    do {
      store = try ProjectStore.load(from: files.projects)
    } catch {
      // Fichier illisible : mis de côté plutôt qu’écrasé.
      let aside = files.projects.appendingPathExtension("illisible-\(Int(Date().timeIntervalSince1970))")
      try? FileManager.default.moveItem(at: files.projects, to: aside)
      log.error("projects.json illisible, mis de côté : \(error.localizedDescription, privacy: .public)")
      store = ProjectStore()
    }
    let now = Date()
    state = AtelierState(now: now, plannedEnd: Preferences.load(from: files.preferences).workHours.proposedEnd(now: now))
    ai = AtelierAIRequests(state: state, cache: AICache(directory: files.aiCache))
    settings = SettingsActions(state: state, files: files, model: model)
    state.actions = self
    state.discovering = true
    settings.onSave = { [weak self] in self?.refresh() }
  }

  /// Met la fenêtre de l’Atelier, ou celle des Réglages, devant (posés par `AtelierWindow`).
  var presentAtelier: (() -> Void)?
  var presentSettings: (() -> Void)?

  /// Fenêtre de l’Atelier, pour les feuilles (choix d’une app).
  var window: NSWindow? {
    get { settings.window }
    set { settings.window = newValue }
  }

  // MARK: Cycle

  func activate() {
    guard !active else { return }
    active = true
    refresh()
    discover()
    catalogue.load()
    ticker = Timer.scheduledTimer(withTimeInterval: Self.refreshInterval, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.scheduleRefresh() }
    }
    observeModel()
  }

  func deactivate() {
    active = false
    state.markReportRead()
    ticker?.invalidate()
    ticker = nil
    // Les rappels des observations en cours ne relanceront plus rien.
    observation += 1
    pendingRefresh?.cancel()
    pendingRefresh = nil
    // À la réouverture, tout est relu : un jour passé a pu recevoir des enregistrements entre-temps.
    journalCache = JournalCache()
  }

  /// La fenêtre passe devant : l’état des hooks et de l’ouverture à la connexion est relu, les dossiers des projets
  /// relus (l’étape de chaque playbook suit les fichiers produits entre-temps), le catalogue et l’installation aussi.
  func windowDidActivate() {
    settings.readStatus()
    discover()
    catalogue.load()
  }

  /// Client et agence ou client, proposés d’après le chemin et « Mes marques » pour chaque fiche que l’utilisateur n’a pas tranchée.
  @discardableResult
  func refreshAudiences() -> Bool {
    let brands = Preferences.load(from: files.preferences).agencyBrands
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    let clients = store.refreshClients(home: home)
    return store.refreshAudiences(agencyBrands: brands, home: home) || clients
  }

  /// Seule l’empreinte des sessions (identité, phase, depuis quand) est observée, pas chaque évènement.
  private func observeModel() {
    observation += 1
    let token = observation
    withObservationTracking {
      _ = model.sessionDigest
      _ = model.seances.history
    } onChange: { [weak self] in
      Task { @MainActor in
        guard let self, self.active, token == self.observation else { return }
        self.scheduleRefresh()
        self.observeModel()
      }
    }
  }

  /// Au plus une relecture par seconde : les changements rapprochés n’en font qu’une.
  private func scheduleRefresh() {
    guard active, pendingRefresh == nil else { return }
    let wait = lastRefresh.map { Self.minimumGap - $0.duration(to: .now) } ?? .zero
    guard wait > .zero else {
      refresh()
      return
    }
    pendingRefresh = Task { [weak self] in
      try? await Task.sleep(for: wait)
      guard let self, !Task.isCancelled else { return }
      self.pendingRefresh = nil
      self.refresh()
    }
  }

  /// Relit tout maintenant (ouverture, geste de l’utilisateur) ; le calcul part hors de l’acteur principal.
  func refresh() {
    pendingRefresh?.cancel()
    pendingRefresh = nil
    lastRefresh = .now
    generation += 1
    let token = generation
    let now = Date()
    let roots = store.cards.map(\.root)
    let job = RefreshJob(
      now: now, weekOffset: state.weekOffset, preferencesURL: files.preferences,
      seances: model.seances.history.seances, cards: store.cards, playbooks: state.playbooks, discovered: discovered, live: model.sessions,
      resolutions: resolutions, discovery: rules, journal: journal, cache: journalCache,
      reviews: ai.reviewsToLoad(now: now, calendar: .autoupdatingCurrent, roots: roots), base: base.current)
    Task { [weak self] in
      let result = await AtelierRefresh.run(job)
      guard let self, token == self.generation else { return }
      self.journalCache = result.cache
      for (folder, root) in result.resolutions where self.resolutions[folder] == nil {
        self.resolutions.updateValue(root, forKey: folder)
      }
      self.state.apply(result.snapshot)
      self.settings.readAppNames(result.snapshot.preferences.workApps)
      if let reviews = result.reviews { self.ai.apply(reviews, roots: roots) }
      // Le rapport du jour, une fois les projets découverts : leur dernière activité est alors connue.
      if let report = result.reportToWrite, !self.state.discovering { self.base.write(report) }
    }
  }

  // MARK: Découverte

  /// Sessions Claude Desktop et 30 jours de journal, lus hors de l’acteur principal. Les nouveaux projets reçoivent
  /// une fiche, avec l’intention proposée (lue une seule fois). Les dossiers résolus servent ensuite aux relectures.
  func discover() {
    guard discoveryTask == nil else { return }
    loadPlaybooks()
    let playbooks = state.playbooks
    let known = Set(store.cards.map(\.root))
    let history = files.history
    let rules = self.rules
    discoveryTask = Task { [weak self] in
      let scan = await AtelierRefresh.scan(known: known, history: history, rules: rules, playbooks: playbooks)
      guard let self else { return }
      self.discoveryTask = nil
      self.discovered = scan.discovered
      self.resolutions = scan.resolutions
      self.state.discovering = false
      let added = self.store.merge(scan.discovered) { scan.intents[$0] }
      // Étapes devinées d’après les fichiers de chaque dossier : elles avancent avec le travail, tant que l’utilisateur ne
      // les a pas choisies lui-même.
      let stepped = self.store.refreshSteps(scan.steps)
      // Le rythme proposé par le playbook de chaque fiche sans rythme choisi : la boucle se suit dès lors.
      let rhythms = self.store.refreshRhythms(playbooks, at: Date())
      let sorted = self.refreshAudiences()
      if !added.isEmpty || stepped || rhythms || sorted { self.saveStore() }
      self.refresh()
    }
  }

  func saveStore() {
    do {
      try store.save(to: files.projects)
    } catch {
      log.error("Écriture de projects.json impossible : \(error.localizedDescription, privacy: .public)")
    }
  }

  // MARK: Gestes

  func startSeance(until end: Date) {
    model.startSeance(until: end, announce: true)
    refresh()
  }

  func endSeance() {
    model.endSeance(reason: "atelier")
    state.extendingSeance = false
    refresh()
  }

  func extendSeance(minutes: Int) {
    model.extendSeance(minutes: minutes)
    state.extendingSeance = false
    refresh()
  }

  func resume(sessionID: String) {
    model.resume(sessionID: sessionID)
  }

  func save(_ card: ProjectCard) {
    store.update(card)
    store.refreshRhythms(state.playbooks, at: Date())  // le rythme d’un playbook choisi à l’instant
    saveStore()
    refresh()
  }

  func edit(_ root: String, _ change: (inout ProjectCard) -> Bool) {
    guard var card = store.card(root), change(&card) else { return }
    save(card)
  }

  func decide(root: String, verdict: Verdict, reason: String?, lesson: LessonAnswer?) {
    guard let stored = store.card(root), let followed = state.followed(stored) else { return }
    // La décision part de l’étape telle que la voie la voit, et avance dans la voie.
    var card = followed.card
    let closing = card.cycle
    let decision = card.decide(verdict, of: followed.playbook, reason: reason, at: Date(), lesson: lesson)
    model.recordGate(decision, root: root)
    base.record(DecisionEntry(decision, project: card.name, in: followed.playbook))
    // La leçon du cycle fermé : dans la base s’il y en a une ; sinon, elle reste sur la fiche.
    if card.cycle > closing, let learned = card.lastLesson { base.record(LessonEntry(learned, project: card.name, in: followed.playbook)) }
    save(card)
  }

  func setLane(root: String, lane: PlaybookLane) {
    guard var card = store.card(root), let playbook = state.playbook(card.playbook) else { return }
    card.setLane(lane, of: playbook)
    save(card)
  }

  func showWeek(offset: Int) {
    state.weekOffset = min(0, offset)
    refresh()
  }

  // MARK: IA

  func requestDayReview() {
    ai.requestDay(aiContext())
  }

  func requestProjectReview(root: String) {
    guard let item = state.project(root) else { return }
    ai.requestProject(item, context: aiContext())
  }

  private func aiContext() -> AIContext {
    AIContext(now: Date(), seances: model.seances.history.seances, live: model.sessions, resolutions: resolutions,
              discovery: rules, journal: journal, playbooks: state.playbooks,
              names: Dictionary(store.cards.map { ($0.root, $0.name) }, uniquingKeysWith: { first, _ in first }))
  }
}
