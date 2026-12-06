# Code Review
type: plugin
catégorie: développement
résumé: Relit une pull request avec plusieurs agents en parallèle et ne garde que les problèmes jugés sûrs.
lien: https://github.com/anthropics/claude-plugins-official/tree/main/plugins/code-review
prix: gratuit
balises: github, pull-request, qualite, controle
éditeur: officiel
éditeur nom: Anthropic
open source: oui
licence: Apache 2.0
statut: à essayer
vérifié: 2026-12-06
rôle: relecture-code
étapes conseillées: developpement/test
détection: plugin:code-review
contenu: Une commande /code-review qui lance des sous-agents de relecture ; aucun hook ni connecteur, elle s’appuie sur gh.

## Pertinence
date: 2026-12-06
auteur: Claude (à valider)
pourquoi: Plusieurs relecteurs en parallèle, et seuls les problèmes jugés sûrs restent.
pas si: Tu n’ouvres pas de pull request sur GitHub.
avis: Relit une pull request avec des sous-agents et ne garde que les problèmes jugés sûrs ; le nombre d’agents dépend de la version.
source: https://github.com/anthropics/claude-plugins-official/blob/main/plugins/code-review/commands/code-review.md
