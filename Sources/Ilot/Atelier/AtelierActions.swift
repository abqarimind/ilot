import Foundation
import IlotCore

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
  /// la fiche et dans le journal. Le motif ne quitte pas le Mac. Quand la décision ferme le cycle, `lesson` est la
  /// réponse à « Ce que tu retiens de ce cycle ? » (`nil` : sans leçon), écrite dans la base s’il y en a une.
  func decide(root: String, verdict: Verdict, reason: String?, lesson: LessonAnswer?)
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
  /// Montre l’affiche d’un playbook dans l’Atelier, avec les logos de la base et du paquet.
  func showPoster(_ id: String)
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
  /// Enregistre le classement des outils, tel que la personne vient de le poser sur le mur.
  func saveRanking(_ ranking: CatalogRanking)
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
  /// « Exporter » : choisir où, puis écrire le playbook `id` en paquet `.plbk`, en plugin Claude Code ou en paquet
  /// Agent Companies ; la ligne de retour se pose sous lui.
  func exportPlaybook(_ id: String, as format: PlaybookExportFormat)
  /// « Montrer dans le Finder » : ce qu’un export a écrit.
  func revealExport(_ url: URL)
  /// « Choisir un dossier… » : la base de l’entreprise, choisie dans le Finder (création de dossier permise).
  func chooseBase()
  /// « Créer « Mon entreprise » dans Documents ».
  func createBase()
  /// « Montrer dans le Finder » : le dossier de la base.
  func revealBase()
  /// « Déménager mes playbooks » : du dossier d’Îlot vers la base, vérifiés, sans rien supprimer.
  func movePlaybooks()
}
