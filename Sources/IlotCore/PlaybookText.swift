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
    // « Porte franchie » se dit seul : « Porte : Porte franchie » bégayait.
    verdict.lowercased().hasPrefix("porte") ? verdict : "Porte : " + verdict
  }

  /// « À corriger, hier : le logo manque », ou « À corriger, il y a 5 min » sans motif.
  public static func lastDecision(_ decision: GateDecision, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let head = decision.verdict + ", " + AtelierText.relative(decision.date, now: now, calendar: calendar)
    guard let reason = decision.reason else { return head }
    return head + " : " + reason
  }

  // MARK: Outils et voie

  /// Au-dessus des outils d’une étape, sur la carte de la porte.
  public static let toolsHeader = "Outils prévus"
  /// L’aide d’un outil qui n’a pas de fiche dans le catalogue.
  public static let toolOutsideCatalog = "Cet outil n’a pas de fiche dans le catalogue."
  /// Le libellé du choix de la voie, sur la fiche.
  public static let laneLabel = "Voie"

  /// « Voie complète », « Voie courte ».
  public static func lane(_ lane: PlaybookLane) -> String {
    switch lane {
    case .full: "Voie complète"
    case .short: "Voie courte"
    }
  }

  /// L’étiquette d’un outil, en minuscules : telle qu’elle s’écrit dans `outils:` et se lit dans le prompt.
  public static func toolAccess(_ access: ToolAccess) -> String {
    switch access {
    case .read: "lecture"
    case .write: "écriture"
    case .spendsMoney: "engage de l’argent"
    }
  }

  /// « Context7 · lecture », ou le nom seul sans étiquette.
  public static func tool(name: String, access: ToolAccess?) -> String {
    name + (access.map { " · " + toolAccess($0) } ?? "")
  }

  /// L’aide d’un outil du catalogue : « Ouvrir la fiche « Context7 » dans le catalogue ».
  public static func toolHelp(entry name: String) -> String {
    "Ouvrir la fiche «\u{202F}\(name)\u{202F}» dans le catalogue"
  }

  /// « 2 outils · 1 écrit · 1 engage de l’argent » : les parties à zéro sont tues.
  public static func toolsSummary(count: Int, writes: Int, spends: Int) -> String {
    var parts = [count == 1 ? "1 outil" : "\(count) outils"]
    if writes > 0 { parts.append(writes == 1 ? "1 écrit" : "\(writes) écrivent") }
    if spends > 0 { parts.append(spends == 1 ? "1 engage de l’argent" : "\(spends) engagent de l’argent") }
    return parts.joined(separator: " · ")
  }

  /// « Atelier · voie courte · étape 2 sur 3 · cycle 1 » : la voie n’est dite que si elle est courte.
  public static func gateDetail(playbook: String, number: Int, count: Int, cycle: Int, lane: PlaybookLane) -> String {
    let parts = [playbook] + (lane == .short ? [self.lane(.short).lowercased()] : [])
      + ["étape \(number) sur \(count)", "cycle \(cycle)"]
    return parts.joined(separator: " · ")
  }
}
