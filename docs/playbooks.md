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

Un playbook est un fichier Markdown, dans `~/Library/Application Support/Ilot/playbooks/`.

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

## Partager le tien

La galerie est dans le dossier [`Playbooks/`](../Playbooks/) du dépôt. Pour y proposer ton playbook, voir [CONTRIBUTING.md](../CONTRIBUTING.md).
