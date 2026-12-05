# CLAUDE.md

## Projet

Îlot est une app macOS pour les personnes qui pilotent plusieurs agents Claude Code. Une île dans l'encoche dit quelle session t'attend ; une fenêtre, l'Atelier, suit chaque projet étape par étape selon des playbooks que chacun écrit.

## Pile technique

- Swift 6.2+, SwiftPM, sans dépendance externe. Aucun Xcode requis : les outils de ligne de commande suffisent.
- SwiftUI et AppKit, macOS 15 minimum. Le verre Liquid Glass est derrière `if #available(macOS 26, *)`.
- Tests avec Swift Testing. Données en fichiers JSON, JSONL et Markdown : pas de base de données, pas de réseau.

## Commandes

```bash
make test                    # tous les tests
make test FILTER=Playbook    # une partie des tests
make build                   # compiler (doit rester à 0 avertissement)
make install                 # installer dans ~/Applications/Ilot.app
make playbooks               # régénérer Playbooks/*.md d'après le code
```

## Où sont les choses

- `Sources/IlotCore/` : toute la logique, sans interface. Pure et testée.
- `Sources/Ilot/` : l'app. L'îlot (`NotchPanel`, `IslandView`, `AppModel`) et le lien avec les fichiers.
- `Sources/Ilot/Atelier/` : les écrans de l'Atelier, un fichier par page ou par carte.
- `Tests/IlotCoreTests/` : un fichier de tests par sujet d'IlotCore.
- `Playbooks/` : la galerie publique des playbooks (Markdown).
- `docs/architecture.md` : la carte détaillée du code et le trajet des données. **À lire avant un changement qui touche plusieurs fichiers.**
- `docs/playbooks.md` : le format d'un playbook.

## Règles du code

- **La logique va dans IlotCore, avec son test.** Une règle (quel état, quel texte, quelle étape) ne s'écrit jamais dans une vue. Écris le test d'abord.
- **Les vues ne décident rien.** Elles affichent un état calculé et appellent une action (`AtelierActions`, `AppModel`).
- La cible `Ilot` est isolée sur l'acteur principal par défaut. Les lectures de disque et les calculs longs partent hors de l'acteur principal (voir `AtelierRefresh`).
- Un fichier par responsabilité, moins de 300 lignes environ. S'il grossit, découpe-le.
- Noms de code en anglais ; commentaires, textes d'interface et messages de commit en français.
- Textes d'interface en français soigné : apostrophe typographique (’), espace fine insécable avant les unités. Ils vivent dans `IslandText` et `AtelierText`.
- Les animations de l'îlot sont choisies par cause dans `AppModel` (voir `Motion`), jamais implicites dans une vue. Respecte « Réduire les animations ».
- Les fichiers de l'utilisateur se lisent avec tolérance : une clé absente prend sa valeur par défaut, un fichier illisible est mis de côté, jamais écrasé.

## À ne pas faire

- Ne jamais lancer la vraie commande `claude`, ni lire ou écrire `~/.claude` ou `~/Library/Application Support/Ilot` pendant le développement ou les tests. Les tests passent par des dossiers temporaires et par `ILOT_BRIDGE`.
- Aucun appel réseau, aucune télémétrie, aucune clé d'API. Les résumés passent par le `claude` local de l'utilisateur (`ClaudeBridge`).
- Aucune donnée personnelle dans le dépôt : pas de vrai nom de client, de vrai chemin, d'e-mail. Les tests utilisent des noms inventés (« La Ruche », « DELTA »).
- Pas de dépendance externe sans en discuter dans une issue.
- Ne pas ajouter un playbook dans le code Swift : un playbook est un fichier de `Playbooks/`. Seule la base « Développement » et les deux exemples historiques sont intégrés.

## Pièges connus

- Créer la fenêtre vide, puis poser `contentViewController` : `NSWindow(contentViewController:)` casse `navigationTitle`.
- Le panneau de l'encoche a une taille fixe (`IslandMetrics.canvas`) et `sizingOptions = []` : SwiftUI ne doit jamais le redimensionner.
- Passer une méthode comme fermeture à `Binding(set:)` peut faire planter le compilateur : écris une fermeture explicite.
- Après un déplacement du dossier, un cache périmé casse la compilation : `rm -rf .build`.
- L'app est signée ad hoc : macOS redemande l'accès aux dossiers après chaque `make install`.

## Avant de dire que c'est fini

1. `make test` passe.
2. `make build` ne montre aucun avertissement.
3. Un changement visible a été regardé dans l'app (`make install`), pas seulement compilé.
4. Si un playbook fourni a changé : `make playbooks`.

## Skills

- `/nouveau-playbook` : écrire un playbook pour la galerie et le faire valider par les tests.
