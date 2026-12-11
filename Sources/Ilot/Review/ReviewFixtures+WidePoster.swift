#if DEBUG
import Foundation

extension ReviewFixtures {
  /// Un grand playbook inventé : quatorze étapes et une quinzaine d’outils, pour voir l’affiche s’élargir, son parcours
  /// défiler et ses tuiles passer à la ligne.
  static let widePosterPlaybook: String = {
    let stages: [(String, String, String, String)] = [
      ("Brief", "orchestrer", "orienter (Ton intention)", "Ardoise (lecture), Fable 5.2 (via Claude, pour planifier)"),
      ("Étude du marché", "en parallèle", "", "Phare (lecture), Sonar (lecture), Opus 5.5 (via Claude, pour exécuter)"),
      ("Positionnement", "confronter", "décider (Tu choisis)", "Fable 5.2 (via Claude, pour planifier)"),
      ("Nom et slogan", "confronter", "décider (Tu choisis)", "Haiku 5.5 (via Claude, pour proposer)"),
      ("Pistes visuelles", "en parallèle", "orienter (Ta patte)", "Nano Banana Pro (via fal.ai, pour générer), Balise (lecture)"),
      ("Vectorisation", "enchaîner", "connexion (Clé fal), payer (Crédits fal)", "Recraft V3 (via fal.ai, pour vectoriser, engage de l’argent)"),
      ("Site vitrine", "orchestrer", "compte (Compte Quai)", "Quai (écriture), Opus 5.5 (via Claude, pour exécuter), Écluse (écriture)"),
      ("Textes", "enchaîner", "", "Plume (écriture), Haiku 5.5 (via Claude, pour proposer)"),
      ("Vidéo de lancement", "orchestrer", "payer (Crédits vidéo)", "Kling 4.0 (via fal.ai, pour animer, engage de l’argent), Régie (écriture)"),
      ("Voix off", "enchaîner", "", "Timbre (écriture)"),
      ("Montage", "enchaîner", "", "Régie (écriture), Rive (écriture)"),
      ("Publication", "aiguiller", "connexion (Comptes sociaux)", "Sémaphore (écriture), Vigie (lecture)"),
      ("Mesure", "en parallèle", "", "Vigie (lecture), Compas (lecture), Amarre (lecture)"),
      ("Bilan de campagne", "confronter", "décider (Tu valides)", "Opus 5.5 (via Claude, pour exécuter), Compas (lecture)"),
    ]
    let head = """
      # Lancement de marque
      description: De l’idée à la campagne publiée et mesurée. Tu donnes le cap et tu tranches ; les agents font le reste.
      version: 2.3
      auteurs: Atelier Fanal

      """
    let body = stages.map { title, gesture, acts, tools in
      var lines = ["## \(title)"]
      if !acts.contains("décider") { lines.append("porte: aucune") }
      lines.append("geste: \(gesture)")
      if !acts.isEmpty { lines.append("interventions: \(acts)") }
      lines.append("outils: \(tools)")
      lines.append("fichiers: \(title.lowercased().replacingOccurrences(of: " ", with: "-")).md")
      if acts.contains("décider") { lines.append("sortie: La décision est prise et notée.") }
      lines.append("prompt: Fais l’étape.")
      return lines.joined(separator: "\n")
    }
    return head + body.joined(separator: "\n\n") + "\n"
  }()
}
#endif
