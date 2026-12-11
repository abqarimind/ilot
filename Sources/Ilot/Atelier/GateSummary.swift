import IlotCore
import SwiftUI

/// La porte d’une étape : où en est le playbook, l’anneau, l’étape, son fichier et sa décision de sortie, puis les
/// gestes. Partagée par la fiche d’un projet et par le guide « Suivre un projet », qui la montre telle quelle.
struct GateSummary<Accessory: View, Decision: View, Actions: View>: View {
  let playbook: Playbook
  let stage: PlaybookStage
  let cycle: Int
  /// La voie suivie : dite dans l’en-tête si elle est courte.
  var lane: PlaybookLane = .full
  /// La santé de la boucle, sous l’anneau ; `nil` pour un projet sans rythme (et dans le guide).
  var health: LoopHealth? = nil
  @ViewBuilder var accessory: Accessory
  /// Sous la décision de sortie : qui décide, les verdicts (la fiche d’un projet).
  @ViewBuilder var decision: Decision
  @ViewBuilder var actions: Actions

  var body: some View {
    let number = (playbook.index(of: stage.id) ?? 0) + 1
    VStack(alignment: .leading, spacing: Space.l) {
      SectionHeader(title: "Prochaine porte",
                    detail: PlaybookText.gateDetail(playbook: playbook.title, number: number,
                                                    count: playbook.stages.count, cycle: cycle, lane: lane)) {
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
      if let health { LoopHealthLine(health: health) }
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
