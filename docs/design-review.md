# Revue de design de l’Atelier

La grille est celle de DESIGN_SPEC.md § 7 : les 5 dimensions de `swiftui-design-skill`, puis la lentille accessibilité d’apple-design (0 point Critique exigé). Les notes viennent des 21 captures du mode `ILOT_SNAPSHOTS` (7 scènes, en clair, en sombre et en Contraste accru), toutes regardées. Le Contraste accru y est simulé : nos couleurs passent à leurs variantes à fort contraste (l’ambre mesuré passe de clair à foncé), mais pas les couleurs du système (DESIGN_SPEC.md § 8). Elles ne sont pas suivies dans le dépôt : pour les refaire, `swift build && ILOT_SNAPSHOTS=<dossier> .build/debug/Ilot`.

## P1 : fondations (5 décembre 2026)

P1 change les jetons et les contrôles, pas la composition des pages. Les notes disent donc où en est chaque écran **après P1**. Une dimension sous 7 renvoie à la phase qui réécrit l’écran. Elle ne bloque pas P1, mais bloquera cette phase.

### Ce que P1 a réglé, vu sur les captures

- **Apparence.** Clair et sombre suivent le système ; la menthe, le violet et le fond quasi noir ont disparu. Le Contraste accru prend les variantes foncées des couleurs et ajoute un filet aux panneaux.
- **Contrôles natifs.** `.borderedProminent` (Démarrer, Copier le prompt), `.bordered`, `Picker(.segmented)` (Pour, Nature), `Toggle(.switch)` et `Stepper` (horaires, délai de dérive), `TextField(.roundedBorder)`.
- **Une seule couleur de sens.** L’ambre ne marque que l’attente : pastilles, segments « À toi », texte « T’attend ». Tout le reste est neutre ; l’accent n’apparaît que dans les contrôles et la sélection de la barre latérale.
- **Défauts trouvés par les captures, puis corrigés.**
  - `ProgressView` peignait en noir sa teinte translucide, en clair comme en sombre : remplacé par `MeterBar`.
  - Les cartes des cycles n’étaient pas alignées en haut dans une rangée : hauteur égale, alignement en haut.
  - Les chiffres de l’inspecteur collaient à leur libellé : ils sont alignés à droite.
  - `sparkles` restait sur « Faire le point » : remplacé par `checklist`.
  - L’ambre en Contraste accru clair donnait 6,33:1 : `#6E3900` donne 7,14:1.

### Notes par écran

Échelle de 1 à 10. Une note vaut pour le clair et le sombre, sauf mention : le sombre ne montre aucun défaut propre, et le Contraste accru simulé non plus. Ph. : philosophie ; Hi. : hiérarchie ; Cr. : finition ; Fo. : fonction ; Or. : originalité.

| Écran | Ph. | Hi. | Cr. | Fo. | Or. | Sous 7 → phase |
|---|---|---|---|---|---|---|
| Aujourd’hui | 7 | 6 | 7 | 7 | 5 | P2 : quatre tuiles « gros chiffre, petit libellé » (motif interdit) ; « À toi » placé après le fil au lieu d’ouvrir la page |
| Aujourd’hui, journée vide | 7 | 7 | 6 | 7 | 6 | P2 : l’illustration de la frise vide flotte au milieu, et « Séance » est trop pâle dans la légende |
| Projets, liste | 8 | 7 | 7 | 7 | 6 | P3 : la liste est propre mais générique ; regroupement encore dans la vue |
| Projets, cycles | 8 | 8 | 8 | 7 | 8 | rien |
| Fiche projet | 8 | 8 | 7 | 7 | 7 | P4 : « Fait à 15 h » et « Refaire » se touchent |
| Semaine | 7 | 6 | 7 | 7 | 5 | P5 : quatre tuiles chiffrées ; « Souhaitées » et « Séance » trop proches en gris |
| Réglages | 7 | 7 | 7 | 7 | sans objet | P6 : fenêtre à onglets ; le champ « Mes marques » prend le focus et se sélectionne à l’ouverture |

Pour l’originalité, la Fiche et les Cycles tiennent déjà, portés par leur signature (la prochaine porte, l’anneau). Aujourd’hui et Semaine dépendent des tuiles que P2 et P5 retirent.

### Lentille accessibilité (apple-design, lentille 1)

| Point | État | Source |
|---|---|---|
| Contraste du texte | Conforme. `Tone.secondary` 4,64:1 au pire en clair, 6,92:1 en sombre. Ambre 4,56:1 au pire en clair, 6,52:1 en sombre. Contraste accru : 7:1 ou plus | `color.md`, `accessibility.md` |
| Couleur seule | Conforme. Chaque pastille ambre a son texte (« T’attend », « Une autorisation est demandée ») | `accessibility.md` |
| Tailles | Conforme. 10 pt au minimum (axes) ; cibles de 20 × 20 au moins (puce d’app, case de jalon 22 × 22) | `accessibility.md` |
| Réduire les animations | Conforme dans l’Atelier. `motion(_:value:)`, `CardPressStyle`, `DurationReadout` | `motion.md` |
| Clavier | Conforme. Chaque session qui attend est un `Button` (clic, Espace, VoiceOver) avec un menu contextuel. **Moyen → P2** : l’indication « Reprendre » n’apparaît qu’au survol, et l’anneau de focus du style `CardPressStyle` reste à vérifier au clavier | `accessibility.md`, `keyboards.md` |

Aucun point Critique.

### Ce qui reste à vérifier à la main

- Le vrai réglage « Augmenter le contraste », dans l’app installée (les captures ne changent pas les couleurs du système).
- Le passage au clavier (Tab) et à VoiceOver sur chaque page.

### Notés pour plus tard (hors P1)

- Le fil cite les demandes entre guillemets anglais (“…”) ; il faut des guillemets français avec espaces fines (« … »). Le texte vient d’IlotCore (`DayFeed`) : P2, test d’abord.
- « Latence de reprise 3 h » paraît énorme avec les données inventées. À vérifier en P2 sur des données réelles avant de garder la tuile ou son équivalent.

## Guides (5 décembre 2026)

Notes tirées des captures : la liste et les cinq guides, en entier (`ILOT_SNAPSHOT_SCROLL=1`), à 1180 × 760 et à 900 × 600, en clair, en sombre et en Contraste accru simulé. La fiche projet a été recapturée : elle partage désormais `GateSummary` avec le guide « Suivre un projet », et n’a pas bougé.

| Écran | Ph. | Hi. | Cr. | Fo. | Or. | Sous 7 |
|---|---|---|---|---|---|---|
| Guides, liste | 8 | 8 | 8 | 8 | 8 | rien |
| Un guide | 8 | 8 | 7 | 8 | 7 | rien |

- **Signature** : le schéma d’ensemble de la liste, sans panneau. Les schémas des guides réutilisent les vrais composants (anneau, porte, forme de l’îlot) : ils se lisent comme l’app, pas comme une illustration posée dessus.
- **Corrigé sur les captures** : le titre de l’îlot dessiné se coupait (« La Ru… t’atte… ») dans le schéma d’ensemble ; le nom et le verbe restent entiers, comme dans le vrai îlot. « Étape proposée » redisait « proposé » sous l’anneau de la détection : retiré. Les noms de fichiers de la liste des étapes n’étaient pas alignés : colonne fixe.
- **Accessibilité** : chaque schéma est un seul élément avec sa description (`GuideFigure.accessibilityLabel`), ses boutons dessinés ne prennent pas le focus. Textes à 10 pt ou plus ; l’îlot dessiné reste noir, ses encres sont celles du vrai. Aucun point Critique.
- **À vérifier à la main** : le passage au clavier (Tab) et à VoiceOver sur la liste et un guide, dans l’app installée.
