import IlotCore
import SwiftUI

/// Fiche d’un projet : nom, client, nature, playbook et étape, dossier.
struct CardSheet: View {
  let state: AtelierState
  let card: ProjectCard
  @State private var name: String
  @State private var client: String
  /// Clé de cette vue parmi les saisies en cours de l’Atelier.
  @State private var editKey = UUID().uuidString

  init(state: AtelierState, card: ProjectCard) {
    self.state = state
    self.card = card
    _name = State(initialValue: card.name)
    _client = State(initialValue: card.client ?? "")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      SectionHeader(title: "Fiche")
      Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
        GridRow {
          fieldLabel("Nom")
          AtelierField(placeholder: "Nom du projet", text: $name, isStatic: state.isStatic, onCommit: commitText)
        }
        GridRow {
          fieldLabel("Client")
          HStack(spacing: 10) {
            AtelierField(placeholder: "Client à préciser", text: $client, isStatic: state.isStatic, onCommit: commitText)
            // Deviné d’après le dossier, comme l’intention : « proposé » tant que l’utilisateur n’y a pas touché.
            if isProposed {
              Text("proposé")
                .font(Typo.caption)
                .foregroundStyle(Tone.tertiary)
                .fixedSize()
            }
          }
        }
        GridRow {
          fieldLabel("Pour")
          HStack(spacing: 10) {
            SegmentedChoice(options: [(ProjectAudience.agency, "Agence"), (.client, "Client")],
                            selection: card.audience ?? .client) { audience in
              save {
                $0.audience = audience
                $0.audienceIsProposed = false
              }
            }
            if card.audienceIsProposed {
              Text("proposé")
                .font(Typo.caption)
                .foregroundStyle(Tone.tertiary)
            }
          }
        }
        GridRow {
          fieldLabel("Nature")
          SegmentedChoice(options: [(nil, "—"), (ProjectNature.nouveau, "Nouveau"), (.evolution, "Évolution")],
                          selection: card.nature) { nature in
            save { $0.nature = nature }
          }
        }
      }
      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
          fieldLabel("Playbook")
          playbookChoice
          if card.stepIsProposed, card.playbook != nil {
            Text("proposé d’après les fichiers du dossier")
              .font(Typo.caption)
              .foregroundStyle(Tone.tertiary)
          }
          Spacer(minLength: 0)
        }
        if let playbook = state.playbook(card.playbook) {
          StageStepper(playbook: playbook, step: card.step) { step in
            save {
              $0.step = step
              $0.stepIsProposed = false
            }
          }
        }
      }
      Rectangle().fill(Tone.hairline).frame(height: 1)
      HStack(spacing: 8) {
        Image(systemName: "folder")
          .font(.system(size: 11))
          .foregroundStyle(Tone.tertiary)
        Text(abbreviated(card.root))
          .font(Typo.mono)
          .foregroundStyle(Tone.tertiary)
          .lineLimit(1)
          .truncationMode(.middle)
        Spacer(minLength: 8)
        if card.archived {
          Text("Archivé")
            .font(Typo.caption)
            .foregroundStyle(Tone.tertiary)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .glassCard()
    // La fenêtre qui se ferme ne fait pas disparaître la vue : la saisie en cours part aussi par `pendingEdits`.
    .onAppear {
      state.pendingEdits[editKey] = { [state, root = card.root, name = $name, client = $client] in
        Self.commit(state: state, root: root, name: name.wrappedValue, client: client.wrappedValue)
      }
    }
    .onDisappear {
      commitText()
      state.pendingEdits[editKey] = nil
    }
  }

  /// Jusqu’à trois playbooks : des segments, tout se voit. Au-delà (chacun ajoute les siens) : un menu.
  @ViewBuilder private var playbookChoice: some View {
    if state.playbooks.count <= 3 {
      SegmentedChoice(options: [(String?.none, "—")] + state.playbooks.map { (Optional($0.id), $0.title) },
                      selection: card.playbook) { id in choosePlaybook(id) }
    } else {
      Picker("Playbook", selection: Binding(get: { card.playbook }, set: { id in choosePlaybook(id) })) {
        Text("Aucun").tag(String?.none)
        Divider()
        ForEach(state.playbooks) { playbook in
          Text(playbook.title).tag(Optional(playbook.id))
        }
      }
      .labelsHidden()
      .pickerStyle(.menu)
      .fixedSize()
    }
  }

  private func choosePlaybook(_ id: String?) {
    save {
      if $0.playbook != id { $0.step = nil }
      $0.playbook = id
      $0.stepIsProposed = false
    }
  }

  private var isProposed: Bool {
    card.clientIsProposed && card.client != nil
      && client.trimmingCharacters(in: .whitespaces) == card.client
  }

  private func fieldLabel(_ text: String) -> some View {
    Text(text)
      .font(Typo.label)
      .foregroundStyle(Tone.secondary)
      .frame(width: 64, alignment: .leading)
  }

  private func commitText() {
    Self.commit(state: state, root: card.root, name: name, client: client)
  }

  /// Nom et client saisis, appliqués à la fiche enregistrée ; rien n’est écrit s’ils n’ont pas changé.
  private static func commit(state: AtelierState, root: String, name: String, client: String) {
    state.actions?.edit(root) { card in apply(name: name, client: client, to: &card) }
  }

  /// Vrai si la fiche change. Un client modifié, même effacé, n’est plus une proposition.
  private static func apply(name: String, client: String, to card: inout ProjectCard) -> Bool {
    let trimmedName = name.trimmingCharacters(in: .whitespaces)
    let trimmedClient = client.trimmingCharacters(in: .whitespaces).nilIfEmpty
    var changed = false
    if !trimmedName.isEmpty, trimmedName != card.name {
      card.name = trimmedName
      changed = true
    }
    if trimmedClient != card.client {
      card.setClient(trimmedClient)
      changed = true
    }
    return changed
  }

  private func save(_ change: (inout ProjectCard) -> Void) {
    // Les champs de texte en cours de saisie partent avec le reste.
    let name = self.name
    let client = self.client
    state.actions?.edit(card.root) { card in
      _ = Self.apply(name: name, client: client, to: &card)
      change(&card)
      return true
    }
  }
}
