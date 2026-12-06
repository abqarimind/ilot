import AppKit
import IlotCore
import Observation
import os
import SwiftUI

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "modèle")

@Observable final class AppModel {
  private(set) var state: IslandState = .idle
  private(set) var expanded = false
  /// Barre des menus et survol de l’encoche : décident de la forme (voir `IslandLook`).
  private(set) var context = IslandContext()
  /// Le panneau n’est à l’écran que pendant une séance.
  private(set) var panelVisible = false
  /// Sessions qui t’attendent (hors mises de côté), dans l’ordre du défilement : les points de l’îlot.
  private(set) var waitingIDs: [String] = []
  /// « Reporter » : la molette de durée remplace le résumé de l’îlot ouvert.
  private(set) var dialOpen = false
  /// Sens du dernier passage d’une session à l’autre (+1 vers la droite, −1 vers la gauche) : la carte glisse de ce côté.
  private(set) var cycleDirection = 1
  /// Session choisie au balayage, ou rouverte après sa mise de côté ; `nil` : la plus urgente.
  @ObservationIgnored private var focusID: String?
  @ObservationIgnored private var pinTask: Task<Void, Never>?
  /// Les sessions en cours, pour l’Atelier (qui travaille, qui attend), de la plus ancienne à la plus récente.
  /// Non observées : elles changent à chaque évènement ; l’Atelier observe `sessionDigest`.
  @ObservationIgnored private(set) var sessions: [Session] = []
  /// Ce que l’Atelier montre des sessions (identité, phase, depuis quand) : ne change qu’avec elles.
  private(set) var sessionDigest: [SessionDigest] = []
  var notchSize = CGSize(width: 185, height: 32)

  /// Taille visée de l'îlot pour l'état courant : sert au dessin et au test de survol.
  var metrics: IslandMetrics {
    IslandMetrics.metrics(for: state, expanded: expanded, notch: notchSize, context: context)
  }

  var look: IslandLook { IslandLook.of(state, in: context, expanded: expanded) }

  /// Appelé à chaque battement du minuteur d'une seconde, après la lecture du spool.
  @ObservationIgnored var onTick: (() -> Void)?
  /// Appelé après un changement de bureau, pendant une séance seulement (l’îlot est à l’écran).
  @ObservationIgnored var onSpaceChange: (() -> Void)?
  /// Séances : l’Atelier lit leur historique ; il démarre et arrête une séance par `startSeance` et `endSeance`.
  @ObservationIgnored let seances: SeanceController
  @ObservationIgnored let briefs = BriefCenter()

  @ObservationIgnored private var board = SessionBoard()
  @ObservationIgnored private var preferences: Preferences
  @ObservationIgnored private var policy: IslandPolicy
  @ObservationIgnored private let spool: SpoolWatcher
  @ObservationIgnored private let files: IlotFiles
  @ObservationIgnored private let journal: Journal
  @ObservationIgnored private let announcements: Announcements
  @ObservationIgnored private var frontmost: String?
  @ObservationIgnored private var loggedFront: String?
  @ObservationIgnored private var ticker: Timer?
  @ObservationIgnored private var collapseTask: Task<Void, Never>?
  @ObservationIgnored private var openTask: Task<Void, Never>?
  @ObservationIgnored private var resumeTask: Task<Void, Never>?
  @ObservationIgnored private var peekCloseTask: Task<Void, Never>?
  /// Le pointeur est sur la carte : une annonce reste tant qu’on la survole.
  @ObservationIgnored private(set) var pointerOnCard = false
  /// App de travail au premier plan quand la dernière demande de chaque session a été envoyée.
  @ObservationIgnored private var promptApp: [String: String] = [:]
  /// Relecture du lancement (spool, premier battement) : le journal n’écrit que ce qui est plus récent que son repère
  /// d’avant le lancement.
  @ObservationIgnored private var replaying = true
  @ObservationIgnored private var lastMenuBarProbe = Date.distantPast
  /// Une app est en plein écran sur l’écran à encoche (dernière lecture).
  @ObservationIgnored private var fullScreenSpace = false
  /// Le pointeur est dans la bande de la barre des menus, en haut de l’écran à encoche.
  @ObservationIgnored private var pointerAtTop = false
  /// Le pointeur vient de quitter le haut de l’écran : la barre remonte après ce délai.
  @ObservationIgnored private var revealLingerTask: Task<Void, Never>?

  private static let claudeDesktop = "com.anthropic.claudefordesktop"
  /// Une session revenue de sa mise de côté reste ouverte ce temps-là sans survol.
  private static let reopenLinger: Duration = .seconds(15)
  /// L’aperçu du calme se referme 300 ms après la sortie de l’encoche.
  private static let peekLinger: Duration = .milliseconds(300)
  /// Relecture de la liste des fenêtres au battement, en plus des changements d’app et de bureau.
  private static let menuBarPollInterval: TimeInterval = 5
  /// En plein écran, la barre des menus monte et descend seule : relecture à chaque battement.
  private static let fullScreenPollInterval: TimeInterval = 1
  /// La barre des menus remonte un peu après le départ du pointeur.
  private static let revealLinger: Duration = .milliseconds(700)

  init(files: IlotFiles, notifier: any UserNotifier) {
    self.files = files
    spool = SpoolWatcher(url: files.spool)
    preferences = Preferences.load(from: files.preferences)
    policy = preferences.policy
    journal = Journal(files: files)
    announcements = Announcements(notifier: notifier)
    seances = SeanceController(files: files, journal: journal, preferences: preferences)
    panelVisible = seances.current != nil
  }

  func start() {
    frontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    let center = NSWorkspace.shared.notificationCenter
    center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
      let id = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
      MainActor.assumeIsolated {
        guard let self else { return }
        self.frontmost = id
        self.logFront()
        self.refreshMenuBar()
        // Changer d’app se fait souvent au clavier, des centaines de fois par jour : jamais animé.
        self.recompute(cause: .frontmost)
      }
    }
    // Veille du Mac, des écrans, ou session passée en arrière-plan : ni temps de séance, ni dérive.
    for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                 NSWorkspace.sessionDidResignActiveNotification] {
      center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.journal.record(.sleep) }
      }
    }
    for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                 NSWorkspace.sessionDidBecomeActiveNotification] {
      center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.wake() }
      }
    }
    center.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        if self.panelVisible { self.onSpaceChange?() }
        // L’îlot reste posé sur l’encoche pendant le balayage ; arrivé, il prend la forme du nouveau bureau en douceur.
        self.refreshMenuBar(animated: self.panelVisible)
        self.recompute(cause: .frontmost)
      }
    }
    // L’app démarre : le Mac est éveillé, une veille restée ouverte (app quittée pendant la veille) se termine ici.
    journal.record(.wake)
    spool.onChange = { [weak self] in self?.drain() }
    spool.ensureWatching()
    drain()
    announcements.begin(board: board)
    spool.compactIfDue { drain() }
    // D’abord le battement : une séance finie pendant que l’app était fermée se ferme à son heure prévue.
    tick()
    // Fin de la relecture : désormais tout ce qui arrive est journalisé, même plus ancien que le repère.
    replaying = false
    // Relance en pleine séance : le suivi de l’app au premier plan reprend.
    if seances.current != nil { logFront(force: true) }
    // Modes communs : le battement continue pendant un défilement, un menu ou une feuille ouverte.
    let ticker = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
    RunLoop.main.add(ticker, forMode: .common)
    self.ticker = ticker
  }

  /// L’app quitte : l’app au premier plan n’est plus suivie, la dérive ne court pas pendant que l’îlot est fermé.
  func willTerminate() {
    guard seances.current != nil else { return }
    journal.record(.front)
    loggedFront = nil
  }

  /// Réveil : la veille se termine et l’app au premier plan est de nouveau notée (pendant une séance).
  private func wake() {
    journal.record(.wake)
    frontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    logFront(force: true)
  }

  func brief(for session: Session) -> ContextBrief? {
    briefs.brief(for: session)
  }

  /// Relit `preferences.json` (après une modification dans l’Atelier).
  func reloadPreferences() {
    preferences = Preferences.load(from: files.preferences)
    let snoozes = policy.snoozes
    policy = preferences.policy
    policy.snoozes = snoozes
    seances.preferences = preferences
    recompute()
  }

  // MARK: Séance

  /// ⌃⌥S : démarre une séance jusqu’à la fin proposée, ou termine la séance en cours. Action clavier : sans animation.
  func toggleSeance() {
    if seances.current != nil {
      endSeance(reason: "raccourci")
    } else {
      startSeance(until: nil, announce: true)
    }
  }

  /// Démarre une séance (fin proposée si `until` est nil). `announce` : courte confirmation dans l’îlot.
  func startSeance(until plannedEnd: Date?, announce: Bool) {
    let now = Date()
    seances.start(until: plannedEnd, now: now)
    panelVisible = true
    logFront(force: true)
    refreshMenuBar()
    if announce, let seance = seances.current { announcements.post(.seanceStarted(until: seance.plannedEnd), now: now) }
    recompute(cause: .keyboard)
  }

  /// Termine la séance en cours ; l’îlot quitte l’écran. `at` : l’heure de fin retenue (maintenant par défaut).
  func endSeance(reason: String, at date: Date? = nil) {
    let now = Date()
    seances.end(at: date ?? now, reason: reason)
    announcements.clear(now: now)
    peekCloseTask?.cancel()
    peekCloseTask = nil
    revealLingerTask?.cancel()
    revealLingerTask = nil
    fullScreenSpace = false
    context = IslandContext()
    expanded = false
    panelVisible = false
    loggedFront = nil
    recompute(cause: .keyboard)
  }

  /// « Prolonger » : de la durée choisie à la molette (30 min par défaut).
  func extendSeance(minutes: Int = 30) {
    let now = Date()
    seances.extend(now: now, minutes: minutes)
    announcements.dismissEndCard(now: now)
    recompute()
  }

  /// « Fermer ».
  func closeSeance() {
    endSeance(reason: "fermer")
  }

  // MARK: Pointeur

  /// Survol : ouverture immédiate si le pointeur arrive lentement, après 90 ms s’il ne fait que passer.
  /// Fermeture après un court délai annulable, donc interruptible. Une annonce survolée reste affichée.
  func hover(_ inside: Bool, fast: Bool = false) {
    pointerOnCard = inside
    if inside { pinTask?.cancel() }
    collapseTask?.cancel()
    openTask?.cancel()
    if inside {
      guard state.focusSession != nil else { return }
      if fast {
        openTask = Task { [weak self] in
          try? await Task.sleep(for: .milliseconds(90))
          if !Task.isCancelled { self?.openIsland() }
        }
      } else {
        openIsland()
      }
    } else {
      collapseTask = Task { [weak self] in
        try? await Task.sleep(for: .milliseconds(180))
        if !Task.isCancelled { self?.closeIsland(animation: Motion.collapse) }
      }
    }
  }

  /// Aperçu du calme : s’ouvre sans délai sur l’encoche, se referme 300 ms après la sortie. Jamais cliquable.
  func peek(_ inside: Bool) {
    if inside {
      peekCloseTask?.cancel()
      peekCloseTask = nil
      if !context.peeking { withAnimation(Motion.expand) { context.peeking = true } }
    } else if context.peeking, peekCloseTask == nil {
      peekCloseTask = Task { [weak self] in
        try? await Task.sleep(for: AppModel.peekLinger)
        guard let self, !Task.isCancelled else { return }
        self.peekCloseTask = nil
        withAnimation(Motion.collapse) { self.context.peeking = false }
      }
    }
  }

  private func openIsland() {
    guard let focus = state.focusSession else { return }
    if !expanded {
      withAnimation(Motion.expand) { expanded = true }
      journal.record(.look, session: focus.id)
    }
    briefs.requestAI(for: focus)
  }

  /// `animation` à nil : changement immédiat (raccourci clavier).
  private func closeIsland(animation: Animation?) {
    collapseTask?.cancel()
    openTask?.cancel()
    guard expanded else { return }
    if let animation {
      withAnimation(animation) {
        expanded = false
        dialOpen = false
      }
    } else {
      expanded = false
      dialOpen = false
    }
  }

  // MARK: Sessions

  /// Rouvre la conversation précise dans Claude Desktop quand la session y est connue ; sinon ramène au premier plan
  /// l’app d’où la dernière demande a été envoyée, Claude Desktop à défaut.
  /// `animated` à faux pour le raccourci clavier : aucune animation sur une action au clavier.
  func resume(animated: Bool = true) {
    guard let focus = state.focusSession else { return }
    open(focus.id, animated: animated)
  }

  /// Une décision prise à la porte d’une étape, depuis l’Atelier : le journal la garde.
  func recordGate(_ decision: GateDecision, root: String) {
    journal.record(gate: decision, root: root)
  }

  /// « Reprendre » depuis l’Atelier : la conversation de cette session précise.
  func resume(sessionID: String) {
    guard board.sessions[sessionID] != nil else { return }
    open(sessionID, animated: false)
  }

  private func open(_ cliID: String, animated: Bool) {
    journal.record(.resume, session: cliID)
    // Pas de synthèse IA ici : on part vers la session, le résumé ne serait pas lu.
    let fallback = [promptApp[cliID], Self.claudeDesktop].compactMap { $0 }
    resumeTask?.cancel()
    resumeTask = Task { [weak self] in
      // Lecture des fichiers de Claude Desktop hors de l’acteur principal.
      let desktopID = await AppModel.desktopSession(for: cliID)
      guard let self, !Task.isCancelled else { return }
      if let desktopID, let link = DesktopSessions.resumeURL(desktopID: desktopID) {
        NSWorkspace.shared.open(link)
      } else {
        guard let app = fallback.lazy.compactMap({ NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }).first
        else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
      }
      self.closeIsland(animation: animated ? Motion.collapse : nil)
    }
  }

  @concurrent
  private static func desktopSession(for cliID: String) async -> String? {
    DesktopSessions.desktopID(forCLISession: cliID, in: DesktopSessions.defaultDirectory)
  }

  func setDial(_ open: Bool) {
    guard open != dialOpen else { return }
    withAnimation(Motion.expand) { dialOpen = open }
  }

  /// Balayage à deux doigts sur l’îlot, ou clic sur ses points : la session voisine passe devant, la carte glisse.
  func cycleFocus(_ step: Int) {
    guard waitingIDs.count > 1,
          let next = IslandFocus.neighbour(of: state.focusSession?.id, in: waitingIDs, step: step) else { return }
    focusID = next
    cycleDirection = step >= 0 ? 1 : -1
    withAnimation(Motion.expand) { recompute(cause: .keyboard) }
  }

  /// Une session mise de côté revient à son heure : l’îlot se rouvre en grand sur elle, le temps qu’on la voie.
  private func reopenSnoozed(now: Date) {
    let due = policy.snoozes.filter { now >= $0.value.until }
    guard !due.isEmpty else { return }
    policy.snoozes = policy.snoozes.filter { now < $0.value.until }
    let waiting = Set(board.waiting.map(\.id))
    guard panelVisible, let id = due.sorted(by: { $0.value.until < $1.value.until }).first(where: { waiting.contains($0.key) })?.key
    else { return }
    focusID = id
    recompute()
    guard let focus = state.focusSession, focus.id == id else { return }
    collapseTask?.cancel()
    openTask?.cancel()
    withAnimation(Motion.alert) { expanded = true }
    journal.record(.look, session: id)
    briefs.requestAI(for: focus)
    // Reste ouvert un moment ; si le pointeur passe dessus, la fermeture suit le survol habituel.
    pinTask?.cancel()
    pinTask = Task { [weak self] in
      try? await Task.sleep(for: AppModel.reopenLinger)
      guard let self, !Task.isCancelled, !self.pointerOnCard else { return }
      self.closeIsland(animation: Motion.collapse)
    }
  }

  /// Mettre la session de côté pour `minutes` (10 par défaut, ou la durée choisie à l’appui long).
  func snooze(_ session: Session, minutes: Int = SnoozeDuration.standard) {
    pinTask?.cancel()
    if focusID == session.id { focusID = nil }
    let until = Date().addingTimeInterval(TimeInterval(minutes * 60))
    policy.snoozes[session.id] = IslandPolicy.Snooze(waitSince: session.since, until: until)
    journal.record(.snooze, session: session.id, extra: ActivityRecord.timestamp(until))
    collapseTask?.cancel()
    openTask?.cancel()
    withAnimation(Motion.settle) {
      expanded = false
      dialOpen = false
      recompute()
    }
  }

  // MARK: Privé

  private func tick() {
    // Filet de sécurité : si la surveillance a sauté, on la relance ; la lecture se fait de toute façon.
    spool.ensureWatching()
    drain()
    spool.compactIfDue { drain() }
    let now = Date()
    // Heure de reprise passée : chaque session libérée t’attend de nouveau, le journal le dit.
    journal.record(hooks: board.advanceRecording(to: now), replay: replaying)
    announcements.update(board: board, now: now, visible: panelVisible)
    if let seance = seances.current {
      switch seances.due(now: now, cardShown: announcements.endCardPosted) {
      case .showEndCard: announcements.post(.seanceEnded(seances.summary(now: now)), now: now)
      case .closeSilently: endSeance(reason: "delai", at: seance.plannedEnd)
      case .none: break
      }
    }
    for notice in announcements.advance(now: now, hovered: pointerOnCard) {
      // Sans réponse à la carte de fin : la séance se termine à l’heure prévue.
      if case .seanceEnded = notice, let seance = seances.current { endSeance(reason: "delai", at: seance.plannedEnd) }
    }
    let interval = fullScreenSpace ? Self.fullScreenPollInterval : Self.menuBarPollInterval
    // Une demi-seconde de marge : le battement d’une seconde relit bien à chaque tour en plein écran.
    if now.timeIntervalSince(lastMenuBarProbe) >= interval - 0.5 { refreshMenuBar(animated: fullScreenSpace) }
    reopenSnoozed(now: now)
    recompute()
    onTick?()
  }

  /// Plein écran au repos : une app occupe l’écran à encoche et la barre des menus est remontée. Lu seulement pendant une
  /// séance, à chaque changement d’app ou de bureau, quand le pointeur arrive en haut de l’écran ou le quitte, et au
  /// battement : chaque seconde en plein écran (la barre remonte seule), toutes les 5 s sinon.
  /// `animated` : la barre descend ou remonte sous le pointeur, l’îlot la suit ; un changement d’app ou de bureau, lui,
  /// ne s’anime pas.
  private func refreshMenuBar(animated: Bool = false) {
    lastMenuBarProbe = Date()
    let reading = panelVisible ? MenuBarProbe.read() : MenuBarReading(fullScreen: false, barShown: false)
    fullScreenSpace = reading.fullScreen
    // Pointeur sur l’îlot : sa forme ne change pas sous lui (la barre descend aussi derrière la carte ouverte).
    guard !pointerOnCard else { return }
    // Le pointeur en haut de l’écran, ailleurs que sur l’îlot, fait descendre la barre : l’îlot s’efface sans attendre
    // ses icônes.
    let hidden = reading.menuBarHidden && !pointerRevealsMenuBar
    let next = IslandContext(menuBarHidden: hidden, peeking: context.peeking, fullScreen: reading.fullScreen)
    guard next != context else { return }
    if animated {
      withAnimation(hidden ? Motion.settle : Motion.collapse) { context = next }
    } else {
      context = next
    }
  }

  /// En plein écran, le pointeur en haut de l’écran fait descendre la barre des menus ; elle remonte peu après son départ.
  /// L’îlot suit : bandeau dans la bande de l’encoche au repos, carte sous la barre tant qu’elle est là.
  func pointerAtScreenTop(_ atTop: Bool) {
    guard atTop != pointerAtTop else { return }
    pointerAtTop = atTop
    guard panelVisible, fullScreenSpace || context.menuBarHidden else { return }
    revealLingerTask?.cancel()
    revealLingerTask = nil
    if atTop {
      refreshMenuBar(animated: true)
    } else {
      revealLingerTask = Task { [weak self] in
        try? await Task.sleep(for: AppModel.revealLinger)
        guard let self, !Task.isCancelled else { return }
        self.revealLingerTask = nil
        self.refreshMenuBar(animated: true)
      }
    }
  }

  /// Le pointeur est en haut de l’écran, ou vient de le quitter (la barre met un instant à remonter).
  private var pointerRevealsMenuBar: Bool { pointerAtTop || revealLingerTask != nil }

  /// App au premier plan, journalisée pendant une séance seulement, à chaque changement.
  private func logFront(force: Bool = false) {
    guard seances.current != nil, let app = frontmost, force || app != loggedFront else { return }
    loggedFront = app
    journal.record(.front, app: app)
  }

  private func drain() {
    let now = Date()
    var records: [ActivityRecord] = []
    for event in spool.readNew() {
      records += board.applyRecording(event)
      // Seules les demandes fraîches disent quelle app était devant : l'historique relu au lancement ne le dit pas.
      if event.kind == .userPromptSubmit, now.timeIntervalSince(event.at) < 10,
         let app = frontmost, policy.workBundleIDs.contains(app) {
        promptApp[event.sessionID] = app
      }
    }
    // Journal durable : à la relecture du lancement, ce qui a déjà été journalisé est ignoré.
    journal.record(hooks: records, replay: replaying)
    recompute()
  }

  private func recompute(cause: IslandTransition.Cause = .events) {
    let now = Date()
    board.prune(olderThan: now.addingTimeInterval(-8 * 3600))
    forgetEndedSessions()
    let previous = state.focusSession
    let waiting = visibleWaiting(board: board, now: now, policy: policy).map(\.id)
    if let focusID, !waiting.contains(focusID) { self.focusID = nil }
    if waiting != waitingIDs { waitingIDs = waiting }
    let base = islandState(board: board, frontmostBundleID: frontmost, now: now, policy: policy, focus: focusID)
    // Une annonce passe devant l’état des sessions le temps de sa durée.
    let next = announcements.current.map(IslandState.notice) ?? base
    if next != state {
      // Chaque changement est animé selon sa cause, pas selon la valeur qui change.
      let change = {
        self.state = next
        if next.focusSession == nil, self.expanded {
          self.expanded = false
          self.dialOpen = false
        }
      }
      if let animation = Motion.animation(for: IslandTransition.kind(from: state, to: next, cause: cause)) {
        withAnimation(animation, change)
      } else {
        change()
      }
    }
    let live = board.sessions.values.sorted { ($0.since, $0.id) < ($1.since, $1.id) }
    if live != sessions { sessions = live }
    let digest = live.map(SessionDigest.init)
    if digest != sessionDigest { sessionDigest = digest }
    let focus = next.focusSession
    briefs.keepBridge(for: focus)
    // Hors séance, rien n’est à l’écran : pas de résumé à préparer.
    if let focus, panelVisible {
      briefs.ensure(for: focus)
      // Îlot ouvert et nouvelle attente au premier plan : on regarde, donc on résume.
      if expanded, previous?.id != focus.id || previous?.since != focus.since { briefs.requestAI(for: focus) }
    }
  }

  /// Oublie tout ce qui concerne les sessions sorties du tableau.
  private func forgetEndedSessions() {
    let live = board.sessions
    func gone(_ id: String) -> Bool { live[id] == nil }
    briefs.forget(where: gone)
    promptApp = promptApp.filter { !gone($0.key) }
    if policy.snoozes.keys.contains(where: gone) { policy.snoozes = policy.snoozes.filter { !gone($0.key) } }
  }
}
