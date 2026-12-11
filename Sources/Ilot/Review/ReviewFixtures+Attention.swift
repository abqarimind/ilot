#if DEBUG
import Foundation
import IlotCore

/// « Ce qui t’attend » et le rapport du matin inventés : la journée ordinaire, la relecture de la revue Lune déposée
/// hier soir (une porte hors boucle), et, avec les boucles, le rapport calculé par IlotCore depuis hier matin.
extension ReviewFixtures {
  private static var yesterday: Date { calendar.date(byAdding: .day, value: -1, to: today)! }

  /// La relecture de la revue Lune attend sa décision depuis hier, 18 h 40.
  static var attentionStageFiles: [String: StageFile] {
    [lune: StageFile(name: "relecture-edition.md", modified: at(yesterday, 18, 40))]
  }

  /// Sans boucle : les deux sessions et la porte de la revue Lune.
  static func attentionInputs() -> AtelierInputs {
    var inputs = inputs()
    inputs.stageFiles = attentionStageFiles
    return inputs
  }

  /// Avec les boucles : sessions, portes (la lettre, la revue de presse, la revue Lune) et la veille en retard.
  static func attentionLoopInputs() -> AtelierInputs {
    var inputs = loopInputs()
    inputs.stageFiles.merge(attentionStageFiles) { $1 }
    return inputs
  }

  /// Une session de la revue de presse ce matin : le rapport la raconte.
  private static var reportRecords: [ActivityRecord] {
    [ActivityRecord(at: at(today, 10, 20), kind: .prompt, session: "r", cwd: revue, text: "Rassemble la semaine"),
     ActivityRecord(at: at(today, 10, 55), kind: .stop, session: "r", cwd: revue)]
  }

  /// Le rapport du matin, tel qu’IlotCore le calcule pour ces boucles, depuis hier 9 h.
  static func morningReport(_ state: AtelierState) -> MorningReport? {
    MorningReport.make(projects: state.projects.map(state.signals), records: reportRecords,
                       since: at(yesterday, 9, 0), now: now, calendar: calendar,
                       blockedDelay: Preferences.defaultBlockedDelay)
  }
}
#endif
