import Foundation

/// Ce qui entoure l’îlot pendant une séance : barre des menus et pointeur.
public struct IslandContext: Equatable, Sendable {
  /// L’app au premier plan couvre tout l’écran à encoche : pas de barre des menus à respecter.
  public var menuBarHidden: Bool
  /// Le pointeur est sur l’encoche (élargie de 8 pt) : aperçu du calme.
  public var peeking: Bool
  /// Une app est en plein écran sur ce bureau, barre des menus masquée ou descendue pour s’en servir.
  public var fullScreen: Bool

  public init(menuBarHidden: Bool = false, peeking: Bool = false, fullScreen: Bool? = nil) {
    self.menuBarHidden = menuBarHidden
    self.peeking = peeking
    self.fullScreen = fullScreen ?? menuBarHidden
  }

  /// Barre des menus visible, pointeur ailleurs.
  public static let menuBar = IslandContext()
}

/// Forme que prend l’îlot (spec D2).
///
/// | État | Barre des menus visible | Barre des menus masquée (plein écran au repos) |
/// | --- | --- | --- |
/// | repos | rien | rien |
/// | calme | rien, sauf survol de l’encoche : oreilles | oreilles |
/// | à toi, dérive | tige + carte | bandeau ; survolé, carte ouverte d’un bloc depuis le haut |
/// | annonce d’une ligne | tige + carte compacte | bandeau |
/// | fin de séance | tige + carte | carte sans tige |
///
/// En plein écran, le pointeur en haut de l’écran ailleurs que sur l’îlot fait descendre la barre des menus pour s’en
/// servir : l’îlot s’efface le temps qu’elle reste là (sauf le bilan de fin de séance), puis revient en bandeau.
public enum IslandLook: Equatable, Sendable {
  /// Rien : la forme reste cachée sous l’encoche.
  case tucked
  /// Oreilles horizontales de part et d’autre de l’encoche : point à gauche, « N agents » à droite.
  /// N’accepte jamais de clic.
  case ears
  /// Bandeau horizontal dans la bande vide de l’encoche (plein écran au repos) : « ● projet t’attend » à gauche,
  /// la durée à droite. Ne descend jamais sur l’app et n’accepte jamais de clic.
  case strip
  /// Carte sous la barre des menus ; `stem` : reliée à l’encoche par une tige de sa largeur.
  case card(stem: Bool)

  /// `expanded` : l’îlot est ouvert (survolé) ; seules « à toi » et la dérive s’ouvrent.
  public static func of(_ state: IslandState, in context: IslandContext, expanded: Bool = false) -> IslandLook {
    // Plein écran, barre descendue pour s’en servir : rien ne la recouvre.
    let barInUse = context.fullScreen && !context.menuBarHidden
    switch state {
    case .idle:
      return .tucked
    case .calm:
      if barInUse { return .tucked }
      return context.menuBarHidden || context.peeking ? .ears : .tucked
    case .notice(.seanceEnded):
      return .card(stem: !context.menuBarHidden)
    case .yourTurn, .drift:
      if barInUse { return .tucked }
      if context.menuBarHidden { return expanded ? .card(stem: false) : .strip }
      return .card(stem: true)
    case .notice:
      if barInUse { return .tucked }
      return context.menuBarHidden ? .strip : .card(stem: true)
    }
  }

  /// Cartes et bandeau prennent le survol (le bandeau s’ouvre) ; oreilles et encoche seule laissent passer le pointeur.
  public var takesPointer: Bool {
    switch self {
    case .card, .strip: true
    case .tucked, .ears: false
    }
  }
}
