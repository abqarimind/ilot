import IlotCore
import SwiftUI

/// Bande de chiffres (DESIGN_SPEC.md § 5) : libellé, valeur, légende, côte à côte et sans boîte. Remplace quatre tuiles
/// à gros chiffres qui pesaient autant que ce qui t’attend. Une légende trop longue passe à la ligne, jamais coupée.
struct StatBand: View {
  let figures: [StatFigure]

  var body: some View {
    HStack(alignment: .top, spacing: Space.l) {
      ForEach(Array(figures.enumerated()), id: \.offset) { index, figure in
        if index > 0 {
          Divider()
        }
        StatColumn(figure: figure)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(.horizontal, Space.xs)
  }
}

private struct StatColumn: View {
  let figure: StatFigure

  var body: some View {
    VStack(alignment: .leading, spacing: Space.xs) {
      HStack(spacing: Space.s) {
        Text(figure.label)
          .font(Typo.label)
          .foregroundStyle(Tone.secondary)
        switch figure.mark {
        case .none: EmptyView()
        case .working: StatusDot(color: Tone.work)
        case .waiting: StatusDot(color: Signal.waiting)
        }
      }
      // Pas de mesure : un tiret court, jamais un zéro inventé.
      Text(figure.value ?? "–")
        .font(.title2.weight(.semibold))
        .monospacedDigit()
        .foregroundStyle(figure.value == nil ? Tone.secondary : Tone.primary)
        .lineLimit(1)
        .contentTransition(.numericText())
      Text(figure.caption)
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}
