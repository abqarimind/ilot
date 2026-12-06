import AppKit
import IlotCore
import SwiftUI

/// « Prochaine porte » : le seul repère à suivre sur un projet. L’étape en cours de son playbook, le fichier qu’elle
/// doit produire, la décision qui la ferme ; « Copier le prompt » pour la lancer dans Claude Code, puis la décision :
/// les verdicts déclarés par le playbook (avec un motif facultatif), ou le seul « Porte franchie ».
struct NextGateCard: View {
  let state: AtelierState
  let item: ProjectItem
  @State private var copied = false
  @State private var reason = ""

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
    let options = GateOptions(card: item.card, playbook: playbook, stage: stage, now: state.now,
                              calendar: state.calendar)
    return GateSummary(playbook: playbook, stage: stage, cycle: item.card.cycle) {
      Button {
        state.actions?.openPlaybook(playbook.id)
      } label: {
        Label("Playbook", systemImage: "book.closed")
      }
      .buttonStyle(.borderless)
      .help("Ouvrir le playbook « \(playbook.title) » pour le modifier")
    } decision: {
      decision(options)
    } actions: {
      Button {
        copyPrompt(playbook: playbook, stage: stage)
      } label: {
        Label(copied ? "Prompt copié" : "Copier le prompt", systemImage: copied ? "checkmark" : "doc.on.doc")
          .contentTransition(.symbolEffect(.replace))
      }
      // Un seul geste principal par carte : les verdicts, quand l’étape en déclare.
      .buttonStyle(ProminenceStyle(prominent: !options.asksVerdict))
      .help("Copie le prompt de l’étape, à coller dans une session Claude Code du projet")
      if !options.asksVerdict, let choice = options.choices.first {
        Button(choice.title) { decide(choice.verdict) }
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
              Button(choice.title) { decide(choice.verdict) }
                .buttonStyle(ProminenceStyle(prominent: index == 0))
                .help(choice.help)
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

  private func decide(_ verdict: Verdict) {
    let typed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
    state.actions?.decide(root: item.card.root, verdict: verdict, reason: typed.isEmpty ? nil : typed)
    reason = ""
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

/// La porte d’une étape : où en est le playbook, l’anneau, l’étape, son fichier et sa décision de sortie, puis les
/// gestes. Partagée par la fiche d’un projet et par le guide « Suivre un projet », qui la montre telle quelle.
struct GateSummary<Accessory: View, Decision: View, Actions: View>: View {
  let playbook: Playbook
  let stage: PlaybookStage
  let cycle: Int
  @ViewBuilder var accessory: Accessory
  /// Sous la décision de sortie : qui décide, les verdicts (la fiche d’un projet).
  @ViewBuilder var decision: Decision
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
      if stage.gate == .human {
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
      } else {
        Text(PlaybookText.noDecision)
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
      }
      decision
      HStack(spacing: Space.s) {
        actions
        Spacer(minLength: 0)
      }
    }
  }
}

extension GateSummary where Decision == EmptyView {
  /// Sans verdicts ni décideur : le guide « Suivre un projet » montre la porte telle quelle.
  init(playbook: Playbook, stage: PlaybookStage, cycle: Int, @ViewBuilder accessory: () -> Accessory,
       @ViewBuilder actions: () -> Actions) {
    self.init(playbook: playbook, stage: stage, cycle: cycle, accessory: accessory, decision: { EmptyView() },
              actions: actions)
  }
}
