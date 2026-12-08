import Foundation
import IlotCore

/// Une relecture de l’Atelier : tout ce qu’il faut, en valeurs, pour lire et calculer hors de l’acteur principal.
nonisolated struct RefreshJob: Sendable {
  var now: Date
  var weekOffset: Int
  var preferencesURL: URL
  var seances: [Seance]
  var cards: [ProjectCard]
  /// Les playbooks lus, pour trouver le fichier de l’étape en cours de chaque fiche.
  var playbooks: [Playbook]
  var discovered: [DiscoveredProject]
  var live: [Session]
  /// Dossiers déjà résolus (découverte, relectures précédentes) : ceux-là ne touchent pas au disque.
  var resolutions: [String: String?]
  var discovery: ProjectDiscovery
  var journal: ActivityLog
  var cache: JournalCache
  /// Réponses de l’IA gardées à relire (premier passage du jour), sinon `nil`.
  var reviews: ReviewLoad?
}

nonisolated struct ReviewLoad: Sendable {
  var cache: AICache
  var roots: [String]
}

nonisolated struct CachedReviews: Sendable {
  var day: Date
  var dayReview: CachedAnswer<DayReview>?
  var projects: [String: CachedAnswer<ProjectReview>]
}

nonisolated struct RefreshResult: Sendable {
  var snapshot: AtelierSnapshot
  var cache: JournalCache
  /// Dossiers résolus pendant ce calcul (y compris ceux qui étaient déjà connus).
  var resolutions: [String: String?]
  var reviews: CachedReviews?
}

/// Dossier → clé de projet le temps d’un calcul : les résolutions connues d’abord, le disque pour les autres.
nonisolated final class KeyResolver {
  private(set) var resolver: ProjectResolver

  init(discovery: ProjectDiscovery, resolutions: [String: String?]) {
    resolver = ProjectResolver(discovery: discovery, resolutions: resolutions)
  }

  func key(_ cwd: String) -> String {
    resolver.root(for: cwd) ?? cwd
  }
}

nonisolated enum AtelierRefresh {
  /// Lit le journal (les jours passés une seule fois), les réglages et les réponses gardées, puis calcule tout ce que
  /// l’Atelier affiche. Jamais sur l’acteur principal.
  @concurrent
  static func run(_ job: RefreshJob) async -> RefreshResult {
    let now = job.now
    let calendar = Calendar.autoupdatingCurrent
    let preferences = Preferences.load(from: job.preferencesURL)
    var cache = job.cache
    let dayStart = calendar.startOfDay(for: now)
    let monday = AtelierState.monday(of: now, calendar: calendar)
    let margin = ActivityStats.staleAfter
    let weekRecords = cache.records(in: DateInterval(start: monday.addingTimeInterval(-margin), end: now),
                                    from: job.journal, now: now)
    let dayRecords = weekRecords.filter { $0.at >= dayStart.addingTimeInterval(-margin) }
    var shownWeek: (start: Date, records: [ActivityRecord])?
    var earliest = monday
    if job.weekOffset != 0, let start = calendar.date(byAdding: .day, value: 7 * job.weekOffset, to: monday),
       let end = calendar.date(byAdding: .day, value: 7, to: start) {
      let interval = DateInterval(start: start.addingTimeInterval(-margin), end: min(end, now))
      shownWeek = (start, cache.records(in: interval, from: job.journal, now: now))
      earliest = start
    }
    // Seules la semaine en cours et la semaine affichée restent en mémoire.
    cache.forget(before: calendar.startOfDay(for: earliest.addingTimeInterval(-margin)))
    let keys = KeyResolver(discovery: job.discovery, resolutions: job.resolutions)
    let inputs = AtelierInputs(
      now: now, calendar: calendar, dayRecords: dayRecords, weekRecords: weekRecords, shownWeek: shownWeek,
      seances: job.seances, preferences: preferences, cards: job.cards, discovered: job.discovered, live: job.live,
      projectKey: keys.key, stageFiles: stageFiles(job.cards, playbooks: job.playbooks))
    let snapshot = AtelierSnapshot(inputs)
    let reviews = job.reviews.map { load in
      CachedReviews(
        day: dayStart,
        dayReview: load.cache.load(DayReview.self, from: load.cache.dayURL(for: now)),
        projects: Dictionary(load.roots.compactMap { root in
          load.cache.load(ProjectReview.self, from: load.cache.projectURL(root: root, day: now)).map { (root, $0) }
        }, uniquingKeysWith: { first, _ in first }))
    }
    return RefreshResult(snapshot: snapshot, cache: cache, resolutions: keys.resolver.resolutions, reviews: reviews)
  }

  /// Le fichier de l’étape en cours de chaque fiche suivie (sans les archives), avec sa date : quelques lectures de
  /// dossier par projet.
  static func stageFiles(_ cards: [ProjectCard], playbooks: [Playbook]) -> [String: StageFile] {
    var files: [String: StageFile] = [:]
    for card in cards where !card.archived {
      guard let full = playbooks.first(where: { $0.id == card.playbook }),
            let stage = card.following(full).stage else { continue }
      files[card.root] = PlaybookDetector.stageFile(stage, in: URL(fileURLWithPath: card.root, isDirectory: true))
    }
    return files
  }

  /// Sessions Claude Desktop et 30 jours de journal ; intentions proposées pour les nouveaux projets. Les dossiers
  /// résolus servent ensuite aux relectures.
  @concurrent
  static func scan(known: Set<String>, history: URL, rules: ProjectDiscovery, playbooks: [Playbook]) async -> Scan {
    let now = Date()
    let records = ActivityLog(directory: history)
      .records(in: DateInterval(start: now.addingTimeInterval(-30 * 86_400), end: now))
    let sessions = DesktopSessions.all(in: DesktopSessions.defaultDirectory)
    var resolver = ProjectResolver(discovery: rules)
    let discovered = rules.discover(sessions: sessions, activity: records, resolver: &resolver)
    var intents: [String: IntentProposal] = [:]
    for project in discovered where !known.contains(project.root) {
      intents[project.root] = IntentReader.proposal(inFolder: URL(fileURLWithPath: project.root))
    }
    var steps: [String: PlaybookDetector.Guess] = [:]
    for project in discovered {
      let files = PlaybookDetector.files(in: URL(fileURLWithPath: project.root))
      steps[project.root] = PlaybookDetector.guess(files: files, playbooks: playbooks)
    }
    return Scan(discovered: discovered, intents: intents, resolutions: resolver.resolutions, steps: steps)
  }

  /// Le catalogue : les fiches fournies avec Îlot, puis les fiches personnelles. Lecture seule, jamais sur l’acteur
  /// principal.
  @concurrent
  static func loadCatalog(bundled: URL?, personal: URL) async -> CatalogLoad {
    CatalogLibrary(bundled: bundled, personal: personal).load()
  }

  /// Les marques posées sur les fiches ; un fichier illisible est mis de côté.
  @concurrent
  static func loadMarks(from url: URL) async -> CatalogMarks {
    CatalogMarks.load(from: url)
  }

  /// Ce qui est installé pour Claude, rapproché des fiches : des noms seulement, gardés en mémoire, jamais écrits ni
  /// envoyés. `apps` : les applications déjà trouvées sur l’acteur principal.
  @concurrent
  static func loadInventory(_ roots: EnvironmentRoots, targets: [ToolMatcher.MatchTarget],
                            apps: Set<String>) async -> InventoryLoad {
    let inventory = EnvironmentReader.read(roots)
    let matches = ToolMatcher.match(inventory, targets: targets, appInstalled: apps.contains)
    return InventoryLoad(installed: ToolMatcher.installedLabels(matches),
                         keys: Set(inventory.tools.filter { $0.enabled != false }.map(\.key)),
                         unreadable: !inventory.unreadable.isEmpty, model: inventory.model?.id)
  }

  /// Où sont les fiches fournies : `ILOT_CATALOGUE` si la variable existe (`make run`, depuis le dépôt), sinon le
  /// dossier `Catalogue` copié dans l’app.
  static func bundledCatalog(environment: [String: String] = ProcessInfo.processInfo.environment) -> URL? {
    if let path = environment["ILOT_CATALOGUE"], !path.isEmpty { return URL(fileURLWithPath: path, isDirectory: true) }
    return Bundle.main.resourceURL?.appendingPathComponent("Catalogue", isDirectory: true)
  }

  /// Réponses de l’IA de plus de 30 jours effacées ; renvoie leur nombre.
  @concurrent
  static func prune(_ cache: AICache) async -> Int {
    cache.prune(now: Date())
  }
}

/// Ce que la lecture de l’installation donne au catalogue.
nonisolated struct InventoryLoad: Sendable {
  /// Identifiant de fiche → genre en mots (« skill », « plugin »…).
  var installed: [String: String]
  /// Les clés des outils allumés, pour les connecteurs d’un paquet.
  var keys: Set<String>
  var unreadable: Bool
  /// Le modèle vu en dernier, identifiant brut.
  var model: String?
}

nonisolated struct Scan: Sendable {
  var discovered: [DiscoveredProject]
  var intents: [String: IntentProposal]
  var resolutions: [String: String?]
  /// Playbook et étape devinés par dossier de projet.
  var steps: [String: PlaybookDetector.Guess]
}
