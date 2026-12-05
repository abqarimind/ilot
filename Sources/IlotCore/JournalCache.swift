import Foundation

/// Le journal relu jour par jour en gardant les jours passés : seul le fichier du jour, qui grandit encore, est relu.
public struct JournalCache: Sendable {
  /// Jours passés déjà lus (début du jour local → ses enregistrements).
  public private(set) var days: [Date: [ActivityRecord]] = [:]

  public init() {}

  /// Les enregistrements de `interval`, comme `ActivityLog.records(in:)`.
  public mutating func records(in interval: DateInterval, from log: ActivityLog, now: Date) -> [ActivityRecord] {
    let calendar = log.calendar
    // Hier reste relu : un évènement daté de 23 h 59 peut encore arriver juste après minuit.
    let today = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)) ?? calendar.startOfDay(for: now)
    var result: [ActivityRecord] = []
    var day = calendar.startOfDay(for: interval.start)
    while day <= interval.end {
      let records: [ActivityRecord]
      if day < today, let known = days[day] {
        records = known
      } else {
        records = log.records(on: day)
        if day < today { days[day] = records }
      }
      result += records.filter { interval.contains($0.at) }
      guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
      day = next
    }
    // Déjà dans l’ordre jour après jour ; le tri stable garde l’ordre du fichier à égalité.
    return result.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
  }

  /// Oublie les jours antérieurs à `start`.
  public mutating func forget(before start: Date) {
    days = days.filter { $0.key >= start }
  }
}

/// Ce que l’Atelier montre d’une session : son identité, sa phase et depuis quand. Contrairement à la session, ne
/// change pas à chaque évènement (outil lancé, heure du dernier évènement).
public struct SessionDigest: Equatable, Sendable {
  public enum Phase: Equatable, Sendable {
    case working
    case waiting(Session.Reason)
    case limited
  }

  public var id: String
  public var phase: Phase
  public var since: Date

  public init(_ session: Session) {
    id = session.id
    since = session.since
    phase = switch session.phase {
    case .working: .working
    case .waiting(let reason, _): .waiting(reason)
    case .limited: .limited
    }
  }
}
