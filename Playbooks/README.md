# La galerie des playbooks

Chaque fichier de ce dossier est une façon de mener un type de projet avec des agents. Copie celui qui t'intéresse dans `~/Library/Application Support/Ilot/playbooks/`, puis adapte-le.

| Playbook | Pour quoi | Étapes | Source |
| --- | --- | --- | --- |
| [Développement](developpement.md) | Construire un logiciel. **La base**, installée d'office | Plan → Design → Build → Test → Deploy → Maintain | Inspiré du [playbook SDLC AI-native d'Anthropic](https://claude.com/fr/resources/articles/the-ai-native-sdlc-playbook) ; `evals.md`, `release.md` et `incidents.md` sont une adaptation d’Îlot |
| [Marque](marque.md) | Créer une identité de marque | Diagnostic → Plateforme → Direction artistique → Identité verbale → Crash-test → Livraison | Brand OS · Le Rouage |
| [Campagne](campagne.md) | Mener une campagne marketing | Brief → Concepts → Production → Contrôle qualité → Lancement → Data | Campaign OS · Le Rouage |
| [Modèle](modele.md) | Point de départ pour écrire le tien : le squelette commun à l’audit, au droit, à la cybersécurité et à l’administratif, avec une voie courte | Cadrer → Réunir les preuves → Produire → Décider → Contrôler → Approuver → Tirer les leçons | — |

Il manque ton métier : cybersécurité, comptabilité, administratif, juridique, recrutement… Le format est expliqué dans [docs/playbooks.md](../docs/playbooks.md), et la marche à suivre pour proposer le tien dans [CONTRIBUTING.md](../CONTRIBUTING.md).

Les quatre fichiers ci-dessus sont générés d'après le code de l'app (`make playbooks`) : ne les modifie pas à la main. Les playbooks ajoutés par la communauté, eux, s'écrivent directement ici.

Le dossier [`paquets/`](paquets/) contient des paquets : un playbook qui transporte aussi ses postes et ses skills. [`paquets/marque/`](paquets/marque/) en est l’exemple ; le format est décrit dans [docs/playbooks.md](../docs/playbooks.md#le-paquet-plbk).
