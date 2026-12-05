# Contribuer à Îlot

Merci de vouloir aider. Il y a deux façons de contribuer, et la première ne demande pas de savoir coder.

## 1. Proposer un playbook

C'est la contribution la plus utile : ton métier, ta méthode.

1. Écris ton playbook dans l'app (**Réglages → Playbooks**) et sers-t'en sur un vrai projet.
2. Copie le fichier depuis `~/Library/Application Support/Ilot/playbooks/` vers le dossier `Playbooks/` du dépôt.
3. Vérifie qu'il est complet :

   ```bash
   make test FILTER=PlaybookGallery
   ```

   Le test dit ce qui manque : une source, une décision de sortie, un nom de fichier déjà pris par un autre playbook…
4. Ajoute une ligne au tableau de `Playbooks/README.md`.
5. Ouvre une pull request. Dis en deux phrases pour quel métier il est fait et sur quoi tu l'as essayé.

Un bon playbook vient du terrain. N'en propose pas un que tu n'as pas utilisé. Retire tout ce qui est propre à un client : noms, chiffres, documents internes.

Le format est décrit dans [docs/playbooks.md](docs/playbooks.md).

## 2. Améliorer l'app

```bash
git clone https://github.com/abqarimind/ilot.git
cd ilot
make test
make install
```

Avant d'écrire du code :

- pour un bug, ouvre une issue avec ce que tu as fait, ce que tu attendais et ce qui s'est passé ;
- pour une idée, ouvre une issue avant la pull request, pour qu'on en parle.

Les règles du code sont dans [CLAUDE.md](CLAUDE.md), et la carte du code dans [docs/architecture.md](docs/architecture.md). En bref :

- la logique va dans `IlotCore`, avec son test ; les vues ne décident rien ;
- `make test` passe et `make build` ne montre aucun avertissement ;
- un changement visible est accompagné d'une capture d'écran ;
- une pull request fait une seule chose.

GitHub compile l'app et relance tous les tests sur chaque pull request : attends la coche verte avant de demander une relecture.

Tu travailles avec un agent ? Le dépôt est fait pour : il lira `CLAUDE.md` tout seul.

## Ce qui n'entre pas dans le dépôt

- Des données personnelles : vrais noms de clients, vrais chemins, e-mails.
- Des clés, des jetons, des mots de passe. Îlot n'en a besoin d'aucun.
- Des appels réseau ou de la télémétrie. Îlot ne parle à aucun serveur.

## Licence

En contribuant, tu acceptes que ta contribution soit publiée sous la [licence MIT](LICENSE).
