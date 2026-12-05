import AppKit
import SwiftUI

/// Couleurs de l’Atelier (palette d’origine : Le Rouage). Une seule couleur d’accent par vue : la menthe, pour l’action principale et les agents au
/// travail. L’ambre ne dit qu’une chose, comme dans l’îlot : quelque chose t’attend.
enum Tone {
  static let background = Color(red: 10 / 255, green: 10 / 255, blue: 15 / 255)
  /// Barre latérale : à peine plus claire que le fond.
  static let sidebar = Color(red: 14 / 255, green: 14 / 255, blue: 20 / 255)
  static let text = Color(red: 245 / 255, green: 245 / 255, blue: 247 / 255)
  static let mint = Color(red: 126 / 255, green: 250 / 255, blue: 219 / 255)
  /// Profondeur, avec parcimonie : la bande des séances.
  static let depth = Color(red: 45 / 255, green: 27 / 255, blue: 78 / 255)
  static let amber = Color(nsColor: .systemOrange)

  // Encre : quatre niveaux sur le fond sombre.
  static let primary = text
  static let secondary = text.opacity(0.68)
  static let tertiary = text.opacity(0.46)
  static let quaternary = text.opacity(0.28)

  // Verre.
  static let glass = Color.white.opacity(0.04)
  static let glassBorder = Color.white.opacity(0.10)
  static let glassBorderHover = Color.white.opacity(0.18)
  static let hairline = Color.white.opacity(0.07)
  static let well = Color.white.opacity(0.06)
}

/// Police système (Plus Jakarta Sans et Inter ne sont pas installées). La hiérarchie vient du poids et de la taille.
enum Typo {
  static let pageTitle = Font.system(size: 26, weight: .semibold)
  static let pageSubtitle = Font.system(size: 13)
  static let sectionTitle = Font.system(size: 13, weight: .semibold)
  static let cardTitle = Font.system(size: 14, weight: .semibold)
  static let body = Font.system(size: 13)
  static let label = Font.system(size: 12, weight: .medium)
  static let small = Font.system(size: 12)
  static let caption = Font.system(size: 11)
  static let micro = Font.system(size: 10, weight: .medium)
  static let tileValue = Font.system(size: 28, weight: .semibold)
  static let mono = Font.system(size: 11, design: .monospaced)
}

/// Mouvement de l’Atelier : rapide et discret, la fenêtre sert des dizaines de fois par jour.
enum AtelierMotion {
  /// Retour d’appui : 120 ms, ease-out.
  static let press = Animation.easeOut(duration: 0.12)
  /// Apparition d’un contenu (réponse de l’IA) : 180 ms, ease-out.
  static let appear = Animation.easeOut(duration: 0.18)
  /// Changement d’état (séance, sessions qui attendent, jalon coché, sélection qui glisse) : ressort court, sans rebond.
  static let spring = Animation.spring(response: 0.32, dampingFraction: 0.86)
}

extension View {
  /// Carte en verre : blanc à 4 %, bordure blanche à 10 %, rayon 12.
  func glassCard(padding: CGFloat = 16, hovered: Bool = false) -> some View {
    self
      .padding(padding)
      .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Tone.glass))
      .overlay(
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .strokeBorder(hovered ? Tone.glassBorderHover : Tone.glassBorder, lineWidth: 1))
  }

  /// Interligne serré des grands titres.
  func titleTracking() -> some View {
    tracking(-0.4)
  }
}

/// Défilement vertical ; simple pile dans le banc de rendu (qu’`ImageRenderer` ne sait pas faire défiler).
struct AtelierScroll<Content: View>: View {
  let isStatic: Bool
  @ViewBuilder var content: Content

  var body: some View {
    if isStatic {
      // Le contenu part du haut et déborde vers le bas, coupé au bord comme dans une fenêtre.
      Color.clear
        .overlay(alignment: .top) {
          VStack(spacing: 0) { content }.fixedSize(horizontal: false, vertical: true)
        }
        .clipped()
    } else {
      ScrollView(.vertical) { content }
        .scrollIndicators(.automatic)
    }
  }
}

/// En-tête de section : titre, détail discret, et place pour un accessoire à droite.
struct SectionHeader<Accessory: View>: View {
  let title: String
  var detail: String?
  @ViewBuilder var accessory: Accessory

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(title)
        .font(Typo.sectionTitle)
        .foregroundStyle(Tone.primary)
      if let detail {
        Text(detail)
          .font(Typo.small)
          .monospacedDigit()
          .foregroundStyle(Tone.tertiary)
      }
      Spacer(minLength: 8)
      accessory
    }
  }
}

extension SectionHeader where Accessory == EmptyView {
  init(title: String, detail: String? = nil) {
    self.init(title: title, detail: detail) { EmptyView() }
  }
}

struct StatusDot: View {
  let color: Color
  var size: CGFloat = 7

  var body: some View {
    Circle().fill(color).frame(width: size, height: size)
  }
}

/// État vide : ce qui remplira cet endroit, dit simplement.
struct EmptyNote: View {
  let symbol: String
  let title: String
  var detail: String?

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      Image(systemName: symbol)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(Tone.tertiary)
        .frame(width: 18)
      VStack(alignment: .leading, spacing: 3) {
        Text(title)
          .font(Typo.label)
          .foregroundStyle(Tone.secondary)
        if let detail {
          Text(detail)
            .font(Typo.small)
            .foregroundStyle(Tone.tertiary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer(minLength: 0)
    }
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
