#if DEBUG
import Foundation
import IlotCore

/// Les boucles inventées des captures : une par état de santé, au mardi 1er décembre 2026, 15 h 20. Les dates de
/// fichier et d’activité sont posées ici : aucun dossier n’est lu.
extension ReviewFixtures {
  static let lettre = "/Users/demo/dev/lettre-du-jeudi"
  static let veille = "/Users/demo/clients/delta/veille"
  static let point = "/Users/demo/clients/lune/point"
  static let facture = "/Users/demo/clients/sel/facturation"
  static let revue = "/Users/demo/dev/revue-de-presse"

  /// Un playbook de boucle qui propose son rythme.
  static let letter = Playbook.parse(markdown: """
    # Lettre du jeudi
    source: Atelier Démo
    rythme: chaque jeudi

    ## Rédaction
    fichiers: brouillon.md
    sortie: Le brouillon est relu à voix haute.
    prompt: Écris la lettre de la semaine d’après les notes du dossier.

    ## Envoi
    décideur: La rédactrice en chef
    fichiers: envoi.md
    sortie: La lettre part aux abonnés.
    prompt: Prépare l’envoi : objet, aperçu, liste.
    """, id: "lettre-du-jeudi")!

  /// Un playbook sans rythme : chaque fiche choisit le sien.
  static let routine = Playbook.parse(markdown: """
    # Routine
    source: Atelier Démo

    ## Collecte
    porte: aucune
    fichiers: collecte.md
    prompt: Rassemble ce qui a changé depuis le dernier cycle.

    ## Synthèse
    verdicts: Validé, À reprendre
    fichiers: synthese.md
    sortie: La synthèse dit ce qui change pour le client.
    prompt: Écris la synthèse en une page.
    """, id: "routine-demo")!

  private static func day(_ offset: Int, _ hour: Int = 10) -> Date {
    at(calendar.date(byAdding: .day, value: offset, to: today)!, hour, 0)
  }

  private static func loop(_ root: String, _ name: String, client: String, playbook: Playbook, step: String,
                           cycle: Int, started: Date, rhythm: LoopRhythm? = nil, lesson: Bool = true) -> ProjectCard {
    var card = ProjectCard(root: root, name: name, client: client, clientIsProposed: false, playbook: playbook.id,
                           step: step, stepIsProposed: false, cycle: cycle, audience: .client,
                           audienceIsProposed: false, cycleStartedAt: started)
    if let rhythm { card.setRhythm(rhythm, at: started) } else { card.proposeRhythm(from: playbook, at: started) }
    if lesson {
      card.lastLesson = CycleLesson(cycle: cycle - 1, text: "Garder la synthèse sur une page.", date: started)
    }
    return card
  }

  /// Bloquée, en retard, muette, sans leçon, en forme.
  static var loopCards: [ProjectCard] {
    [
      // Jeudi 26 : cycle 12 ; envoi.md déposé vendredi, la décision attend.
      loop(lettre, "Lettre du jeudi", client: "La Ruche", playbook: letter, step: "envoi", cycle: 12, started: day(-5)),
      // Chaque lundi : le cycle d’hier n’a pas commencé.
      loop(veille, "Veille DELTA", client: "DELTA", playbook: routine, step: "synthese", cycle: 7, started: day(-8),
           rhythm: .weekly(weekday: 2)),
      // Un mardi sur deux : plus une session depuis le 12 novembre.
      loop(point, "Point Lune", client: "Lune", playbook: routine, step: "collecte", cycle: 3, started: day(-7),
           rhythm: .biweekly(weekday: 3, anchor: day(-21))),
      // Le 1er de chaque mois : le cycle 4 s’est fermé ce matin sans leçon.
      loop(facture, "Facturation Sel", client: "Sel", playbook: routine, step: "collecte", cycle: 5, started: day(0, 9),
           rhythm: .monthly(.day(1)), lesson: false),
      // Chaque vendredi : tout va bien.
      loop(revue, "Revue de presse", client: "Phare", playbook: routine, step: "synthese", cycle: 9, started: day(-4),
           rhythm: .weekly(weekday: 6)),
    ]
  }

  /// La dernière activité de chaque boucle.
  static var loopDiscovered: [DiscoveredProject] {
    [(lettre, day(-1)), (veille, day(-1)), (point, day(-19)), (facture, day(0, 9)), (revue, day(0, 11))].map {
      DiscoveredProject(root: $0.0, name: ProjectPaths.name(ofRoot: $0.0), client: nil, sessions: [], lastActivity: $0.1)
    }
  }

  /// Le fichier de l’étape en cours, là où il existe.
  static var loopStageFiles: [String: StageFile] {
    [lettre: StageFile(name: "envoi.md", modified: day(-4, 17)),
     revue: StageFile(name: "synthese.md", modified: day(0, 11))]
  }

  /// Les entrées des scènes des boucles : la journée ordinaire, plus les boucles.
  static func loopInputs() -> AtelierInputs {
    var inputs = inputs(cards: cards + loopCards)
    inputs.discovered += loopDiscovered
    inputs.stageFiles = loopStageFiles
    return inputs
  }
}
#endif
