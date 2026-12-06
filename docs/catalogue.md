# Le catalogue des outils

Le catalogue recense des skills, des connecteurs, des plugins, des logiciels et des playbooks. Chaque outil y est jugé par quelqu'un qui s'en sert. Îlot n'installe jamais rien : il montre, et la personne décide.

C'est une **sélection courte**, pas un annuaire de plus. Les grands annuaires existent déjà : le registre officiel MCP, skills.sh, le répertoire de plugins d'Anthropic. Le catalogue ajoute trois choses qu'ils ne donnent pas :

- un avis daté et signé ;
- l'effet de chaque nouveau modèle d'IA sur l'utilité de l'outil ;
- plus tard, une recommandation selon l'étape du projet.

## Où sont les fiches

| Dossier | Contenu | Qui écrit |
|---|---|---|
| `Catalogue/` dans le dépôt | Les fiches publiques, une par outil | Les contributeurs, par pull request |
| `Catalogue/modeles/` | Les modèles marquants, un fichier chacun | Idem |
| `~/Library/Application Support/Ilot/catalogue/` | Tes fiches privées. Une fiche de même nom remplace la fiche publique. | Toi seul ; Îlot ne fait que lire ce dossier |

Les fiches publiques sont copiées dans l'app à la compilation (`make app`). Îlot ne lit rien sur le réseau.

## Une fiche

Le nom du fichier est le nom de l'outil en minuscules, avec des tirets à la place des espaces : `Catalogue/ardoise-mcp.md`.

```markdown
# Ardoise MCP
type: connecteur
catégorie: pilotage
résumé: Lit et met à jour les tableaux de suivi Ardoise depuis une session.
lien: https://ardoise.example
prix: gratuit avec limite
montant: 12 € par mois au-delà de 3 tableaux
relevé: 2026-11-20
balises: macos, web, suivi
éditeur: entreprise
éditeur nom: Ardoise SAS
open source: non
statut: recommandé
sensibilité: tous
vérifié: 2026-12-01
accès: écriture
hébergement: distant
compte: oui

## Pertinence
date: 2026-12-01
auteur: Le Rouage
avis: Utile dès qu’un projet a plus de trois personnes ; inutile en solo.

## Pertinence
date: 2026-12-04
auteur: Le Rouage
modèle: modele-texte-x
effet: moins utile
avis: Le modèle tient le suivi dans un simple fichier.
```

### Les clés

| Clé | Valeurs | Obligatoire |
|---|---|---|
| `type` | skill, connecteur, plugin, logiciel, playbook | oui |
| `catégorie` | design et marque, développement, marketing et campagne, contenu, recherche et documentation, pilotage | oui |
| `résumé` | Une phrase, 140 caractères au plus | oui |
| `lien` | Une adresse en `https` | oui |
| `prix` | gratuit, gratuit avec limite, payant | oui |
| `montant` et `relevé` | Le montant affiché par l'éditeur, et la date (AAAA-MM-JJ) où tu l'as lu | si le prix n'est pas « gratuit » |
| `balises` | Six au plus, séparées par des virgules : plateforme, langage, logiciel visé, étape | non |
| `éditeur` | officiel, entreprise, indépendant, communauté | oui |
| `éditeur nom` | Le nom de l'éditeur | non |
| `open source` | oui, non | oui |
| `licence` | La licence, si l'outil est open source | non |
| `statut` | recommandé, à essayer, en perte de vitesse, dépassé | oui |
| `sensibilité` | tous, modèles modestes : l'outil sert-il encore avec un modèle récent, ou surtout avec un modèle plus modeste ? | non |
| `vérifié` | La date où tu as relu la fiche en entier | oui |

Clés propres au type :

| Type | Clés |
|---|---|
| Connecteur | `accès` (lecture, écriture, engage de l’argent), `hébergement` (local, distant), `compte` (oui, non), `quota` |
| Skill | `déclenchement` (quand elle se lance), `remplacé par` |
| Plugin | `contenu` (ce qu'il apporte : skills, connecteurs, hooks) |
| Logiciel | `connecteur` (le connecteur qui le pilote, s'il existe), `offre gratuite` |
| Playbook | `playbook` (son nom dans `Playbooks/`), `étapes` |

- Une valeur peut continuer sur la ligne suivante si celle-ci commence par des espaces.
- Une clé inconnue est ignorée par l'app et signalée par les tests.

### La pertinence

Chaque fiche a au moins une section `## Pertinence`. C'est un avis, pas un fait : l'app l'affiche sous la forme « Selon Le Rouage, le 4 décembre 2026 ».

| Clé | Sens |
|---|---|
| `date` | Le jour de l'avis |
| `auteur` | Un nom public : ton pseudonyme, le nom de ton agence. Jamais un e-mail. |
| `avis` | Une ou deux phrases, tirées de ton usage réel |
| `modèle` | Facultatif : le modèle dont tu juges l'effet, par le nom de son fichier dans `Catalogue/modeles/` |
| `effet` | Obligatoire avec `modèle` : renforcé, inchangé, transformé, moins utile, remplacé en partie, remplacé |

« Transformé » veut dire que l'outil reste utile mais s'utilise autrement, par exemple parce qu'il intègre lui-même le nouveau modèle.

L'avis affiché en premier est le plus récent. Les anciens restent visibles dans la fiche : un outil change de statut, il ne disparaît pas.

## Un modèle marquant

```markdown
# Modèle Texte X
éditeur: Éditeur inventé
genre: texte et code
arrivée: 2026-12-03
changement: Tient un projet entier en mémoire de travail.
domaines: pilotage, développement
balises: suivi, planification
lien: https://exemple.example/annonce
```

- `genre` vaut texte et code, image, vidéo ou audio.
- `domaines` reprend les catégories du catalogue, et `balises` les balises des fiches.
- Le modèle **concerne** une fiche si la catégorie de la fiche figure dans ses domaines, ou s'ils ont une balise commune. Préfère les balises : une catégorie entière marque beaucoup de fiches.

## Ce que l'app calcule

- **À revoir.** Un modèle concerne la fiche, il est arrivé après la date `vérifié`, et aucun avis ne le cite. La fiche affiche alors « Pas revu depuis l’arrivée de… ».
- **Vu avec un modèle.** Dans le catalogue, le menu « Vu avec » montre pour chaque outil son effet avec ce modèle : jugé, pas encore jugé, ou non concerné.
- **Ce que ce modèle a changé.** La page d'un modèle range les outils en quatre groupes : renforcés, transformés, en recul, à revoir.

## Contribuer

1. Écris la fiche avec la skill `/nouvelle-fiche`, ou à la main d'après ce document.
2. Vérifie le lien et le prix sur le site de l'éditeur le jour même, puis date `vérifié` et `relevé`.
3. Lance `make test FILTER=CatalogGallery`.
4. Ouvre une pull request.
