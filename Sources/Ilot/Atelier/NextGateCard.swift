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
    VStack(alignment: .leading, spacing: Space.l) {
      if let playbook = state.playbook(item.card.playbook) {
        if let stage = playbook.stage(item.card.step) {
          gate(playbook: playbook, stage: stage)
        } else {
          start(playbook: playbook)
        }
      } else {
        SectionHeader(title: "Prochaine porte")
        Text("Choisis le playbook de ce projet dans la fiche. Ses étapes et ses décisions de sortie s’afficheront ici.")
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
          .fixedSize(horizontal: false, vertical: true)
        GuideLinkButton(state: state, link: .guide(.playbooks), title: GuideText.whatIsAPlaybook)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
    .motion(AtelierMotion.spring, value: item.card.step)
  }

  private func gate(playbook: Playbook, stage: PlaybookStage) -> some View {
    GateSummary(playbook: playbook, stage: stage, cycle: item.card.cycle) {
      Button {
        state.actions?.openPlaybook(playbook.id)
      } label: {
        Label("Playbook", systemImage: "book.closed")
      }
      .buttonStyle(.borderless)
      .help("Ouvrir le playbook « \(playbook.title) » pour le modifier")
    } actions: {
      Button {
        copyPrompt(playbook: playbook, stage: stage)
      } label: {
        Label(copied ? "Prompt copié" : "Copier le prompt", systemImage: copied ? "checkmark" : "doc.on.doc")
          .contentTransition(.symbolEffect(.replace))
      }
      .buttonStyle(.borderedProminent)
      .help("Copie le prompt de l’étape, à coller dans une session Claude Code du projet")
      if let next = playbook.stage(after: stage.id) {
        Button("Porte franchie") { pass(playbook) }
          .buttonStyle(.bordered)
          .help("Décision prise : passer à « \(next.title) »")
      } else if let first = playbook.stages.first {
        Button("Nouveau cycle") { pass(playbook) }
          .buttonStyle(.bordered)
          .help("Dernière porte franchie : le projet repart en « \(first.title) », cycle \(item.card.cycle + 1)")
      }
    }
  }

  private func start(playbook: Playbook) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: "Prochaine porte", detail: playbook.title)
      Text("Aucune étape n’est posée. Commence par la première, ou choisis où en est le projet dans la fiche.")
        .font(Typo.secondary)
        .foregroundStyle(Tone.secondary)
        .fixedSize(horizontal: false, vertical: true)
      if let first = playbook.stages.first {
        Button("Commencer par « \(first.title) »") { advance(to: first.id) }
          .buttonStyle(.bordered)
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

/// La porte d’une étape : où en est le playbook, l’anneau, l’étape, son fichier et sa décision de sortie, puis les
/// gestes. Partagée par la fiche d’un projet et par le guide « Suivre un projet », qui la montre telle quelle.
struct GateSummary<Accessory: View, Actions: View>: View {
  let playbook: Playbook
  let stage: PlaybookStage
  let cycle: Int
  @ViewBuilder var accessory: Accessory
  @ViewBuilder var actions: Actions

  var body: some View {
    let number = (playbook.index(of: stage.id) ?? 0) + 1
    VStack(alignment: .leading, spacing: Space.l) {
      SectionHeader(title: "Prochaine porte",
                    detail: "\(playbook.title) · étape \(number) sur \(playbook.stages.count) · cycle \(cycle)") {
        accessory
      }
      HStack(alignment: .center, spacing: Space.m) {
        CycleRing(playbook: playbook, step: stage.id, cycle: cycle, size: 44, lineWidth: 5)
        Text(stage.title)
          .font(Typo.signature)
          .contentTransition(.opacity)
        if !stage.artifacts.isEmpty {
          Text(stage.artifacts.joined(separator: " · "))
            .font(Typo.mono)
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
        }
      }
      VStack(alignment: .leading, spacing: Space.xs) {
        Text("Décision de sortie")
          .font(Typo.label)
          .foregroundStyle(Tone.secondary)
        Text(stage.exit)
          .font(Typo.body)
          .foregroundStyle(Tone.primary)
          .lineSpacing(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      HStack(spacing: Space.s) {
        actions
        Spacer(minLength: 0)
      }
    }
  }
}
