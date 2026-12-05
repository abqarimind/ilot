import Foundation
import IlotCore
import Observation
import os

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "séance")

/// Séances : historique persistant (`seances.json`), début et fin journalisés, bilan de fin.
/// L’îlot passe par `AppModel` (qui gère l’affichage) ; l’Atelier lit `history` et `current`.
@Observable final class SeanceController {
  private(set) var history: SeanceHistory

  var current: Seance? { history.current }

  @ObservationIgnored var preferences: Preferences
  @ObservationIgnored private let url: URL
  @ObservationIgnored private let journal: Journal

  init(files: IlotFiles, journal: Journal, preferences: Preferences) {
    url = files.seances
    self.journal = journal
    self.preferences = preferences
    do {
      history = try SeanceHistory.load(from: url)
    } catch {
      // Fichier illisible : mis de côté plutôt qu’écrasé à la prochaine écriture.
      IlotFiles.moveAside(url)
      log.error("seances.json illisible, mis de côté : \(error.localizedDescription, privacy: .public)")
      history = SeanceHistory()
    }
  }

  /// Fin proposée : la fin du jour en cours si elle est à venir, sinon maintenant + 2 h.
  func proposedEnd(now: Date = Date()) -> Date {
    preferences.workHours.proposedEnd(now: now)
  }

  /// Une séance encore ouverte est d’abord terminée par `end` (cause `nouvelle`) : sa fin est journalisée.
  func start(until plannedEnd: Date?, now: Date = Date()) {
    if current != nil { end(at: now, reason: "nouvelle") }
    history.start(at: now, until: plannedEnd ?? proposedEnd(now: now))
    save()
    if let seance = current {
      journal.record(.seanceStart, extra: ActivityRecord.timestamp(seance.plannedEnd), at: now)
    }
  }

  /// `reason` : `fermer`, `delai`, `raccourci`, `atelier`, `nouvelle` (consigné dans le journal).
  func end(at date: Date, reason: String) {
    guard current != nil else { return }
    history.end(at: date)
    save()
    journal.record(.seanceEnd, extra: reason, at: date)
  }

  func extend(now: Date = Date(), minutes: Int = 30) {
    history.extend(now: now, by: TimeInterval(minutes * 60))
    save()
  }

  func due(now: Date, cardShown: Bool) -> SeanceHistory.Due {
    history.due(now: now, cardShown: cardShown)
  }

  /// Les trois chiffres de la séance en cours, tirés du journal.
  func summary(now: Date = Date()) -> SeanceSummary {
    guard let seance = current else { return SeanceSummary(usefulWork: 0, resumes: 0, drift: 0) }
    let period = seance.interval(now: now)
    // Un peu d’avant la séance : l’état des sessions à son début.
    let records = journal.records(in: DateInterval(start: period.start.addingTimeInterval(-ActivityStats.staleAfter), end: now))
    return ActivityStats.compute(records: records, period: period, seances: [seance], workApps: Set(preferences.workApps),
                                 driftGrace: preferences.driftGrace, now: now).summary
  }

  private func save() {
    do {
      try history.save(to: url)
    } catch {
      log.error("Écriture de seances.json impossible : \(error.localizedDescription, privacy: .public)")
    }
  }
}
