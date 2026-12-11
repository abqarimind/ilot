import Foundation

/// Les textes du mur de classement.
public enum CatalogSortText {
  public static let title = "Tri"
  public static let open = "Trier"
  public static let openHelp = "Classer les outils du catalogue selon ton envie"
  public static let tray = "À classer"
  public static let allSorted = "Tout est classé. Déplace une tuile si tu changes d’avis."
  public static let reasonHeading = "Pourquoi ce choix ?"
  public static let notIf = "Pas si"
  public static let nothingSelected = "Choisis un outil pour voir ce qu’on en sait."
  public static let openEntry = "Ouvrir la fiche"

  public static func tier(_ tier: CatalogTier) -> String {
    switch tier {
    case .want: "Je veux"
    case .useful: "Utile"
    case .maybe: "À voir"
    case .meh: "Bof"
    }
  }

  public static func reason(_ reason: RankingReason) -> String {
    switch reason {
    case .now: "maintenant"
    case .later: "plus tard"
    case .client: "pour un client"
    case .hype: "du vent"
    }
  }

  /// « vide », « 1 outil », « 3 outils ».
  public static func count(_ count: Int) -> String {
    count == 0 ? "vide" : "\(count) outil\(count > 1 ? "s" : "")"
  }

  /// « +14 », et dessous « autres ».
  public static func more(_ count: Int) -> String { "+\(count)" }
  public static func moreLabel(_ count: Int) -> String { count > 1 ? "autres" : "autre" }

  public static let fold = "replier"
  public static let foldHelp = "Revenir à une rangée"
  public static let moreHelp = "Tout voir, et ranger à l’intérieur"

  /// « 3 à classer », ou « tout est classé ».
  public static func pending(_ count: Int) -> String {
    count == 0 ? "tout est classé" : "\(count) à classer"
  }

  /// Les gestes, rappelés en bas du mur : la touche, puis ce qu’elle fait.
  public static let keys: [(keys: String, meaning: String)] = [
    ("← ↑ ↓ →", "se promener"),
    ("⇧ ↑ ↓", "changer de bande"),
    ("⇧ ← →", "avancer ou reculer"),
    ("espace", "le rappel"),
    ("espace deux fois", "remettre à classer"),
    ("↩", "le prochain à classer"),
  ]
}
