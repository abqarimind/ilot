# Écrire un playbook

Un playbook décrit ta façon de mener un type de projet avec des agents. Îlot s'en sert pour trois choses :

- montrer **où en est** chaque projet (l'anneau, la « prochaine porte ») ;
- te donner le **prompt** de l'étape en cours, prêt à coller dans Claude Code ;
- te rappeler la **décision** qu'une personne doit prendre avant de passer à la suite.

## L'idée

Chaque étape se termine par deux choses :

1. **un fichier**, que l'étape suivante lit. C'est ce qui permet à un agent de reprendre le travail sans tout réexpliquer ;
2. **une décision de sortie**, prise par une personne. L'agent prépare, la personne décide.

Le playbook « Développement » fourni avec Îlot suit ce principe sur six étapes : Plan, Design, Build, Test, Deploy, Maintain. C'est la base. Il s'inspire du playbook SDLC d'Anthropic, qui nomme `intent.md`, `spec.md`, `plan.md`, puis `verifier.md`, `REVIEW.md` et `triage.md` ; les fichiers des trois dernières étapes d'Îlot (`evals.md`, `release.md`, `incidents.md`) sont une adaptation. Pour un autre métier, pars plutôt du **modèle en sept cases** (voir plus bas) et change les mots, les fichiers et les décisions.

## Le format

Un playbook est un fichier Markdown, dans `~/Library/Application Support/Ilot/playbooks/`. Un paquet installé y est un dossier qui contient un `PLAYBOOK.md` (voir plus bas).

```markdown
# Titre du playbook
source: qui a écrit cette méthode, ou un lien

Deux ou trois phrases libres : ta façon de travailler.
Elles sont rappelées à l'agent dans le prompt de chaque étape.

## Titre de la première étape
fichiers: cadrage.md
sortie: La décision qui ferme l'étape, et qui la prend.
prompt: Ce que l'agent doit faire, lire et écrire pendant l'étape.
  Une ligne sans « clé: » continue la valeur précédente.

## Titre de la deuxième étape
fichiers: conception.md, maquettes.json
sortie: …
prompt: …

## Contrôle
décideur: La directrice de création
verdicts: Validé, Validé avec réserves (suite), À corriger, Refusé
voie: courte
outils: context7 (lecture), figma-mcp-server (écriture), Régie publicitaire (engage de l’argent)
fichiers: controle.md
sortie: Chaque pièce est prête à partir.
prompt: …

## Mise en ligne
porte: aucune
voie: courte
fichiers: mise-en-ligne.md
prompt: …
```

| Élément | Rôle | Obligatoire |
| --- | --- | --- |
| `# Titre` | Le nom du playbook | oui |
| `source:` | L'auteur de la méthode, ou un lien | pour la galerie |
| `rythme:` | Le rythme proposé aux projets qui suivent ce playbook : ils deviennent des boucles (voir plus bas) | non |
| Texte libre sous le titre | Ta façon de travailler | non |
| `## Titre` | Une étape. L'ordre du fichier est l'ordre des étapes | au moins une |
| `fichiers:` | Les fichiers qui prouvent que l'étape est faite, séparés par des virgules. Le premier est celui à produire | recommandé |
| `sortie:` | La décision de sortie | recommandé |
| `prompt:` | Le prompt de l'étape | recommandé |
| `décideur:` | La personne ou le rôle qui prend la décision de sortie | non |
| `verdicts:` | Les verdicts possibles à la porte, séparés par des virgules | non |
| `porte:` | `humaine` (par défaut) ou `aucune`, pour une étape sans décision (elle n’a pas de `sortie:`) | non |
| `voie:` | `courte` : l’étape fait partie de la voie courte | non |
| `outils:` | Les outils prévus à l’étape, séparés par des virgules, chacun avec une étiquette facultative entre parenthèses | non |

### La porte d'une étape

Par défaut, une personne décide à la sortie de chaque étape, et la fiche du projet propose un seul bouton, « Porte franchie ». Trois clés facultatives précisent cette porte :

- **`décideur:`** nomme qui tranche. Le prompt de l'étape demande alors de préparer la décision pour cette personne, et la fiche l'affiche sous la décision de sortie.
- **`verdicts:`** remplace « Porte franchie » par tes propres verdicts. **Le premier fait avancer l'étape.** Un autre verdict suivi de `(suite)` la fait aussi avancer ; les autres la laissent en place, avec leur motif noté sur la fiche et dans le journal.
- **`porte: aucune`** dit qu'une étape n'a pas de décision : la fiche propose simplement « Étape suivante ».

**Place-les juste sous le titre de l'étape, avant `fichiers:`.** Une version plus ancienne d'Îlot les ignore alors sans rien casser ; placées plus bas, elles seraient collées à la valeur précédente.

Le motif d'un verdict reste sur ton Mac : il n'est jamais envoyé dans un résumé par l'IA.

Le nom du fichier sert d'identifiant : minuscules, sans accents, avec des tirets (`cybersecurite.md`).

### Les clés en anglais

Îlot lit les clés en français **et** en anglais, valeurs comprises, même mélangées dans un fichier. Il écrit en français les playbooks de toujours (la galerie, ceux créés dans les Réglages) et en anglais les paquets.

| Français | Anglais | Où |
| --- | --- | --- |
| `fichiers:` | `files:` | étape |
| `sortie:` | `exit:` | étape |
| `prompt:` | `prompt:` | étape |
| `décideur:` | `decider:` | étape |
| `verdicts:` | `verdicts:` | étape |
| `porte: aucune` (ou `humaine`) | `gate: none` (ou `human`) | étape |
| `voie: courte` | `lane: short` | étape |
| `outils:` | `tools:` | étape |
| `poste:` | `role:` | étape |
| `geste: confronter` | `pattern: confront` | étape |
| `interventions: payer (Crédits)` | `interventions: pay (Crédits)` | étape |
| `source:` | `source:` | en-tête |
| `format:` | `format:` | en-tête |
| `description:` | `description:` | en-tête |
| `version:` | `version:` | en-tête |
| `auteurs:` | `authors:` | en-tête |
| `licence:` | `license:` | en-tête |
| `connecteurs:` | `connectors:` | en-tête |
| `rythme:` | `rhythm:` | en-tête |

Les étiquettes entre parenthèses suivent la même règle : `(lecture)` et `(read)`, `(écriture)` et `(write)`, `(engage de l’argent)` et `(spends money)`, `(facultatif)` et `(optional)`, à combiner : `Régie publicitaire (engage de l’argent, facultatif)`. Un verdict qui fait avancer s’écrit `(suite)` ou `(advances)`. Deux étiquettes disent d’où vient un outil et à quoi il sert : `(via fal.ai)` (le fournisseur, souvent celui d’un modèle) et `(pour vectoriser)` ou `(to execute)`. Exemple : `Recraft V3 (via fal.ai, pour vectoriser, engage de l’argent)`.

Les gestes s’écrivent `enchaîner` / `chain`, `en parallèle` / `parallel`, `aiguiller` / `route`, `orchestrer` / `orchestrate`, `confronter` / `confront` ; les interventions `décider` / `decide`, `orienter` / `steer`, `payer` / `pay`, `compte` / `account`, `connexion` / `sign-in`.

Les clés d’en-tête se placent sous `source:`, avant la première étape ; `poste:` se place juste sous le titre de l’étape, avec les autres clés facultatives. `format: playbook/1` dit la version du format. Une ancienne version d’Îlot ignore `poste:` ; elle lit les nouvelles clés d’en-tête comme du texte libre.

### L'affiche d'un playbook

Réglages › Playbooks › « Affiche », ou le bouton « Playbook » de la carte d'un projet, montre le playbook d'un coup d'œil : sa promesse (`description:`), ses outils avec leurs logos, les modèles rangés derrière leur fournisseur, puis chaque étape avec le **geste** de ses agents et ce que **toi seul** fais. À l'ouverture, l'affiche se raconte une fois, étape par étape ; au survol d'une étape, ses agents travaillent en boucle et seuls ses outils restent en haut.

- **`geste:`** dit comment les agents travaillent pendant l'étape. Ce sont les cinq schémas décrits par Anthropic (« Building effective agents ») : chaque agent passe son travail au suivant (`enchaîner`), plusieurs agents en même temps puis on rassemble (`en parallèle`), le cas choisit une voie (`aiguiller`), un agent répartit le travail puis assemble (`orchestrer`), un agent propose et un autre critique (`confronter`). Sans clé, l'affiche dessine `enchaîner`.
- **`interventions:`** dit où ta responsabilité est engagée : `décider`, `orienter` (l'intention, la patte qui fait la personnalité du résultat), `payer`, `compte` (en créer un), `connexion` (se connecter, donner une clé). Un libellé court entre parenthèses remplace celui du geste : `payer (Crédits fal)`. Une étape avec une porte humaine compte déjà une décision.
- **Les logos** se rangent dans le dossier `logos/` de la base (ou du paquet), un fichier par nom d'outil en slug : `fal-ai.png`, `opus-5-5.svg`, `canva.jpg`. Sans logo, l'affiche montre les initiales. Îlot n'en fournit aucun : ce sont des marques.

Ces clés se placent elles aussi juste sous le titre de l'étape, avant `fichiers:`.

### Le rythme d'une boucle

Un projet qui suit un playbook devient une **boucle** quand il a un rythme : il repart à chaque échéance (une lettre chaque jeudi, une veille chaque jour, la facturation chaque mois). Le rythme se choisit sur la fiche du projet ; un playbook peut en proposer un par défaut, sous `source:` :

```markdown
# Lettre du jeudi
source: Atelier Démo
rythme: chaque jeudi
```

La fiche le reprend en « proposé », comme l'étape devinée, tant que tu n'en as pas choisi un à la main. Une version d'Îlot qui ne connaît pas cette clé la lit comme du texte libre.

| Rythme | En français | En anglais |
| --- | --- | --- |
| Aucun (par défaut) | `aucun`, ou pas de clé | `none` |
| Chaque jour | `chaque jour`, `tous les jours` | `daily`, `every day` |
| Chaque semaine, tel jour | `chaque jeudi`, `chaque semaine le jeudi` | `every thursday`, `weekly on thursday` |
| Toutes les deux semaines, tel jour | `toutes les deux semaines le lundi`, `un lundi sur deux` | `every two weeks on monday`, `every other monday` |
| Chaque mois, tel jour | `chaque mois le 5`, `le 1er de chaque mois`, `chaque mois le dernier jour` | `monthly on the 5th`, `monthly on the last day` |

La lecture est tolérante : majuscules, accents et ponctuation ne comptent pas. « Chaque semaine » sans jour se lit le lundi, « chaque mois » sans jour le 1er ; un jour du mois au-delà du 28 se lit « dernier jour ». Un rythme incompris est ignoré : le playbook ne propose alors aucun rythme. Îlot écrit `chaque jeudi` en français et `every thursday` en anglais.

À chaque fin de cycle, Îlot demande ce que tu en retiens ; la leçon va dans la base (`lecons/AAAA-MM.md`). La fiche dit l'état de la boucle : bloquée, en retard, muette, sans leçon ou en forme (voir le guide « Tes boucles »).

## Comment Îlot devine l'étape

Îlot regarde les noms de fichiers à la racine du projet, et dans les sous-dossiers `docs`, `doc`, `brand`, `marque`, `campaign`, `campagne` et `playbook`. L'étape en cours est celle qui suit la dernière étape dont un fichier existe.

Deux conséquences :

- **choisis des noms de fichiers propres à ton playbook.** Si deux playbooks produisent `plan.md`, Îlot ne peut pas savoir lequel le projet suit ;
- c'est une **proposition**. Dès que tu choisis l'étape à la main dans la fiche, Îlot ne la change plus.

Après la dernière étape, « Nouveau cycle » ramène le projet à la première et augmente le numéro du cycle.

## Le modèle en sept cases

Le modèle que crée Îlot reprend le squelette commun aux métiers où une personne signe ce qui part : l’audit, le droit, la cybersécurité, l’administratif. Chaque case a son fichier, préfixé par le nom du playbook (`audit-cadrage.md`, `audit-preuves.md`…).

| Case | Fichier | Ce qui s’y passe |
| --- | --- | --- |
| 1. Cadrer | le cadrage signé | Le problème, le résultat attendu, le périmètre et **les interdits**. Rien ne commence avant la signature |
| 2. Réunir les preuves | le registre de preuves | Chaque source, sa date, ce qu’elle établit. L’agent n’invente aucune source |
| 3. Produire | les brouillons | Le seul fichier où l’agent rédige |
| 4. Décider | le journal des décisions | Les choix ouverts, tranchés par une personne et notés avec leur raison |
| 5. Contrôler | le contrôle | Un verdict fermé par pièce : `verdicts: Conforme, À corriger, Arbitrage requis` |
| 6. Approuver | la version approuvée | `décideur: La personne qui signe`. L’agent ne change rien lui-même : il dépose la version signée telle quelle, puis n’y écrit plus |
| 7. Tirer les leçons | les apprentissages | Ce qu’il faut changer dans la méthode, et le cadrage du cycle suivant en brouillon. `porte: aucune` |

Cadrer, Produire, Contrôler et Approuver portent `voie: courte` : un petit projet garde la signature et le contrôle, et saute le reste.

## Trois façons de créer le tien

Dans **Réglages → Playbooks** :

1. **Créer.** Donne un nom. Îlot écrit le modèle en sept cases et l'ouvre : il reste à le réécrire avec tes mots.
2. **L'écrire avec Claude.** Îlot copie un prompt. Colle-le dans Claude Code : il te pose ses questions une à la fois, propose les étapes, puis écrit le fichier au bon endroit.
3. **À la main.** Tout fichier `.md` ajouté au dossier devient un playbook.

## Les conseils qui comptent

- **4 à 7 étapes.** Moins, ce n'est plus un parcours. Plus, personne ne le suit.
- **Une décision par étape, et quelqu'un pour la prendre.** « Le client a validé… », « Le responsable autorise… ».
- **Un prompt qui dit quoi lire.** « Lis cadrage.md, puis… » : c'est ce qui relie les étapes entre elles.
- **Des mots de ton métier.** Un playbook de comptabilité ne parle pas de « build ».
- **Ce que l'agent ne doit pas faire seul.** Publier, payer, envoyer : dis-le dans le prompt.

## Le paquet `.plbk`

Un playbook simple reste un fichier `.md`. Le paquet sert quand le playbook transporte autre chose que lui-même : les postes qui font les étapes, leurs skills, les connecteurs demandés. C'est un dossier :

```text
marque/
├── PLAYBOOK.md                  le playbook, clés en anglais (format: playbook/1)
├── postes/                      ou roles/
│   └── directrice-artistique/
│       └── AGENTS.md            un poste, au format Agent Companies
├── skills/
│   └── revue-de-marque/
│       └── SKILL.md             une skill, au format Agent Skills, telle quelle
├── modeles/                     ou templates/ : des squelettes .md (facultatif)
└── LICENCE                      ou LICENSE
```

Ce qu'Îlot lit :

- `PLAYBOOK.md`, obligatoire. L'identifiant du playbook est le nom du dossier, sans l'extension `.plbk`.
- Dans `AGENTS.md`, l'en-tête `name`, `title`, `description` et `skills`, puis les consignes du poste. Une étape le cite par son nom de dossier : `role: directrice-artistique`.
- Dans `SKILL.md`, `name` et `description`. Une skill qui contient un dossier `scripts/`, un fichier exécutable ou un script (`.sh`, `.py`, `.js`, `.ts`, `.rb`, `.swift`, `.command`) est signalée : elle « contient du code ».
- `connectors:` : les connecteurs demandés, écrits comme `tools:`. Le paquet les **nomme**, il ne les installe pas. Îlot dit si tu les as déjà.

Ce qu'Îlot écarte : tout le reste. Un `.mcp.json`, un dossier `hooks/`, un `settings.json`, un binaire, un fichier caché ou un fichier imprévu est listé à l'écran et n'est jamais lu. Un lien symbolique n'est jamais suivi. Au-delà de 500 fichiers ou de 20 Mo, le paquet est refusé.

Avant d'installer, Îlot montre ce que le paquet apporte, ce qu'il demande, et ce qui mérite ton attention : une skill avec du code, un connecteur qui engage de l'argent, des caractères invisibles dans un texte, des fichiers écartés, un poste ou une skill cités mais absents. Ce sont des faits constatés, pas un jugement.

**Installer copie du texte. Rien n'est branché ni lancé.**

Un exemple complet : [`Playbooks/paquets/marque/`](../Playbooks/paquets/marque/).

### L'archive `.plbk` et l'installation

Un dossier voyage mal par e-mail ou par message : on partage donc une archive, un zip ordinaire à l'extension `.plbk`. Pour la fabriquer à la main : `ditto -c -k --keepParent marque marque.plbk`.

Deux façons de l'ouvrir :

- **un double-clic** dans le Finder : l'Atelier vient devant, sur l'écran d'installation ;
- **Réglages → Playbooks → « Installer un paquet… »**, puis choisis l'archive.

Avant d'ouvrir l'archive, Îlot lit sa liste : il la refuse si un chemin sort de son dossier (absolu, ou avec `..`), si elle contient un lien symbolique, plus de 500 éléments ou plus de 20 Mo une fois ouverte. Il l'ouvre ensuite dans un dossier temporaire, puis lit le paquet avec les mêmes contrôles qu'un dossier. Le paquet est à la racine de l'archive, ou dans son unique dossier. Une archive refusée montre sa raison, et un seul bouton : « Fermer ».

L'écran dit d'où vient le fichier quand macOS l'a noté au téléchargement (« reçu par Safari depuis exemple.fr ») : le nom de l'app et le site, jamais l'adresse complète.

Ce qu'« Installer » fait :

- le paquet devient un dossier dans le dossier des playbooks, sous son identifiant : `playbooks/marque/`, avec `PLAYBOOK.md`, `postes/`, `skills/`, `modeles/` et la licence. Seuls les fichiers retenus à la lecture sont copiés ; ce qui a été écarté reste dehors ;
- **le code d'une skill est laissé de côté**, sauf si tu coches « Copier aussi le code » pour elle : la skill arrive avec son `SKILL.md` et ses textes, sans son dossier `scripts/`, ses scripts ni ses exécutables. Même copié, rien n'est lancé ;
- un petit fichier `.ilot-install.json` note la version, d'où vient le paquet, le jour, ses auteurs, les skills dont le code a été laissé de côté, et l'empreinte (SHA-256) de chaque fichier copié ;
- une copie intacte de ces fichiers attend dans le dossier caché `.ilot-origine/` : c'est la base des mises à jour ;
- si un playbook du même nom existe déjà (un fichier `marque.md`, un dossier `marque/` qu'Îlot n'a pas installé, ou la base « Développement »), rien n'est écrasé : l'écran le dit et « Installer » reste grisé. Si c'est le même paquet, déjà installé, l'écran propose une mise à jour (voir plus bas).

La copie se fait dans un dossier caché voisin, renommé à la fin : un paquet est installé en entier, ou pas du tout. Le playbook installé apparaît ensuite partout où apparaissent les autres : l'Atelier, la fiche d'un projet, les Réglages, la détection d'étape. Tu peux le modifier comme n'importe quel fichier.

Les dossiers cachés `.ilot-*` d'un paquet installé ne font pas partie du paquet : ni le chargement des playbooks ni la lecture d'un paquet ne les regardent.

### Les mises à jour

Rouvrir l'archive d'un paquet déjà installé (même identifiant) ouvre le même écran, en mode mise à jour : « Version 1.0 → 1.1 », puis « Ce qui change », en lignes courtes (« 3 fichiers remplacés », « 1 gardé : tu l'avais modifié », « 1 à comparer… »), et le bouton « Mettre à jour ».

Îlot compare chaque fichier à son empreinte notée à l'installation :

| Ta copie | La nouvelle version | Ce que fait Îlot |
|---|---|---|
| Intacte | Changée | Il la remplace |
| Modifiée par toi | Inchangée | Il garde la tienne |
| Modifiée par toi | Changée autrement | Il garde la tienne et pose la nouvelle dans `.ilot-proposee/<chemin>`, pour comparer |
| — (absent de l'ancienne version) | Nouvelle | Il l'ajoute |
| Présente | Retirée de la nouvelle version | Il la garde, et le dit |

Un fichier que tu as ajouté toi-même n'est jamais touché. Pour chaque fichier à comparer, « Montrer les deux » sélectionne ta version et la nouvelle dans le Finder. Un paquet installé avant les empreintes se met aussi à jour : un fichier identique à la nouvelle version ne bouge pas, un fichier différent est gardé et la nouvelle version posée à côté. On ne perd jamais rien.

Les règles qui protègent :

- **mêmes auteurs.** Un paquet du même identifiant mais d'autres auteurs n'est pas une mise à jour : l'écran le refuse, comme un playbook qui existe déjà ;
- **jamais en arrière.** Les versions se comparent nombre par nombre (`1.10` est après `1.9`). Une version plus ancienne est refusée. La même version sans aucun fichier changé dit « Déjà à jour ». Sans numéro de version, Îlot se fie aux empreintes ;
- **jamais de code en silence.** Une skill installée sans son code reste sans code. Tout fichier de code nouveau ou changé demande la même case « Copier aussi le code » qu'à l'installation, décochée par défaut ; refusé, l'ancien code reste tel quel ;
- **un playbook `.md`** ou la base intégrée n'est jamais mis à jour par un paquet.

La mise à jour se prépare dans une copie cachée du dossier, échangée à la fin : elle se fait en entier, ou l'ancien dossier reste intact. Ensuite, `.ilot-install.json` porte la nouvelle version et ses empreintes, et `.ilot-origine/` la nouvelle version : c'est la base de la prochaine comparaison.

### Copier une skill dans Claude Code

Les skills d'un paquet installé restent dans son dossier : Îlot ne les copie jamais tout seul. Dans **Réglages → Playbooks**, chaque paquet installé montre ses skills, chacune avec un bouton « Copier dans Claude Code ». Il copie `skills/<nom>/` dans `~/.claude/skills/<nom>` :

- si une skill de ce nom y est déjà, rien n'est écrasé : « Elle existe déjà dans Claude Code » ;
- seul ce qui a été installé voyage : le code laissé de côté reste dehors, même ajouté depuis à la main ;
- une fois copiée, la ligne dit « Copiée ».

### Exporter

Ton playbook n’est pas enfermé dans Îlot. Dans **Réglages → Playbooks**, le menu « Exporter », à côté de « Modifier », propose trois formats. La base « Développement » s’exporte aussi.

| Choix | Ce qu’Îlot écrit |
| --- | --- |
| « En paquet .plbk… » | L’archive, à l’endroit choisi (nom proposé : `<id>.plbk`). Un playbook `.md` y devient un `PLAYBOOK.md` écrit en anglais (`format: playbook/1`) ; un paquet installé y part tel qu’il est maintenant, avec tes modifications |
| « En plugin Claude Code… » | Un dossier `<id>/` dans le dossier choisi, à charger avec `claude --plugin-dir <dossier>` |
| « En paquet Agent Companies… » | Un dossier `<id>/` au format Agent Companies (`COMPANY.md`) |

Le plugin Claude Code :

```text
marque/
├── .claude-plugin/plugin.json        name, displayName, version (sinon 0.1.0), description, author, license,
│                                     keywords ; metadata.ilot garde l’ordre des étapes, leurs fichiers, décisions,
│                                     portes, décideurs, verdicts, voie, outils, postes, et les connecteurs
├── skills/marque/SKILL.md            la méthode, la liste des étapes et la règle des portes
├── skills/marque-diagnostic/SKILL.md une skill par étape, disable-model-invocation: true : /marque:marque-diagnostic
├── skills/revue-de-marque/SKILL.md   les skills du paquet, telles quelles
├── agents/directrice-artistique.md   un sous-agent par poste (name, description, skills ; title et reportsTo en commentaire)
└── README.md                         d’où il vient, les connecteurs à brancher, comment l’essayer
```

Le paquet Agent Companies :

```text
marque/
├── COMPANY.md                            schema: agentcompanies/v1, kind: company, slug, name, description, version,
│                                         license, authors, metadata.ilot (portes et ordre) ; corps : la méthode
├── agents/directrice-artistique/AGENTS.md les postes, tels quels
├── skills/revue-de-marque/SKILL.md       les skills, telles quelles
├── projects/marque/PROJECT.md            la méthode
└── tasks/01-diagnostic/TASK.md           une tâche par étape : name, description, assignee (le poste), project,
                                          metadata.ilot (ordre, fichiers, décision, porte, décideur, verdicts) ; corps : le prompt
```

Ces deux formats ne savent pas dire une porte : chaque skill d’étape (ou chaque tâche) s’arrête et demande la décision, et la porte reste lisible dans `metadata.ilot`. Aucun `.mcp.json` n’est écrit : le README nomme les connecteurs, Îlot ne connaît pas leur configuration.

Les règles communes :

- un export ne suit jamais un lien, ne copie jamais les dossiers `.ilot-*`, ni le code d’une skill installée sans lui ;
- il n’écrase rien : si la cible existe, il s’appelle `marque-2`, puis `marque-3`… ;
- il s’écrit d’abord dans un élément caché voisin, renommé à la fin : il est là en entier, ou pas du tout ;
- aucun chemin propre à ta machine, aucun secret.

Après coup, une ligne dit où est l’export (« Exporté : ~/Downloads/marque.plbk ») avec « Montrer dans le Finder », ou l’erreur en clair. Pour un plugin, elle rappelle la commande qui l’essaie. Pour le vérifier : `claude plugin validate <dossier>`.

## Partager le tien

La galerie est dans le dossier [`Playbooks/`](../Playbooks/) du dépôt. Pour y proposer ton playbook, voir [CONTRIBUTING.md](../CONTRIBUTING.md).
