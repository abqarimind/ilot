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
    VStack(alignment: .leading, spacing: Space.l) {
      SectionHeader(title: "Fiche")
      Grid(alignment: .leading, horizontalSpacing: Space.m, verticalSpacing: Space.m) {
        GridRow {
          fieldLabel("Nom")
          TextField("Nom du projet", text: $name)
            .textFieldStyle(.roundedBorder)
            .onSubmit(commitText)
        }
        GridRow {
          fieldLabel("Client")
          HStack(spacing: Space.m) {
            TextField("Client à préciser", text: $client)
              .textFieldStyle(.roundedBorder)
              .onSubmit(commitText)
            // Deviné d’après le dossier, comme l’intention : « proposé » tant que l’utilisateur n’y a pas touché.
            if isProposed { ProposedTag() }
          }
        }
        GridRow {
          fieldLabel("Pour")
          HStack(spacing: Space.m) {
            Picker("Pour", selection: Binding(get: { card.audience ?? .client }, set: { audience in
              save {
                $0.audience = audience
                $0.audienceIsProposed = false
              }
            })) {
              Text("Agence").tag(ProjectAudience.agency)
              Text("Client").tag(ProjectAudience.client)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            if card.audienceIsProposed { ProposedTag() }
          }
        }
        GridRow {
          fieldLabel("Nature")
          Picker("Nature", selection: Binding(get: { card.nature }, set: { nature in save { $0.nature = nature } })) {
            Text("Aucune").tag(ProjectNature?.none)
            Text("Nouveau").tag(ProjectNature?.some(.nouveau))
            Text("Évolution").tag(ProjectNature?.some(.evolution))
          }
          .pickerStyle(.segmented)
          .labelsHidden()
          .fixedSize()
        }
      }
      VStack(alignment: .leading, spacing: Space.m) {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
          fieldLabel("Playbook")
          playbookChoice
          if card.stepIsProposed, card.playbook != nil { ProposedTag(text: "proposé d’après les fichiers du dossier") }
          Spacer(minLength: 0)
        }
        if let full = state.playbook(card.playbook), card.offersLaneChoice(full) {
          // Au début d’un cycle seulement : la voie se choisit avant de s’engager dans les étapes.
          HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            fieldLabel(PlaybookText.laneLabel)
            Picker(PlaybookText.laneLabel, selection: Binding(get: { card.following(full).lane }, set: { lane in
              state.actions?.setLane(root: card.root, lane: lane)
            })) {
              Text(PlaybookText.lane(.full)).tag(PlaybookLane.full)
              Text(PlaybookText.lane(.short)).tag(PlaybookLane.short)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Spacer(minLength: 0)
          }
        }
        if card.playbook != nil {
          HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            fieldLabel(LoopText.rhythmLabel)
            RhythmChoice(state: state, card: card)
            Spacer(minLength: 0)
          }
        }
        if let followed = state.followed(card) {
          StageStepper(playbook: followed.playbook, step: followed.card.step) { step in
            save {
              $0.step = step
              $0.stepIsProposed = false
            }
          }
        }
      }
      Divider()
      HStack(spacing: Space.s) {
        Image(systemName: "folder")
          .font(Typo.secondary)
          .accessibilityHidden(true)
          .foregroundStyle(Tone.secondary)
        Text(abbreviated(card.root))
          .font(Typo.mono)
          .foregroundStyle(Tone.secondary)
          .lineLimit(1)
          .truncationMode(.middle)
        Spacer(minLength: 8)
        if card.archived {
          Text("Archivé")
            .font(Typo.legend)
            .foregroundStyle(Tone.secondary)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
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

  /// Un menu : les titres de playbook sont longs, et chacun ajoute les siens.
  private var playbookChoice: some View {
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

  private func choosePlaybook(_ id: String?) {
    save {
      // Un autre playbook repart de zéro : sans étape, en voie complète.
      if $0.playbook != id {
        $0.step = nil
        $0.lane = nil
      }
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
      .accessibilityHidden(true)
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
