# Îlot : la spec de design

Ce document sert de référence pour la refonte de l’Atelier, puis de l’îlot. Un écart à la spec se décide ici avant d’entrer dans le code.

## 1. La thèse

**Îlot te dit quand c’est à toi.** La couleur n’apparaît que lorsque quelque chose t’attend. Tout le reste est natif, calme et lisible en clair comme en sombre.

- L’Atelier suit l’apparence du système, sans réglage propre à l’app (`dark-mode.md` › « Avoid offering an app-specific appearance setting »).
- L’îlot reste noir. Il prolonge l’encoche matérielle : ce n’est pas une couche de contrôles posée sur du contenu.
- Les composants système portent la navigation et les contrôles. L’identité tient dans trois choses : un moment signature par écran, la règle de l’ambre et la voix française en « tu ».
- L’icône dit la même chose : l’îlot noir au centre (toi), les anneaux des projets en étapes autour, comme des ronds dans l’eau, et une seule étape en ambre, celle qui t’attend. Source dans `Resources/Logo/`, `make icon` la redessine.

## 2. Couleur

Chaque couleur a un seul sens.

| Jeton | Sens | Clair | Sombre |
|---|---|---|---|
| `Signal.waiting` | **À toi** : texte, pastille, segment d’attente | `#9A5000` | `systemOrange` `#FF9230` |
| `Signal.ready` | Terminé, à relire. Pastille seulement, jamais du texte. Dans l’îlot, et dans l’Atelier là où l’état le distingue | `#248A3D` | `systemGreen` `#30D158` |
| `Signal.error` | Échec : hooks absents, nom déjà pris, IA en erreur | `systemRed` | `systemRed` |
| Accent | Contrôles et sélection dessinés par le système, rien d’autre | `Color.accentColor`, celui du réglage système | idem |

- Contrastes calculés, pire cas compris : un panneau posé sur l’ancien fond gris `#ECECEC` de macOS 15.

  | | Fond blanc | Panneau sur blanc | `#ECECEC` | Panneau sur `#ECECEC` |
  |---|---|---|---|---|
  | `#9A5000` (texte, 4,5:1 exigé) | 5,96 | 5,37 | 5,05 | 4,56 |
  | `#248A3D` (graphique, 3:1 exigé) | 4,40 | 3,96 | 3,72 | 3,36 |

  En sombre, sur `#1E1E1E` puis sur un panneau : ambre 7,47 et 6,52, vert 8,25 et 7,20. En clair, `systemOrange` plafonne à 2,31:1, d’où la variante foncée de l’ambre ; `#A85700` tombait à 3,99:1 sur un panneau gris.
- Les couleurs adaptatives passent par `NSColor(name:dynamicProvider:)`, avec une branche pour `.accessibilityHighContrastAqua` et une pour `.accessibilityHighContrastDarkAqua`. Valeurs fixées en P1 ; les textes tiennent 7:1 sur un panneau, pire cas compris :

  | Contraste accru | Clair | Pire cas clair | Sombre | Pire cas sombre |
  |---|---|---|---|---|
  | `Signal.waiting` | `#6E3900` | 7,14 | `#FFB24D` | 8,12 |
  | `Tone.secondary` | `#3D3D40` | 8,28 | `#D0D0D4` | 9,46 |
  | `Signal.ready` (graphique) | `#1A6B2E` | 5,04 | `#5BE07D` | 8,59 |
- **Neutres** (`Tone`). Jamais d’opacité de blanc.
  - Texte : `Tone.primary` (`.primary`) et `Tone.secondary`. Le gris secondaire du système ne tient que 3,10:1 en clair : `Tone.secondary` vaut `#626266` en clair (6,07 sur blanc, 4,64 au pire, panneau sur `#ECECEC`) et reprend `secondaryLabelColor` en sombre (6,92).
  - `Tone.tertiary` (1,66:1 en clair) ne sert qu’aux textes d’exemple et aux éléments désactivés, jamais à une information. `Tone.quaternary` ne sert qu’aux graphiques.
  - Les agents au travail (`Tone.work`, `secondaryLabelColor`) et la séance (`Tone.seance`, `quaternaryLabelColor`) sont en gris. Ce sont des `NSColor` dynamiques : un `Color.primary.opacity` passé en teinte à un contrôle AppKit se résout en noir. La dérive est en ambre hachuré : c’est du temps où un agent t’attendait (voir § 6, « Écarts et décisions »).
  - `ProgressView` peint en noir toute teinte translucide sur macOS : les jauges neutres passent par `MeterBar`.
- **Le contenu n’utilise jamais l’accent.** Un accent système réglé sur orange se confondrait avec l’ambre. La séance, l’étape en cours, la ligne de l’heure et les anneaux restent donc en neutres (`.primary`, `.secondary`, `.quaternary`).
- **Surfaces.**
  - Le fond de page reste celui de la fenêtre.
  - Un panneau est un rectangle arrondi rempli de `Color(nsColor: .tertiarySystemFill)` (noir ou blanc à 4,7 %), sans bordure. On écarte `.quaternarySystemFill` (2,7 %), trop pâle, et `.quinary`, qui dépend du style de premier plan hérité. Confirmé sur les captures de P1.
  - Avec Contraste accru, le panneau reçoit un filet `.separator` de 1 pt.
  - L’inspecteur n’a pas de panneaux : des sections séparées par `Divider()`.
- **Retirés** :
  - la menthe `#7EFADB`, le violet `depth`, `Tone.background`, `Tone.sidebar` et `.tint(Tone.mint)` ;
  - `.scrollContentBackground(.hidden)` ;
  - le forçage `.darkAqua` (`AtelierWindow.swift:111,127`).

## 3. Typographie

On utilise SF partout, avec les styles de texte de macOS et sans tracking manuel (`typography.md` › « Minimize the number of typefaces »). Tailles vérifiées avec `NSFont.preferredFont` :

| Usage | Style | Taille |
|---|---|---|
| Titre de page | `navigationTitle` / `navigationSubtitle` dans la barre d’outils (déjà en place) | système |
| Élément signature de la page | `.title.weight(.semibold)` | 22 |
| Titre de section | `.headline` | 13 gras |
| Titre de ligne | `.body.weight(.medium)` | 13 |
| Corps | `.body` | 13 |
| Secondaire | `.callout` + `Tone.secondary` | 12 |
| Légende | `.subheadline` | 11 |
| Axe, graduation | `.caption` | 10, le minimum (`typography.md`) |

- Les chiffres prennent `.monospacedDigit()`. Les fichiers et les chemins prennent `.monospaced()`.
- **Exceptions.** `DurationReadout` est en `.rounded` (partagé avec l’îlot). Les graphiques dessinés (anneau, frise, cadran) peuvent fixer une taille en points, jamais sous 10 pt. L’anneau de 44 pt n’affiche pas de texte au centre.

## 4. Espace, formes, cibles

- **Base 4** : 4 · 8 · 12 · 16 · 24 · 32. Les valeurs 3, 5, 6, 7, 10, 14, 15, 18, 22 et 28 disparaissent.
- **Page** : 24 sur les côtés et en haut, 32 en bas. Sections espacées de 24.
- **Panneau** : 16 de marge intérieure, 12 entre les lignes, 8 entre un libellé et sa valeur, 8 entre deux boutons voisins.
- **Rayons** : 12 pour un panneau, 6 pour une ligne survolée, capsule pour une pastille. Les contrôles gardent leurs formes système.
- **Composants uniques** : une `StatusDot` de 8 pt, un `LegendSwatch` en capsule de 12 × 6, `Divider()` pour tous les filets.
- **Cibles** : les contrôles sont en taille `.regular`, sauf dans la barre d’outils. Toute icône cliquable faite main a une zone d’au moins 20 × 20 (`accessibility.md`) : la croix d’`AppChip`, la corbeille d’un jalon, les points de session.

## 5. Composants : du fait main au natif

| Avant | Après |
|---|---|
| `AtelierButtonStyle` (primaire, secondaire, fantôme) ; capsules menthe faites main (`TodayPage.swift:88,126`) | `.borderedProminent` pour l’action la plus probable de la vue, une seule (avis, d’après `buttons.md`) ; `.bordered` ; `.borderless`. Les actions d’un panneau s’alignent sur son contenu, à gauche |
| `AtelierSwitchStyle` | `Toggle` en `.switch` |
| `SegmentedChoice` | `Picker` en `.segmented` pour Pour et Nature ; Playbook toujours en `.menu` |
| `TimeStepper` | `Stepper` libellé « 18 h 30 », par pas de 30 min, dans un `LabeledContent`. Le pas et les bornes vont dans IlotCore. On écarte `DatePicker` en `.stepperField`, qui avance à la minute |
| `AtelierField` | `TextField` en `.roundedBorder` |
| `TextEditor` de l’intention sur `Tone.well` | `TextEditor` sur la surface de panneau, filet `.separator` |
| `glassCard()` | `.panel()` (§ 2) |
| `glassEffect` de `CycleCard` | `.panel()` (`materials.md` › « Don’t use Liquid Glass in the content layer ») |
| Liseré menthe de `NextGateCard` | supprimé |
| `ProgressLine`, barre de séance faite main | `ProgressView(value:)` en `.linear` |
| `StatTile` ×4, `ProjectActivityCard` | Bande de chiffres : paires libellé et valeur en ligne, `.monospacedDigit()`, sans boîte. `LabeledContent` dans l’inspecteur |
| `sparkles` pour « IA » | Un symbole qui dit l’action : Faire le point `checklist`, Où on en est `text.magnifyingglass`, L’écrire avec Claude `square.and.pencil` |
| `AIBlock` en chargement, texte seul | `ProgressView().controlSize(.small)` + « jusqu’à 60 s » |
| Actions qui n’apparaissent qu’au survol (Reprendre, corbeille) | Toujours visibles en `.borderless` discret. Le survol ne remplace jamais une information (le temps écoulé reste). S’y ajoutent `.accessibilityAction` et un menu contextuel |
| `StatusDot` seule | Toujours accompagnée d’un texte qui dit l’état (« t’attend », « au travail ») : la couleur ne porte jamais seule le sens (`accessibility.md`) |
| `StageStepper` | Couleurs du § 2. Chaque étape est un bouton accessible : on retire `.accessibilityElement(children: .ignore)` |
| `KeyCap`, `Chip`, `AppChip` | Gardés, sur la surface de panneau, avec un filet `.separator` |
| Pied de la barre latérale (pastilles + 14 pt) | Lignes d’état en `.subheadline`, `StatusDot`, base 4 |
| Page vide | `ContentUnavailableView`. Dans un panneau : `EmptyNote` restylé. `EmptyDay` devient une frise vide aux heures de travail, avec une légende |
| Trois styles de légende, filets faits main, pastilles de 5 à 8 pt | `LegendSwatch`, `Divider()`, `StatusDot` |
| Étiquette « proposé » en trois variantes | Un seul composant, `ProposedTag` |
| `isStatic`, `AtelierScroll` statique, texte figé d’`AtelierField` | Supprimés : le banc de rendu n’existe plus |
| Animations sans garde (`.spring`, `.snappy` dans les pages) | Toutes passent par `AtelierMotion`, qui rend `nil` ou un fondu quand « Réduire les animations » est actif |

## 6. Les écrans

Chaque écran a une thèse, ce à quoi il répond, et une signature, le seul endroit poussé à 120 %. Le reste reste discret.

**Aujourd’hui.** *Qui t’attend, puis ta journée.*
1. **En attente.**
   - La première session : « La Ruche t’attend » en style signature, la raison, le temps écoulé et le résumé (`WaitingItem.summary`). Objectif et suite seulement si `ContextBrief` est relié à l’instantané ; c’est à décider en P2.
   - Les suivantes : des lignes denses (nom, raison, temps, Reprendre).
   - Une seule action prominente : Reprendre. S’il n’y a pas d’attente, c’est Démarrer la séance.
2. **Séance.** Une barre compacte : état, `ProgressView`, bande de chiffres (travail utile, reprises, dérive, agents au travail, latence de reprise). Le cadran n’apparaît qu’à la demande.
3. **Fil du jour**, avec « Faire le point » à droite si la largeur le permet (`ViewThatFits`), sinon en dessous.

La frise doit rester visible sans défiler quand deux sessions attendent, à 1180 × 760.

*Signature* : la frise. L’ambre n’y marque que l’attente, la séance est une bande neutre, et un trait fin en `.primary` marque l’heure actuelle.

**Projets.** *Où en est chaque projet.*
- Une `List` en `.inset`, groupée par client.
- Chaque ligne porte un mini-anneau de 16 pt (étape et cycle) ; la pastille ambre n’apparaît que si le projet attend.
- La vue Cycles est une grille adaptative. C’est une collection de données, pas une grille de fonctionnalités : la règle de symétrie ne s’y applique pas.

*Signature* : l’anneau des cycles. L’étape en cours est en `.primary`, plus épaisse ; les étapes passées sont en `Tone.work`, les suivantes en `Tone.track`. L’ambre n’y entre que si le projet attend.

**Fiche projet.** *Quelle est la prochaine porte.*
- **La porte** ouvre la page, sans panneau, sur toute la largeur de lecture : anneau de 44 pt, titre de l’étape en style signature, fichier attendu en monospace, décision de sortie, puis « Copier le prompt » en action prominente, alignée à gauche.
- Suivent un `Divider`, la fiche (une `Grid` de contrôles natifs), l’intention et les jalons.
- L’inspecteur utilise `LabeledContent` et des sections sans panneau.
- La largeur de lecture est de 820 pt au plus.

*Signature* : la porte.

**Semaine.** *Où est passé le temps.*
- La bande de chiffres vient au-dessus du graphique, sur sa propre ligne, jamais dans la légende.
- Clients et latences : barres avec libellé d’accessibilité.
- Données manquantes : `ProgressView`, puis `ContentUnavailableView`.

*Signature* : le graphique. L’attente est en ambre, la séance neutre, les heures souhaitées en `.quaternary`.

**Réglages.** *Un utilitaire discret, sans signature, par choix.*
- Barre latérale de volets, à la manière de Réglages Système, plutôt que la barre d’outils à onglets que décrit `settings.md` › Desktop : six volets et leurs groupes tiennent mieux dans une liste, et c’est le modèle que les gens voient dans Réglages Système. Elle ne se masque pas (ni bouton, ni ⌃⌘S, et elle revient si on la replie en glissant).
- Ce que `settings.md` › Desktop demande est gardé : le titre de la fenêtre suit le volet, le dernier volet est rouvert (`SettingsPane.restored`), les boutons Réduire et Agrandir sont grisés, pas de plein écran.
- Chaque volet est un `Form` en `.grouped` ; le focus part de la barre latérale ; `settingsAppeared()` est conservé. Retirer les hooks demande confirmation.
- Volets (`SettingsPane`, dans IlotCore) :

  | Groupe | Volet | Contenu |
  |---|---|---|
  | Ta journée | Général | Ouverture à la connexion, marques côté Agence |
  | | Horaires | Une case par jour, début et fin par demi-heure |
  | | Dérive | Délai, apps de travail |
  | Tes outils | Playbooks | Installés, exemples, nouveau playbook |
  | | Claude Code | Hooks ; une pastille neutre dans la barre latérale s’ils sont à vérifier |
  | Aide-mémoire | Raccourcis | Partout, dans l’Atelier |

**Guides.** *Comment se servir d’Îlot, et ce qu’est un playbook.*
- Une page de la barre latérale, dans sa propre section sous les pages du jour : on y vient pour apprendre, pas dix fois par jour, donc pas de ⌘4. Le menu Aide (⌘?) ouvre la liste ou un guide ; Réglages › Playbooks et la porte d’un projet sans playbook y mènent (« Qu’est-ce qu’un playbook ? »).
- La liste : le schéma d’ensemble, puis les cinq guides dans l’ordre de lecture (symbole, titre, ce qu’il apprend, durée). Un guide : le titre en style signature, les blocs à 680 pt de large au plus, le guide suivant en bas. La pile donne ‹ et ⌘[.
- Contenu dans IlotCore (`Guide`, `GuideContent`, `GuideSamples`) : textes, liens et schémas y sont décidés et testés. Les étapes montrées viennent du playbook fourni, l’exemple Markdown est lu par `Playbook.parse` dans un test.
- Les schémas sont dessinés avec les composants de l’app (`CycleRing`, `GateSummary`, `NotchShape`) et des données inventées, pas des captures : ils suivent le clair, le sombre et le Contraste accru, et ne montrent jamais une étape qui n’existe plus. Rien n’y est cliquable ; chacun a un texte d’accessibilité. L’îlot dessiné reste noir.
- L’ambre n’y marque que l’attente (la session qui t’attend) ; la décision de sortie est en `.primary`.

*Signature* : le schéma d’ensemble de la liste (tes sessions → l’îlot → l’Atelier), sans panneau, à grande échelle.

**Catalogue.** *Avec ce projet, à cette étape, avec ce modèle et ce que j’ai déjà, qu’est-ce qui vaut le coup ?*
- En tête, la barre de contexte en `.title3` : « Pour **La Ruche** · Développement › Design · avec **Modèle Texte X** (supposé) ». Le projet et le modèle sont des menus ; sans projet suivi avec playbook, elle commence au modèle et une `EmptyNote` dit quoi faire.
- Puis les étagères, dans l’ordre de `CatalogShelves` : Pour ce projet, Ta trousse, une par playbook, Partout. Chacune : titre, une ligne d’explication, une grille adaptative de cartes (260 pt au moins), « Déjà chez toi : A et B » (chaque nom mène à sa fiche), puis « N autres, moins utiles ici », qui déplie en place.
- **La règle des 7** : une étagère montre sept outils au plus. Le reste se replie ; ce qu’on a déjà n’entre pas dans le compte.
- **La carte**, dans `.panel()`, de hauteur égale sur une rangée : le type en pastille et le nom ; pourquoi lui (deux lignes) ; « Pas si… » en `Tone.secondary` (deux lignes) ; au pied, sa place et la signature de l’avis. La puce de verdict (`StaticChip`) n’apparaît que si le verdict n’est pas celui attendu sur l’étagère (doublon, plus besoin, déjà chez toi hors de la trousse) : quatre « À considérer » à la suite ne disent rien. Toute la carte ouvre la fiche ; VoiceOver lit nom, verdict et pourquoi.
- Ta trousse, tant que la personne n’a pas répondu, porte l’invitation à lire l’installation (une action prominente, « Plus tard » à côté) ; « Plus tard » se reprend d’un lien dans l’en-tête de l’étagère. Des listes illisibles : une ligne discrète, pas d’alerte.
- La fiche s’ouvre sur « Pour toi, ici » : les raisons de l’outil dans le contexte courant, et deux bascules, « Je l’ai » et « Pas pour moi ».
- « Tout le catalogue », en bas, et toute recherche ou filtre montrent la liste complète à la place des étagères, avec « Retour aux conseils » (et ⌘[).
- **Pas d’ambre** : rien dans le Catalogue ne t’attend. Les verdicts, les effets et l’invitation restent neutres ; seul l’accent du système dessine ses contrôles. Aucune image distante.

*Signature* : la barre de contexte, une phrase qu’on corrige d’un clic.

**Chrome de l’app.**
- Menu Îlot : ajout de « À propos d’Îlot ».
- Menu Aide : « Guides d’Îlot » (⌘?), puis un article par guide. macOS y ajoute son champ de recherche.
- Menu Fenêtre, avec les libellés d’AppKit en français (`MenuCommands.loctable`) : « Minimiser » ⌘M, à la place de « Réduire » ; « Réduire/agrandir », déduit de « Zoom All », à confirmer dans le Finder ; « Tout ramener au premier plan ».
- Un seul catalogue de raccourcis dans IlotCore alimente `HotKey`, `installMenu()` et `ShortcutsPane`.
- `navigationTitle` reste tel quel : la fenêtre est déjà créée vide (piège noté dans CLAUDE.md).

**Îlot** (dernière phase). La forme et la mécanique ne changent pas.
- `Ink` passe de cinq niveaux à quatre, et la menthe du cadran disparaît.
- « Réduire les animations » est respecté à `IslandView.swift:265` et `DurationDial.swift:110,126`.
- « Reporter », « Reprendre », « Objectif », « Fait », « Ensuite » et « Annuler » passent dans `IslandText`.
- Le filet est renforcé avec Contraste accru, et le titre de la carte est regroupé pour VoiceOver.
- `DurationDial` reçoit sa palette en paramètre, et sa saisie au clavier est vérifiée.

**Écarts et décisions (revue des pages, décembre 2026).** Ce qui s’écarte du texte ci-dessus, et pourquoi.
- **La dérive reste en ambre hachuré** (fil, graphique de la semaine, pastille du chiffre), décidé en décembre 2026 ; le § 2 a été mis à jour. La dérive est du temps où un agent t’attendait pendant que tu étais ailleurs : c’est de l’attente, la règle « l’ambre ne dit qu’une chose » tient. La hachure la distingue de l’attente traitée.
- **« Agence / Clients » en mots**, pas en icônes : un immeuble et deux silhouettes ne disaient pas « pour qui » (`segmented-controls.md` › « Use nouns or noun phrases for segment labels »). Le sélecteur « Liste / Cycles » de Projets garde ses icônes, comme le sélecteur de présentation du Finder.
- **La barre d’outils, même ordre sur chaque page** : à gauche le bouton de la barre latérale (au bord droit de la colonne, remonté en tête quand elle est masquée : une seule déclaration, jamais deux), le ‹ de la fiche et le titre. À droite, les gestes de la page, un espace fixe, la séance ; puis, s’il y en a, la recherche (Projets) ou le bouton du panneau (fiche) au bord. Un mot n’est jamais collé à un symbole : `ToolbarSpacer(.fixed)` entre les deux (`toolbars.md` › « Keep actions with text labels separate »), au plus trois groupes. « Faire le point » est en mots sur Aujourd’hui ; sur la fiche il passe dans le menu ⋯, sa carte du panneau ayant aussi son bouton. Les archives de Projets sont un menu (coche, symbole plein, sous-titre « archivés »), plus deux segments. Sous macOS 15, sans `ToolbarSpacer`, les groupes se suivent sans espace fixe. À 900 pt avec le panneau ouvert, la séance et le bouton du panneau passent dans le menu de débordement » ; ⌥⌘I reste.
- **« Agence / Clients » en tête de la barre latérale**, plus dans la barre d’outils : le sélecteur change ce qu’elle liste et les projets, il se collait au titre et au ‹ de la fiche. Barre latérale masquée, le menu Présentation le garde (avec coche). La règle « un client de l’autre côté renvoie aux projets » est dans `AtelierState.choose(scope:)`, pour les deux chemins.
- **Aujourd’hui** : la bande de chiffres est une rangée à part, sous la séance, et non dans la barre de séance ; elle reste visible hors séance. Personne n’attend : une ligne discrète, pas de panneau. Le fil et le point s’empilent sous 880 pt de large (`onGeometryChange`, plutôt que `ViewThatFits` qui mesurerait deux fois le fil).
- **La journée vide** montre les heures souhaitées sur l’axe des heures, sans couloirs factices.
- **Le fil répond à une question** : « où sont allés mes agents aujourd’hui, et quand les ai-je fait attendre ? ». Ce qui attend maintenant est déjà en tête de page, les totaux dans la bande de chiffres ; le fil dit où et quand (`charts.md` › « Summarize the main message of your chart »).
  - **En tête**, une phrase que la bande ne dit pas : le projet qui a eu le plus de temps d’agents, et sa part (`AtelierText.threadSummary`).
  - **La frise.** La ligne Séance et chaque entrée de la légende n’apparaissent que si la journée en a. Une plage de 3 h ou plus sans agent au travail, sans demande ni séance, se replie en une coupure étroite marquée sur l’axe (`ThreadScale`) : la nuit n’écrase plus l’après-midi. Chaque couloir porte à droite son temps d’agents.
  - **Le survol.** Un trait suit le pointeur sur toute la frise et une bulle dit l’heure et l’état de chaque projet à cet instant, avec la demande en cours (`ThreadMoment`). Une attente se compte depuis le dernier travail du projet : une session restée ouverte depuis le matin ne contredit pas le travail que la frise montre l’après-midi, comme dans Santé (`charts.md` › « consider expanding the hit target to include the entire plot area »). Rien n’existe qu’au survol : la liste porte les mêmes faits, et VoiceOver lit un élément par couloir.
  - **La liste montre des séquences, pas des évènements** (`DayEpisodes`). Une séquence regroupe les échanges d’un projet qui se suivent à moins de 30 min. Sa ligne : l’heure ou la plage, le projet, la première vraie demande, la dernière réponse de l’agent (première phrase, sans Markdown), et à droite le temps d’agents. Les échanges se déplient, par un triangle sur le bord de tête comme dans le Finder (`disclosure-controls.md` : il pointe vers l’intérieur, puis vers le bas) ; un chevron à droite se lirait comme une navigation. « tu as relancé » et « l’agent a travaillé » disparaissent : la colonne de droite le dit.
  - **Ce qui n’est pas une demande n’est pas cité comme telle** (`FeedPrompt`) : une notification de tâche devient « tâche de fond terminée », une commande « /review ». Le texte est lu par sa balise d’ouverture, car le journal coupe à 280 caractères.
  - **L’ambre reste à ce qui attend encore.** Une autorisation ou une question déjà traitée devient un compte neutre dans sa séquence (« 1 question »). Les séances quittent la liste, puisque la frise les montre ; les portes et les limites restent des lignes à part.
  - **Un évènement compte pour le projet où sa session finit**, comme son couloir : une session ouverte un dossier trop haut, puis descendue dans le projet, ne laisse plus de ligne orpheline.
- **Le client** n’est écrit à côté du nom que s’il dit autre chose (`ProjectCard.distinctClient`).
- **Restent à faire** : hors séance, le cadran de durée est encore toujours ouvert (le texte dit « à la demande ») ; la semaine sans données n’affiche encore ni `ProgressView` ni `ContentUnavailableView`.

## 7. La grille de revue

Chaque vue modifiée passe deux revues : les 5 dimensions de `swiftui-design-skill` (`references/design-review.md`) et la revue apple-design. Les adaptations sont fixées ici une fois pour toutes.

**S’appliquent telles quelles**
- Aucun motif de `references/anti-ai-slop.md`.
- Une signature par écran ; Réglages en est exempté (§ 6).
- Au moins trois niveaux de hiérarchie.
- SF Symbols seulement.
- États vide, chargement et erreur.
- Clair et sombre testés.
- Seuil : toutes les dimensions à 7 ou plus, aucune sous 5.

**Remplacées par la règle macOS**

| Règle du skill | Ici | Source |
|---|---|---|
| Serif pour les titres | SF seule | `typography.md` › « Minimize the number of typefaces » |
| Accent personnalisé (pas de bleu par défaut) | L’ambre est la marque, l’accent système sert aux contrôles. C’est un choix de l’utilisateur. | `branding.md` › « Apply your app’s accent color judiciously » ; `color.md` › Control accent |
| Grille de 8 | Base 4 (§ 4) | `accessibility.md` (environ 12 pt autour d’un contrôle à bordure) |
| Cibles de 44 × 44 | 28 × 28 par défaut, 20 × 20 au minimum | `accessibility.md` |
| Le titre est le plus grand texte | Le titre est dans la barre d’outils ; le plus grand texte du contenu est la signature | `toolbars.md` › Titles |

**D’où vient l’originalité (7 ou plus).** Des signatures traitées à part : pas de panneau, plus d’échelle, un dessin propre. De la règle « l’ambre ne dit qu’une chose ». De la voix des textes. Une signature qui se lit comme un panneau de plus fait échouer la dimension.

**Apple-design.** 0 point Critique à la lentille 1 (accessibilité) pour chaque vue livrée.

## 8. La vérification

Pour chaque phase, avant la suivante :

1. `make test` passe.
2. `make build` ne montre aucun avertissement.
3. `xcodebuild -scheme Ilot -destination 'platform=macOS' -derivedDataPath <hors du dépôt> build` réussit sans avertissement. C’est une porte ajoutée pour cette refonte ; le projet reste construisible sans Xcode.
4. **Captures** en clair, en sombre et avec Contraste accru, faites par un mode debug `ILOT_SNAPSHOTS=<dossier>`, à construire et à éprouver en P1.
   - Il bifurque dans `main.swift` **avant** `AppModel`. Il utilise des `UserDefaults` éphémères et des données inventées (« La Ruche », « DELTA »). Il ne touche ni `~/Library/Application Support/Ilot` ni `~/.claude`.
   - Il ouvre de vraies fenêtres et les capture avec `screencapture -l <id>` (`Sources/Ilot/Review/`, compilé en debug seulement). Commande : `swift build && ILOT_SNAPSHOTS=<dossier> .build/debug/Ilot`, 45 captures (9 scènes, plus les 6 volets des Réglages, × 3 apparences) en deux minutes environ. `ILOT_SNAPSHOT_ONLY=aujourdhui,semaine` n’en prend que certaines. `ILOT_SNAPSHOT_SCROLL=1` capture aussi la suite d’une page longue (un guide), une image par hauteur de fenêtre.
   - Lancée depuis un terminal, l’app n’obtient pas le premier plan et Stage Manager range ses fenêtres sur le côté : System Events la passe devant (`osascript`). L’écran doit être déverrouillé.
   - Contraste accru : `NSAppearance(named: .accessibilityHighContrastAqua)` rend Aqua, on ne peut pas créer cette apparence. La capture « contraste » est donc en clair, avec `Signal.forcesHighContrast` (debug seulement), qui force les variantes à fort contraste de nos couleurs, et l’`EnvironmentKey` `forcesIncreasedContrast`, qui ajoute le filet des panneaux. Les couleurs du système n’y changent pas : le vrai réglage se vérifie à la main, dans l’app installée.
5. La revue en 5 dimensions est consignée dans `docs/design-review.md` : un tableau par vue modifiée, en clair et en sombre.
6. On regarde le résultat dans l’app (`make install`) et on teste au clavier (Tab, VoiceOver sur la page).

**Base de référence (5 décembre 2026)**
- HEAD `40394de`, plus le correctif non committé de `fix/swift-6.4-shape-isolation`.
- Swift 6.4.2 ; Xcode à `/Applications/Xcode.app` ; un seul schéma, `Ilot`.
- `xcodebuild … build` : BUILD SUCCEEDED, 0 avertissement.
- `make build` : 0 avertissement.
- `make test` : 269 tests passent.

## 9. La feuille de route

Le travail se fait sur la branche `design/atelier-natif`, ouverte une fois le correctif en cours committé. Une règle ne sort d’une vue que si cette vue est réécrite, et son test s’écrit d’abord.

| Phase | Contenu | Règles qui passent dans IlotCore |
|---|---|---|
| P1. Fondations | Jetons (§ 2, § 3, § 4), `.panel()`, contrôles natifs, apparence du système, `AtelierMotion` gardé, suppression de `isStatic`, mode de capture | — |
| P2. Aujourd’hui | § 6 | `DayAxis` (ex-`hourRange` de `DayThread`) ; seuil de dérive (écrit deux fois) ; fin de séance (écrite trois fois) |
| P3. Projets et cycles | § 6 | `ProjectGrouping` : filtre, regroupement, « Autres clients » |
| P4. Fiche projet | § 6 | — |
| P5. Semaine | § 6 | `WeekSummary` : sommes, médiane, séries |
| P6. Réglages | Barre latérale de volets et `Form` | `SettingsPane`, `SettingsBounds` (pas et bornes), `SettingsText` |
| P7. Menus | À propos, menu Fenêtre | Catalogue des raccourcis |
| P8. Îlot | § 6 | Textes vers `IslandText` |

**Points chauds**
- Les `Canvas` et les Swift Charts dont les opacités de blanc sont écrites en dur (`DayThread`, `WeekPage`) deviennent invisibles en clair sans aucune erreur de compilation.
- `DurationDial` est partagé entre l’îlot et l’Atelier.

**Hors périmètre**
- La localisation.
- Les règles qui vivent dans des vues non réécrites.
