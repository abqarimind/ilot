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
    VStack(alignment: .leading, spacing: Space.m) {
      SectionHeader(title: "Intention", detail: source) {
        if dirty {
          Button("Enregistrer", action: commit)
            .buttonStyle(.bordered)
        }
      }
      // Un champ de texte du système : fond du texte, filet, comme `TextField` en `.roundedBorder`.
      TextEditor(text: $draft)
        .scrollContentBackground(.hidden)
        .font(Typo.body)
        .lineSpacing(3)
        .foregroundStyle(Tone.primary)
        .frame(minHeight: 72, maxHeight: 140)
        .overlay(alignment: .topLeading) {
          if draft.isEmpty {
            Text(placeholder)
              .font(Typo.body)
              .foregroundStyle(Color(nsColor: .placeholderTextColor))
              .padding(.leading, 5)
              .allowsHitTesting(false)
          }
        }
        .padding(Space.s)
        .background(RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
          .fill(Color(nsColor: .textBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
          .strokeBorder(Tone.separator, lineWidth: 1))
        .accessibilityLabel("Intention")
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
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
