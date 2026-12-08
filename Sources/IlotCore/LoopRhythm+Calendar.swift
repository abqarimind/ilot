import Foundation

/// Les dates d’un rythme. Une date du rythme est un jour (son début, dans le fuseau du calendrier donné) ; le
/// calendrier est toujours injecté, pour que les tests tiennent sur des dates fixes.
public extension LoopRhythm {
  /// Le premier jour du rythme le jour de `date` ou après.
  func occurrence(onOrAfter date: Date, calendar: Calendar) -> Date {
    let start = calendar.startOfDay(for: date)
    return days(from: start, step: 1, calendar: calendar).first { isOccurrence($0, calendar: calendar) } ?? start
  }

  /// La prochaine échéance d’un cycle commencé à `start` : le jour du rythme qui suit celui que le cycle a pris. Un
  /// cycle compte pour le jour du rythme le plus proche de son début (à égalité, le précédent) : commencé un peu en
  /// avance ou un peu en retard, il ne fait pas manquer l’échéance qu’il a remplie.
  func due(cycleStartedAt start: Date, calendar: Calendar) -> Date {
    let day = calendar.startOfDay(for: start)
    // Sans ancre, la semaine du rythme est celle du jour le plus proche du début : on le cherche chaque semaine.
    let slots: LoopRhythm = if case .biweekly(let weekday, nil) = self { .weekly(weekday: weekday) } else { self }
    let next = slots.occurrence(onOrAfter: day, calendar: calendar)
    let previous = slots.days(from: day, step: -1, calendar: calendar).first { slots.isOccurrence($0, calendar: calendar) }
    var slot = next
    if let previous, dayDistance(previous, day, calendar) <= dayDistance(day, next, calendar) { slot = previous }
    if case .biweekly(_, nil) = self { return calendar.date(byAdding: .day, value: 14, to: slot) ?? slot }
    let after = calendar.date(byAdding: .day, value: 1, to: slot) ?? slot
    return occurrence(onOrAfter: after, calendar: calendar)
  }

  /// La boucle s’est tue : pas une session dans son dossier depuis plus d’un rythme (un jour, une semaine, deux
  /// semaines, un mois), comptés en jours entiers. Aucune session connue : tue.
  func isSilent(since last: Date?, now: Date, calendar: Calendar) -> Bool {
    guard let last else { return true }
    let from = calendar.startOfDay(for: last)
    let limit: Date? = switch self {
    case .daily: calendar.date(byAdding: .day, value: 1, to: from)
    case .weekly: calendar.date(byAdding: .day, value: 7, to: from)
    case .biweekly: calendar.date(byAdding: .day, value: 14, to: from)
    case .monthly: calendar.date(byAdding: .month, value: 1, to: from)
    }
    return calendar.startOfDay(for: now) > (limit ?? from)
  }

  /// Le jour `day` (un début de jour) est-il un jour du rythme ?
  internal func isOccurrence(_ day: Date, calendar: Calendar) -> Bool {
    switch self {
    case .daily:
      return true
    case .weekly(let weekday):
      return calendar.component(.weekday, from: day) == weekday
    case .biweekly(let weekday, let anchor):
      guard calendar.component(.weekday, from: day) == weekday else { return false }
      guard let anchor else { return true }
      let first = LoopRhythm.weekly(weekday: weekday).occurrence(onOrAfter: anchor, calendar: calendar)
      return (dayDistance(first, day, calendar) % 14 + 14) % 14 == 0
    case .monthly(.day(let number)):
      return calendar.component(.day, from: day) == number
    case .monthly(.last):
      let tomorrow = calendar.date(byAdding: .day, value: 1, to: day) ?? day
      return calendar.component(.month, from: tomorrow) != calendar.component(.month, from: day)
    }
  }

  /// Les jours à partir de `start` (compris), vers l’avant ou vers l’arrière ; deux mois suffisent à tout rythme.
  private func days(from start: Date, step: Int, calendar: Calendar) -> [Date] {
    (0..<62).compactMap { calendar.date(byAdding: .day, value: $0 * step, to: start) }
  }
}

/// Jours entiers de `from` à `to`.
func dayDistance(_ from: Date, _ to: Date, _ calendar: Calendar) -> Int {
  calendar.dateComponents([.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: to)).day ?? 0
}
