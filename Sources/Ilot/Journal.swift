import Foundation
import IlotCore
import os

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "journal")

/// Journal durable côté app : les hooks (sans doublons à la relecture du lancement) et les gestes faits dans l’app.
/// Une écriture qui échoue est signalée une fois et n’arrête jamais l’îlot.
final class Journal {
  private var hooks: HookJournal
  private var failureLogged = false

  init(files: IlotFiles) {
    hooks = HookJournal(log: ActivityLog(directory: files.history), stateURL: files.state)
  }

  /// `replay` : relecture du spool au lancement (seul ce qui est plus récent que le repère est écrit).
  func record(hooks records: [ActivityRecord], replay: Bool) {
    guard !records.isEmpty else { return }
    do { try hooks.record(records, replay: replay) } catch { report(error) }
  }

  func record(_ kind: ActivityRecord.Kind, session: String? = nil, app: String? = nil, extra: String? = nil,
              at date: Date = Date()) {
    do {
      try hooks.recordApp(ActivityRecord(at: date, kind: kind, session: session, app: app, extra: extra))
    } catch {
      report(error)
    }
  }

  /// Une décision à la porte d’une étape.
  func record(gate decision: GateDecision, root: String) {
    do {
      try hooks.recordApp(GateRecord.record(decision, root: root))
    } catch {
      report(error)
    }
  }

  func records(in interval: DateInterval) -> [ActivityRecord] {
    hooks.log.records(in: interval)
  }

  private func report(_ error: any Error) {
    guard !failureLogged else { return }
    failureLogged = true
    log.error("Écriture du journal impossible : \(error.localizedDescription, privacy: .public)")
  }
}
