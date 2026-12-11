# Îlot

[![Tests](https://github.com/abqarimind/ilot/actions/workflows/tests.yml/badge.svg)](https://github.com/abqarimind/ilot/actions/workflows/tests.yml)

**L'atelier AI-native du Mac.** Îlot vit dans l'encoche de ton écran et te dit quand un de tes agents Claude Code t'attend. Sa fenêtre, l'Atelier, suit tes projets étape par étape selon *tes* playbooks.

> *Îlot is a macOS app for people who work with several Claude Code agents at once. A notch island tells you which session is waiting for you; a companion window tracks every project through your own step-by-step playbooks. Everything stays on your Mac. The interface is in French for now.*

## Pourquoi

Quand plusieurs agents travaillent en parallèle, le temps se perd entre deux : une session a fini depuis dix minutes et personne ne l'a vu, ou on est parti sur autre chose. Îlot règle trois choses :

- **Savoir quand c'est à toi.** L'encoche s'ouvre : « mon-projet t'attend », avec l'objectif, ce qui est fait et la suite. Un clic pour reprendre.
- **Savoir où en est chaque projet.** Chaque projet suit un playbook : des étapes, le fichier que chacune produit, la décision qui la ferme.
- **Voir sa journée telle qu'elle a été.** Travail utile, reprises, temps d'attente, dérive. Sans rien saisir.

## Ce que fait l'app

### L'îlot, dans l'encoche

- Pendant une **séance** de travail, il annonce la session qui t'attend, avec un résumé en trois lignes (Objectif, Fait, Ensuite).
- **Reprendre** ouvre la bonne session. **Reporter** la met de côté pour une durée choisie à la molette.
- Plusieurs sessions attendent ? Un balayage à deux doigts passe de l'une à l'autre.
- Il signale la **dérive** (tu es parti sur autre chose alors qu'on t'attend) et les **limites d'usage** de Claude.
- En plein écran, il tient dans la bande de l'encoche et ne recouvre pas ton app.

### L'Atelier, la fenêtre

- **Aujourd'hui** : le **rapport du matin** (trois lignes par boucle : où elle en est, ce qui s'est passé depuis hier, le geste attendu), puis **ce qui t'attend** en une seule liste (sessions, portes à décider, boucles dues), avec ta charge du jour en une phrase ; la séance, le fil de la journée, et « Faire le point ».
- **Projets** : tes projets retrouvés tout seuls d'après tes sessions. En liste, ou en **cycles** (un anneau par projet : l'étape en cours et le numéro du cycle).
- **Fiche d'un projet** : la « prochaine porte », c'est-à-dire l'étape en cours, le fichier attendu, la décision à prendre, et le prompt de l'étape à copier.
- **Semaine** : où est passé le temps.
- **Guides** : comment se servir d'Îlot et ce qu'est un playbook, avec des schémas et des exemples (menu Aide, ⌘?).
- **Agence / Clients** : un sélecteur pour séparer ce que tu fais pour ta propre activité de ce que tu fais pour d'autres.

### Les playbooks

Un playbook, c'est ta façon de mener un type de projet. Îlot en fournit un, **Développement** (Plan, Design, Build, Test, Deploy, Maintain), inspiré du [playbook SDLC AI-native d'Anthropic](https://claude.com/fr/resources/articles/the-ai-native-sdlc-playbook). C'est la base : tu peux t'en servir tel quel, ou t'en inspirer pour écrire le tien.

Chacun vient avec son métier : design, marketing, cybersécurité, comptabilité, administratif… Un playbook est un simple fichier Markdown :

```markdown
# Cybersécurité
source: ton nom, ou un lien

Deux ou trois phrases : ta façon de travailler, rappelée à l'agent à chaque étape.

## Cartographie
fichiers: actifs.md
sortie: Le responsable a validé la liste des actifs critiques.
prompt: Liste les actifs du projet, puis classe-les par criticité dans actifs.md.
```

Trois façons d'en créer un, dans **Réglages → Playbooks** :

1. **Créer** : donne un nom, Îlot écrit un modèle à compléter.
2. **L'écrire avec Claude** : Îlot copie un prompt ; Claude Code te pose ses questions, puis écrit le fichier.
3. **Ajouter un exemple** : *Marque* et *Campagne* sont fournis.
4. **Installer un paquet** : une archive `.plbk` reçue s'ouvre d'un double-clic. Îlot montre ce qu'elle apporte et ce qu'elle demande avant de copier quoi que ce soit.

Îlot devine ensuite l'étape de chaque projet d'après les fichiers présents dans son dossier. Le format complet est dans [docs/playbooks.md](docs/playbooks.md), et la galerie dans [Playbooks/](Playbooks/). Partage le tien : voir [CONTRIBUTING.md](CONTRIBUTING.md).

## Installer

Il faut :

- macOS 15 ou plus récent (le verre « Liquid Glass » apparaît à partir de macOS 26) ;
- un Mac à encoche, de préférence ;
- [Claude Code](https://claude.com/claude-code) installé ;
- les outils de ligne de commande d'Apple, avec Swift 6.2 ou plus récent : `xcode-select --install`.

```bash
git clone https://github.com/abqarimind/ilot.git
cd ilot
make install
open ~/Applications/Ilot.app
```

Au premier lancement, ouvre **Réglages** (⌘,) et installe les *hooks de Claude Code* : c'est par eux qu'Îlot sait ce que font tes sessions. macOS peut aussi demander l'accès aux dossiers de tes projets : Îlot y lit les noms de fichiers et le début du README, rien d'autre.

L'app est signée localement (« ad hoc »), sans compte développeur Apple. macOS redemande donc certaines autorisations après chaque nouvelle compilation.

## Raccourcis

| Raccourci | Geste |
| --- | --- |
| ⌃⌥Espace | Reprendre la session qui attend |
| ⌃⌥S | Démarrer ou terminer une séance |
| ⌃⌥A | Ouvrir ou fermer l'Atelier |
| ⌘, | Réglages |

## Tes données restent chez toi

Îlot n'a ni serveur, ni compte, ni télémétrie, et ne fait aucun appel réseau lui-même. Voici exactement ce qu'il touche sur ton Mac :

| Quoi | Où | Pourquoi |
| --- | --- | --- |
| Ses propres fichiers | `~/Library/Application Support/Ilot/` | Journal, séances, fiches projet, playbooks (sans base), réglages |
| Ta base, si tu en choisis une | le dossier que tu choisis | Tes playbooks, chaque décision prise à une porte avec son motif, la leçon de chaque fin de cycle et le rapport du matin de chaque jour, en Markdown. Îlot y fait un commit git des seuls fichiers qu'il vient d'écrire, avec le `git` de ton Mac ; il ne pousse, ne tire et ne change jamais de branche : rien ne quitte ton Mac |
| Les hooks de Claude Code | `~/.claude/settings.json` | Ajoute un script qui note les évènements de tes sessions. « Retirer » dans les Réglages les enlève |
| Les transcripts de tes sessions | là où Claude Code les range | Lecture seule, pour résumer la session qui t'attend |
| La liste des sessions de Claude Desktop | `~/Library/Application Support/Claude/` | Lecture seule, pour retrouver tes projets |
| Les dossiers de tes projets | là où ils sont | Lecture seule : les noms de fichiers (étape du playbook) et le début de `intent.md`, `CLAUDE.md` ou `README.md` (intention proposée) |
| L'app au premier plan | macOS | Son identifiant seulement, pour reconnaître la dérive. Rien de ce qu'elle affiche |
| Un paquet `.plbk` que tu ouvres | là où il est, puis un dossier temporaire | Contrôlé, puis ouvert pour te le montrer. « Installer » copie son texte dans `playbooks/<nom>/` avec `.ilot-install.json` (version, d'où il vient, code laissé de côté). La provenance vient de ce que macOS note au téléchargement : l'app et le site, jamais l'adresse complète |
| Ce qui est installé pour Claude | `~/.claude`, `~/.claude.json`, `.claude` de tes projets | Seulement si tu l'acceptes dans le Catalogue : les **noms** de tes skills, plugins et connecteurs, pour savoir ce que tu as déjà. Jamais leur contenu ni tes clés ; gardés en mémoire, rien ne quitte ton Mac |

**Les résumés passent par ton Claude Code.** Pour écrire « Objectif, Fait, Ensuite », « Faire le point » et « Où on en est », Îlot lance la commande `claude` de ton Mac avec le modèle Haiku, et lui donne un extrait de la session : tes dernières demandes et la dernière réponse de l'agent. Cet extrait part donc chez Anthropic, par ton propre compte, comme tout ce que tu fais dans Claude Code. Sans la commande `claude`, Îlot affiche un résumé plus simple, fait sur place.

## Développer

```bash
make test      # les tests de la logique (IlotCore)
make build     # compiler
make run       # lancer sans installer
make install   # installer dans ~/Applications
```

Avec Xcode complet plutôt que les seuls outils de ligne de commande, `swift test` suffit.

Le code est en deux parties : `Sources/IlotCore` (la logique, sans interface, entièrement testée) et `Sources/Ilot` (l'app SwiftUI et AppKit). La carte du code est dans [docs/architecture.md](docs/architecture.md). Le dépôt est préparé pour travailler avec des agents : voir [CLAUDE.md](CLAUDE.md).

## État du projet

Version 0.1.0 : jeune, utilisée tous les jours par son auteur, pas encore par beaucoup d'autres. L'interface est en français. Pas encore d'app signée à télécharger : on compile soi-même.

## Licence

[MIT](LICENSE). Projet né chez [Le Rouage](https://lerouage.fr).
