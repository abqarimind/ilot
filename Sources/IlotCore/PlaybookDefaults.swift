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
        prompt: "Pose-moi tes questions d’analyste sur ce que je veux construire, une à la fois. Puis rédige intent.md : problème, résultat attendu, utilisateurs, contraintes, questions ouvertes."),
      PlaybookStage(
        id: "design", title: "Design", artifacts: ["spec.md"],
        exit: "spec.md est validé et chaque point de vigilance (marque, sécurité, conformité, UX) est tranché.",
        prompt: "Lis intent.md et les skills du projet. Rédige spec.md : exigences et conception dans un même document, avec les points de vigilance signalés à part."),
      PlaybookStage(
        id: "build", title: "Build", artifacts: ["plan.md"],
        exit: "plan.md est assez précis pour qu’un autre ingénieur l’exécute seul, et le code reste conforme au plan.",
        prompt: "Passe en mode plan. Lis intent.md et spec.md, et propose plan.md sans modifier de fichier. Une fois le plan accepté, implémente-le ; si le code s’en écarte, mets plan.md à jour dans le même commit."),
      PlaybookStage(
        id: "test", title: "Test", artifacts: ["evals.md"],
        exit: "Les tests et les évaluations prouvent que spec.md est tenu, et tournent à chaque changement.",
        prompt: "Écris les tests et les évaluations qui prouvent que spec.md est tenu. Lance-les, corrige ce qui échoue, et résume le résultat dans evals.md."),
      PlaybookStage(
        id: "deploy", title: "Deploy", artifacts: ["release.md"],
        exit: "La revue par agents est faite, un humain a relu ce qui est critique, et une personne nommée autorise la mise en production.",
        prompt: "Prépare la mise en production : résumé du changement, résultats des tests, points qu’un humain doit relire. Note dans release.md ce qui part et qui l’autorise."),
      PlaybookStage(
        id: "maintain", title: "Maintain", artifacts: ["incidents.md"],
        exit: "Les seuils de production sont suivis ; chaque dépassement devient un nouvel intent.md.",
        prompt: "Analyse ce signal de production (erreur, lenteur, retour client). Diagnostique-le dans incidents.md, puis rédige le prochain intent.md qui le corrige."),
    ])

  static let brand = Playbook(
    id: "marque", title: "Marque", source: "Brand OS · Le Rouage",
    stages: [
      PlaybookStage(
        id: "diagnostic", title: "Diagnostic", artifacts: ["discovery.md"],
        exit: "Le client a validé l’audience prioritaire, le moment où elle rencontre le problème, sa solution actuelle et le registre des preuves.",
        prompt: "À partir de mes notes d’entretien, classe chaque observation dans discovery.md : situation, source, degré de certitude, question ouverte. Sépare les mots du client de nos interprétations."),
      PlaybookStage(
        id: "plateforme", title: "Plateforme", artifacts: ["strategy.md"],
        exit: "Le client a choisi un territoire après avoir vu deux premiers écrans de positionnements différents.",
        prompt: "Lis discovery.md. Rédige strategy.md comme une série de choix qui excluent des pistes séduisantes : situation d’achat, promesse et identifiant de preuve, trait de caractère, territoire écarté et pourquoi."),
      PlaybookStage(
        id: "direction-artistique", title: "Direction artistique", artifacts: ["VISUAL_DIR.md", "tokens.json"],
        exit: "Une même consigne tient en écran mobile, en affiche monochrome et en première image vidéo.",
        prompt: "Lis strategy.md. Propose des références (source, principe observé, adaptation, ce qu’on écarte), puis rédige VISUAL_DIR.md et les décisions mesurables dans tokens.json au format DTCG."),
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
        prompt: "Assemble BRAND_OS.md : version publiée, fichiers à lire d’abord, preuves, tokens, assets autorisés, évaluation, circuit d’exception et propriétaire des changements."),
    ])

  static let campaign = Playbook(
    id: "campagne", title: "Campagne", source: "Campaign OS · Le Rouage",
    stages: [
      PlaybookStage(
        id: "brief", title: "Brief", artifacts: ["brief.md"],
        exit: "L’hypothèse, la variable testée, les constantes, le budget plafond et la règle d’arrêt sont décidés avant diffusion.",
        prompt: "Pars des questions des prospects et des résultats du compte. Fais la veille (source, date, pays, première image, promesse, preuve, appel à l’action), puis rédige brief.md : audience, objectif, événement qualifié, hypothèse, variable, constantes, preuves, décideur."),
      PlaybookStage(
        id: "concepts", title: "Concepts", artifacts: ["concept.md"],
        exit: "Le directeur de création a retenu une piste qui tient en une image et mène naturellement à la page d’arrivée.",
        prompt: "Lis brief.md et BRAND_OS.md. Propose une fiche par angle (angle, première image, décision créative), puis écris concept.md avec la piste retenue et le motif de rejet des autres."),
      PlaybookStage(
        id: "production", title: "Production", artifacts: ["assets.json"],
        exit: "Le master, ses déclinaisons et la landing page partagent la même promesse et la même preuve.",
        prompt: "Lis concept.md. Sépare ce qui reste identique de ce qui porte le test, produis le master puis les déclinaisons par placement, et la landing page. Recense chaque export dans assets.json (version, variante, canal, destination, sources, version de marque)."),
      PlaybookStage(
        id: "controle-qualite", title: "Contrôle qualité", artifacts: ["qa.md"],
        exit: "Chaque export est « prêt » : aucune allégation sans preuve, aucune destination cassée, aucune autorisation d’image manquante.",
        prompt: "Contrôle chaque export (dimensions, durée, liens, logo, événement de test) et compare promesse, preuves et règles du canal. Donne à chacun un statut dans qa.md : prêt, à corriger ou arbitrage requis."),
      PlaybookStage(
        id: "lancement", title: "Lancement", artifacts: ["launch.md"],
        exit: "Promesse, bon à diffuser et dépense sont accordés par les personnes nommées, et une publicité d’essai a été suivie jusqu’au CRM.",
        prompt: "Prépare les brouillons en pause et un aperçu par canal. Rassemble dans launch.md les trois accords (promesse, bon à diffuser, dépense) avec versions, noms et date. Ne publie rien toi-même."),
      PlaybookStage(
        id: "data", title: "Data", artifacts: ["learnings.md"],
        exit: "La conclusion respecte le volume prévu ; sinon « résultat indéterminé », et le brief suivant est prêt.",
        prompt: "Rapproche les coûts du compte et les demandes qualifiées du CRM. Écris learnings.md (observation chiffrée, limites, variable à retester, décideur), puis le prochain brief.md en brouillon."),
    ])
}

public extension Playbook {
  /// Le point de départ d’un nouveau playbook : les six moments de la base (cadrer, concevoir, produire, vérifier,
  /// livrer, suivre), à réécrire avec les mots, les fichiers et les décisions de son métier.
  static func template(title: String) -> Playbook {
    let key = slug(title)
    func file(_ name: String) -> [String] { [key + "-" + name + ".md"] }
    return Playbook(
      id: key, title: title, source: "à compléter : qui a écrit cette méthode",
      method: "Décris ici ta façon de travailler en deux ou trois phrases : elle est rappelée à l’agent à chaque étape. Puis réécris les étapes ci-dessous avec les mots de ton métier ; tu peux en ajouter, en retirer, les renommer.",
      stages: [
        PlaybookStage(
          id: "cadrer", title: "Cadrer", artifacts: file("cadrage"),
          exit: "La personne qui porte la demande a relu et accepté le cadrage : problème, résultat attendu, contraintes.",
          prompt: "Pose-moi tes questions une à la fois sur ce que je veux obtenir. Puis rédige le cadrage : problème, résultat attendu, personnes concernées, contraintes, questions ouvertes."),
        PlaybookStage(
          id: "concevoir", title: "Concevoir", artifacts: file("conception"),
          exit: "La solution retenue est validée, et chaque point de vigilance du métier est tranché.",
          prompt: "Lis le cadrage. Propose la solution et ses variantes écartées, avec les points de vigilance du métier signalés à part."),
        PlaybookStage(
          id: "produire", title: "Produire", artifacts: file("plan"),
          exit: "Le plan est assez précis pour qu’une autre personne l’exécute seule, et le travail reste conforme au plan.",
          prompt: "Lis le cadrage et la conception. Propose un plan sans rien modifier ; une fois le plan accepté, exécute-le et tiens-le à jour."),
        PlaybookStage(
          id: "verifier", title: "Vérifier", artifacts: file("verification"),
          exit: "Les contrôles prouvent que la conception est tenue.",
          prompt: "Liste les contrôles qui prouvent que le travail est juste, fais-les, corrige ce qui échoue et résume le résultat."),
        PlaybookStage(
          id: "livrer", title: "Livrer", artifacts: file("livraison"),
          exit: "Une personne nommée a relu ce qui est critique et autorise la livraison.",
          prompt: "Prépare la livraison : ce qui part, résultat des contrôles, points qu’une personne doit relire, et qui autorise."),
        PlaybookStage(
          id: "suivre", title: "Suivre", artifacts: file("suivi"),
          exit: "Les retours sont suivis ; chaque écart devient un nouveau cadrage.",
          prompt: "Analyse ce retour (erreur, délai, remarque). Note le diagnostic, puis rédige le prochain cadrage qui le corrige."),
      ])
  }
}

/// Devine le playbook et l’étape d’un projet d’après les fichiers de son dossier : l’étape en cours suit la dernière
/// étape dont l’artefact existe. Une proposition, affichée comme telle tant qu’elle n’est pas confirmée.
public enum PlaybookDetector {
  public struct Guess: Equatable, Sendable {
    public var playbook: String
    public var stage: String?

    public init(playbook: String, stage: String?) {
      self.playbook = playbook
      self.stage = stage
    }
  }

  /// Sous-dossiers où les artefacts sont souvent rangés.
  public static let folders = ["docs", "doc", "brand", "marque", "campaign", "campagne", "playbook"]
  /// Fichiers qui disent « c’est du code » quand aucun artefact n’existe encore.
  static let codeMarkers: Set<String> = [
    "package.swift", "package.json", "cargo.toml", "pyproject.toml", "go.mod", "gemfile", "pom.xml",
    "build.gradle", "requirements.txt", "src", "sources",
  ]

  public static func guess(files: Set<String>, playbooks: [Playbook]) -> Guess? {
    let present = Set(files.map { $0.lowercased() })
    var best: (playbook: Playbook, done: Int, last: Int)?
    for playbook in playbooks {
      let doneIndices = playbook.stages.indices.filter { index in
        playbook.stages[index].artifacts.contains { present.contains($0.lowercased()) }
      }
      guard let last = doneIndices.last else { continue }
      if best == nil || doneIndices.count > best!.done { best = (playbook, doneIndices.count, last) }
    }
    if let best {
      let next = min(best.last + 1, best.playbook.stages.count - 1)
      return Guess(playbook: best.playbook.id, stage: best.playbook.stages[next].id)
    }
    let isCode = !present.isDisjoint(with: codeMarkers) || present.contains { $0.hasSuffix(".xcodeproj") }
    if isCode, let development = playbooks.first(where: { $0.id == Playbook.development.id }) {
      return Guess(playbook: development.id, stage: nil)
    }
    return nil
  }

  /// Noms des fichiers et dossiers à la racine du projet et dans ses sous-dossiers usuels. Dossier illisible : vide.
  public static func files(in folder: URL) -> Set<String> {
    let manager = FileManager.default
    var names = Set((try? manager.contentsOfDirectory(atPath: folder.path)) ?? [])
    for sub in names.filter({ folders.contains($0.lowercased()) }) {
      names.formUnion((try? manager.contentsOfDirectory(atPath: folder.appendingPathComponent(sub).path)) ?? [])
    }
    return names
  }
}

/// Le dossier des playbooks : un fichier Markdown par playbook. Celui de départ est écrit s’il manque ; un fichier
/// ajouté (par exemple `cybersecurite.md`) devient un playbook de plus.
public struct PlaybookLibrary: Sendable {
  public let directory: URL

  public init(directory: URL) {
    self.directory = directory
  }

  /// Écrit les playbooks de départ absents ; ne touche jamais un fichier existant.
  public func installDefaults() {
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    for playbook in Playbook.defaults {
      let url = directory.appendingPathComponent(playbook.id + ".md")
      guard !FileManager.default.fileExists(atPath: url.path) else { continue }
      try? Data(playbook.markdown.utf8).write(to: url, options: .atomic)
    }
  }

  /// Ajoute un playbook fourni (un exemple) au dossier ; ne remplace jamais un fichier existant. Vrai s’il a été écrit.
  @discardableResult
  public func install(_ playbook: Playbook) -> Bool {
    let url = file(playbook.id)
    guard !FileManager.default.fileExists(atPath: url.path) else { return false }
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return (try? Data(playbook.markdown.utf8).write(to: url, options: .atomic)) != nil
  }

  /// Crée un playbook à partir du modèle et renvoie son fichier, à ouvrir pour l’écrire. `nil` si le titre est vide
  /// ou si un playbook porte déjà ce nom.
  public func create(title: String) -> URL? {
    let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
    let playbook = Playbook.template(title: title)
    guard !playbook.id.isEmpty, install(playbook) else { return nil }
    return file(playbook.id)
  }

  /// Le fichier d’un playbook dans le dossier.
  public func file(_ id: String) -> URL {
    directory.appendingPathComponent(id + ".md")
  }

  /// Les playbooks lisibles : celui de départ d’abord, puis les autres par titre. Un fichier de départ illisible est
  /// remplacé par sa version intégrée, pour que l’Atelier garde toujours sa base.
  public func load() -> [Playbook] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
    var loaded: [String: Playbook] = [:]
    for name in names where name.hasSuffix(".md") {
      let id = String(name.dropLast(3))
      guard let text = try? String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8),
            let playbook = Playbook.parse(markdown: text, id: id) else { continue }
      loaded[id] = playbook
    }
    let defaults = Playbook.defaults.map { loaded[$0.id] ?? $0 }
    let others = loaded.values.filter { item in !Playbook.defaults.contains { $0.id == item.id } }
      .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    return defaults + others
  }
}
