---
name: nouveau-playbook
description: Écrire un playbook Îlot pour un métier (cybersécurité, comptabilité, juridique…) et l'ajouter à la galerie Playbooks/. À utiliser quand on demande de créer, d'ajouter ou de corriger un playbook.
---

# Nouveau playbook

Un playbook décrit la façon de mener un type de projet : des étapes, le fichier que chacune produit, la décision qui la ferme. Lis `docs/playbooks.md` avant de commencer : il donne le format et les règles.

## Étapes

1. **Interroge la personne, une question à la fois** : son métier, le type de projet, ce qu'elle livre, qui décide quoi, ce qui rate le plus souvent. N'invente pas une méthode à sa place : un playbook vient du terrain.
2. **Propose 4 à 7 étapes** dans l'ordre. Pars de `Playbooks/modele.md`, le modèle en sept cases (cadrer, réunir les preuves, produire, décider, contrôler, approuver, tirer les leçons), et adapte les mots au métier. Fais valider la liste avant d'écrire.
3. **Pour chaque étape**, écris `fichiers:`, `sortie:` et `prompt:`.
   - Le fichier porte un nom propre à ce playbook (vérifie dans `Playbooks/` qu'aucun autre ne le produit).
   - La sortie nomme la personne qui décide.
   - Le prompt dit quel fichier lire d'abord, et ce que l'agent ne doit pas faire seul.
   - Si besoin, nomme le décideur (`décideur:`), les verdicts possibles (`verdicts:`, le premier fait avancer), ou marque une étape sans décision (`porte: aucune`, sans `sortie:`).
   - Si le métier a des petits projets, marque les étapes à garder avec `voie: courte`.
   - Liste les outils de l'étape avec `outils:` (`context7 (lecture), Régie publicitaire (engage de l’argent)`). Un nom écrit comme un identifiant doit avoir sa fiche dans `Catalogue/`.
   - Ces clés vont juste sous le titre de l'étape, avant `fichiers:`.
4. **Écris le fichier** `Playbooks/<nom>.md` : nom en minuscules, sans accents, avec des tirets. Ajoute `source:` (l'auteur) et deux ou trois phrases de méthode sous le titre.
5. **Valide** :

   ```bash
   make test FILTER=PlaybookGallery
   ```

   Corrige jusqu'à ce que le test passe. Il signale une source manquante, une étape incomplète, un nom de fichier déjà pris ou un outil sans fiche au catalogue.
6. **Ajoute une ligne** au tableau de `Playbooks/README.md`.

## À ne pas faire

- Ne modifie pas `developpement.md`, `marque.md`, `campagne.md` ni `modele.md` à la main : ils sont générés par `make playbooks` d'après `Sources/IlotCore/PlaybookDefaults.swift`.
- N'ajoute pas le playbook dans le code Swift.
- Ne laisse aucun nom de client ni document interne dans le fichier.
