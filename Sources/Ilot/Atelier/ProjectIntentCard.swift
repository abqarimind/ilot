import IlotCore
import SwiftUI

/// Intention d’un projet, proposée d’après ses fichiers puis réécrite par l’utilisateur.
struct IntentCard: View {
  let state: AtelierState
  let card: ProjectCard
  @State private var draft: String
  /// Clé de cette vue parmi les saisies en cours de l’Atelier.
  @State private var editKey = UUID().uuidString

  init(state: AtelierState, card: ProjectCard) {
    self.state = state
    self.card = card
    _draft = State(initialValue: card.intent ?? "")
  }

  private var dirty: Bool { draft.trimmingCharacters(in: .whitespacesAndNewlines) != (card.intent ?? "") }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      SectionHeader(title: "Intention", detail: source) {
        if dirty {
          Button("Enregistrer", action: commit)
            .buttonStyle(AtelierButtonStyle(kind: .secondary, compact: true))
        }
      }
      Group {
        if state.isStatic {
          Text(draft.isEmpty ? placeholder : draft)
            .foregroundStyle(draft.isEmpty ? Tone.quaternary : Tone.primary)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        } else {
          TextEditor(text: $draft)
            .scrollContentBackground(.hidden)
            .foregroundStyle(Tone.primary)
            .frame(minHeight: 72, maxHeight: 140)
            .overlay(alignment: .topLeading) {
              if draft.isEmpty {
                Text(placeholder)
                  .foregroundStyle(Tone.quaternary)
                  .padding(.leading, 5)
                  .allowsHitTesting(false)
              }
            }
        }
      }
      .font(Typo.body)
      .lineSpacing(3)
      .padding(10)
      .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Tone.well))
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .glassCard()
    // La fenêtre qui se ferme ne fait pas disparaître la vue : la saisie en cours part aussi par `pendingEdits`.
    .onAppear {
      state.pendingEdits[editKey] = { [state, root = card.root, draft = $draft] in
        Self.commit(state: state, root: root, text: draft.wrappedValue)
      }
    }
    .onDisappear {
      if dirty { commit() }
      state.pendingEdits[editKey] = nil
    }
  }

  private var placeholder: String { "Ce que ce projet doit changer pour le client, en une ou deux phrases." }

  private var source: String? {
    guard let source = card.intentSource, card.intent != nil else { return nil }
    return "proposée à partir de " + source
  }

  private func commit() {
    Self.commit(state: state, root: card.root, text: draft)
  }

  /// L’intention réécrite par l’utilisateur n’est plus une proposition ; rien n’est écrit si elle n’a pas changé.
  private static func commit(state: AtelierState, root: String, text: String) {
    let intent = text.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    state.actions?.edit(root) { card in
      guard intent != card.intent else { return false }
      card.intent = intent
      card.intentSource = nil
      return true
    }
  }
}
