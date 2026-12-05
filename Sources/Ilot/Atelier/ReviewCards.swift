import IlotCore
import SwiftUI

/// « Faire le point » : à la demande, gardé pour la journée.
struct DayReviewCard: View {
  let state: AtelierState

  var body: some View {
    AIBlock(
      title: "Faire le point",
      pitch: "Ce qui a avancé, ce qui bloque et tes trois prochains gestes, tirés du journal du jour.",
      action: "Faire le point",
      loading: "Lecture du journal du jour.",
      state: state.dayReview,
      calendar: state.calendar,
      request: { state.actions?.requestDayReview() }
    ) { review in
      VStack(alignment: .leading, spacing: 14) {
        ReviewList(title: "Ça avance", items: review.advanced, empty: "Rien de notable dans le journal.")
        ReviewList(title: "Ça bloque", items: review.blocked, empty: "Rien ne bloque.")
        ReviewList(title: "Prochains gestes", items: review.next, empty: "", numbered: true)
      }
    }
  }
}

/// « Où on en est » : état, risques, et un jalon suivant à ajouter d’un clic.
struct ProjectReviewCard: View {
  let state: AtelierState
  let item: ProjectItem

  var body: some View {
    AIBlock(
      title: "Où on en est",
      pitch: "L’état du projet, ses risques et le jalon suivant, d’après la fiche et le journal des deux dernières semaines.",
      action: "Faire le point du projet",
      loading: "Lecture de la fiche et du journal.",
      state: state.review(for: item.card.root),
      boxed: false,
      calendar: state.calendar,
      request: { state.actions?.requestProjectReview(root: item.card.root) }
    ) { review in
      VStack(alignment: .leading, spacing: 14) {
        Text(review.state)
          .font(Typo.body)
          .foregroundStyle(Tone.primary)
          .lineSpacing(2)
          .fixedSize(horizontal: false, vertical: true)
        ReviewList(title: "Risques", items: review.risks, empty: "Aucun risque visible.")
        if let milestone = review.suggestedMilestone {
          suggestion(milestone)
        }
      }
    }
  }

  private func suggestion(_ title: String) -> some View {
    let added = item.card.milestones.contains { $0.title == title }
    return VStack(alignment: .leading, spacing: 8) {
      Text("Jalon suggéré")
        .font(Typo.axis)
        .foregroundStyle(Tone.secondary)
      HStack(alignment: .center, spacing: 10) {
        Text(title)
          .font(Typo.label)
          .foregroundStyle(Tone.primary)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 6)
        if added {
          Label("Ajouté", systemImage: "checkmark")
            .font(Typo.legend)
            .foregroundStyle(Tone.secondary)
        } else {
          Button("Ajouter") {
            var card = item.card
            card.milestones.append(Milestone(title: title))
            state.actions?.save(card)
          }
          .buttonStyle(.bordered)
        }
      }
      .panel(padding: Space.m)
    }
  }
}

/// Bloc d’IA commun : présentation, attente, réponse, échec. Jamais de relance automatique.
private struct AIBlock<Value: Equatable, Content: View>: View {
  let title: String
  let pitch: String
  let action: String
  let loading: String
  let state: AIState<Value>
  /// Dans un panneau (Aujourd’hui), ou à nu dans le panneau de droite d’une fiche.
  var boxed = true
  let calendar: Calendar
  let request: () -> Void
  @ViewBuilder var content: (Value) -> Content
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: title)
      switch state {
      case .idle:
        Text(pitch)
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
          .lineSpacing(2)
          .fixedSize(horizontal: false, vertical: true)
        Button(action, action: request)
          .buttonStyle(.bordered)
      case .loading:
        // L’attente peut durer une minute : le petit indicateur du système, et la durée dite.
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
          ProgressView().controlSize(.small)
          VStack(alignment: .leading, spacing: Space.xs) {
            Text(loading)
              .font(Typo.secondary)
              .foregroundStyle(Tone.secondary)
            Text("Jusqu’à 60\u{202F}s")
              .font(Typo.legend)
              .foregroundStyle(Tone.secondary)
          }
        }
        .frame(minHeight: 32, alignment: .leading)
      case .ready(let value, let at):
        content(value)
          .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 4)))
        // L’heure d’un côté, l’action de l’autre : collés, « Fait à 15 h Refaire » se lisait comme une phrase.
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
          Text("Fait à " + IslandText.clock(at, calendar: calendar))
            .font(Typo.legend)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
          Spacer(minLength: Space.s)
          Button("Refaire", systemImage: "arrow.clockwise", action: request)
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Refaire avec le journal à jour")
        }
      case .failed(let message):
        HStack(alignment: .top, spacing: 8) {
          Image(systemName: "exclamationmark.circle")
            .font(Typo.secondary)
            .foregroundStyle(Signal.error)
            .accessibilityHidden(true)
          Text(message)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Button("Réessayer", action: request)
          .buttonStyle(.bordered)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .motion(AtelierMotion.appear, value: state)
    .modifier(Boxed(boxed: boxed))
  }
}

/// Un panneau, ou rien.
private struct Boxed: ViewModifier {
  let boxed: Bool

  func body(content: Content) -> some View {
    if boxed { content.panel() } else { content }
  }
}

private struct ReviewList: View {
  let title: String
  let items: [String]
  let empty: String
  var numbered = false

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title)
        .font(Typo.axis)
        .foregroundStyle(Tone.secondary)
      if items.isEmpty {
        Text(empty)
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
      }
      ForEach(Array(items.enumerated()), id: \.offset) { index, item in
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text(numbered ? "\(index + 1)" : "–")
            .font(numbered ? Typo.legend.weight(.semibold) : Typo.secondary)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
            .frame(width: 10, alignment: .leading)
          Text(item)
            .font(Typo.secondary)
            .foregroundStyle(Tone.primary)
            .lineSpacing(1.5)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
  }
}
