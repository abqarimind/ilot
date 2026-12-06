import Foundation

/// Textes de la porte d’une étape, partagés par le modèle, la carte « Prochaine porte » et le fil de la journée.
public enum PlaybookText {
  /// Le verdict implicite d’une étape qui n’en déclare aucun.
  public static let gatePassed = "Porte franchie"
  /// Le bouton d’une étape sans décision (`porte: aucune`).
  public static let nextStage = "Étape suivante"
  /// Le bouton de la dernière étape, quand il fait repartir le playbook.
  public static let newCycle = "Nouveau cycle"
  /// À la place de la décision de sortie, pour une étape sans décision.
  public static let noDecision = "Pas de décision à cette étape"
  /// Le champ du motif, au-dessus des verdicts.
  public static let reasonPlaceholder = "Motif (facultatif)"

  /// « Décide : La directrice de création ».
  public static func decider(_ name: String) -> String {
    "Décide : " + name
  }

  /// « Porte : À corriger », dans le fil de la journée (le projet s’écrit à côté).
  public static func feed(verdict: String) -> String {
    "Porte : " + verdict
  }

  /// « À corriger, hier : le logo manque », ou « À corriger, il y a 5 min » sans motif.
  public static func lastDecision(_ decision: GateDecision, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let head = decision.verdict + ", " + AtelierText.relative(decision.date, now: now, calendar: calendar)
    guard let reason = decision.reason else { return head }
    return head + " : " + reason
  }
}
