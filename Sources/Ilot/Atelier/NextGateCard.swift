import AppKit
import IlotCore
import SwiftUI

/// « Prochaine porte » : le seul repère à suivre sur un projet. L’étape en cours de son playbook, le fichier qu’elle
/// doit produire, la décision qui la ferme ; « Copier le prompt » pour la lancer dans Claude Code, « Porte franchie »
/// pour passer à la suivante.
struct NextGateCard: View {
  let state: AtelierState
  let item: ProjectItem
  @State private var copied = false

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      if let playbook = state.playbook(item.card.playbook) {
        if let stage = playbook.stage(item.card.step) {
          gate(playbook: playbook, stage: stage)
        } else {
          start(playbook: playbook)
        }
      } else {
        SectionHeader(title: "Prochaine porte")
        Text("Choisis le playbook de ce projet dans la fiche. Ses étapes et ses décisions de sortie s’afficheront ici.")
          .font(Typo.small)
          .foregroundStyle(Tone.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .glassCard()
    .overlay(alignment: .leading) {
      // Un filet menthe : la carte à regarder en premier.
      RoundedRectangle(cornerRadius: 1.5).fill(Tone.mint.opacity(0.8)).frame(width: 3).padding(.vertical, 16)
    }
    .animation(AtelierMotion.spring, value: item.card.step)
  }

  private func gate(playbook: Playbook, stage: PlaybookStage) -> some View {
    let number = (playbook.index(of: stage.id) ?? 0) + 1
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Prochaine porte",
                    detail: "\(playbook.title) · étape \(number) sur \(playbook.stages.count) · cycle \(item.card.cycle)") {
        Button {
          state.actions?.openPlaybook(playbook.id)
        } label: {
          Label("Playbook", systemImage: "book.closed")
        }
        .buttonStyle(AtelierButtonStyle(kind: .ghost, compact: true))
        .help("Ouvrir le playbook « \(playbook.title) » pour le modifier")
      }
      HStack(alignment: .center, spacing: 14) {
        CycleRing(playbook: playbook, step: stage.id, cycle: item.card.cycle, size: 44, lineWidth: 5)
        Text(stage.title)
          .font(.system(size: 20, weight: .semibold))
          .titleTracking()
          .contentTransition(.opacity)
        if !stage.artifacts.isEmpty {
          Text("→ " + stage.artifacts.joined(separator: " · "))
            .font(Typo.mono)
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
        }
      }
      VStack(alignment: .leading, spacing: 4) {
        Text("Décision de sortie")
          .font(Typo.micro)
          .foregroundStyle(Tone.tertiary)
        Text(stage.exit)
          .font(Typo.body)
          .foregroundStyle(Tone.primary)
          .lineSpacing(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      HStack(spacing: 8) {
        Button {
          copyPrompt(playbook: playbook, stage: stage)
        } label: {
          Label(copied ? "Prompt copié" : "Copier le prompt", systemImage: copied ? "checkmark" : "doc.on.doc")
            .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(AtelierButtonStyle(kind: .primary, compact: true))
        .help("Copie le prompt de l’étape, à coller dans une session Claude Code du projet")
        if let next = playbook.stage(after: stage.id) {
          Button("Porte franchie") { pass(playbook) }
            .buttonStyle(AtelierButtonStyle(kind: .secondary, compact: true))
            .help("Décision prise : passer à « \(next.title) »")
        } else if let first = playbook.stages.first {
          Button("Nouveau cycle") { pass(playbook) }
            .buttonStyle(AtelierButtonStyle(kind: .secondary, compact: true))
            .help("Dernière porte franchie : le projet repart en « \(first.title) », cycle \(item.card.cycle + 1)")
        }
        Spacer(minLength: 0)
      }
    }
  }

  private func start(playbook: Playbook) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: "Prochaine porte", detail: playbook.title)
      Text("Aucune étape n’est posée. Commence par la première, ou choisis où en est le projet dans la fiche.")
        .font(Typo.small)
        .foregroundStyle(Tone.secondary)
        .fixedSize(horizontal: false, vertical: true)
      if let first = playbook.stages.first {
        Button("Commencer par « \(first.title) »") { advance(to: first.id) }
          .buttonStyle(AtelierButtonStyle(kind: .secondary, compact: true))
      }
    }
  }

  private func pass(_ playbook: Playbook) {
    state.actions?.edit(item.card.root) { card in
      card.pass(gateOf: playbook)
      return true
    }
  }

  private func advance(to step: String) {
    state.actions?.edit(item.card.root) { card in
      card.step = step
      card.stepIsProposed = false
      return true
    }
  }

  private func copyPrompt(playbook: Playbook, stage: PlaybookStage) {
    let text = PlaybookPrompt.text(project: item.card.name, playbook: playbook, stage: stage)
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
    copied = true
    Task {
      try? await Task.sleep(for: .seconds(2))
      copied = false
    }
  }
}

/// Réglages : les playbooks installés, les exemples à ajouter, et comment écrire le sien (à la main depuis le modèle,
/// ou avec Claude, qui pose les questions et écrit le fichier).
struct PlaybooksCard: View {
  let state: AtelierState
  @State private var newTitle = ""
  @State private var nameTaken = false
  @State private var copied = false

  private var examples: [Playbook] {
    Playbook.examples.filter { example in !state.playbooks.contains { $0.id == example.id } }
  }

  var body: some View {
    settingsCard("Playbooks", detail: "\(state.playbooks.count)") {
      VStack(alignment: .leading, spacing: 12) {
        Text("Un playbook, c’est ta façon de mener un type de projet : des étapes, le fichier que chacune produit, la décision qui la ferme. « Développement » est la base ; écris les tiens pour ton métier.")
          .font(Typo.caption)
          .foregroundStyle(Tone.tertiary)
          .fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: 8) {
          ForEach(state.playbooks) { playbook in
            row(playbook, action: "Modifier") { state.actions?.openPlaybook(playbook.id) }
          }
          ForEach(examples) { playbook in
            row(playbook, action: "Ajouter", dimmed: true) { state.actions?.installPlaybook(playbook) }
          }
        }
        Rectangle().fill(Tone.hairline).frame(height: 1)
        VStack(alignment: .leading, spacing: 8) {
          Text("Nouveau playbook")
            .font(Typo.label)
            .foregroundStyle(Tone.secondary)
          HStack(spacing: 8) {
            AtelierField(placeholder: "Son nom : Cybersécurité, Comptabilité…", text: $newTitle,
                         isStatic: state.isStatic, onCommit: create)
            Button("Créer", action: create)
              .buttonStyle(AtelierButtonStyle(kind: .primary, compact: true))
              .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
              .help("Crée le fichier à partir du modèle et l’ouvre : il reste à réécrire les étapes")
          }
          if nameTaken {
            Text("Un playbook porte déjà ce nom.")
              .font(Typo.caption)
              .foregroundStyle(Tone.amber)
              .transition(.opacity)
          }
          HStack(spacing: 8) {
            Button {
              copyAuthoringPrompt()
            } label: {
              Label(copied ? "Prompt copié" : "L’écrire avec Claude", systemImage: copied ? "checkmark" : "sparkles")
                .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(AtelierButtonStyle(kind: .secondary, compact: true))
            .help("Copie un prompt à coller dans Claude Code : il te pose ses questions, puis écrit le playbook dans le dossier")
            Button("Ouvrir le dossier") { state.actions?.openPlaybook(nil) }
              .buttonStyle(AtelierButtonStyle(kind: .ghost, compact: true))
              .help("Chaque playbook est un fichier Markdown ; un fichier ajouté ici devient un playbook")
            Spacer(minLength: 0)
          }
        }
      }
      .animation(AtelierMotion.spring, value: state.playbooks.map(\.id))
      .animation(AtelierMotion.appear, value: nameTaken)
    }
  }

  private func row(_ playbook: Playbook, action: String, dimmed: Bool = false, perform: @escaping () -> Void) -> some View {
    HStack(spacing: 8) {
      Text(playbook.title)
        .font(Typo.body)
        .foregroundStyle(dimmed ? Tone.secondary : Tone.primary)
        .fixedSize()
      Text(dimmed ? "exemple · " + playbook.stages.map(\.title).joined(separator: " → ")
             : playbook.stages.map(\.title).joined(separator: " → "))
        .font(Typo.caption)
        .foregroundStyle(Tone.tertiary)
        .lineLimit(1)
        .truncationMode(.tail)
      Spacer(minLength: 8)
      Button(action, action: perform)
        .buttonStyle(AtelierButtonStyle(kind: .ghost, compact: true))
    }
  }

  private func create() {
    let title = newTitle.trimmingCharacters(in: .whitespaces)
    guard !title.isEmpty else { return }
    if state.actions?.createPlaybook(title: title) == true {
      newTitle = ""
      nameTaken = false
    } else {
      nameTaken = true
    }
  }

  private func copyAuthoringPrompt() {
    let text = PlaybookPrompt.authoring(directory: IlotFiles.standard.playbooks.path)
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
    copied = true
    Task {
      try? await Task.sleep(for: .seconds(2))
      copied = false
    }
  }
}
