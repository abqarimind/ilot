import IlotCore
import SwiftUI

/// Jalons d’un projet : ajout, coche, suppression ; l’avancement n’existe qu’avec eux.
struct MilestonesCard: View {
  let state: AtelierState
  let card: ProjectCard
  @State private var newTitle = ""

  var body: some View {
    VStack(alignment: .leading, spacing: Space.m) {
      SectionHeader(title: "Jalons", detail: card.milestones.isEmpty ? nil : "\(card.doneCount)/\(card.milestones.count)")
      if let progress = card.progress {
        ProgressLine(fraction: progress)
      }
      if card.milestones.isEmpty {
        Text("Pas encore de jalon. Sans jalon, pas de pourcentage d’avancement.")
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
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
      HStack(spacing: Space.s) {
        TextField("Ajouter un jalon", text: $newTitle)
          .textFieldStyle(.roundedBorder)
          .onSubmit(add)
        Button("Ajouter", action: add)
          .buttonStyle(.bordered)
          .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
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
    HStack(spacing: Space.m) {
      Button(action: toggle) {
        Image(systemName: milestone.done ? "checkmark.circle.fill" : "circle")
          .font(.title3)
          .foregroundStyle(milestone.done ? Tone.primary : Tone.secondary)
          .frame(width: 22, height: 22)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(milestone.done ? "Marquer à faire" : "Marquer fait")
      Text(milestone.title)
        .font(Typo.body)
        .foregroundStyle(milestone.done ? Tone.secondary : Tone.primary)
        .strikethrough(milestone.done, color: Tone.secondary)
        .lineLimit(2)
      Spacer(minLength: 8)
      // Toujours là, discrète : une action cachée au survol est introuvable au clavier.
      Button(action: remove) {
        Image(systemName: "trash")
          .font(Typo.secondary)
          .foregroundStyle(hovering ? Tone.primary : Tone.secondary)
          .frame(width: 24, height: 24)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .help("Supprimer le jalon")
      .accessibilityLabel("Supprimer le jalon")
    }
    .padding(.vertical, Space.xs)
    .onHover { hovering = $0 }
    .contextMenu {
      Button(milestone.done ? "Marquer à faire" : "Marquer fait", action: toggle)
      Button("Supprimer le jalon", role: .destructive, action: remove)
    }
  }
}
