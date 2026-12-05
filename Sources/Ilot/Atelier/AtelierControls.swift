import IlotCore
import SwiftUI

/// Boutons de l’Atelier : la menthe pour l’action principale de la vue, le verre pour le reste.
/// Retour à l’appui (pas au relâchement), survol immédiat sans animation.
struct AtelierButtonStyle: ButtonStyle {
  enum Kind {
    case primary
    case secondary
    case ghost
  }

  var kind: Kind = .secondary
  var compact = false

  func makeBody(configuration: Configuration) -> some View {
    AtelierButtonLabel(configuration: configuration, kind: kind, compact: compact)
  }
}

private struct AtelierButtonLabel: View {
  let configuration: ButtonStyleConfiguration
  let kind: AtelierButtonStyle.Kind
  let compact: Bool
  @State private var hovering = false
  @Environment(\.isEnabled) private var enabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let pressed = configuration.isPressed
    configuration.label
      .font(.system(size: compact ? 12 : 13, weight: .medium))
      .lineLimit(1)
      .foregroundStyle(foreground)
      .padding(.horizontal, compact ? 10 : 14)
      .frame(height: compact ? 26 : 32)
      .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(fill))
      .overlay {
        if kind == .secondary {
          RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Tone.glassBorder, lineWidth: 1)
        }
      }
      .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
      .opacity(enabled ? (pressed && reduceMotion ? 0.8 : 1) : 0.4)
      // Avec « Réduire les animations », l’appui se lit à l’opacité, sans mouvement.
      .scaleEffect(pressed && !reduceMotion ? 0.97 : 1)
      .animation(AtelierMotion.press, value: pressed)
      .onHover { hovering = $0 }
  }

  private var foreground: Color {
    switch kind {
    case .primary: Tone.background
    case .secondary: Tone.primary
    case .ghost: hovering ? Tone.primary : Tone.secondary
    }
  }

  private var fill: Color {
    switch kind {
    case .primary: Tone.mint.opacity(hovering ? 0.88 : 1)
    case .secondary: Color.white.opacity(hovering ? 0.11 : 0.07)
    case .ghost: Color.white.opacity(hovering ? 0.06 : 0)
    }
  }
}

/// Interrupteur dessiné en SwiftUI (rendu identique dans la fenêtre et dans le banc).
struct AtelierSwitchStyle: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Button {
      configuration.isOn.toggle()
    } label: {
      HStack(spacing: 10) {
        configuration.label
        Spacer(minLength: 0)
        Capsule()
          .fill(configuration.isOn ? Tone.text.opacity(0.92) : Color.white.opacity(0.12))
          .frame(width: 30, height: 18)
          .overlay(alignment: configuration.isOn ? .trailing : .leading) {
            Circle()
              .fill(configuration.isOn ? Tone.background : Tone.text.opacity(0.7))
              .frame(width: 14, height: 14)
              .padding(2)
          }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}

/// Choix exclusif en segments ; `nil` possible (« — ») quand la valeur peut rester vide. Le fond de la sélection glisse.
struct SegmentedChoice<Value: Hashable>: View {
  let options: [(value: Value, label: String)]
  let selection: Value
  let choose: (Value) -> Void
  @Namespace private var marker
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    HStack(spacing: 2) {
      ForEach(options.indices, id: \.self) { index in
        let option = options[index]
        let selected = option.value == selection
        Button {
          choose(option.value)
        } label: {
          Text(option.label)
            .font(Typo.label)
            .foregroundStyle(selected ? Tone.primary : Tone.tertiary)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background {
              if selected {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                  .fill(Color.white.opacity(0.10))
                  .matchedGeometryEffect(id: "selection", in: marker)
              }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
    }
    .padding(2)
    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Tone.well))
    .animation(reduceMotion ? nil : AtelierMotion.spring, value: selection)
  }
}

/// Heure réglable par pas : « 18 h » entre − et +.
struct TimeStepper: View {
  let label: String
  let decrement: () -> Void
  let increment: () -> Void
  var canDecrement = true

  var body: some View {
    HStack(spacing: 0) {
      stepButton("minus", action: decrement, enabled: canDecrement)
      Text(label)
        .font(.system(size: 13, weight: .medium))
        .monospacedDigit()
        .foregroundStyle(Tone.primary)
        .frame(minWidth: 58)
      stepButton("plus", action: increment, enabled: true)
    }
    .frame(height: 32)
    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Tone.well))
    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Tone.glassBorder, lineWidth: 1))
  }

  private func stepButton(_ symbol: String, action: @escaping () -> Void, enabled: Bool) -> some View {
    Button(action: action) {
      Image(systemName: symbol)
        .font(.system(size: 10, weight: .bold))
        .frame(width: 28, height: 32)
        .contentShape(Rectangle())
    }
    .buttonStyle(StepButtonStyle())
    .disabled(!enabled)
  }
}

private struct StepButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var enabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(configuration.isPressed ? Tone.primary : Tone.secondary)
      .opacity(enabled ? 1 : 0.3)
  }
}

/// Petite étiquette en capsule.
struct Chip: View {
  let text: String
  var color: Color = Tone.secondary

  var body: some View {
    Text(text)
      .font(Typo.micro)
      .foregroundStyle(color)
      .padding(.horizontal, 7)
      .frame(height: 18)
      .overlay(Capsule().strokeBorder(Tone.glassBorder, lineWidth: 1))
  }
}

/// Touche d’un raccourci.
struct KeyCap: View {
  let key: String

  var body: some View {
    Text(key)
      .font(.system(size: 12, weight: .medium))
      .foregroundStyle(Tone.secondary)
      .frame(minWidth: 22)
      .padding(.horizontal, 5)
      .frame(height: 22)
      .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Tone.well))
      .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Tone.glassBorder, lineWidth: 1))
  }
}

/// Champ de texte sur une ligne, au style de l’Atelier ; texte figé dans le banc de rendu.
struct AtelierField: View {
  let placeholder: String
  @Binding var text: String
  var isStatic = false
  var onCommit: () -> Void = {}

  var body: some View {
    Group {
      if isStatic {
        Text(text.isEmpty ? placeholder : text)
          .foregroundStyle(text.isEmpty ? Tone.quaternary : Tone.primary)
          .frame(maxWidth: .infinity, alignment: .leading)
          .lineLimit(1)
      } else {
        TextField(placeholder, text: $text)
          .textFieldStyle(.plain)
          .foregroundStyle(Tone.primary)
          .onSubmit(onCommit)
      }
    }
    .font(Typo.body)
    .padding(.horizontal, 10)
    .frame(height: 32)
    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Tone.well))
    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Tone.glassBorder, lineWidth: 1))
  }
}

/// Les étapes d’un playbook en segments : vides tant qu’aucune étape n’est posée. Les étapes passées sont pleines,
/// l’étape en cours est en menthe ; le repère glisse d’une étape à l’autre.
struct StageStepper: View {
  let playbook: Playbook
  let step: String?
  var choose: ((String?) -> Void)?
  @Namespace private var marker
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    HStack(spacing: 4) {
      ForEach(playbook.stages) { stage in
        segment(stage)
      }
    }
    .animation(reduceMotion ? AtelierMotion.appear : AtelierMotion.spring, value: step)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Étape : " + (playbook.stage(step)?.title ?? "à définir"))
  }

  private func segment(_ stage: PlaybookStage) -> some View {
    let current = stage.id == step
    return Button {
      // Cliquer l’étape en cours la retire : la fiche redevient vide.
      choose?(current ? nil : stage.id)
    } label: {
      VStack(alignment: .leading, spacing: 7) {
        ZStack(alignment: .leading) {
          RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(color(stage))
          if current {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
              .fill(Tone.mint)
              .matchedGeometryEffect(id: "step", in: marker)
          }
        }
        .frame(height: 5)
        Text(stage.title)
          .font(Typo.caption)
          .foregroundStyle(current ? Tone.primary : Tone.tertiary)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .help(current ? "Retirer l’étape" : "Passer à l’étape « \(stage.title) »")
  }

  private func color(_ stage: PlaybookStage) -> Color {
    guard let current = playbook.index(of: step), let index = playbook.index(of: stage.id) else {
      return Color.white.opacity(0.08)
    }
    return index < current ? Tone.text.opacity(0.38) : Color.white.opacity(0.08)
  }
}
