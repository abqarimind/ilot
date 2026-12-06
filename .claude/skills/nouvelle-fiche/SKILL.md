---
name: nouvelle-fiche
description: Écrire ou mettre à jour une fiche du catalogue d'outils d'Îlot (skill, connecteur, plugin, logiciel, playbook) ou un modèle marquant, et la faire valider par les tests. À utiliser quand on demande d'ajouter un outil au catalogue, de juger un outil ou de noter l'effet d'un nouveau modèle.
---

# Nouvelle fiche du catalogue

Une fiche dit à quoi sert un outil, ce qu'il coûte, ce qu'il peut lire ou écrire, et ce qu'en pense quelqu'un qui s'en sert. Lis `docs/catalogue.md` avant de commencer : il donne le format et les règles.

## Étapes

1. **Cherche un doublon** dans `Catalogue/`. Si l'outil y est déjà, mets à jour sa fiche au lieu d'en créer une.
2. **Relève les faits sur le site de l'éditeur, le jour même** : lien officiel, prix et montant, licence, ce que l'outil peut lire, écrire ou payer. Rien de mémoire. Ce qui reste incertain est omis, ou vaut la valeur la plus prudente.
3. **Interroge la personne, une question à la fois**, sur son usage réel : depuis quand, pour quoi, ce qui marche, ce qui manque. Le statut (`recommandé`, `à essayer`, `en perte de vitesse`, `dépassé`) et l'avis viennent d'elle, pas de toi.
4. **Écris l'avis** dans une section `## Pertinence` : `date`, `auteur` (le nom public qu'elle choisit, jamais un e-mail), `avis` (une ou deux phrases), `source` si l'avis s'appuie sur une page.
5. **Un nouveau modèle ?** S'il change l'utilité de l'outil, ajoute une seconde section `## Pertinence` avec `modèle:` et `effet:`. Si le modèle n'a pas encore de fichier, crée `Catalogue/modeles/<nom>.md` à partir de son annonce officielle. Préfère des balises précises à une catégorie entière.
6. **Date** `vérifié` au jour où tout a été relu, et `relevé` au jour où le prix a été lu.
7. **Valide** :

   ```bash
   make test FILTER=CatalogGallery
   ```

   Corrige jusqu'à ce que le test passe. Il signale une clé manquante, un lien qui n'est pas en https, un modèle inexistant ou une date incohérente.

## À ne pas faire

- N'écris pas un avis à la place de la personne. Une proposition se signe « Claude (à valider) ».
- N'ajoute pas de fiche dans le code Swift : une fiche est un fichier de `Catalogue/`.
- Ne dévalorise pas un outil payant ; affiche son prix, rien de plus.
- Ne laisse aucun nom de client, chemin local ou e-mail dans une fiche.
