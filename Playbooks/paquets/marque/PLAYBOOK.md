# Marque
format: playbook/1
source: Brand OS · Le Rouage
description: Construire une identité de marque en six étapes, du diagnostic au Brand OS qu’un collaborateur absent du projet sait appliquer seul.
version: 1.0.0
authors: Le Rouage
license: MIT
connectors: Exa MCP (spends money), Figma MCP server (write), Mobbin MCP (write, optional)

## Diagnostic
tools: Exa MCP, grill-me
files: discovery.md
exit: Le client a validé l’audience prioritaire, le moment où elle rencontre le problème, sa solution actuelle et le registre des preuves.
prompt: À partir de mes notes d’entretien, classe chaque observation dans discovery.md : situation, source, degré de certitude, question ouverte. Sépare les mots du client de nos interprétations.

## Plateforme
files: strategy.md
exit: Le client a choisi un territoire après avoir vu deux premiers écrans de positionnements différents.
prompt: Lis discovery.md. Rédige strategy.md comme une série de choix qui excluent des pistes séduisantes : situation d’achat, promesse et identifiant de preuve, trait de caractère, territoire écarté et pourquoi.

## Direction artistique
role: directrice-artistique
tools: Figma MCP server, Mobbin MCP, Adobe Photoshop
files: VISUAL_DIR.md, tokens.json
exit: Une même consigne tient en écran mobile, en affiche monochrome et en première image vidéo.
prompt: Lis strategy.md. Propose des références (source, principe observé, adaptation, ce qu’on écarte), puis rédige VISUAL_DIR.md et les décisions mesurables dans tokens.json au format DTCG.

## Identité verbale
files: VERBAL_ID.md
exit: Le client a validé une accroche, une consigne et un message d’incident ; une version refusée est gardée avec sa raison.
prompt: Lis strategy.md. Rédige VERBAL_ID.md : posture, niveau de langue, lexique métier, formulations à éviter, variations selon le contexte, et un prompt maître qui exige une preuve pour chaque affirmation.

## Crash-test
files: brand-tests.md
exit: Zéro promesse sans preuve, et une seconde lecture de toute pièce dont l’émetteur est confondu.
prompt: Monte le crash-test dans brand-tests.md : reconnaissance sans logo, promesse sous pression, support contraint. Pour chaque épreuve : brief, sortie attendue, résultat, écart, responsable de la correction.

## Livraison
tools: skill-creator
files: BRAND_OS.md
exit: Un collaborateur absent du projet produit une pièce juste à partir du seul Brand OS.
prompt: Assemble BRAND_OS.md : version publiée, fichiers à lire d’abord, preuves, tokens, assets autorisés, évaluation, circuit d’exception et propriétaire des changements.
