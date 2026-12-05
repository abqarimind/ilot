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
        .font(Typo.micro)
        .foregroundStyle(Tone.tertiary)
      HStack(alignment: .center, spacing: 10) {
        Text(title)
          .font(Typo.label)
          .foregroundStyle(Tone.primary)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 6)
        if added {
          Label("Ajouté", systemImage: "checkmark")
            .font(Typo.caption)
            .foregroundStyle(Tone.tertiary)
        } else {
          Button("Ajouter") {
            var card = item.card
            card.milestones.append(Milestone(title: title))
            state.actions?.save(card)
          }
          .buttonStyle(AtelierButtonStyle(kind: .secondary, compact: true))
        }
      }
      .padding(10)
      .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Tone.well))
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
  let calendar: Calendar
  let request: () -> Void
  @ViewBuilder var content: (Value) -> Content
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: title) {
        Image(systemName: "sparkles")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(Tone.tertiary)
      }
      switch state {
      case .idle:
        Text(pitch)
          .font(Typo.small)
          .foregroundStyle(Tone.secondary)
          .lineSpacing(2)
          .fixedSize(horizontal: false, vertical: true)
        Button(action, action: request)
          .buttonStyle(AtelierButtonStyle(kind: .secondary))
      case .loading:
        // Texte fixe plutôt qu’un indicateur qui tourne : l’attente peut durer une minute.
        VStack(alignment: .leading, spacing: 3) {
          Text(loading)
            .font(Typo.small)
            .foregroundStyle(Tone.secondary)
          Text("En cours… (jusqu’à 60\u{202F}s)")
            .font(Typo.caption)
            .foregroundStyle(Tone.tertiary)
        }
        .frame(minHeight: 32, alignment: .leading)
      case .ready(let value, let at):
        content(value)
          .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 4)))
        HStack(spacing: 2) {
          Text("Fait à " + IslandText.clock(at, calendar: calendar))
            .font(Typo.caption)
            .foregroundStyle(Tone.tertiary)
          Button("Refaire", action: request)
            .buttonStyle(AtelierButtonStyle(kind: .ghost, compact: true))
        }
      case .failed(let message):
        HStack(alignment: .top, spacing: 8) {
          Image(systemName: "exclamationmark.circle")
            .font(.system(size: 12))
            .foregroundStyle(Tone.secondary)
          Text(message)
            .font(Typo.small)
            .foregroundStyle(Tone.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Button("Réessayer", action: request)
          .buttonStyle(AtelierButtonStyle(kind: .secondary, compact: true))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(AtelierMotion.appear, value: state)
    .glassCard()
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
        .font(Typo.micro)
        .foregroundStyle(Tone.tertiary)
      if items.isEmpty {
        Text(empty)
          .font(Typo.small)
          .foregroundStyle(Tone.tertiary)
      }
      ForEach(Array(items.enumerated()), id: \.offset) { index, item in
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text(numbered ? "\(index + 1)" : "–")
            .font(numbered ? .system(size: 11, weight: .semibold) : Typo.small)
            .monospacedDigit()
            .foregroundStyle(numbered ? Tone.secondary : Tone.tertiary)
            .frame(width: 10, alignment: .leading)
          Text(item)
            .font(Typo.small)
            .foregroundStyle(Tone.primary)
            .lineSpacing(1.5)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
  }
}
