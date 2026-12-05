import CoreGraphics
import Foundation

public struct IslandMetrics: Equatable, Sendable {
  public var width: CGFloat
  public var height: CGFloat
  /// Rayon des coins du bas.
  public var radius: CGFloat
  /// Rayon des épaules concaves sous la barre des menus, là où la carte s’évase depuis la tige ; 0 sans carte.
  public var shoulder: CGFloat
  /// Largeur dans la bande de la barre des menus : jamais plus que l’encoche, pour laisser les menus et icônes accessibles.
  public var stemWidth: CGFloat

  public init(width: CGFloat, height: CGFloat, radius: CGFloat, shoulder: CGFloat, stemWidth: CGFloat) {
    self.width = width
    self.height = height
    self.radius = radius
    self.shoulder = shoulder
    self.stemWidth = stemWidth
  }

  /// Une seule largeur de carte pour « à toi », la dérive et l’îlot ouvert : le titre ne bouge jamais, l’ouverture ne fait que descendre.
  public static let focusWidth: CGFloat = 400
  /// Hauteur sous la bande du titre quand l’îlot est ouvert : résumé, boutons et marge du bas.
  public static let briefHeight: CGFloat = 170
  /// Largeur des annonces d’une ligne (limite, séance démarrée).
  public static let compactWidth: CGFloat = 340
  /// Largeur de chaque oreille du calme, de part et d’autre de l’encoche.
  public static let earWidth: CGFloat = 72
  /// Largeur de chaque côté du bandeau plein écran : le nom du projet à gauche, la durée à droite.
  public static let stripEarWidth: CGFloat = 200
  /// La tige déborde de l’encoche de 2 pt de chaque côté : aucun liseré clair entre l’encoche et l’îlot (même réglage
  /// que boring.notch).
  public static let notchBleed: CGFloat = 4
  /// Hauteur sous le titre de la carte « Séance terminée » : chiffres, boutons et marge du bas.
  public static let seanceEndBody: CGFloat = 108

  /// Taille fixe du panneau, centré sur l’encoche : assez grand pour chaque forme (bandeau plein écran compris) et pour
  /// l’îlot ouvert au dernier palier de dérive. Il ne change jamais : une forme plus large l’élargirait vers la droite
  /// seulement, et tout l’îlot quitterait le centre de l’encoche.
  public static func canvas(notch: CGSize) -> CGSize {
    let widest = max(focusWidth, compactWidth, notch.width + 2 * max(earWidth, stripEarWidth))
    return CGSize(width: ceil(widest) + 40, height: notch.height + 6 + 56 + briefHeight + 30)
  }

  /// Paliers de dérive : moins de 3 min, moins de 7 min, au-delà.
  public static func driftLevel(seconds: Int) -> Int {
    seconds < 180 ? 0 : seconds < 420 ? 1 : 2
  }

  /// Bande en haut de la carte où le titre est centré ; identique fermé ou ouvert, pour que le titre ne bouge pas à l’ouverture.
  public static func titleBand(for state: IslandState) -> CGFloat {
    switch state {
    case .idle, .calm: 0
    case .yourTurn: 46
    case .drift(_, let seconds, _): 46 + 10 * CGFloat(driftLevel(seconds: seconds))
    case .notice(.seanceEnded): 46
    case .notice: 40
    }
  }

  /// Forme : une tige de la largeur de l’encoche traverse la barre des menus, la carte ne s’élargit qu’en dessous.
  /// Barre des menus masquée (plein écran), la carte monte jusqu’en haut de l’écran, sans tige ni épaules.
  public static func metrics(for state: IslandState, expanded: Bool, notch: CGSize,
                             context: IslandContext = .menuBar) -> IslandMetrics {
    switch IslandLook.of(state, in: context, expanded: expanded) {
    case .tucked:
      // Un peu plus petit que l’encoche : invisible, et la forme sort de dessous l’encoche.
      return IslandMetrics(width: notch.width - 6, height: notch.height - 2, radius: 8, shoulder: 0, stemWidth: notch.width - 6)
    case .ears:
      // Dans la bande de la barre des menus seulement : point à gauche, compte à droite.
      let width = notch.width + 2 * earWidth
      return IslandMetrics(width: width, height: notch.height, radius: 10, shoulder: 0, stemWidth: width)
    case .strip:
      // Plein écran au repos : toute la forme reste dans la bande noire de l’encoche, et ne s’ouvre jamais.
      let width = notch.width + 2 * stripEarWidth
      return IslandMetrics(width: width, height: notch.height, radius: 10, shoulder: 0, stemWidth: width)
    case .card(let stem):
      let shoulder: CGFloat = stem ? 6 : 0
      let card = notch.height + shoulder + titleBand(for: state)
      let (width, height, radius): (CGFloat, CGFloat, CGFloat) = switch state {
      case .notice(.seanceEnded): (focusWidth, card + seanceEndBody, 26)
      case .notice: (compactWidth, card, 20)
      default: expanded ? (focusWidth, card + briefHeight, 29) : (focusWidth, card, 22)
      }
      return IslandMetrics(width: width, height: height, radius: radius, shoulder: shoulder, stemWidth: stem ? notch.width + notchBleed : width)
    }
  }
}
