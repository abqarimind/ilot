import IlotCore
import SwiftUI

/// Heure ou durée réglable par pas : « 18 h » et le `Stepper` du système.
struct ValueStepper: View {
  let label: String
  let accessibilityLabel: String
  let decrement: () -> Void
  let increment: () -> Void
  var canDecrement = true
  var canIncrement = true

  var body: some View {
    HStack(spacing: Space.xs) {
      Text(label)
        .font(Typo.body)
        .monospacedDigit()
        .foregroundStyle(Tone.primary)
        .frame(minWidth: 52, alignment: .trailing)
      Stepper(accessibilityLabel) {
        if canIncrement { increment() }
      } onDecrement: {
        if canDecrement { decrement() }
      }
      .labelsHidden()
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityValue(label)
  }
}

/// Jauge fine et neutre : une piste, une part remplie. Pas une `ProgressView` : sur macOS, elle peint en noir toute
/// teinte translucide ou dynamique. `GeometryReader` assumé ici : une feuille sans enfant, qui ne mesure que sa largeur.
struct MeterBar: View {
  let fraction: Double
  let label: String
  var height: CGFloat = 4

  var body: some View {
    let filled = min(max(fraction, 0), 1)
    Capsule()
      .fill(Tone.track)
      .overlay(alignment: .leading) {
        GeometryReader { proxy in
          Capsule().fill(Tone.work).frame(width: proxy.size.width * filled)
        }
      }
      .frame(height: height)
      .accessibilityElement()
      .accessibilityLabel(label)
      .accessibilityValue(Text(filled, format: .percent.precision(.fractionLength(0))))
  }
}

/// Touche d’un raccourci.
struct KeyCap: View {
  let key: String

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
    Text(key)
      .font(Typo.secondary.weight(.medium))
      .foregroundStyle(Tone.secondary)
      .frame(minWidth: 22)
      .padding(.horizontal, Space.xs)
      .frame(height: 22)
      .background(shape.fill(Tone.panel))
      .overlay(shape.strokeBorder(Tone.separator, lineWidth: 1))
  }
}

/// Les étapes d’un playbook en segments : vides tant qu’aucune étape n’est posée. Les étapes passées sont pleines,
/// l’étape en cours est marquée et plus sombre ; le repère glisse d’une étape à l’autre. Chaque étape est un bouton.
struct StageStepper: View {
  let playbook: Playbook
  let step: String?
  var choose: ((String?) -> Void)?
  @Namespace private var marker

  var body: some View {
    HStack(spacing: Space.xs) {
      ForEach(playbook.stages) { stage in
        segment(stage)
      }
    }
    .motion(AtelierMotion.spring, value: step)
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Étapes du playbook " + playbook.title)
  }

  private func segment(_ stage: PlaybookStage) -> some View {
    let current = stage.id == step
    return Button {
      // Cliquer l’étape en cours la retire : la fiche redevient vide.
      choose?(current ? nil : stage.id)
    } label: {
      VStack(alignment: .leading, spacing: Space.s) {
        ZStack(alignment: .leading) {
          Capsule().fill(color(stage))
          if current {
            Capsule()
              .fill(Tone.primary)
              .matchedGeometryEffect(id: "step", in: marker)
          }
        }
        .frame(height: 4)
        Text(stage.title)
          .font(Typo.legend.weight(current ? .semibold : .regular))
          .foregroundStyle(current ? Tone.primary : Tone.secondary)
          .lineLimit(1)
          .minimumScaleFactor(0.85)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .help(current ? "Retirer l’étape" : "Passer à l’étape « \(stage.title) »")
    .accessibilityLabel(stage.title)
    .accessibilityValue(current ? "étape en cours" : "")
    .accessibilityAddTraits(current ? .isSelected : [])
  }

  private func color(_ stage: PlaybookStage) -> Color {
    guard let current = playbook.index(of: step), let index = playbook.index(of: stage.id) else {
      return Tone.track
    }
    return index < current ? Tone.work : Tone.track
  }
}

/// Une balise cliquable : capsule neutre, contour `.primary` quand elle est choisie. Un clic la bascule.
struct TagChip: View {
  let title: String
  var selected = false
  let action: () -> Void
  @State private var hovering = false

  var body: some View {
    Button(action: action) {
      Text(title)
        .font(Typo.legend)
        .foregroundStyle(Tone.primary)
        .lineLimit(1)
        .padding(.horizontal, Space.s)
        .padding(.vertical, Space.xs)
        // Au moins 20 pt de haut : la cible minimale d’une commande faite main (DESIGN_SPEC.md § 4).
        .frame(minHeight: 20)
        .background(Capsule().fill(hovering && !selected ? Tone.panel : Tone.track))
        .overlay {
          if selected { Capsule().strokeBorder(Tone.primary, lineWidth: 1) }
        }
        .contentShape(Capsule())
    }
    .buttonStyle(CardPressStyle())
    .onHover { hovering = $0 }
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

/// Une puce comme `TagChip`, mais qui ne mène nulle part : un outil prévu par le playbook qui n’a pas de fiche au
/// catalogue. Sans survol ni geste.
struct StaticChip: View {
  let title: String

  var body: some View {
    Text(title)
      .font(Typo.legend)
      .foregroundStyle(Tone.primary)
      .lineLimit(1)
      .padding(.horizontal, Space.s)
      .padding(.vertical, Space.xs)
      .frame(minHeight: 20)
      .background(Capsule().fill(Tone.track))
  }
}
