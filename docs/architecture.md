# La carte du code

Îlot est un paquet SwiftPM avec trois cibles :

| Cible | Rôle |
| --- | --- |
| `IlotCore` | Toute la logique, sans interface : états, textes, calculs, lecture et écriture des fichiers. Testée. |
| `Ilot` | L'app : l'îlot dans l'encoche, la fenêtre de l'Atelier, le lien avec le système. |
| `IlotCoreTests` | Les tests d'IlotCore (Swift Testing). |

## Le trajet d'un évènement

```
Claude Code ──hook──▶ ilot-hook.sh ──▶ events.jsonl (le « spool »)
                                            │
                                   SpoolWatcher / SpoolReader
                                            │
                              SessionBoard (qui travaille, qui attend)
                                   │                    │
                         IslandState → IslandLook       Journal → history/AAAA-MM-JJ.jsonl
                                   │                    │
                          l'îlot (IslandView)      l'Atelier (stats, fil du jour)
```

1. **Les hooks.** `HookInstaller` ajoute `ilot-hook.sh` (`HookScript`) aux hooks de Claude Code. Le script écrit une ligne JSON par évènement dans le spool. Il ne bloque jamais et n'écrit rien sur sa sortie.
2. **Le tableau des sessions.** `SpoolReader` lit les nouvelles lignes, `HookEvent` les décode, `SessionBoard` tient l'état de chaque session : au travail, en attente (terminé, question, autorisation), limite d'usage.
3. **L'état de l'îlot.** `IslandState` choisit quoi dire (calme, à toi, dérive, annonce). `IslandLook` choisit la forme selon le contexte (barre des menus, plein écran). `IslandMetrics` en donne les dimensions.
4. **Le journal.** `Journal` écrit chaque évènement utile dans `history/`, un fichier par jour. `ActivityStats`, `DayTimeline` et `DayFeed` en tirent la journée et la semaine de l'Atelier.

## IlotCore, par sujet

| Sujet | Fichiers |
| --- | --- |
| Hooks et spool | `HookScript`, `HookInstaller`, `HookEvent`, `SpoolReader` |
| Sessions | `SessionBoard`, `SessionBoard+Limit`, `UsageLimit`, `LimitAnnouncer` |
| L'îlot | `IslandState`, `IslandLook`, `IslandMetrics`, `IslandNotice`, `IslandTransition`, `IslandText`, `NotchLayout`, `Pointer`, `FullScreenDetector` |
| Séances | `Seance`, `Preferences` (dont le chemin de la base et le délai avant « bloquée ») |
| Résumés | `Transcript`, `ContextBrief`, `ClaudeBridge`, `AtelierAI`, `AICache` |
| Journal et chiffres | `ActivityRecord`, `ActivityLog`, `JournalCache`, `ActivityStats`, `IntervalSet`, `DayTimeline`, `DayFeed`, `StatFigures` (les bandes de chiffres), `DayAxis` (espacement des heures) |
| Projets | `ProjectPaths`, `ProjectDiscovery`, `ProjectCard`, `ProjectStore`, `IntentReader`, `DesktopSessions`, `DesktopSessionList` |
| Playbooks | `Playbook` (modèle : étapes, porte, verdicts), `PlaybookMarkdown` (lecture et écriture du Markdown), `PlaybookKeys` (les clés et les valeurs en français et en anglais, la langue d’écriture), `PlaybookPrompt` (prompt d'une étape, prompt d'écriture), `PlaybookText` (textes de la porte), `PlaybookDefaults` (base, exemples, modèle en sept cases), `PlaybookLane` (voie courte, ce que suit une fiche : `FollowedPlaybook`), `StageTools` (outils d'une étape rapprochés du catalogue), `PlaybookDetector` (étape devinée d'après les fichiers), `PlaybookLibrary` (dossier des playbooks), `GateDecision` (décider à la porte, la décision dans le journal), `GateOptions` (ce que la carte « Prochaine porte » propose) |
| Paquets de playbook | `Frontmatter` (l’en-tête d’un `AGENTS.md` ou d’un `SKILL.md`), `PlaybookPackage` (le paquet lu depuis un dossier : playbook, postes, skills, modèles, fichiers écartés, références cassées), `PackageScan` (le tour du dossier, sans lien suivi, avec plafonds), `PackageAudit` (ce que l’écran d’installation montre : apports, connecteurs présents ou manquants, signaux ; `installedKeys`, ce qui est déjà chez toi), `PackageArchive` (l’archive `.plbk` : contrôle avec `zipinfo`, ouverture et fabrication avec `ditto`), `PackageOrigin` (d’où vient le fichier, d’après la quarantaine de macOS), `PackageInstaller` (installer un paquet en dossier dans `PlaybookLibrary`, le code des skills laissé de côté sans accord), `PackageLock` (les empreintes SHA-256, `.ilot-install.json` avec `PackageInstallRecord`, la copie `.ilot-origine/`), `PackageUpdate` (`PackageVersion`, et `PackageUpdatePlan` : ce que ferait une nouvelle version, fichier par fichier, et ses refus), `PackageUpdater` (`updatePlan` et `update` : la mise à jour tout ou rien), `SkillCopy` (les skills d’un paquet installé, et leur copie vers Claude Code sans écraser), `PackageInstallScreen` (l’écran calculé : installer, mettre à jour, déjà à jour ou refusé ; en-tête, signaux du plus grave au moins grave, lignes à lire, ce qui change), `PackageText` et `PackageUpdateText` (leurs textes) ; format dans `docs/playbooks.md` |
| Guides | `Guide` (modèle, ordre, textes), `GuideContent`, `GuideContent+Projects`, `GuideContent+Sharing` et `GuideContent+Base` (le texte des sept guides ; « Ta base » montre un vrai fichier de décisions écrit par `DecisionLog`), `GuideSamples` (les données inventées des schémas, tirées du playbook fourni) |
| La base de l’entreprise | `CompanyBase` (le dossier, son arborescence `playbooks/`, `postes/`, `decisions/`, `lecons/`, `rapports/`, le `LISEZ-MOI.md` et le `.gitignore`, créés sans rien écraser ; `relativePath(of:)`), `CompanyBase+Git` (`setUp` : mise en place et premier commit ; `commit` : écrire puis commiter, `BaseWriteOutcome`), `BaseGit` (l’historique : `git` lancé sans shell ni hook ni éditeur, état prêt / en pause / introuvable, commit de chemins précis, jamais `-A` ni `push`, identité de la personne ou « Îlot »), `GitProcess` (le lancement, avec délai maximal), `PlaybookMove` (le déménagement des playbooks, vérifié par `PlaybookLibrary`, l’ancien dossier renommé `playbooks.avant-base`), `DecisionLog` (la section d’une décision dans `decisions/AAAA-MM.md`, `DecisionEntry`), `BaseScreen` (`BaseSummary` lu sur le disque, et le volet Base calculé), `BaseText` (dates à la française, textes du volet, messages des commits) |
| Catalogue | `Catalog` (fiches, modèles, « à revoir », bilan d'un modèle), `CatalogModel`, `CatalogMarkdown` (lecture des fiches), `CatalogLibrary` (dossier fourni puis dossier personnel), `CatalogSearch` (recherche, filtres, tri), `CatalogBrowse` (groupes d'un modèle, balises proposées, symboles), `CatalogText` et `CatalogPageText` (les textes) ; `CatalogLinks` (étapes conseillées, traces de détection), `CatalogMarks` (« Je l’ai », « Pas pour moi »), `CatalogEffect` (effet hérité d’un modèle plus ancien), `CatalogContext` (ce qu’Îlot sait pour conseiller), `CatalogFocus` (projet et modèle regardés, fabrication du contexte, cibles du rapprochement), `CatalogRelevance` (place, verdict, raisons, classement), `CatalogShelves` (les étagères, la règle des 7), `CatalogShelfText` et `CatalogReasonText` (leurs textes) ; format et classement dans `docs/catalogue.md` |
| Environnement de Claude Code | `EnvironmentRoots` (où lire, `CLAUDE_CONFIG_DIR`), `EnvironmentSources` et `EnvironmentSources+MCP` (une fonction par source, des noms seulement), `EnvironmentFiles`, `EnvironmentReader` (l’inventaire : outils, sources illisibles, modèle), `ToolMatcher` (clés normalisées, rapprochement avec les fiches), `ModelDetector` (modèle utilisé, rapproché du catalogue) |
| Fichiers | `IlotFiles` (tous les chemins ; `playbookFolder(base:)` : la base quand elle existe), `AtelierText`, `Notifier` |

## L'app, par sujet

| Sujet | Fichiers |
| --- | --- |
| Démarrage | `main.swift` (assemblage, raccourcis, balayage à deux doigts), `AppDelegate` (relance, fichiers ouverts depuis le Finder) |
| L'îlot | `AppModel` (état observable et animations), `NotchPanel` (le panneau), `IslandView`, `NoticeViews`, `NotchShape`, `Motion`, `PointerTracker`, `MenuBarProbe` |
| Résumés | `BriefCenter` |
| Séances et annonces | `SeanceController`, `Announcements` |
| Journal | `Journal`, `SpoolWatcher` |
| L'Atelier | `AtelierWindow` (fenêtres et menus), `AtelierWindow+Help` (menu Aide), `AtelierController` (actions ; `+Playbooks` : le dossier des playbooks et les paquets ; `+Settings` : réglages, guides, liens et catalogue), `AtelierRefresh` (relecture hors de l'acteur principal), `BaseActions` (Réglages › Base : choisir, créer, montrer, déménager ; les décisions et les playbooks écrits dans la base, commités par l’acteur `BaseWorker`, une écriture à la fois, hors de l’acteur principal), `CatalogActions` (catalogue, marques et lecture de l'installation, en mémoire seulement), `PackageActions` (ouvrir une archive `.plbk` hors de l’acteur principal, la montrer, l’installer ou mettre à jour le paquet installé, « Montrer les deux », copier une skill dans `~/.claude/skills`), `AtelierAIRequests`, `SettingsActions`, `HookSetup` |
| Les écrans | `Atelier/` : `AtelierRoot` (barre latérale, barre d'outils), `TodayPage` (avec `WaitingSection`, `SeanceStrip`, `EmptyDay`), `ProjectsPage`, `ProjectDetailPage`, `WeekPage`, `CataloguePage` (barre de contexte `CatalogueContextBar`, étagères `CatalogueShelf` de cartes `CatalogueCard`, invitation `CatalogueKitInvite`, puis la liste complète `CatalogueList` avec `CatalogueFilters` et `CatalogueRow`), `CatalogueEntryPage` (une fiche, ouverte par `CatalogueForYou`) et `CatalogueModelPage` (ce qu'un modèle a changé), `GuidesPage` (liste des guides) et `GuidePage` (un guide, avec `GuideFigures`, `GuideProjectFigures` et `IslandMiniature` pour les schémas), `SettingsPage` (barre latérale des volets, puis un volet `Settings…Pane` par fichier, dont `SettingsBasePane`), `PackageInstallSheet`, `PackageInstallSections` et `PackageUpdateSections` (l’écran d’installation ou de mise à jour d’un paquet, en feuille sur l’Atelier, « Ce qui change », « Déjà à jour », et la confirmation `PackageNotice`), `SettingsPackageSkills` (les skills d’un paquet installé et « Copier dans Claude Code », dans Réglages › Playbooks), et une carte par fichier |
| L'état des écrans | `Atelier/AtelierState` (observable), le protocole `Atelier/AtelierActions`, `Atelier/AtelierState+Base` (`BasePanel` : la base lue, le dossier des playbooks, le compte rendu d’un geste), `Atelier/AtelierStatus` (hooks, ouverture à la connexion), `Atelier/AtelierState+Catalog` (contexte et étagères du catalogue), `Atelier/AtelierState+Package` (le paquet montré, `PackageRequest` et son plan de mise à jour, le retour d’une copie de skill) ; `Atelier/AtelierPlace` (pages de la barre latérale, détours sans raccourci, routes du catalogue, ‹ et ⌘[) |
| Composants partagés | `Atelier/AtelierTheme`, `AtelierControls`, `DurationDial`, `CycleViews`, `StatBand` |
| Captures de revue (debug) | `Review/ReviewSnapshots` et `ReviewSnapshots+Scene` (les scènes), `ReviewSnapshots+Package` (la feuille d’installation), `ReviewFixtures` (projets, playbook inventé, journal), `ReviewFixtures+Catalog` (catalogue inventé), `ReviewFixtures+Package` et `ReviewFixtures+PackageUpdate` (paquets et mises à jour inventés), `ReviewFixtures+Base` (une base inventée, sans disque ni `git`) : `ILOT_SNAPSHOTS=<dossier>` (et `ILOT_SNAPSHOT_ONLY=scène,scène` pour n’en prendre que certaines, `ILOT_SNAPSHOT_PANE=base` pour un seul volet des réglages), voir DESIGN_SPEC.md § 8 |

## Les fichiers de l'utilisateur

Tout est dans `~/Library/Application Support/Ilot/` (voir `IlotFiles`), sauf ce qui va dans la base quand elle est choisie :

| Fichier | Contenu |
| --- | --- |
| `events.jsonl` | Le spool des hooks, vidé au-delà de 5 Mo |
| `history/AAAA-MM-JJ.jsonl` | Le journal durable, un fichier par jour |
| `seances.json` | L'historique des séances |
| `projects.json` | Les fiches projet |
| `playbooks/*.md` | Les playbooks de l'utilisateur, tant qu’il n’a pas de base ; après le déménagement, l’ancien dossier s’appelle `playbooks.avant-base` |
| `playbooks/<id>/` | Un paquet installé : `PLAYBOOK.md`, ses postes, skills et modèles ; `.ilot-install.json` (version, provenance, jour, auteurs, skills dont le code a été laissé de côté, empreinte de chaque fichier amont), `.ilot-origine/` (la version amont intacte) et, après une mise à jour, `.ilot-proposee/` (les nouvelles versions des fichiers que tu avais modifiés) |
| `catalogue/*.md` | Les fiches personnelles du catalogue, lues seulement ; une fiche de même nom remplace la fiche fournie |
| `catalogue-marks.json` | Les marques posées sur les fiches : « Je l’ai », « Pas pour moi » |
| `preferences.json` | Horaires, apps de travail, délai de dérive, marques de l'agence, modèle choisi pour le catalogue, accord pour lire l’installation, chemin de la base, délai avant « bloquée » |
| `ai-cache/` | Les réponses de l'IA du jour |

La base (`CompanyBase`), dans le dossier choisi par la personne (Réglages › Base) :

| Fichier | Contenu |
| --- | --- |
| `LISEZ-MOI.md`, `.gitignore` | Écrits à la création s’ils manquent, jamais réécrits |
| `playbooks/` | Les playbooks et les paquets installés : `PlaybookLibrary` y lit et y écrit quand la base existe. Le playbook de départ n’y est écrit que si on l’ouvre |
| `postes/` | Les fiches de poste (lues, remplies plus tard) |
| `decisions/AAAA-MM.md` | Chaque décision prise à une porte, avec son motif (`DecisionLog`) |
| `lecons/`, `rapports/` | Créés vides ; remplis par les boucles et le rapport du matin |
| `.git/` | L’historique : un commit par écriture d’Îlot, de ses seuls fichiers (« Décision : La Ruche › Plateforme, Validé », « Playbook installé : Marque 1.1.0 », « Playbooks déménagés dans la base »). Îlot ne pousse jamais. Un dépôt existant est gardé ; un dossier rangé dans le dépôt d’un autre projet reçoit son propre dépôt |

## Les playbooks dans le code

- `PlaybookLibrary` lit le dossier `playbooks/` : la base « Développement » d'abord, puis les autres par titre. Un dossier qui contient un `PLAYBOOK.md` (un paquet installé) compte comme un fichier ; un fichier `.md` l’emporte sur un dossier du même nom.
- `PlaybookDetector` devine l'étape d'un projet : c'est celle qui suit la dernière étape dont le fichier existe (à la racine, ou dans `docs`, `doc`, `brand`, `marque`, `campaign`, `campagne`, `playbook`).
- La fiche garde le playbook, l'étape et le numéro du cycle (`ProjectCard`). Un choix fait à la main n'est jamais remplacé par une proposition.
- À la porte d'une étape, `ProjectCard.decide` applique un verdict : le premier déclaré (ou un verdict « (suite) ») fait avancer, les autres laissent l'étape en place. La dernière décision reste sur la fiche (`lastDecision`), chacune est écrite dans le journal (`k: gate`, voir `GateRecord`). Ce n'est pas un évènement de hook : le motif n'entre ni dans les chiffres ni dans les prompts de l'IA. Avec une base, `AtelierController.decide` passe aussi la décision à `BaseActions.record` (`DecisionLog.record`, hors de l’acteur principal) ; une écriture ratée ne bloque jamais la décision.
- La fiche garde aussi sa voie (`lane`). `AtelierState.followed` est le seul endroit où l'app obtient « le playbook de cette fiche » : `ProjectCard.following` le réduit à la voie et ramène l'étape dans la voie. L'anneau, la porte, `decide` et le prompt partent de là.
- `StageTools` rapproche les `outils:` d'une étape du catalogue (nom passé en slug = identifiant d'une fiche) pour la carte « Prochaine porte ».
- `PlaybookKeys` reconnaît les clés et les valeurs dans les deux langues. `Playbook.markdown` écrit en français (galerie, Réglages) ; `markdown(language: .english)` écrit les paquets, avec `format: playbook/1`.
- `PlaybookPackage.read(directory:)` lit un paquet (dossier) sans suivre de lien ni lire un fichier imprévu ; `PackageAudit.audit(_:installed:)` le confronte aux clés `ToolMatcher.normalize` de l’installation. Une archive `.plbk` ouverte (double-clic, `AppDelegate`, ou Réglages) passe par `PackageActions` : `PackageArchive.load` dans un dossier temporaire, `PackageOrigin.read`, puis `PackageInstallSheet` montre `PackageInstallScreen`. « Installer » appelle `PlaybookLibrary.install(_:from:approvedCodeSkills:origin:)`, puis relit les playbooks. Si le paquet est déjà installé, `PackageActions.load` calcule aussi `PlaybookLibrary.updatePlan(for:from:)` ; l’écran passe en mise à jour, et « Mettre à jour » appelle `PlaybookLibrary.update(_:from:approvedCodeSkills:origin:)`, qui recalcule le plan au moment d’écrire.
- `PlaybookPrompt` fabrique le prompt d'une étape (voie courte et outils compris), et le prompt qui fait écrire un nouveau playbook par Claude.

## Le catalogue et l'installation

`CatalogActions` relit les fiches et les marques à l'activation de la fenêtre, hors de l'acteur principal. Si la personne l'a accepté (`Preferences.readsEnvironment`), elle lit ensuite l'installation de Claude : `EnvironmentRoots.standard` (avec les dossiers des projets suivis), `EnvironmentReader`, puis `ToolMatcher` contre les cibles des fiches. Les applications des traces `app:` sont cherchées avec `NSWorkspace` avant de quitter l'acteur principal. Le résultat (fiche → genre en mots, clés des outils allumés pour les connecteurs d’un paquet, sources illisibles, modèle vu en dernier) reste en mémoire dans `AtelierState` : il n'est jamais écrit, ni envoyé à `ClaudeBridge`. Le mode de capture (`ILOT_SNAPSHOTS`) ne crée pas de contrôleur et ne lit jamais l'installation.

## Les résumés par l'IA

`ClaudeBridge` lance la commande `claude -p` de l'utilisateur, avec le modèle Haiku, sans outil, sans MCP, sans session gardée. Îlot ne parle à aucun serveur lui-même. La variable `ILOT_BRIDGE` empêche les hooks de se déclencher sur ces appels.
