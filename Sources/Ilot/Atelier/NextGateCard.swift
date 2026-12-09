import AppKit
import IlotCore
import SwiftUI

/// « Prochaine porte » : le seul repère à suivre sur un projet. L’étape en cours de son playbook, le fichier qu’elle
/// doit produire, la décision qui la ferme ; « Copier le prompt » pour la lancer dans Claude Code, puis la décision :
/// les verdicts déclarés par le playbook (avec un motif facultatif), ou le seul « Porte franchie ». Les outils prévus
/// pour l’étape suivent la décision ; un clic sur l’un d’eux ouvre sa fiche dans le Catalogue.
struct NextGateCard: View {
  let state: AtelierState
  let item: ProjectItem
  @State private var copied = false
  @State private var reason = ""

  var body: some View {
    VStack(alignment: .leading, spacing: Space.l) {
      if let followed = state.followed(item.card) {
        if let stage = followed.stage {
          gate(followed, stage: stage)
        } else {
          start(playbook: followed.playbook)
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

  private func gate(_ followed: FollowedPlaybook, stage: PlaybookStage) -> some View {
    let playbook = followed.playbook
    let options = GateOptions(card: followed.card, playbook: playbook, stage: stage, now: state.now,
                              calendar: state.calendar)
    let tools = StageTools(stage: stage, catalog: state.catalog)
    return GateSummary(playbook: playbook, stage: stage, cycle: item.card.cycle, lane: followed.lane,
                       health: state.loopHealth(item)) {
      // L’affiche d’abord, d’un coup d’œil ; elle ouvre le fichier pour le détail.
      Button {
        state.actions?.showPoster(playbook.id)
      } label: {
        Label("Playbook", systemImage: "book.closed")
      }
      .buttonStyle(.borderless)
      .help("Voir l’affiche du playbook « \(playbook.title) » : ses outils, le geste des agents, ce que toi seul fais")
    } decision: {
      decision(options)
      toolsRow(tools)
    } actions: {
      Button {
        copyPrompt(playbook: playbook, stage: stage, lane: followed.lane)
      } label: {
        Label(copied ? "Prompt copié" : "Copier le prompt", systemImage: copied ? "checkmark" : "doc.on.doc")
          .contentTransition(.symbolEffect(.replace))
      }
      // Un seul geste principal par carte : les verdicts, quand l’étape en déclare.
      .buttonStyle(ProminenceStyle(prominent: !options.asksVerdict))
      .help("Copie le prompt de l’étape, à coller dans une session Claude Code du projet")
      if !options.asksVerdict, let choice = options.choices.first {
        Button(choice.title) { decide(choice) }
          .buttonStyle(.bordered)
          .help(choice.help)
      }
    }
  }

  /// Sous la décision de sortie : qui décide, la dernière décision restée sans suite, puis le motif et les verdicts.
  @ViewBuilder
  private func decision(_ options: GateOptions) -> some View {
    if options.decider != nil || options.lastDecision != nil || options.asksVerdict {
      VStack(alignment: .leading, spacing: Space.s) {
        if let decider = options.decider {
          Text(decider)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
        }
        if let last = options.lastDecision {
          Text(last)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        if options.asksVerdict {
          TextField(PlaybookText.reasonPlaceholder, text: $reason)
            .textFieldStyle(.roundedBorder)
            .lineLimit(1)
            .frame(maxWidth: 420)
            .padding(.top, Space.xs)
          HStack(spacing: Space.s) {
            ForEach(Array(options.choices.enumerated()), id: \.element.id) { index, choice in
              Button(choice.title) { decide(choice) }
                .buttonStyle(ProminenceStyle(prominent: index == 0))
                .help(choice.help)
            }
          }
        }
      }
    }
  }

  /// Les outils prévus pour l’étape : une puce par outil, cliquable s’il a une fiche au catalogue. Rien sans outil.
  @ViewBuilder
  private func toolsRow(_ tools: StageTools) -> some View {
    if let summary = tools.summary {
      VStack(alignment: .leading, spacing: Space.xs) {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
          Text(PlaybookText.toolsHeader)
            .font(Typo.label)
            .foregroundStyle(Tone.secondary)
          Text(summary)
            .font(Typo.legend)
            .foregroundStyle(Tone.secondary)
        }
        ChipFlow(spacing: Space.s) {
          ForEach(tools.items) { item in
            if let entry = item.entry {
              TagChip(title: item.title) { state.open(catalog: .entry(entry.id)) }
                .help(PlaybookText.toolHelp(entry: entry.name))
            } else {
              StaticChip(title: item.title)
                .help(PlaybookText.toolOutsideCatalog)
            }
          }
        }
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

  /// Un choix qui ferme le cycle demande d’abord la leçon (la feuille décide) ; les autres décident tout de suite.
  private func decide(_ choice: GateOptions.Choice) {
    let typed = reason.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    if choice.closesCycle {
      state.lessonRequest = LessonRequest(root: item.card.root, verdict: choice.verdict, reason: typed,
                                          project: item.card.name, cycle: item.card.cycle)
    } else {
      state.actions?.decide(root: item.card.root, verdict: choice.verdict, reason: typed, lesson: nil)
    }
    reason = ""
  }

  private func advance(to step: String) {
    state.actions?.edit(item.card.root) { card in
      card.step = step
      card.stepIsProposed = false
      return true
    }
  }

  private func copyPrompt(playbook: Playbook, stage: PlaybookStage, lane: PlaybookLane) {
    let text = PlaybookPrompt.text(project: item.card.name, playbook: playbook, stage: stage, lane: lane,
                                   memory: state.memoryBase, rhythm: state.loopRhythm(item.card))
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
    copied = true
    Task {
      try? await Task.sleep(for: .seconds(2))
      copied = false
    }
  }
}

/// `.borderedProminent` ou `.bordered`, choisi par l’état (les deux styles n’ont pas le même type).
private struct ProminenceStyle: PrimitiveButtonStyle {
  let prominent: Bool

  func makeBody(configuration: Configuration) -> some View {
    if prominent {
      Button(configuration).buttonStyle(.borderedProminent)
    } else {
      Button(configuration).buttonStyle(.bordered)
    }
  }
}
