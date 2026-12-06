import AppKit
import SwiftUI

/// Couleurs de l’Atelier (DESIGN_SPEC.md § 2). La couleur ne dit qu’une chose : quelque chose t’attend. Le reste est neutre et
/// suit l’apparence du système, clair ou sombre ; l’accent du système ne colore que les contrôles qu’il dessine.
nonisolated enum Signal {
  /// « À toi » : texte, pastille, segment d’attente. Clair `#9A5000` (4,56:1 au pire, sur un panneau gris), sombre
  /// `systemOrange`.
  static let waiting = adaptive("IlotWaiting", light: 0x9A5000, dark: nil, darkSystem: .systemOrange,
                                lightContrast: 0x6E3900, darkContrast: 0xFFB24D)
  /// Terminé, à relire : une pastille, jamais du texte.
  static let ready = adaptive("IlotReady", light: 0x248A3D, dark: nil, darkSystem: .systemGreen,
                              lightContrast: 0x1A6B2E, darkContrast: 0x5BE07D)
  /// Un échec : hooks illisibles, nom déjà pris.
  static let error = Color(nsColor: .systemRed)

  #if DEBUG
  /// Captures de revue : `NSAppearance(named:)` refuse les apparences à fort contraste (elle rend Aqua) ; ce drapeau
  /// force les variantes de Contraste accru de ces couleurs-ci. Les couleurs du système, elles, n’en changent pas.
  nonisolated(unsafe) static var forcesHighContrast = false
  #endif

  static func adaptive(_ name: String, light: Int, dark: Int?, darkSystem: NSColor,
                       lightContrast: Int, darkContrast: Int) -> Color {
    Color(nsColor: NSColor(name: NSColor.Name(name)) { appearance in
      var match = appearance.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua,
                                              .accessibilityHighContrastDarkAqua])
      #if DEBUG
      if forcesHighContrast {
        match = match == .darkAqua ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua
      }
      #endif
      return switch match {
      case .accessibilityHighContrastAqua: srgb(lightContrast)
      case .accessibilityHighContrastDarkAqua: srgb(darkContrast)
      case .darkAqua: dark.map(srgb) ?? darkSystem
      default: srgb(light)
      }
    })
  }

  private static func srgb(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}

/// Neutres de l’Atelier : les niveaux de texte du système et les remplissages pour les surfaces et les graphiques.
enum Tone {
  static let primary = Color.primary
  /// Texte secondaire. Le gris secondaire du système ne donne que 3,10:1 en clair : celui-ci tient 4,64:1 au pire
  /// (panneau sur fond gris), et reprend le gris du système en sombre (6,92:1).
  static let secondary = Signal.adaptive("IlotSecondaryText", light: 0x626266, dark: nil, darkSystem: .secondaryLabelColor,
                                         lightContrast: 0x3D3D40, darkContrast: 0xD0D0D4)
  /// Texte d’exemple d’un champ vide, élément désactivé : jamais une information (1,66:1 en clair).
  static let tertiary = Color(nsColor: .tertiaryLabelColor)
  /// Graphique seulement (piste, étape à venir) : trop pâle pour du texte.
  static let quaternary = Color(nsColor: .quaternaryLabelColor)
  /// Le fond d’un panneau.
  static let panel = Color(nsColor: .tertiarySystemFill)
  /// La piste d’une barre, une étape à venir.
  static let track = Color(nsColor: .secondarySystemFill)
  /// Survol d’une ligne.
  static let hover = Color(nsColor: .quaternarySystemFill)
  static let separator = Color(nsColor: .separatorColor)
  /// Temps des agents au travail, séance : neutres, ils ne demandent rien.
  /// Couleurs AppKit dynamiques, pour suivre l’apparence partout, Canvas compris. (Une `ProgressView` les peint
  /// quand même en noir : les jauges passent par `MeterBar`.)
  static let work = Color(nsColor: .secondaryLabelColor)
  static let seance = Color(nsColor: .quaternaryLabelColor)
}

/// Styles de texte de macOS (DESIGN_SPEC.md § 3) : la hiérarchie vient du poids et de la taille, sans tracking manuel.
enum Typo {
  /// L’élément signature d’une page : 22 pt.
  static let signature = Font.title.weight(.semibold)
  /// L’avis courant d’une fiche du catalogue, son moment signature : 15 pt.
  static let opinion = Font.title3
  /// Titre de section : 13 pt gras.
  static let section = Font.headline
  /// Titre de ligne : 13 pt.
  static let rowTitle = Font.body.weight(.medium)
  static let body = Font.body
  /// Texte secondaire : 12 pt.
  static let secondary = Font.callout
  /// Libellé d’un champ ou d’une petite liste : 12 pt.
  static let label = Font.callout.weight(.medium)
  /// Légende : 11 pt.
  static let legend = Font.subheadline
  /// Axe, graduation : 10 pt, le minimum.
  static let axis = Font.caption
  static let mono = Font.callout.monospaced()
}

/// Espacements, base 4 (DESIGN_SPEC.md § 4).
enum Space {
  static let xs: CGFloat = 4
  static let s: CGFloat = 8
  static let m: CGFloat = 12
  static let l: CGFloat = 16
  static let xl: CGFloat = 24
  static let xxl: CGFloat = 32
}

enum Radius {
  static let panel: CGFloat = 12
  static let row: CGFloat = 6
}

/// Mouvement de l’Atelier : rapide et discret, la fenêtre sert des dizaines de fois par jour. Avec « Réduire les animations »,
/// tout passe par un fondu court (`motion(_:value:)`).
enum AtelierMotion {
  /// Retour d’appui : 120 ms, ease-out.
  static let press = Animation.easeOut(duration: 0.12)
  /// Apparition d’un contenu (réponse de l’IA) : 180 ms, ease-out.
  static let appear = Animation.easeOut(duration: 0.18)
  /// Changement d’état (séance, sessions qui attendent, jalon coché, sélection qui glisse) : ressort court, sans rebond.
  static let spring = Animation.spring(response: 0.32, dampingFraction: 0.86)
  /// Compteur qui défile.
  static let count = Animation.snappy(duration: 0.2)

  /// L’animation à jouer, ou un fondu quand « Réduire les animations » est actif.
  static func resolved(_ animation: Animation, reduceMotion: Bool) -> Animation {
    reduceMotion ? appear : animation
  }
}

private struct MotionModifier<Value: Equatable>: ViewModifier {
  let animation: Animation
  let value: Value
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    content.animation(AtelierMotion.resolved(animation, reduceMotion: reduceMotion), value: value)
  }
}

/// Clé écrite à la main plutôt qu’avec `@Entry` : la macro demande Xcode complet, et Îlot doit se compiler avec les seuls
/// outils de ligne de commande.
private struct ForcesIncreasedContrastKey: EnvironmentKey {
  nonisolated static let defaultValue = false
}

extension EnvironmentValues {
  /// Contraste accru forcé (captures de revue) : `NSAppearance` ne change pas `colorSchemeContrast`.
  nonisolated var forcesIncreasedContrast: Bool {
    get { self[ForcesIncreasedContrastKey.self] }
    set { self[ForcesIncreasedContrastKey.self] = newValue }
  }
}

private struct PanelModifier: ViewModifier {
  let padding: CGFloat
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.forcesIncreasedContrast) private var forced

  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
    content
      .padding(padding)
      .background(shape.fill(Tone.panel))
      .overlay {
        if contrast == .increased || forced { shape.strokeBorder(Tone.separator, lineWidth: 1) }
      }
  }
}

extension View {
  /// Panneau : remplissage du système, rayon 12, sans bordure (un filet avec Contraste accru).
  func panel(padding: CGFloat = Space.l) -> some View {
    modifier(PanelModifier(padding: padding))
  }

  /// Animation de l’Atelier, qui devient un fondu avec « Réduire les animations ».
  func motion<Value: Equatable>(_ animation: Animation, value: Value) -> some View {
    modifier(MotionModifier(animation: animation, value: value))
  }
}

/// Mise en page commune d’une page : marges et défilement. Le titre est dans la barre d’outils (`navigationTitle`).
struct PageScaffold<Content: View>: View {
  @ViewBuilder var content: Content

  var body: some View {
    ScrollView(.vertical) {
      VStack(alignment: .leading, spacing: Space.xl) {
        content
      }
      .padding(.horizontal, Space.xl)
      .padding(.top, Space.xl)
      .padding(.bottom, Space.xxl)
      .frame(maxWidth: .infinity, alignment: .topLeading)
    }
  }
}

/// En-tête de section : titre, détail discret, et place pour un accessoire à droite.
struct SectionHeader<Accessory: View>: View {
  let title: String
  var detail: String?
  @ViewBuilder var accessory: Accessory

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
      Text(title)
        .font(Typo.section)
        .foregroundStyle(Tone.primary)
        .accessibilityAddTraits(.isHeader)
      if let detail {
        Text(detail)
          .font(Typo.secondary)
          .monospacedDigit()
          .foregroundStyle(Tone.secondary)
      }
      Spacer(minLength: Space.s)
      accessory
    }
  }
}

extension SectionHeader where Accessory == EmptyView {
  init(title: String, detail: String? = nil) {
    self.init(title: title, detail: detail) { EmptyView() }
  }
}

/// Pastille d’état, 8 pt. Toujours accompagnée d’un texte qui dit l’état : la couleur ne porte jamais seule le sens.
struct StatusDot: View {
  let color: Color

  var body: some View {
    Circle().fill(color).frame(width: 8, height: 8).accessibilityHidden(true)
  }
}

/// Repère de légende : une capsule de 12 × 6.
struct LegendSwatch: View {
  let color: Color
  let text: String

  var body: some View {
    HStack(spacing: Space.xs + 2) {
      Capsule().fill(color).frame(width: 12, height: 6)
      Text(text)
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
    }
  }
}

/// « proposé » : une valeur devinée que l’utilisateur n’a pas encore touchée.
struct ProposedTag: View {
  var text = "proposé"

  var body: some View {
    Text(text)
      .font(Typo.legend)
      .foregroundStyle(Tone.secondary)
      .fixedSize()
  }
}

/// État vide dans un panneau : ce qui remplira cet endroit, dit simplement.
struct EmptyNote: View {
  let symbol: String
  let title: String
  var detail: String?

  var body: some View {
    HStack(alignment: .top, spacing: Space.m) {
      Image(systemName: symbol)
        .font(Typo.body)
        .foregroundStyle(Tone.secondary)
        .frame(width: 20)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(title)
          .font(Typo.rowTitle)
          .foregroundStyle(Tone.primary)
        if let detail {
          Text(detail)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer(minLength: 0)
    }
    .accessibilityElement(children: .combine)
  }
}

/// Appui sur une ligne ou une carte : léger tassement, 120 ms ; à l’opacité avec « Réduire les animations ».
struct CardPressStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
      .opacity(configuration.isPressed && reduceMotion ? 0.85 : 1)
      .animation(AtelierMotion.press, value: configuration.isPressed)
  }
}
