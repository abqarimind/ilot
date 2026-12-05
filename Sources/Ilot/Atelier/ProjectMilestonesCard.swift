import IlotCore
import SwiftUI

/// Jalons d’un projet : ajout, coche, suppression ; l’avancement n’existe qu’avec eux.
struct MilestonesCard: View {
  let state: AtelierState
  let card: ProjectCard
  @State private var newTitle = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: "Jalons", detail: card.milestones.isEmpty ? nil : "\(card.doneCount)/\(card.milestones.count)")
      if let progress = card.progress {
        ProgressLine(fraction: progress)
      }
      if card.milestones.isEmpty {
        Text("Pas encore de jalon. Sans jalon, pas de pourcentage d’avancement.")
          .font(Typo.small)
          .foregroundStyle(Tone.tertiary)
      }
      VStack(spacing: 0) {
        ForEach(card.milestones) { milestone in
          MilestoneRow(milestone: milestone, toggle: {
            save { card in
              if let index = card.milestones.firstIndex(where: { $0.id == milestone.id }) {
                card.milestones[index].done.toggle()
              }
            }
          }, remove: {
            save { $0.milestones.removeAll { $0.id == milestone.id } }
          })
        }
      }
      HStack(spacing: 8) {
        AtelierField(placeholder: "Ajouter un jalon", text: $newTitle, isStatic: state.isStatic, onCommit: add)
        Button("Ajouter", action: add)
          .buttonStyle(AtelierButtonStyle(kind: .secondary))
          .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .glassCard()
  }

  private func add() {
    let title = newTitle.trimmingCharacters(in: .whitespaces)
    guard !title.isEmpty else { return }
    save { $0.milestones.append(Milestone(title: title)) }
    newTitle = ""
  }

  private func save(_ change: (inout ProjectCard) -> Void) {
    var updated = card
    change(&updated)
    state.actions?.save(updated)
  }
}

struct MilestoneRow: View {
  let milestone: Milestone
  let toggle: () -> Void
  let remove: () -> Void
  @State private var hovering = false

  var body: some View {
    HStack(spacing: 10) {
      Button(action: toggle) {
        Image(systemName: milestone.done ? "checkmark.circle.fill" : "circle")
          .font(.system(size: 15))
          .foregroundStyle(milestone.done ? Tone.text.opacity(0.85) : Tone.tertiary)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(milestone.done ? "Marquer à faire" : "Marquer fait")
      Text(milestone.title)
        .font(Typo.body)
        .foregroundStyle(milestone.done ? Tone.tertiary : Tone.primary)
        .strikethrough(milestone.done, color: Tone.quaternary)
        .lineLimit(2)
      Spacer(minLength: 8)
      Button(action: remove) {
        Image(systemName: "trash")
          .font(.system(size: 11))
          .foregroundStyle(Tone.tertiary)
          .frame(width: 24, height: 24)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .opacity(hovering ? 1 : 0)
      .accessibilityLabel("Supprimer le jalon")
    }
    .padding(.vertical, 5)
    .onHover { hovering = $0 }
  }
}
