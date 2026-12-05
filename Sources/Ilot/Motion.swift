import AppKit
import IlotCore
import SwiftUI

/// Mouvements de l’îlot, choisis par cause dans le modèle. Avec « Réduire les animations », tout passe par `reduced`.
enum Motion {
  static var reduce: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

  /// « Réduire les animations » : fondu court, sans ressort ni rebond.
  static let reduced = Animation.easeOut(duration: 0.18)
  /// Ouverture au survol : geste de l’utilisateur, léger tassement physique en fin de course.
  static var expand: Animation { reduce ? reduced : .spring(response: 0.32, dampingFraction: 0.86) }
  /// Fermeture : réponse du système, plus rapide et sans rebond.
  static var collapse: Animation { reduce ? reduced : .spring(response: 0.26, dampingFraction: 1.0) }
  /// Une session se met à attendre : petit îlot, un peu plus de rebond.
  static var alert: Animation { reduce ? reduced : .spring(response: 0.40, dampingFraction: 0.72) }
  /// Tout autre changement de forme.
  static var settle: Animation { reduce ? reduced : .spring(response: 0.38, dampingFraction: 1.0) }
  /// Palier de dérive ; sans animation du tout avec « Réduire les animations ».
  static var escalate: Animation? { reduce ? nil : .spring(response: 0.45, dampingFraction: 0.75) }
  /// Retour de pression, dans la fenêtre 100–160 ms.
  static let press = Animation.spring(response: 0.16, dampingFraction: 1.0)

  static func animation(for kind: IslandTransition.Kind) -> Animation? {
    switch kind {
    case .none: nil
    case .alert: alert
    case .settle: settle
    case .escalate: escalate
    }
  }
}

/// Quatre niveaux d’encre sur le noir, pas plus.
enum Ink {
  static let primary = Color.white
  static let secondary = Color.white.opacity(0.82)
  static let tertiary = Color.white.opacity(0.62)
  /// Étiquettes et durée : 5,9:1 sur le noir.
  static let quaternary = Color.white.opacity(0.5)
  /// Sous-titre après 5 min de dérive.
  static let emphasized = Color.white.opacity(0.85)
  /// Liseré du bas, pour détacher l’îlot d’une fenêtre sombre.
  static let hairline = Color.white.opacity(0.08)
  static let finished = Color(nsColor: .systemGreen)
  static let attention = Color(nsColor: .systemOrange)
  /// Menthe de la palette : la molette et son bouton.
  static let mint = Color(red: 126 / 255, green: 250 / 255, blue: 219 / 255)
}

/// Bouton qui réagit à l’appui, pas au relâchement, et au survol du pointeur.
struct PressableStyle: ButtonStyle {
  var prominent = false

  func makeBody(configuration: Configuration) -> some View {
    PressableLabel(configuration: configuration, prominent: prominent)
  }
}

private struct PressableLabel: View {
  let configuration: ButtonStyleConfiguration
  let prominent: Bool
  @State private var hovering = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let pressed = configuration.isPressed
    configuration.label
      .font(.system(size: 12, weight: .medium))
      .foregroundStyle(prominent ? Color.black : Ink.secondary)
      .padding(.horizontal, 12)
      .frame(height: 26)
      .background(background, in: Capsule())
      // Sans mouvement avec « Réduire les animations » : l’appui se lit à l’opacité.
      .scaleEffect(pressed && !reduceMotion ? 0.97 : 1)
      .opacity(pressed && reduceMotion ? 0.8 : 1)
      .animation(Motion.press, value: pressed)
      // Survol instantané, sans animation.
      .onHover { hovering = $0 }
  }

  private var background: Color {
    prominent ? Color.white.opacity(hovering ? 0.9 : 1) : Color.white.opacity(hovering ? 0.18 : 0.12)
  }
}
