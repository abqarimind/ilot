#if DEBUG
import Foundation
import IlotCore

/// Données inventées des captures de revue (`ILOT_SNAPSHOTS`) : un mardi après-midi, deux sessions qui attendent, une au
/// travail, une séance en cours. Aucun fichier de l’utilisateur n’est lu.
enum ReviewFixtures {
  static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "fr_FR")
    calendar.firstWeekday = 2
    return calendar
  }()

  /// Mardi 1er décembre 2026, 15 h 20.
  static let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
  static let now = at(today, 15, 20)

  static let ruche = "/Users/demo/dev/la-ruche"
  static let crm = "/Users/demo/dev/delta-crm"
  static let site = "/Users/demo/dev/delta-site"
  static let carnet = "/Users/demo/dev/carnet"
  static let herbier = "/Users/demo/dev/herbier"
  static let phare = "/Users/demo/dev/phare"
  static let lune = "/Users/demo/clients/lune/revue"
  static let sel = "/Users/demo/clients/sel/catalogue"

  static let zed = "dev.zed.Zed"
  static let safari = "com.apple.Safari"

  static func at(_ day: Date, _ hour: Int, _ minute: Int) -> Date {
    calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
  }

  // MARK: Entrées

  /// La journée pleine, ou vide (`busy == false` : ni séance, ni journal, ni session).
  /// `running` : la séance de l’après-midi est en cours ; `waiting` : deux sessions attendent (sinon, elles travaillent).
  static func inputs(busy: Bool = true, running: Bool = true, waiting: Bool = true) -> AtelierInputs {
    let monday = calendar.date(byAdding: .day, value: -1, to: today)!
    let todays = busy ? tuesdayRecords(today) : []
    var allSeances = busy ? seances(monday: monday) : []
    if !running { allSeances.removeLast() }
    var sessions = busy ? live : []
    if !waiting {
      for index in sessions.indices { sessions[index].phase = .working(since: at(today, 15, 10)) }
    }
    return AtelierInputs(
      now: now, calendar: calendar, dayRecords: todays,
      weekRecords: busy ? mondayRecords(monday) + todays : [],
      shownWeek: nil, seances: allSeances, preferences: preferences,
      cards: cards, discovered: busy ? discovered : [], live: sessions, projectKey: { $0 })
  }

  static let preferences = Preferences(workApps: [zed, "com.anthropic.claudefordesktop"], agencyBrands: ["Carnet"])

  static let appNames = [zed: "Zed", "com.anthropic.claudefordesktop": "Claude"]

  static func seances(monday: Date) -> [Seance] {
    [
      Seance(start: at(monday, 9, 30), plannedEnd: at(monday, 12, 0), endedAt: at(monday, 12, 0)),
      Seance(start: at(monday, 14, 0), plannedEnd: at(monday, 17, 30), endedAt: at(monday, 17, 30)),
      Seance(start: at(today, 9, 15), plannedEnd: at(today, 12, 0), endedAt: at(today, 12, 0)),
      Seance(start: at(today, 14, 0), plannedEnd: at(today, 16, 0)),
    ]
  }

  static let live: [Session] = [
    Session(id: "a", cwd: ruche, lastPrompt: "Lance la migration sur la base de test",
            lastAssistantMessage: "Je dois lancer la migration sur la base de test. Puis-je exécuter la commande ?",
            phase: .waiting(.permission, since: at(today, 15, 16))),
    Session(id: "b", cwd: crm, lastPrompt: "Vérifie le format des dates dans l’export",
            lastAssistantMessage: "Les tests de l’export CSV passent. Il reste à choisir le format des dates.",
            phase: .waiting(.finished, since: at(today, 15, 8))),
    Session(id: "c", cwd: site, lastPrompt: "Refais la grille de la page d’accueil",
            phase: .working(since: at(today, 15, 14))),
  ]

  static let cards: [ProjectCard] = [
    ProjectCard(root: ruche, name: "La Ruche", client: "La Ruche", clientIsProposed: false, nature: .evolution,
                playbook: "developpement", step: "build", stepIsProposed: false, cycle: 2, audience: .client,
                audienceIsProposed: false,
                milestones: [Milestone(title: "Schéma des ruchers validé", done: true),
                             Milestone(title: "Migration testée sur une copie"),
                             Milestone(title: "Mise en ligne avant la saison")],
                intent: "Que chaque apiculteur retrouve ses ruchers après la migration, sans rien ressaisir."),
    ProjectCard(root: crm, name: "CRM DELTA", client: "DELTA", clientIsProposed: false, nature: .nouveau,
                playbook: "developpement", step: "test", stepIsProposed: false, audience: .client,
                audienceIsProposed: false),
    ProjectCard(root: site, name: "Site DELTA", client: "DELTA", clientIsProposed: false, nature: .evolution,
                playbook: "developpement", step: "design", audience: .client, audienceIsProposed: false),
    ProjectCard(root: herbier, name: "Herbier", client: "Herbier", playbook: "developpement", step: "deploy",
                stepIsProposed: false, audience: .client),
    ProjectCard(root: phare, name: "Phare", client: "Phare", audience: .client),
    ProjectCard(root: carnet, name: "Carnet", client: "Carnet", playbook: "developpement", step: "plan",
                audience: .agency, audienceIsProposed: false),
    // Un playbook inventé qui nomme son décideur et ses verdicts.
    ProjectCard(root: lune, name: "Revue Lune", client: "Lune", clientIsProposed: false, nature: .nouveau,
                playbook: edition.id, step: "relecture", stepIsProposed: false, audience: .client,
                audienceIsProposed: false),
    // Le même playbook, après un verdict qui a laissé l’étape en place (hier).
    ProjectCard(root: sel, name: "Catalogue Sel", client: "Sel", clientIsProposed: false, nature: .evolution,
                playbook: edition.id, step: "relecture", stepIsProposed: false, audience: .client,
                audienceIsProposed: false,
                lastDecision: GateDecision(playbook: edition.id, stage: "relecture", cycle: 1, verdict: "À corriger",
                                           advanced: false, reason: "Les légendes des photos ne citent pas leurs auteurs.",
                                           date: at(calendar.date(byAdding: .day, value: -1, to: today)!, 17, 40))),
  ]

  /// Un playbook inventé, écrit comme un fichier de l’utilisateur et lu par le vrai `parse` : une étape qui nomme son
  /// décideur et ses verdicts, une étape sans décision. Les playbooks fournis avec l’app n’y sont pour rien.
  static let edition = Playbook.parse(markdown: """
    # Édition
    source: Atelier Démo

    ## Sommaire
    fichiers: sommaire-edition.md
    sortie: L’éditrice a validé le sommaire et le calendrier.
    prompt: Propose le sommaire et le calendrier de l’ouvrage.

    ## Relecture
    décideur: La directrice de création
    verdicts: Validé, Validé avec réserves (suite), À corriger, Refusé
    fichiers: relecture-edition.md
    sortie: Chaque page est prête pour la mise en page : textes, légendes et droits des images.
    prompt: Relis chaque page et note dans relecture-edition.md ce qui manque, page par page.

    ## Mise en page
    porte: aucune
    fichiers: maquette-edition.md
    prompt: Prépare la maquette d’après relecture-edition.md.

    ## Impression
    décideur: L’éditrice
    fichiers: bat-edition.md
    sortie: Le bon à tirer est signé.
    prompt: Rassemble le bon à tirer : fichiers, papier, quantités et date.
    """, id: "edition-demo")!

  static var discovered: [DiscoveredProject] {
    [DiscoveredProject(root: ruche, name: "la-ruche", client: "La Ruche", sessions: [
      DesktopSession(id: "local_1", cliID: "a", folder: ruche, title: "Migration des fiches ruchers",
                     createdAt: at(today, 9, 20), lastActivityAt: at(today, 15, 16), archived: false),
      DesktopSession(id: "local_2", cliID: nil, folder: ruche, title: "Pagination de la liste",
                     createdAt: at(today, 9, 0), lastActivityAt: at(today, 11, 5), archived: false),
    ], lastActivity: at(today, 15, 16))]
  }

  static var dayReview: DayReview {
    DayReview(advanced: ["Le plan de migration de La Ruche est prêt.", "L’export CSV de DELTA passe ses tests."],
              blocked: ["La migration attend ton accord pour toucher la base de test."],
              next: ["Choisir le format des dates de l’export.", "Relire la grille du site DELTA."])
  }

  static var projectReview: ProjectReview {
    ProjectReview(state: "La migration est prête côté code ; elle attend ton accord pour tourner sur la base de test.",
                  risks: ["Les ruchers sans géolocalisation ne passent pas la validation."],
                  suggestedMilestone: "Valider la migration sur une copie de production")
  }

  // MARK: Catalogue

  /// Un catalogue inventé, écrit comme les vraies fiches et lu par les vrais `parse` : une fiche à l’historique de
  /// trois avis, deux à revoir, des effets variés sur deux modèles.
  static var catalog: Catalog {
    let entries = catalogEntries.compactMap { CatalogEntry.parse(markdown: $0.markdown, id: $0.id, origin: .bundled) }
    let models = catalogModels.compactMap { CatalogModel.parse(markdown: $0.markdown, id: $0.id) }
    return Catalog(entries: entries, models: models)
  }

  private static func opinion(_ date: String, _ text: String, model: String? = nil, effect: String? = nil) -> String {
    var lines = ["## Pertinence", "date: " + date, "auteur: Atelier Démo"]
    if let model, let effect { lines += ["modèle: " + model, "effet: " + effect] }
    return (lines + ["avis: " + text]).joined(separator: "\n")
  }

  private static let catalogModels: [(id: String, markdown: String)] = [
    ("modele-texte-x", """
    # Modèle Texte X
    éditeur: Éditeur inventé
    genre: texte et code
    arrivée: 2026-11-24
    changement: Tient un projet entier en mémoire de travail et suit seul ses tâches.
    domaines: pilotage, développement
    balises: suivi
    """),
    ("modele-image-z", """
    # Modèle Image Z
    éditeur: Studio inventé
    genre: image
    arrivée: 2026-11-10
    changement: Dessine une maquette lisible à partir d’une phrase.
    domaines: design et marque
    """),
  ]

  private static let catalogEntries: [(id: String, markdown: String)] = [
    ("ardoise-mcp", """
    # Ardoise MCP
    type: connecteur
    catégorie: pilotage
    résumé: Lit et met à jour les tableaux de suivi Ardoise depuis une session.
    lien: https://ardoise.example
    prix: gratuit avec limite
    montant: 12 € par mois au-delà de 3 tableaux
    relevé: 2026-11-20
    balises: macos, web, suivi
    éditeur: entreprise
    éditeur nom: Ardoise SAS
    open source: non
    statut: en perte de vitesse
    sensibilité: modèles modestes
    vérifié: 2026-11-26
    accès: écriture
    hébergement: distant
    compte: oui
    """ + "\n" + opinion("2026-06-12", "Indispensable dès qu’un projet dépasse trois personnes.") + "\n"
      + opinion("2026-09-03", "Toujours utile, mais la limite gratuite se fait sentir.") + "\n"
      + opinion("2026-11-26", "Le modèle tient le suivi dans un simple fichier ; Ardoise ne sert plus qu’à partager.",
                model: "modele-texte-x", effect: "moins utile")),
    ("pinceau", """
    # Pinceau
    type: skill
    catégorie: design et marque
    résumé: Prépare des maquettes cohérentes avec la charte d’un projet.
    lien: https://pinceau.example
    prix: gratuit
    balises: maquette, figma
    éditeur: indépendant
    open source: oui
    licence: MIT
    statut: recommandé
    vérifié: 2026-11-15
    déclenchement: Quand tu demandes une maquette ou une déclinaison.
    """ + "\n" + opinion("2026-11-15", "Il confie le dessin au modèle et garde la charte : plus rapide qu’avant.",
                         model: "modele-image-z", effect: "transformé")),
    ("boussole", """
    # Boussole
    type: plugin
    catégorie: pilotage
    résumé: Planifie les étapes d’un projet et rappelle la prochaine à chaque session.
    lien: https://boussole.example
    prix: payant
    montant: 9 € par mois
    relevé: 2026-10-01
    balises: suivi, planification
    éditeur: entreprise
    open source: non
    statut: recommandé
    vérifié: 2026-10-01
    contenu: Deux skills et un hook de début de session.
    """ + "\n" + opinion("2026-10-01", "Le meilleur rappel d’étape que j’aie essayé.")),
    ("gabarit", """
    # Gabarit
    type: logiciel
    catégorie: design et marque
    résumé: Range les gabarits de pages et les exporte pour une session.
    lien: https://gabarit.example
    prix: gratuit avec limite
    montant: 5 € par mois
    relevé: 2026-10-20
    balises: maquette, web
    éditeur: entreprise
    open source: non
    statut: à essayer
    vérifié: 2026-10-20
    offre gratuite: Trois gabarits.
    """ + "\n" + opinion("2026-10-20", "Prometteur, l’export reste lent.")),
    ("trame", """
    # Trame
    type: skill
    catégorie: développement
    résumé: Relit une branche et propose les tests qui manquent.
    lien: https://trame.example
    prix: gratuit
    balises: revue, tests
    éditeur: communauté
    open source: oui
    licence: Apache-2.0
    statut: recommandé
    vérifié: 2026-11-28
    """ + "\n" + opinion("2026-11-28", "Avec un modèle qui voit tout le projet, ses propositions tombent juste.",
                         model: "modele-texte-x", effect: "renforcé")),
    ("fil-rouge", """
    # Fil rouge
    type: playbook
    catégorie: contenu
    résumé: Mène un article de l’idée à la publication en cinq étapes.
    lien: https://fil-rouge.example
    prix: gratuit
    balises: redaction, suivi
    éditeur: communauté
    open source: oui
    statut: à essayer
    vérifié: 2026-11-25
    playbook: fil-rouge
    étapes: 5
    """ + "\n" + opinion("2026-11-25", "Le modèle tient seul le plan ; les étapes de relecture restent utiles.",
                         model: "modele-texte-x", effect: "remplacé en partie")),
  ]

  // MARK: Journal

  private static func record(_ day: Date, _ hour: Int, _ minute: Int, _ kind: ActivityRecord.Kind,
                             _ session: String? = nil, _ cwd: String? = nil, _ text: String? = nil,
                             app: String? = nil, extra: String? = nil) -> ActivityRecord {
    ActivityRecord(at: at(day, hour, minute), kind: kind, session: session, cwd: cwd, text: text, app: app, extra: extra)
  }

  private static func planned(_ day: Date, _ hour: Int, _ minute: Int) -> String {
    String(Int(at(day, hour, minute).timeIntervalSince1970))
  }

  private static func mondayRecords(_ d: Date) -> [ActivityRecord] {
    [
      record(d, 9, 30, .seanceStart, extra: planned(d, 12, 0)), record(d, 9, 30, .front, app: zed),
      record(d, 9, 32, .prompt, "a", ruche, "Ajoute la pagination à la liste des ruchers"),
      record(d, 9, 58, .stop, "a", ruche, "La pagination est en place."),
      record(d, 10, 5, .prompt, "a", ruche, "Garde la page choisie dans l’adresse"),
      record(d, 10, 10, .prompt, "b", crm, "Crée le modèle des contacts"),
      record(d, 10, 40, .permission, "a", ruche, extra: "Bash"), record(d, 10, 46, .work, "a", ruche),
      record(d, 11, 5, .stop, "b", crm, "Le modèle est créé."),
      record(d, 11, 20, .stop, "a", ruche, "C’est fait."),
      record(d, 11, 30, .front, app: safari), record(d, 11, 40, .front, app: zed),
      record(d, 12, 0, .seanceEnd, extra: "fermer"),
      record(d, 14, 0, .seanceStart, extra: planned(d, 17, 30)), record(d, 14, 0, .front, app: zed),
      record(d, 14, 5, .prompt, "c", site, "Propose trois grilles pour l’accueil"),
      record(d, 14, 20, .prompt, "a", ruche, "Prépare le schéma des ruchers"),
      record(d, 15, 30, .stop, "c", site, "Voici trois grilles."),
      record(d, 16, 10, .stop, "a", ruche, "Le schéma est prêt."),
      record(d, 17, 30, .seanceEnd, extra: "fermer"),
    ]
  }

  private static func tuesdayRecords(_ d: Date) -> [ActivityRecord] {
    [
      record(d, 9, 15, .seanceStart, extra: planned(d, 12, 0)), record(d, 9, 15, .front, app: zed),
      record(d, 9, 20, .prompt, "a", ruche, "Prépare la migration des fiches ruchers vers le nouveau schéma"),
      record(d, 9, 40, .prompt, "b", crm, "Écris l’export CSV des contacts"),
      record(d, 10, 10, .stop, "a", ruche, "Le plan de migration est prêt."),
      record(d, 10, 15, .prompt, "a", ruche, "Écris la migration"),
      record(d, 10, 30, .question, "b", crm, "Quel séparateur pour l’export ?"), record(d, 10, 42, .work, "b", crm),
      record(d, 11, 5, .stop, "a", ruche, "La migration est écrite."),
      record(d, 11, 30, .stop, "b", crm, "L’export est écrit."),
      record(d, 11, 35, .front, app: safari), record(d, 11, 50, .front, app: zed),
      record(d, 12, 0, .seanceEnd, extra: "fermer"),
      record(d, 14, 0, .seanceStart, extra: planned(d, 16, 0)), record(d, 14, 2, .front, app: zed),
      record(d, 14, 5, .prompt, "a", ruche, "Lance la migration sur la base de test"),
      record(d, 14, 30, .prompt, "b", crm, "Vérifie le format des dates dans l’export"),
      // Une porte franchie dans l’Atelier : le fil dit le verdict et le projet, jamais le motif.
      GateRecord.record(GateDecision(playbook: edition.id, stage: "sommaire", cycle: 1, verdict: PlaybookText.gatePassed,
                                     advanced: true, reason: nil, date: at(d, 14, 40)), root: lune),
      record(d, 15, 8, .stop, "b", crm, "Les tests de l’export CSV passent."),
      record(d, 15, 14, .prompt, "c", site, "Refais la grille de la page d’accueil"),
      record(d, 15, 16, .permission, "a", ruche, extra: "Bash"),
    ]
  }
}
#endif
