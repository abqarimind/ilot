import Foundation

/// Les playbooks fournis avec Îlot. Un seul est installé au départ : le cycle de développement AI-native (la base,
/// sur laquelle chacun peut calquer le sien). Les autres sont des exemples à ajouter d’un clic depuis les Réglages.
/// Chacun écrit ensuite ses propres playbooks : ils vivent dans des fichiers, pas dans ce code.
/// Les mêmes textes sont publiés dans le dossier `Playbooks/` du dépôt (un test vérifie qu’ils restent identiques).
public extension Playbook {
  /// Installés au premier lancement, et toujours présents.
  static let defaults: [Playbook] = [development]
  /// Proposés dans les Réglages ; installés seulement si on les ajoute.
  static let examples: [Playbook] = [brand, campaign]

  static let development = Playbook(
    id: "developpement", title: "Développement",
    source: "https://claude.com/fr/resources/articles/the-ai-native-sdlc-playbook (evals.md, release.md et incidents.md sont une adaptation d’Îlot)",
    method: "Chaque étape se termine par un fichier, que l’étape suivante lit, et par une décision prise par une personne. L’agent prépare, la personne décide.",
    stages: [
      PlaybookStage(
        id: "plan", title: "Plan", artifacts: ["intent.md"],
        exit: "Le responsable produit a relu et accepté intent.md : problème, résultat attendu, utilisateurs, contraintes, questions ouvertes.",
        prompt: "Pose-moi tes questions d’analyste sur ce que je veux construire, une à la fois. Puis rédige intent.md : problème, résultat attendu, utilisateurs, contraintes, questions ouvertes.",
        tools: [StageTool(name: "Exa MCP"), StageTool(name: "grill-me"), StageTool(name: "AI-Firstify")]),
      PlaybookStage(
        id: "design", title: "Design", artifacts: ["spec.md"],
        exit: "spec.md est validé et chaque point de vigilance (marque, sécurité, conformité, UX) est tranché.",
        prompt: "Lis intent.md et les skills du projet. Rédige spec.md : exigences et conception dans un même document, avec les points de vigilance signalés à part.",
        tools: [StageTool(name: "Figma MCP server"), StageTool(name: "Mobbin MCP"), StageTool(name: "frontend-design")]),
      PlaybookStage(
        id: "build", title: "Build", artifacts: ["plan.md"],
        exit: "plan.md est assez précis pour qu’un autre ingénieur l’exécute seul, et le code reste conforme au plan.",
        prompt: "Passe en mode plan. Lis intent.md et spec.md, et propose plan.md sans modifier de fichier. Une fois le plan accepté, implémente-le ; si le code s’en écarte, mets plan.md à jour dans le même commit.",
        tools: [StageTool(name: "Context7"), StageTool(name: "Superpowers"), StageTool(name: "Supabase MCP"), StageTool(name: "GitHub MCP Server")]),
      PlaybookStage(
        id: "test", title: "Test", artifacts: ["evals.md"],
        exit: "Les tests et les évaluations prouvent que spec.md est tenu, et tournent à chaque changement.",
        prompt: "Écris les tests et les évaluations qui prouvent que spec.md est tenu. Lance-les, corrige ce qui échoue, et résume le résultat dans evals.md.",
        tools: [StageTool(name: "Playwright MCP"), StageTool(name: "Code Review")]),
      PlaybookStage(
        id: "deploy", title: "Deploy", artifacts: ["release.md"],
        exit: "La revue par agents est faite, un humain a relu ce qui est critique, et une personne nommée autorise la mise en production.",
        prompt: "Prépare la mise en production : résumé du changement, résultats des tests, points qu’un humain doit relire. Note dans release.md ce qui part et qui l’autorise.",
        tools: [StageTool(name: "Vercel MCP"), StageTool(name: "GitHub MCP Server")]),
      PlaybookStage(
        id: "maintain", title: "Maintain", artifacts: ["incidents.md"],
        exit: "Les seuils de production sont suivis ; chaque dépassement devient un nouvel intent.md.",
        prompt: "Analyse ce signal de production (erreur, lenteur, retour client). Diagnostique-le dans incidents.md, puis rédige le prochain intent.md qui le corrige.",
        tools: [StageTool(name: "Vercel MCP"), StageTool(name: "skill-creator")]),
    ])

  static let brand = Playbook(
    id: "marque", title: "Marque", source: "Brand OS · Le Rouage",
    stages: [
      PlaybookStage(
        id: "diagnostic", title: "Diagnostic", artifacts: ["discovery.md"],
        exit: "Le client a validé l’audience prioritaire, le moment où elle rencontre le problème, sa solution actuelle et le registre des preuves.",
        prompt: "À partir de mes notes d’entretien, classe chaque observation dans discovery.md : situation, source, degré de certitude, question ouverte. Sépare les mots du client de nos interprétations.",
        tools: [StageTool(name: "Exa MCP"), StageTool(name: "grill-me")]),
      PlaybookStage(
        id: "plateforme", title: "Plateforme", artifacts: ["strategy.md"],
        exit: "Le client a choisi un territoire après avoir vu deux premiers écrans de positionnements différents.",
        prompt: "Lis discovery.md. Rédige strategy.md comme une série de choix qui excluent des pistes séduisantes : situation d’achat, promesse et identifiant de preuve, trait de caractère, territoire écarté et pourquoi."),
      PlaybookStage(
        id: "direction-artistique", title: "Direction artistique", artifacts: ["VISUAL_DIR.md", "tokens.json"],
        exit: "Une même consigne tient en écran mobile, en affiche monochrome et en première image vidéo.",
        prompt: "Lis strategy.md. Propose des références (source, principe observé, adaptation, ce qu’on écarte), puis rédige VISUAL_DIR.md et les décisions mesurables dans tokens.json au format DTCG.",
        tools: [StageTool(name: "Figma MCP server"), StageTool(name: "Mobbin MCP"), StageTool(name: "Adobe Photoshop")]),
      PlaybookStage(
        id: "identite-verbale", title: "Identité verbale", artifacts: ["VERBAL_ID.md"],
        exit: "Le client a validé une accroche, une consigne et un message d’incident ; une version refusée est gardée avec sa raison.",
        prompt: "Lis strategy.md. Rédige VERBAL_ID.md : posture, niveau de langue, lexique métier, formulations à éviter, variations selon le contexte, et un prompt maître qui exige une preuve pour chaque affirmation."),
      PlaybookStage(
        id: "crash-test", title: "Crash-test", artifacts: ["brand-tests.md"],
        exit: "Zéro promesse sans preuve, et une seconde lecture de toute pièce dont l’émetteur est confondu.",
        prompt: "Monte le crash-test dans brand-tests.md : reconnaissance sans logo, promesse sous pression, support contraint. Pour chaque épreuve : brief, sortie attendue, résultat, écart, responsable de la correction."),
      PlaybookStage(
        id: "livraison", title: "Livraison", artifacts: ["BRAND_OS.md"],
        exit: "Un collaborateur absent du projet produit une pièce juste à partir du seul Brand OS.",
        prompt: "Assemble BRAND_OS.md : version publiée, fichiers à lire d’abord, preuves, tokens, assets autorisés, évaluation, circuit d’exception et propriétaire des changements.",
        tools: [StageTool(name: "skill-creator")]),
    ])

  static let campaign = Playbook(
    id: "campagne", title: "Campagne", source: "Campaign OS · Le Rouage",
    stages: [
      PlaybookStage(
        id: "brief", title: "Brief", artifacts: ["brief.md"],
        exit: "L’hypothèse, la variable testée, les constantes, le budget plafond et la règle d’arrêt sont décidés avant diffusion.",
        prompt: "Pars des questions des prospects et des résultats du compte. Fais la veille (source, date, pays, première image, promesse, preuve, appel à l’action), puis rédige brief.md : audience, objectif, événement qualifié, hypothèse, variable, constantes, preuves, décideur.",
        tools: [StageTool(name: "Exa MCP"), StageTool(name: "grill-me")]),
      PlaybookStage(
        id: "concepts", title: "Concepts", artifacts: ["concept.md"],
        exit: "Le directeur de création a retenu une piste qui tient en une image et mène naturellement à la page d’arrivée.",
        prompt: "Lis brief.md et BRAND_OS.md. Propose une fiche par angle (angle, première image, décision créative), puis écris concept.md avec la piste retenue et le motif de rejet des autres."),
      PlaybookStage(
        id: "production", title: "Production", artifacts: ["assets.json"],
        exit: "Le master, ses déclinaisons et la landing page partagent la même promesse et la même preuve.",
        prompt: "Lis concept.md. Sépare ce qui reste identique de ce qui porte le test, produis le master puis les déclinaisons par placement, et la landing page. Recense chaque export dans assets.json (version, variante, canal, destination, sources, version de marque).",
        tools: [StageTool(name: "Canva MCP"), StageTool(name: "Descript"), StageTool(name: "Remotion"), StageTool(name: "Adobe After Effects")]),
      PlaybookStage(
        id: "controle-qualite", title: "Contrôle qualité", artifacts: ["qa.md"],
        exit: "Chaque export est « prêt » : aucune allégation sans preuve, aucune destination cassée, aucune autorisation d’image manquante.",
        prompt: "Contrôle chaque export (dimensions, durée, liens, logo, événement de test) et compare promesse, preuves et règles du canal. Donne à chacun un statut dans qa.md : prêt, à corriger ou arbitrage requis.",
        tools: [StageTool(name: "Playwright MCP")]),
      PlaybookStage(
        id: "lancement", title: "Lancement", artifacts: ["launch.md"],
        exit: "Promesse, bon à diffuser et dépense sont accordés par les personnes nommées, et une publicité d’essai a été suivie jusqu’au CRM.",
        prompt: "Prépare les brouillons en pause et un aperçu par canal. Rassemble dans launch.md les trois accords (promesse, bon à diffuser, dépense) avec versions, noms et date. Ne publie rien toi-même."),
      PlaybookStage(
        id: "data", title: "Data", artifacts: ["learnings.md"],
        exit: "La conclusion respecte le volume prévu ; sinon « résultat indéterminé », et le brief suivant est prêt.",
        prompt: "Rapproche les coûts du compte et les demandes qualifiées du CRM. Écris learnings.md (observation chiffrée, limites, variable à retester, décideur), puis le prochain brief.md en brouillon.",
        tools: [StageTool(name: "skill-creator")]),
    ])
}

public extension Playbook {
  /// Le point de départ d’un nouveau playbook : sept cases, le squelette commun aux métiers où une personne signe
  /// (audit, droit, cybersécurité, administratif). Cadrer, réunir les preuves, produire, décider, contrôler, approuver,
  /// tirer les leçons ; quatre d’entre elles forment la voie courte. À réécrire avec les mots, les fichiers et les
  /// décisions de son métier.
  static func template(title: String) -> Playbook {
    let key = slug(title)
    func name(_ part: String) -> String { key + "-" + part + ".md" }
    let framing = name("cadrage"), evidence = name("preuves"), drafts = name("brouillons"),
        decisions = name("decisions"), control = name("controle"), approved = name("version-approuvee"),
        lessons = name("lecons")
    return Playbook(
      id: key, title: title, source: "à compléter : qui a écrit cette méthode",
      method: "Décris ici ta façon de travailler en deux ou trois phrases : elle est rappelée à l’agent à chaque étape. Puis réécris les étapes ci-dessous avec les mots de ton métier ; tu peux en ajouter, en retirer, les renommer. Les étapes marquées « voie: courte » suffisent pour un petit projet.",
      stages: [
        PlaybookStage(
          id: "cadrer", title: "Cadrer", artifacts: [framing],
          exit: "La personne qui porte la demande a signé le cadrage : problème, résultat attendu, périmètre et interdits.",
          prompt: "Pose-moi tes questions une à la fois sur ce que je veux obtenir. Puis rédige \(framing) : problème, résultat attendu, personnes concernées, périmètre, ce qui est interdit, questions ouvertes. Ne commence rien d’autre avant que je l’aie signé.",
          inShortLane: true),
        PlaybookStage(
          id: "reunir-les-preuves", title: "Réunir les preuves", artifacts: [evidence],
          exit: "Chaque affirmation à venir pourra s’appuyer sur une source datée du registre, et les manques sont signalés.",
          prompt: "Lis \(framing). Rassemble les sources utiles et tiens le registre des preuves : pour chacune, la source, la date, ce qu’elle établit et son degré de certitude. Signale ce qui manque ; n’invente aucune source."),
        PlaybookStage(
          id: "produire", title: "Produire", artifacts: [drafts],
          exit: "Les brouillons couvrent tout le cadrage, et chaque affirmation renvoie au registre des preuves.",
          prompt: "Lis \(framing), puis \(evidence) s’il existe. Écris les brouillons dans \(drafts) : c’est le seul fichier où tu rédiges. Rattache chaque affirmation à une preuve, et ne touche jamais à la version approuvée.",
          inShortLane: true),
        PlaybookStage(
          id: "decider", title: "Décider", artifacts: [decisions],
          exit: "Chaque choix ouvert est tranché et noté au journal, avec qui l’a pris et pourquoi.",
          prompt: "Lis \(drafts). Liste les choix encore ouverts, avec pour chacun les options et leurs conséquences. Note dans \(decisions) chaque décision que je prends : sa date, qui l’a prise et pourquoi. Ne tranche rien toi-même."),
        PlaybookStage(
          id: "controler", title: "Contrôler", artifacts: [control],
          exit: "Chaque pièce a un verdict, au regard du cadrage, des preuves et du journal des décisions.",
          prompt: "Lis \(framing) et \(drafts), puis \(evidence) et \(decisions) s’ils existent. Contrôle chaque pièce : respect du cadrage et de ses interdits, appui sur une preuve, accord avec les décisions. Note dans \(control) un verdict par pièce : conforme, à corriger ou arbitrage requis. Ne corrige rien sans me le dire.",
          verdicts: [Verdict(label: "Conforme", advances: true), Verdict(label: "À corriger", advances: false),
                     Verdict(label: "Arbitrage requis", advances: false)],
          inShortLane: true),
        PlaybookStage(
          id: "approuver", title: "Approuver", artifacts: [approved],
          exit: "La personne qui signe a relu la version finale et l’approuve.",
          prompt: "Lis \(control). Présente à la personne qui signe ce qui part, le verdict du contrôle et les points à relire. Tu ne changes rien toi-même : une fois la version signée, dépose-la telle quelle dans \(approved), puis n’y écris plus jamais. Ne publie, n’envoie et ne paie rien.",
          decider: "La personne qui signe", inShortLane: true),
        PlaybookStage(
          id: "tirer-les-lecons", title: "Tirer les leçons", artifacts: [lessons], exit: "",
          prompt: "Lis \(decisions) et \(control). Note dans \(lessons) ce qui a marché, ce qui a coincé et ce qu’il faut changer dans la méthode. Puis propose, en brouillon, le cadrage du cycle suivant : c’est la personne qui porte la demande qui le signera.",
          gate: .none),
      ])
  }
}
