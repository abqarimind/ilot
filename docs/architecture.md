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
| Journal et chiffres | `ActivityRecord`, `ActivityLog`, `JournalCache`, `ActivityStats`, `IntervalSet`, `DayTimeline`, `DayFeed`, `StatFigures` (les bandes de chiffres), `DayAxis` (espacement des heures) ; pour le fil : `FeedPrompt` (ce qu’une demande est vraiment, la réponse de l’agent), `DayEpisodes` (la liste en séquences), `ThreadScale` (l’axe et ses coupures), `ThreadMoment` (la bulle du survol) |
| Projets | `ProjectPaths`, `ProjectDiscovery`, `ProjectCard` (dont le rythme, le début du cycle et la dernière leçon), `ProjectStore`, `IntentReader`, `DesktopSessions`, `DesktopSessionList` |
| Ton attention | `AttentionLedger` (`ProjectSignals` : la fiche, son playbook, sa dernière session, le fichier de son étape ; `AttentionEntry` : session, porte ou boucle, phrase, « depuis », geste ; la liste triée de la plus ancienne à la plus récente ; `AttentionText` : la charge du jour), `MorningReport` (trois lignes par boucle, d’après `LoopHealth`, le journal et le fichier de l’étape ; `ReportText`), `MorningReport+Base` (`rapports/AAAA-MM-JJ.md`, « depuis le dernier rapport », l’écriture une fois par jour sans réécrire, puis le commit) |
| Boucles | `LoopRhythm` (aucun, chaque jour, chaque semaine, toutes les deux semaines, chaque mois ; lu et écrit en français et en anglais, texte court de l’interface), `LoopRhythm+Calendar` (prochaine date du rythme, échéance d’un cycle d’après la date du rythme la plus proche de son début, boucle tue ; calendrier injecté), `ProjectCard+Loop` (`LessonAnswer`, `CycleLesson`, rythme proposé par le playbook ou choisi, `cycleClosedWithoutLesson`, `ProjectStore.refreshRhythms`), `LessonLog` (la leçon dans `lecons/AAAA-MM.md`, `LessonEntry`, `LessonText`), `LoopHealth` (`StageFile`, l’état le plus grave d’une boucle et sa phrase, l’échéance ; `waitingGate`, la porte qui attend une décision, sans délai ; `conditions` rend tous les états, du plus grave au moins grave ; `LoopText`), `LoopText+Rhythm` (le choix du rythme, le délai « bloquée ») |
| Playbooks | `Playbook` (modèle : étapes, porte, verdicts), `PlaybookMarkdown` (lecture et écriture du Markdown), `PlaybookKeys` (les clés et les valeurs en français et en anglais, la langue d’écriture), `PlaybookPrompt` (prompt d'une étape, prompt d'écriture), `PlaybookText` (textes de la porte), `PlaybookDefaults` (base, exemples, modèle en sept cases), `PlaybookLane` (voie courte, ce que suit une fiche : `FollowedPlaybook`), `StageTools` (outils d'une étape rapprochés du catalogue), `PlaybookDetector` (étape devinée d'après les fichiers ; `stageFile` : le fichier de l’étape en cours et sa date), `PlaybookLibrary` (dossier des playbooks), `GateDecision` (décider à la porte, la décision dans le journal), `GateOptions` (ce que la carte « Prochaine porte » propose) |
| Paquets de playbook | `Frontmatter` (l’en-tête d’un `AGENTS.md` ou d’un `SKILL.md`), `PlaybookPackage` (le paquet lu depuis un dossier : playbook, postes, skills, modèles, fichiers écartés, références cassées), `PackageScan` (le tour du dossier, sans lien suivi, avec plafonds), `PackageAudit` (ce que l’écran d’installation montre : apports, connecteurs présents ou manquants, signaux ; `installedKeys`, ce qui est déjà chez toi), `PackageArchive` (l’archive `.plbk` : contrôle avec `zipinfo`, ouverture et fabrication avec `ditto`), `PackageOrigin` (d’où vient le fichier, d’après la quarantaine de macOS), `PackageInstaller` (installer un paquet en dossier dans `PlaybookLibrary`, le code des skills laissé de côté sans accord), `PackageLock` (les empreintes SHA-256, `.ilot-install.json` avec `PackageInstallRecord`, la copie `.ilot-origine/`), `PackageUpdate` (`PackageVersion`, et `PackageUpdatePlan` : ce que ferait une nouvelle version, fichier par fichier, et ses refus), `PackageUpdater` (`updatePlan` et `update` : la mise à jour tout ou rien), `SkillCopy` (les skills d’un paquet installé, et leur copie vers Claude Code sans écraser), `PackageInstallScreen` (l’écran calculé : installer, mettre à jour, déjà à jour ou refusé ; en-tête, signaux du plus grave au moins grave, lignes à lire, ce qui change), `PackageText` et `PackageUpdateText` (leurs textes) ; format dans `docs/playbooks.md` |
| Exports | `PlaybookExport` (`PlaybookExportFormat`, `PlaybookLibrary.export` : le paquet propre préparé dans un dossier temporaire, puis l’un des trois formats), `ExportPlacement` (`ExportFile`, le nom libre « marque-2 », l’écriture dans un élément caché voisin renommé à la fin), `PluginExport` (le plugin Claude Code, chemin → fichier), `AgentCompaniesExport` (le paquet Agent Companies), `ExportMetadata` (`metadata.ilot`, les noms courts des étapes), `ExportYAML` (`ExportValue`, l’en-tête YAML écrit à la main et le même arbre en JSON), `ExportText`, `ExportText+Plugin` et `ExportText+Companies` (le menu, `ExportOutcome` et la ligne de retour ; le texte des fichiers écrits) |
| Guides | `Guide` (modèle, ordre, textes), `GuideContent`, `GuideContent+Projects`, `GuideContent+Sharing`, `GuideContent+Base`, `GuideContent+Loops` et `GuideContent+Report` (le texte des huit guides ; « Ta base » montre un vrai fichier de décisions écrit par `DecisionLog`, « Tes boucles » un vrai fichier de leçons écrit par `LessonLog` et un vrai rapport écrit par `MorningReport`), `GuideSamples` (les données inventées des schémas, tirées du playbook fourni) |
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
| L'Atelier | `AtelierWindow` (fenêtres et menus), `AtelierWindow+Help` (menu Aide), `AtelierController` (actions ; `+Playbooks` : le dossier des playbooks et les paquets ; `+Settings` : réglages, guides, liens et catalogue), `AtelierRefresh` (relecture hors de l'acteur principal), `BaseActions` (Réglages › Base : choisir, créer, montrer, déménager ; les décisions, les leçons et les playbooks écrits dans la base, commités par l’acteur `BaseWorker`, une écriture à la fois, hors de l’acteur principal), `CatalogActions` (catalogue, marques et lecture de l'installation, en mémoire seulement), `PackageActions` (ouvrir une archive `.plbk` hors de l’acteur principal, la montrer, l’installer ou mettre à jour le paquet installé, « Montrer les deux », copier une skill dans `~/.claude/skills`), `ExportActions` (« Exporter » : le choix de l’emplacement, l’écriture hors de l’acteur principal, la ligne de retour, « Montrer dans le Finder »), `AtelierAIRequests`, `SettingsActions`, `HookSetup` |
| Les écrans | `Atelier/` : `AtelierRoot` (barre latérale, barre d'outils), `TodayPage` (avec `MorningReportCard`, le rapport du matin repliable, `WaitingSection`, « Ce qui t’attend », `SeanceStrip`, `EmptyDay`, et le fil : `DayThread`, sa frise `DayLanes` et sa bulle `ThreadProbeCard`, sa liste `DayEpisodeList`), `ProjectsPage`, `ProjectDetailPage` (avec `NextGateCard` et `GateSummary`, la porte et la santé de la boucle), `LoopViews` (`LoopHealthLine`, `LoopBadge` dans Projets, `RhythmChoice` sur la fiche, la feuille `LessonSheet`), `WeekPage`, `CataloguePage` (barre de contexte `CatalogueContextBar`, étagères `CatalogueShelf` de cartes `CatalogueCard`, invitation `CatalogueKitInvite`, puis la liste complète `CatalogueList` avec `CatalogueFilters` et `CatalogueRow`), `CatalogueEntryPage` (une fiche, ouverte par `CatalogueForYou`) et `CatalogueModelPage` (ce qu'un modèle a changé), `GuidesPage` (liste des guides) et `GuidePage` (un guide, avec `GuideFigures`, `GuideProjectFigures` et `IslandMiniature` pour les schémas), `SettingsPage` (barre latérale des volets, puis un volet `Settings…Pane` par fichier, dont `SettingsBasePane`), `PackageInstallSheet`, `PackageInstallSections` et `PackageUpdateSections` (l’écran d’installation ou de mise à jour d’un paquet, en feuille sur l’Atelier, « Ce qui change », « Déjà à jour », et la confirmation `PackageNotice`), `SettingsPackageSkills` (les skills d’un paquet installé et « Copier dans Claude Code », dans Réglages › Playbooks), `SettingsPlaybookExport` (le menu « Exporter » et la ligne de retour `ExportOutcomeRow`), et une carte par fichier |
| L'état des écrans | `Atelier/AtelierState` (observable), le protocole `Atelier/AtelierActions`, `Atelier/AtelierState+Base` (`BasePanel` : la base lue, le dossier des playbooks, le compte rendu d’un geste), `Atelier/AtelierState+Loop` (`LessonRequest`, le rythme et la santé d’une fiche, la base pour le prompt), `Atelier/AtelierState+Attention` (« Ce qui t’attend », `signals`, le rapport déplié ou lu, ouvrir une fiche depuis Aujourd’hui), `Atelier/AtelierStatus` (hooks, ouverture à la connexion), `Atelier/AtelierState+Catalog` (contexte et étagères du catalogue), `Atelier/AtelierState+Package` (le paquet montré, `PackageRequest` et son plan de mise à jour, le retour d’une copie de skill), `AtelierState.exportOutcome` (le dernier export) ; `Atelier/AtelierPlace` (pages de la barre latérale, détours sans raccourci, routes du catalogue, ‹ et ⌘[) |
| Composants partagés | `Atelier/AtelierTheme`, `AtelierControls`, `DurationDial`, `CycleViews`, `StatBand` |
| Captures de revue (debug) | `Review/ReviewSnapshots` et `ReviewSnapshots+Scene` (les scènes), `ReviewSnapshots+Package` (la feuille d’installation), `ReviewFixtures` (projets, playbook inventé, journal), `ReviewFixtures+Catalog` (catalogue inventé), `ReviewFixtures+Package` et `ReviewFixtures+PackageUpdate` (paquets et mises à jour inventés), `ReviewFixtures+Base` (une base inventée, sans disque ni `git`), `ReviewFixtures+Loops` et `ReviewSnapshots+Loops` (une boucle par état de santé, la feuille de leçon), `ReviewFixtures+Attention` (une porte hors boucle, le rapport du matin calculé : scènes `aujourdhui-rapport`, `aujourdhui-sans-boucle` et `aujourdhui-ouvrir-fiche`) : `ILOT_SNAPSHOTS=<dossier>` (et `ILOT_SNAPSHOT_ONLY=scène,scène` pour n’en prendre que certaines, `ILOT_SNAPSHOT_PANE=base` pour un seul volet des réglages), voir DESIGN_SPEC.md § 8 |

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
| `catalogue-tri.json` | Le classement des outils fait sur le mur de classement : une bande par outil, un ordre, une raison |
| `preferences.json` | Horaires, apps de travail, délai de dérive, marques de l'agence, modèle choisi pour le catalogue, accord pour lire l’installation, chemin de la base, délai avant « bloquée » |
| `ai-cache/` | Les réponses de l'IA du jour |

La base (`CompanyBase`), dans le dossier choisi par la personne (Réglages › Base) :

| Fichier | Contenu |
| --- | --- |
| `LISEZ-MOI.md`, `.gitignore` | Écrits à la création s’ils manquent, jamais réécrits |
| `playbooks/` | Les playbooks et les paquets installés : `PlaybookLibrary` y lit et y écrit quand la base existe. Le playbook de départ n’y est écrit que si on l’ouvre |
| `postes/` | Les fiches de poste (lues, remplies plus tard) |
| `decisions/AAAA-MM.md` | Chaque décision prise à une porte, avec son motif (`DecisionLog`) |
| `lecons/AAAA-MM.md` | La leçon de chaque fin de cycle, ou « Rien à retenir. » (`LessonLog`) |
| `rapports/AAAA-MM-JJ.md` | Le rapport du matin (`MorningReport`), écrit au premier calcul de la journée s’il manque, jamais réécrit |
| `.git/` | L’historique : un commit par écriture d’Îlot, de ses seuls fichiers (« Décision : La Ruche › Plateforme, Validé », « Leçon : Lettre du jeudi, cycle 12 », « Playbook installé : Marque 1.1.0 », « Rapport du matin du 8 décembre », « Playbooks déménagés dans la base »). Îlot ne pousse jamais. Un dépôt existant est gardé ; un dossier rangé dans le dépôt d’un autre projet reçoit son propre dépôt |

## Les playbooks dans le code

- `PlaybookLibrary` lit le dossier `playbooks/` : la base « Développement » d'abord, puis les autres par titre. Un dossier qui contient un `PLAYBOOK.md` (un paquet installé) compte comme un fichier ; un fichier `.md` l’emporte sur un dossier du même nom.
- `PlaybookDetector` devine l'étape d'un projet : c'est celle qui suit la dernière étape dont le fichier existe (à la racine, ou dans `docs`, `doc`, `brand`, `marque`, `campaign`, `campagne`, `playbook`).
- La fiche garde le playbook, l'étape et le numéro du cycle (`ProjectCard`). Un choix fait à la main n'est jamais remplacé par une proposition.
- À la porte d'une étape, `ProjectCard.decide` applique un verdict : le premier déclaré (ou un verdict « (suite) ») fait avancer, les autres laissent l'étape en place. La dernière décision reste sur la fiche (`lastDecision`), chacune est écrite dans le journal (`k: gate`, voir `GateRecord`). Ce n'est pas un évènement de hook : le motif n'entre ni dans les chiffres ni dans les prompts de l'IA. Avec une base, `AtelierController.decide` passe aussi la décision à `BaseActions.record` (`DecisionLog.record`, hors de l’acteur principal) ; une écriture ratée ne bloque jamais la décision.
- La fiche garde aussi sa voie (`lane`). `AtelierState.followed` est le seul endroit où l'app obtient « le playbook de cette fiche » : `ProjectCard.following` le réduit à la voie et ramène l'étape dans la voie. L'anneau, la porte, `decide` et le prompt partent de là.
- `StageTools` rapproche les `outils:` d'une étape du catalogue (nom passé en slug = identifiant d'une fiche) pour la carte « Prochaine porte ».
- `PlaybookKeys` reconnaît les clés et les valeurs dans les deux langues. `Playbook.markdown` écrit en français (galerie, Réglages) ; `markdown(language: .english)` écrit les paquets, avec `format: playbook/1`.
- `PlaybookPackage.read(directory:)` lit un paquet (dossier) sans suivre de lien ni lire un fichier imprévu ; `PackageAudit.audit(_:installed:)` le confronte aux clés `ToolMatcher.normalize` de l’installation. Une archive `.plbk` ouverte (double-clic, `AppDelegate`, ou Réglages) passe par `PackageActions` : `PackageArchive.load` dans un dossier temporaire, `PackageOrigin.read`, puis `PackageInstallSheet` montre `PackageInstallScreen`. « Installer » appelle `PlaybookLibrary.install(_:from:approvedCodeSkills:origin:)`, puis relit les playbooks. Si le paquet est déjà installé, `PackageActions.load` calcule aussi `PlaybookLibrary.updatePlan(for:from:)` ; l’écran passe en mise à jour, et « Mettre à jour » appelle `PlaybookLibrary.update(_:from:approvedCodeSkills:origin:)`, qui recalcule le plan au moment d’écrire.
- « Exporter » (Réglages › Playbooks) passe par `ExportActions` : un `NSSavePanel` pour l’archive, un `NSOpenPanel` de dossier pour les deux autres formats, puis `PlaybookLibrary.export(_:as:to:)` hors de l’acteur principal. L’export prépare d’abord le paquet propre (un `.md` ou la base intégrée réécrits en anglais ; un paquet installé copié d’après `PlaybookPackage.read` et `copyList`, sans `.ilot-*`, sans lien, sans le code de `codeLeftOut`), le relit, puis écrit `PackageArchive.create`, `PluginExport.files` ou `AgentCompaniesExport.files` par `ExportPlacement`. `ExportOutcome` donne la ligne de retour.
- `PlaybookPrompt` fabrique le prompt d'une étape (voie courte et outils compris ; pour une boucle, quand la base existe, une ligne qui invite l’agent à relire ses décisions et ses leçons, par le chemin des dossiers `decisions/` et `lecons/`), et le prompt qui fait écrire un nouveau playbook par Claude.

## Les boucles dans le code

- Un projet devient une boucle quand il a un rythme (`LoopRhythm`). `ProjectCard.loopRhythm(proposedBy:)` rend celui que la personne a choisi (`setRhythm`, « Aucun » compris), sinon celui de la clé `rythme:` du playbook. `ProjectStore.refreshRhythms` (à la découverte et à chaque enregistrement) recopie la proposition sur la fiche et pose `cycleStartedAt` quand la boucle commence à être suivie.
- À la dernière étape, un verdict qui avance ferme le cycle (`GateOptions.Choice.closesCycle`). La carte « Prochaine porte » pose alors `AtelierState.lessonRequest` ; la feuille `LessonSheet` rappelle `decide(root:verdict:reason:lesson:)` avec la leçon ou « Rien à retenir ». `ProjectCard.decide` pose `cycleStartedAt` et `lastLesson` ; sans réponse, `lastLesson` reste vide et la boucle est « sans leçon ». Avec une base, `BaseActions.record(_ entry: LessonEntry)` écrit et commite la leçon hors de l’acteur principal ; une écriture ratée ne bloque jamais le nouveau cycle.
- La santé (`LoopHealth.assess`) est une fonction pure : la fiche, le playbook, l’heure, `Preferences.blockedDelay` (Réglages › Base), la dernière activité du projet (`ProjectItem.lastActivity`, tirée du journal et des sessions Desktop) et le fichier de l’étape (`ProjectItem.stageFile`, lu par `AtelierRefresh.stageFiles` hors de l’acteur principal). Un fichier plus ancien que le début du cycle est celui du cycle d’avant : il ne bloque rien. Le rapport du matin et « Ce qui t’attend » partent de `LoopHealth.assess`, de `due` et de `isDue(on:calendar:)`.

## Ton attention dans le code

- **Ce qui t’attend.** `AtelierState.attention` (sur l’acteur principal, un calcul court) passe à `AttentionLedger` les sessions de l’îlot (`WaitingItem` → `AttentionEntry.session`) et les signaux de chaque fiche (`signals`). Une porte vaut pour tout projet : `LoopHealth.waitingGate`, la règle de « Bloquée » sans le délai. Une boucle due aujourd’hui ou en retard ne s’ajoute que si sa porte n’attend pas déjà. La liste remplace les seules sessions dans `WaitingSection` ; le compte de la barre latérale la suit. « Ouvrir la fiche » passe par `AtelierState.open(project:)` : la fiche est posée après le changement de page (`pendingProject`), qui vide sinon la pile.
- **Le rapport du matin.** `AtelierRefresh.run` (hors de l’acteur principal) lit le journal depuis le dernier rapport (`MorningReport.since(in:)`, au plus une semaine ; 24 h sans base), calcule `MorningReport.make` et le pose dans `AtelierSnapshot.morningReport`. Si la base existe et n’a pas le fichier du jour, `RefreshResult.reportToWrite` le rend ; `AtelierController` le passe à `BaseActions.write` une fois les projets découverts (leur dernière activité est alors connue), et `BaseWorker` l’écrit puis le commite. `MorningReport.write` ne réécrit jamais un rapport du jour. Rien ne passe par `ClaudeBridge`.
- **Lu dans la journée.** La carte s’ouvre dépliée tant que `AtelierState.reportReadDay` n’est pas aujourd’hui (gardé dans les préférences de l’app, `atelier.reportRead`). Quitter Aujourd’hui pour une autre page, ou fermer l’Atelier, la marque lue ; un clic sur l’en-tête la déplie ou la replie à la main.

## Le catalogue et l'installation

`CatalogActions` relit les fiches et les marques à l'activation de la fenêtre, hors de l'acteur principal. Si la personne l'a accepté (`Preferences.readsEnvironment`), elle lit ensuite l'installation de Claude : `EnvironmentRoots.standard` (avec les dossiers des projets suivis), `EnvironmentReader`, puis `ToolMatcher` contre les cibles des fiches. Les applications des traces `app:` sont cherchées avec `NSWorkspace` avant de quitter l'acteur principal. Le résultat (fiche → genre en mots, clés des outils allumés pour les connecteurs d’un paquet, sources illisibles, modèle vu en dernier) reste en mémoire dans `AtelierState` : il n'est jamais écrit, ni envoyé à `ClaudeBridge`. Le mode de capture (`ILOT_SNAPSHOTS`) ne crée pas de contrôleur et ne lit jamais l'installation.

## Les résumés par l'IA

`ClaudeBridge` lance la commande `claude -p` de l'utilisateur, avec le modèle Haiku, sans outil, sans MCP, sans session gardée. Îlot ne parle à aucun serveur lui-même. La variable `ILOT_BRIDGE` empêche les hooks de se déclencher sur ces appels.
