# Le catalogue des outils

Le catalogue recense des skills, des connecteurs, des plugins, des logiciels et des playbooks. Chaque outil y est jugé par quelqu'un qui s'en sert. Îlot n'installe jamais rien : il montre, et la personne décide.

C'est une **sélection courte**, pas un annuaire de plus. Les grands annuaires existent déjà : le registre officiel MCP, skills.sh, le répertoire de plugins d'Anthropic. Le catalogue ajoute trois choses qu'ils ne donnent pas :

- un avis daté et signé ;
- l'effet de chaque nouveau modèle d'IA sur l'utilité de l'outil ;
- une recommandation selon le projet, son étape, le modèle choisi et ce que tu as déjà.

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
rôle: suivi-de-projet
étapes conseillées: developpement/plan, campagne
détection: mcp:ardoise, claude-ai:ardoise

## Pertinence
date: 2026-12-01
auteur: Le Rouage
pourquoi: Partage l’avancement avec un client qui ne lit pas le dépôt.
pas si: Tu travailles seul : un fichier de suivi suffit.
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
| `rôle` | Ce que fait l'outil, en quelques mots passés en slug (`maquette`, `suivi-de-projet`) : deux fiches de même rôle font doublon | oui pour une fiche publique |
| `étapes conseillées` | Où l'outil sert, séparé par des virgules : `developpement/design` (une étape), `marque` (tout un playbook), `*` (partout). Les morceaux sont les identifiants des playbooks fournis et de leurs étapes | oui pour une fiche publique |
| `détection` | Les traces qui disent que l'outil est déjà installé : `skill:nom`, `plugin:nom`, `mcp:nom`, `claude-ai:nom` (connecteur branché sur claude.ai), `app:identifiant.de.paquet`. Sans trace, Îlot compare le nom de la fiche aux noms installés | non |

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

Chaque fiche a au moins une section `## Pertinence`, et chaque section exige `avis:` (avec `date` et `auteur`) : `pourquoi` et `pas si` complètent un avis, ils ne le remplacent pas. C'est un avis, pas un fait : l'app l'affiche sous la forme « Selon Le Rouage, le 4 décembre 2026 ». Un avis signé « Claude (à valider) » est une proposition : la carte l'affiche tel quel.

| Clé | Sens |
|---|---|
| `date` | Le jour de l'avis |
| `auteur` | Un nom public : ton pseudonyme, le nom de ton agence. Jamais un e-mail. |
| `avis` | Une ou deux phrases, tirées de ton usage réel |
| `pourquoi` | Pourquoi prendre l'outil, en une phrase de 90 signes au plus : la ligne « pourquoi lui » des cartes. Une fiche publique en a au moins un |
| `pas si` | Quand s'en passer, écrit pour suivre « Pas si » (« Tu travailles seul : … »). Une fiche publique en a au moins un |
| `source` | Facultatif : la page en https sur laquelle l'avis s'appuie |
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

## Les étagères

Quand la recherche est vide, le Catalogue répond à une question : avec ce projet, à cette étape, avec ce modèle et ce que j'ai déjà, qu'est-ce qui vaut le coup ? Tout part du **contexte** (`CatalogFocus`) :

- **le projet** choisi dans la barre de contexte, sinon la fiche ouverte, sinon le projet suivi le plus récemment actif ; seulement un projet non archivé qui suit un playbook connu. Son étape est celle que suit la fiche, dans sa voie ;
- **le modèle** choisi par la personne, sinon le modèle vu en dernier dans l'installation, sinon le plus récent modèle de texte, alors marqué « supposé » ;
- **ce qui est déjà là** : ce qu'Îlot a vu installé (seulement si la personne l'a accepté), sinon ce qu'elle a marqué « Je l'ai ». « Pas pour moi » retire l'outil des conseils. Les marques sont dans `catalogue-marks.json`.

**La place** d'un outil (`CatalogRelevance`), de la plus proche à la plus lointaine : prévu par le playbook à l'étape en cours (`outils:`), conseillé pour cette étape, pour tout le playbook, partout.

**Le verdict** : pas pour moi, plus besoin (le modèle le remplace), déjà chez toi, fait doublon (un outil de même `rôle` est déjà là), à considérer.

**Le classement**, à place égale : l'effet du modèle (renforcé d'abord, remplacé en dernier ; un effet jugé avec un modèle plus ancien du même genre est hérité), le statut, l'open source d'abord, puis le nom.

**Les étagères** (`CatalogShelves`), dans cet ordre, chacune omise si elle est vide :

| Étagère | Ce qu'elle montre |
|---|---|
| Pour ce projet | Ce qui est prévu ou conseillé à l'étape en cours, ou pour tout le playbook |
| Ta trousse | Ce qui est déjà là, ce qui recule avec le modèle d'abord. Tant que la lecture de l'installation n'est pas acceptée, elle garde sa place pour l'invitation |
| Un playbook | Ce qui est conseillé à l'une de ses étapes |
| Partout | Ce qui est conseillé partout (`*`) |

Chaque étagère montre **sept outils au plus** à considérer. Ce qui est déjà là passe dans une ligne « Déjà chez toi : … » ; les doublons, ce dont on n'a plus besoin et ce qui dépasse les sept sont repliés sous « N autres, moins utiles ici ».

## Le mur de classement

Le bouton « Trier » du catalogue ouvre un mur : en haut les outils « à classer », puis quatre bandes, « Je veux », « Utile », « À voir » et « Bof ». La personne y pose son intuition, sans noter dans l'absolu : elle compare.

- **À la souris** : on fait glisser une tuile dans une bande. Dans une bande, l'ordre compte : en tête, ce qu'on veut le plus.
- **Au clavier** : les flèches promènent la sélection ; ⇧ + ↑ ou ↓ change la tuile de bande, ⇧ + ← ou → la fait avancer ou reculer.
- **Espace** ouvre un rappel court sur la tuile ; deux fois de suite, la tuile retourne « à classer ». **Entrée** amène la sélection sur le prochain outil à classer.
- Chaque zone tient sur une rangée : le reste attend derrière « +N » et arrive quand une place se libère. Un clic sur « +N » ouvre la zone en grand, pour tout voir et ranger à l'intérieur ; « replier » la referme.
- À droite, la fiche de l'outil, et une raison d'un mot : « maintenant », « plus tard », « pour un client », « du vent ».

Le classement est un avis personnel : il est écrit dans `catalogue-tri.json`, à côté des marques, et ne part jamais ailleurs. Les règles sont dans `CatalogRanking`, `CatalogBoard` et `CatalogBoardLayout`.

## Contribuer

1. Écris la fiche avec la skill `/nouvelle-fiche`, ou à la main d'après ce document.
2. Vérifie le lien et le prix sur le site de l'éditeur le jour même, puis date `vérifié` et `relevé`.
3. Lance `make test FILTER=CatalogGallery`.
4. Ouvre une pull request.
