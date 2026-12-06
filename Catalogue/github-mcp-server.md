# GitHub MCP Server
type: connecteur
catégorie: développement
résumé: Relie l’agent à GitHub pour lire le code, gérer issues et pull requests et suivre les workflows.
lien: https://github.com/github/github-mcp-server
prix: gratuit
balises: github, git, ci, livraison
éditeur: entreprise
éditeur nom: GitHub
open source: oui
licence: MIT
statut: à essayer
vérifié: 2026-12-06
rôle: github
étapes conseillées: developpement/build, developpement/deploy, developpement/maintain
détection: mcp:github, claude-ai:github
accès: écriture
hébergement: distant
compte: oui

## Pertinence
date: 2026-12-06
auteur: Claude (à valider)
pourquoi: Issues, pull requests et CI depuis l’agent, sans quitter la session.
pas si: La commande gh est déjà installée : Claude Code s’en sert très bien.
avis: Lit le code et gère issues et pull requests ; un mode lecture seule limite ce que l’agent peut modifier.
source: https://github.com/github/github-mcp-server/blob/HEAD/docs/remote-server.md
