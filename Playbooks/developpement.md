# Développement
source: https://claude.com/fr/resources/articles/the-ai-native-sdlc-playbook (evals.md, release.md et incidents.md sont une adaptation d’Îlot)

Chaque étape se termine par un fichier, que l’étape suivante lit, et par une décision prise par une personne. L’agent prépare, la personne décide.

## Plan
outils: Exa MCP, grill-me, AI-Firstify
fichiers: intent.md
sortie: Le responsable produit a relu et accepté intent.md : problème, résultat attendu, utilisateurs, contraintes, questions ouvertes.
prompt: Pose-moi tes questions d’analyste sur ce que je veux construire, une à la fois. Puis rédige intent.md : problème, résultat attendu, utilisateurs, contraintes, questions ouvertes.

## Design
outils: Figma MCP server, Mobbin MCP, frontend-design
fichiers: spec.md
sortie: spec.md est validé et chaque point de vigilance (marque, sécurité, conformité, UX) est tranché.
prompt: Lis intent.md et les skills du projet. Rédige spec.md : exigences et conception dans un même document, avec les points de vigilance signalés à part.

## Build
outils: Context7, Superpowers, Supabase MCP, GitHub MCP Server
fichiers: plan.md
sortie: plan.md est assez précis pour qu’un autre ingénieur l’exécute seul, et le code reste conforme au plan.
prompt: Passe en mode plan. Lis intent.md et spec.md, et propose plan.md sans modifier de fichier. Une fois le plan accepté, implémente-le ; si le code s’en écarte, mets plan.md à jour dans le même commit.

## Test
outils: Playwright MCP, Code Review
fichiers: evals.md
sortie: Les tests et les évaluations prouvent que spec.md est tenu, et tournent à chaque changement.
prompt: Écris les tests et les évaluations qui prouvent que spec.md est tenu. Lance-les, corrige ce qui échoue, et résume le résultat dans evals.md.

## Deploy
outils: Vercel MCP, GitHub MCP Server
fichiers: release.md
sortie: La revue par agents est faite, un humain a relu ce qui est critique, et une personne nommée autorise la mise en production.
prompt: Prépare la mise en production : résumé du changement, résultats des tests, points qu’un humain doit relire. Note dans release.md ce qui part et qui l’autorise.

## Maintain
outils: Vercel MCP, skill-creator
fichiers: incidents.md
sortie: Les seuils de production sont suivis ; chaque dépassement devient un nouvel intent.md.
prompt: Analyse ce signal de production (erreur, lenteur, retour client). Diagnostique-le dans incidents.md, puis rédige le prochain intent.md qui le corrige.
