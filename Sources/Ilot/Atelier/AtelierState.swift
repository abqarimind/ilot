import AppKit
import IlotCore
import Observation

/// Les gestes de l’Atelier. L’app les relie à l’îlot, aux fichiers et au pont IA ; les captures de revue ne font rien.
protocol AtelierActions: AnyObject {
  func startSeance(until end: Date)
  func endSeance()
  /// Repousse la fin de la séance en cours de `minutes`.
  func extendSeance(minutes: Int)
  func resume(sessionID: String)
  func requestDayReview()
  func requestProjectReview(root: String)
  func save(_ card: ProjectCard)
  /// Modifie la fiche enregistrée (la plus récente, pas une copie affichée) ; `change` dit si elle a changé.
  func edit(_ root: String, _ change: (inout ProjectCard) -> Bool)
  /// Décide à la porte de l’étape en cours du projet : la fiche avance ou garde son étape, la décision est notée sur
  /// la fiche et dans le journal. Le motif ne quitte pas le Mac.
  func decide(root: String, verdict: Verdict, reason: String?)
  /// Choisit la voie du projet dans son playbook (complète ou courte) ; l’étape est ramenée dans la voie.
  func setLane(root: String, lane: PlaybookLane)
  func openDesktopSession(_ session: DesktopSession)
  func revealFolder(_ path: String)
  func savePreferences(_ preferences: Preferences)
  func addWorkApp()
  func installHooks()
  func removeHooks()
  func setLaunchAtLogin(_ enabled: Bool)
  func openLoginItemsSettings()
  func showWeek(offset: Int)
  /// Ouvre le fichier d’un playbook (ou le dossier des playbooks avec `nil`) pour le modifier.
  func openPlaybook(_ id: String?)
  /// Crée un playbook à partir du modèle et ouvre son fichier ; faux si le nom est vide ou déjà pris.
  func createPlaybook(title: String) -> Bool
  /// Ajoute un playbook d’exemple fourni avec l’app.
  func installPlaybook(_ playbook: Playbook)
  /// « Réglages » s’affiche : l’état des hooks et de l’ouverture à la connexion est relu.
  func settingsAppeared()
  /// Ouvre l’Atelier sur un guide (ou sur la liste des guides avec `nil`), d’où que l’on soit.
  func showGuide(_ id: GuideID?)
  /// Ouvre la fenêtre « Réglages » sur un volet.
  func showSettings(_ pane: SettingsPane)
  /// Ouvre un lien du catalogue (site d’un outil, source d’un avis) dans le navigateur, sur un clic seulement.
  func openLink(_ url: URL)
  /// Pose une marque sur une fiche du catalogue (« Je l’ai », « Pas pour moi »), ou l’efface avec `nil`.
  func mark(entry id: String, as mark: CatalogMark?)
  /// Le modèle à travers lequel regarder le catalogue ; `nil` : le modèle vu en dernier, sinon le plus récent.
  func setCatalogModel(_ id: String?)
  /// Accepte ou non qu’Îlot lise les noms de ce qui est installé pour Claude ; accepté, la lecture part aussitôt.
  func allowEnvironment(_ allowed: Bool)
  /// « Installer un paquet… » : choisir une archive `.plbk`, puis l’écran d’installation dans l’Atelier.
  func choosePackage()
  /// Installe ou met à jour le paquet montré ; les skills de `approvedCodeSkills` (noms de dossier) reçoivent leur code.
  func installPackage(approvedCodeSkills: Set<String>)
  /// Ferme l’écran d’installation sans rien installer.
  func cancelPackage()
  /// « Montrer les deux » : ta version d’un fichier et la nouvelle, sélectionnées dans le Finder.
  func showComparison(_ path: String)
  /// « Copier dans Claude Code » : la skill `slug` du paquet installé `playbook`, jamais par-dessus une autre.
  func copySkill(_ slug: String, of playbook: String)
}

/// Liste ou anneaux des cycles, dans « Projets ».
enum ProjectsLayout: String {
  case list
  case cycles
}

/// État en direct d’un projet, d’après les sessions de l’îlot.
nonisolated enum LiveState: Equatable {
  case working
  case waiting
  case idle
}

/// Réponse de l’IA : rien demandé, en cours, prête (avec son heure), ou l’échec dit simplement.
enum AIState<Value: Equatable>: Equatable {
  case idle
  case loading
  case ready(Value, at: Date)
  case failed(String)
}

/// Une session qui t’attend maintenant, prête à reprendre.
nonisolated struct WaitingItem: Identifiable, Equatable {
  var id: String
  var project: String
  var since: Date
  var reason: Session.Reason
  /// Début de la dernière réponse de l’agent, ou ce que tu lui avais demandé.
  var summary: String?
}

/// Un projet tel que l’Atelier le montre : la fiche, ce qui en témoigne et son activité.
nonisolated struct ProjectItem: Identifiable, Equatable {
  var card: ProjectCard
  var sessions: [DesktopSession]
  var lastActivity: Date?
  var live: LiveState
  var weekAgentTime: TimeInterval
  var weekPrompts: Int

  var id: String { card.root }
}

nonisolated struct WeekData: Equatable {
  var start: Date
  /// Lundi à dimanche.
  var days: [ActivityStats]
  /// Heures souhaitées de chaque jour.
  var planned: [TimeInterval]
  /// Temps d’agents par client, du plus au moins.
  var byClient: [(client: String, agentTime: TimeInterval)]

  static func == (a: WeekData, b: WeekData) -> Bool {
    a.start == b.start && a.days == b.days && a.planned == b.planned
      && a.byClient.map(\.client) == b.byClient.map(\.client) && a.byClient.map(\.agentTime) == b.byClient.map(\.agentTime)
  }
}

/// Tout ce que l’Atelier affiche. Les vues ne lisent que cet état et passent par `actions`.
@Observable final class AtelierState {
  /// Sélection de la barre latérale ; `nil` le temps d’un changement (la liste peut la vider).
  var place: AtelierPlace? = .today
  var now: Date
  var calendar: Calendar = .autoupdatingCurrent

  // Séance et journée.
  var seance: Seance?
  /// Fin proposée au démarrage d’une séance (modifiable avant de démarrer).
  var plannedEnd: Date
  /// « Prolonger » : la molette s’ouvre sur la séance en cours (bouton de la page, ou menu de la barre d’outils).
  var extendingSeance = false
  var extendMinutes = 30
  /// Durée choisie sur la molette de la prochaine séance ; « Démarrer » (et ⌘↩) part pour cette durée.
  var seanceMinutes = 60 {
    didSet { plannedEnd = now.addingTimeInterval(TimeInterval(seanceMinutes * 60)) }
  }
  /// Fin des horaires souhaités aujourd’hui, si elle est à venir.
  var workdayEnd: Date?
  /// Statistiques de la séance en cours, sinon de la journée.
  var stats: ActivityStats?
  var timeline: DayTimeline?
  /// Dans l’ordre chronologique.
  var feed: [FeedEvent] = []
  var waiting: [WaitingItem] = []
  /// Sessions au travail en ce moment (îlot).
  var workingCount = 0
  var dayReview: AIState<DayReview> = .idle

  // Projets.
  var projects: [ProjectItem] = []
  var showArchived = false
  /// « Agence » (ce qui fait grandir sa propre activité) ou « Clients » : le sélecteur en tête de la barre latérale et le
  /// menu Présentation. Gardé d’une ouverture à l’autre. Se change par `choose(scope:)`.
  var scope: ProjectAudience = .client {
    didSet { defaults.set(scope.rawValue, forKey: "atelier.scope") }
  }
  /// Section « Marques » ou « Clients » de la barre latérale, dépliée ou repliée : gardée d’une ouverture à l’autre, comme
  /// dans le Finder.
  var clientsExpanded = true {
    didSet { defaults.set(clientsExpanded, forKey: "atelier.clientsExpanded") }
  }
  var projectsLayout: ProjectsLayout = .list {
    didSet { defaults.set(projectsLayout.rawValue, forKey: "atelier.layout") }
  }
  /// Fiches ouvertes depuis la liste, la dernière devant (pile de navigation : ‹ et ⌘[ reviennent en arrière).
  var projectPath: [String] = []
  /// Guides ouverts depuis leur liste (pile de navigation, comme les fiches).
  var guidePath: [GuideID] = []
  /// Recherche de la barre d’outils sur la liste des projets.
  var projectQuery = ""
  /// Le catalogue des outils, lu au démarrage et quand la fenêtre redevient active ; ses fichiers laissés de côté.
  var catalog = Catalog(entries: [], models: [])
  var catalogRejected: [String] = []
  /// Texte et filtres de la liste complète du catalogue (le regard est le modèle choisi, dans les préférences).
  var catalogQuery = CatalogQuery()
  /// Fiches et modèles ouverts depuis le catalogue (pile de navigation), et les marques posées sur les fiches.
  var catalogPath: [CatalogRoute] = []
  var catalogMarks = CatalogMarks()
  /// L’installation, en mémoire seulement et vide sans lecture acceptée : ce qu’Îlot a vu par fiche (le genre en mots),
  /// des listes illisibles, le modèle vu en dernier (identifiant brut).
  var inventoryMatches: [String: String] = [:]
  /// Les clés `ToolMatcher.normalize` des outils lus, pour dire si un connecteur demandé par un paquet est déjà là.
  var inventoryKeys: Set<String> = []
  var inventoryUnreadable = false
  var detectedModel: String?
  /// Le projet choisi dans la barre de contexte du catalogue (`nil` : la fiche ouverte, sinon le plus récemment actif),
  /// et « Tout le catalogue » : la liste complète à la place des étagères.
  var catalogProjectID: String?
  var catalogShowsAll = false
  /// ⌘F : chaque demande place le curseur dans la recherche de la page affichée (projets ou catalogue).
  var searchRequests = 0
  /// Barre latérale masquée (bouton de la barre latérale, ⌃⌘S).
  var sidebarCollapsed = false
  /// Panneau de droite d’une fiche (« Où on en est », activité, sessions).
  var showsInspector = true
  var projectReviews: [String: AIState<ProjectReview>] = [:]
  /// Playbooks lus dans leur dossier : la base (Développement), puis ceux que chacun a ajoutés ou écrits.
  var playbooks: [Playbook] = Playbook.defaults
  /// La découverte n’a pas encore tourné.
  var discovering = false

  /// Le paquet montré par l’écran d’installation (double-clic sur une archive, ou Réglages), puis la confirmation.
  var packageInstall: PackageRequest?
  var packageNotice: String?
  /// Les skills des paquets installés, par playbook, et ce qu’a donné « Copier dans Claude Code ».
  var packageSkills: [String: [InstalledSkill]] = [:]
  var skillCopies: [SkillCopyKey: SkillCopyFeedback] = [:]

  // Semaine.
  var weekOffset = 0
  var week: WeekData?

  // Réglages.
  var preferences = Preferences()
  var appNames: [String: String] = [:]
  /// Icônes des apps de travail, lues avec leurs noms.
  var appIcons: [String: NSImage] = [:]
  var hooks: HookState = .absent
  var settingsPath = "~/.claude/settings.json"
  var login: LoginState = .disabled

  @ObservationIgnored weak var actions: (any AtelierActions)?
  /// Saisies en cours (nom, client, intention), enregistrées aussi quand la fenêtre se ferme ou que l’app quitte :
  /// la vue reste en place, son `onDisappear` ne partirait pas.
  @ObservationIgnored var pendingEdits: [String: () -> Void] = [:]

  /// Où se gardent le côté choisi, la section dépliée et la présentation des projets (éphémère pour les captures).
  @ObservationIgnored private let defaults: UserDefaults

  init(now: Date = Date(), plannedEnd: Date, defaults: UserDefaults = .standard) {
    self.now = now
    self.plannedEnd = plannedEnd
    self.defaults = defaults
    scope = ProjectAudience(rawValue: defaults.string(forKey: "atelier.scope") ?? "") ?? .client
    clientsExpanded = defaults.object(forKey: "atelier.clientsExpanded") as? Bool ?? true
    projectsLayout = ProjectsLayout(rawValue: defaults.string(forKey: "atelier.layout") ?? "") ?? .list
  }

  /// Nom affiché d’un projet à partir de sa clé (sa racine) : le nom choisi sur la fiche, sinon le dossier.
  func projectName(_ key: String?) -> String {
    guard let key, !key.isEmpty else { return "Sans projet" }
    if let item = projects.first(where: { $0.card.root == key }) { return item.card.name }
    return ProjectPaths.name(ofRoot: key)
  }

  /// Fiche ouverte : la dernière de la pile.
  var openProject: String? {
    get { projectPath.last }
    set { projectPath = newValue.map { [$0] } ?? [] }
  }

  /// Passe côté Agence ou Clients. Un client de l’autre côté n’a plus sa place : retour à la liste des projets.
  func choose(scope: ProjectAudience) {
    self.scope = scope
    if case .client = place { go(to: .projects) }
  }

  /// Va à une page de la barre latérale ; revenir sur « Projets » referme la fiche ouverte.
  func go(to place: AtelierPlace) {
    if place == self.place { projectPath = [] }
    self.place = place
  }

  func playbook(_ id: String?) -> Playbook? {
    guard let id else { return nil }
    return playbooks.first { $0.id == id }
  }

  /// Ce que suit la fiche : son playbook réduit à sa voie, et son étape ramenée dans la voie. Le seul endroit où l’app
  /// obtient « le playbook de cette fiche » : l’anneau, la porte, les décisions et le prompt partent de là.
  func followed(_ card: ProjectCard) -> FollowedPlaybook? {
    playbook(card.playbook).map(card.following)
  }

  /// « Design », ou « Marque » sans étape posée ; `nil` sans playbook.
  func stepLabel(_ card: ProjectCard) -> String? {
    guard let followed = followed(card) else { return nil }
    return followed.stage?.title ?? followed.playbook.title
  }

  /// Le projet est-il du côté choisi (Agence ou Clients) ? Sans réponse encore, côté clients.
  func inScope(_ item: ProjectItem) -> Bool {
    (item.card.audience ?? .client) == scope
  }

  func project(_ root: String) -> ProjectItem? {
    projects.first { $0.card.root == root }
  }

  func review(for root: String) -> AIState<ProjectReview> {
    projectReviews[root] ?? .idle
  }

  func commitPendingEdits() {
    for commit in pendingEdits.values { commit() }
  }
}
