import Foundation

/// L’axe des heures de la frise du fil : de la première activité du jour à maintenant, en heures pleines, avec les
/// longs creux repliés en une coupure étroite. Sans cela, une demande à minuit écrasait l’après-midi dans le quart
/// droit de la frise (DESIGN_SPEC.md § 6, « Le fil »).
public struct ThreadScale: Equatable, Sendable {
  /// Un creux replié.
  public struct Fold: Equatable, Sendable {
    /// Les heures pleines que la coupure remplace.
    public var shown: DateInterval
    /// Le creux réel, de la dernière activité à la suivante.
    public var quiet: DateInterval

    public init(shown: DateInterval, quiet: DateInterval) {
      self.shown = shown
      self.quiet = quiet
    }
  }

  /// Ce que désigne une position sur la frise.
  public enum Reading: Equatable, Sendable {
    case time(Date)
    case fold(Fold)
  }

  public struct Tick: Equatable, Sendable {
    public var date: Date
    /// Faux pour l’heure qui précède une coupure, collée au libellé de l’heure qui la suit, et quand la place manque.
    public var labeled: Bool
  }

  /// Un creux de cette durée ou plus se replie : ni agent au travail, ni demande, ni séance.
  public static let minimumFold: TimeInterval = 3 * 3600

  public var range: DateInterval
  public var folds: [Fold]

  public init(range: DateInterval, folds: [Fold]) {
    self.range = range
    self.folds = folds
  }

  /// - Parameters:
  ///   - working: le travail des agents, tous projets confondus.
  ///   - moments: les évènements du fil (demandes, attentes, portes).
  ///   - plannedEnd: la fin prévue de la séance en cours : l’axe va jusque-là.
  public static func day(working: [DateInterval], seances: [DateInterval], moments: [Date], plannedEnd: Date?,
                         now: Date, calendar: Calendar) -> ThreadScale {
    let starts = moments + seances.map(\.start) + working.map(\.start)
    let earliest = min(starts.min() ?? now, now.addingTimeInterval(-3600))
    let latest = ([now, plannedEnd].compactMap { $0 } + seances.map(\.end)).max() ?? now
    let start = calendar.dateInterval(of: .hour, for: earliest)?.start ?? earliest
    // Une fin pile à l’heure (18 h) ne pousse pas l’axe d’une heure de plus.
    let onTheHour = calendar.dateComponents([.minute, .second], from: latest) == DateComponents(minute: 0, second: 0)
    var end = onTheHour ? latest : (calendar.dateInterval(of: .hour, for: latest)?.end ?? latest)
    if end.timeIntervalSince(start) < 4 * 3600 { end = start.addingTimeInterval(4 * 3600) }
    let range = DateInterval(start: start, end: end)

    // Les creux entre les activités, fusionnées.
    let busy = (working + seances + (moments + [now]).map { DateInterval(start: $0, duration: 0) })
      .sorted { $0.start < $1.start }
    var folds: [Fold] = []
    var reach = busy.first?.end ?? now
    for interval in busy.dropFirst() {
      if interval.start.timeIntervalSince(reach) >= minimumFold,
         let first = calendar.dateInterval(of: .hour, for: reach)?.end,
         let last = calendar.dateInterval(of: .hour, for: interval.start)?.start, last > first {
        folds.append(Fold(shown: DateInterval(start: first, end: last), quiet: DateInterval(start: reach, end: interval.start)))
      }
      reach = max(reach, interval.end)
    }
    return ThreadScale(range: range, folds: folds)
  }

  /// La coupure qui remplace cet instant (ses bords exclus : ce sont des heures montrées).
  public func fold(containing date: Date) -> Fold? {
    folds.first { $0.shown.start < date && date < $0.shown.end }
  }

  /// La durée montrée, coupures retirées.
  private var shownDuration: TimeInterval {
    range.duration - folds.reduce(0) { $0 + $1.shown.duration }
  }

  /// La position d’une date, de 0 à `width` ; une date dans une coupure tombe dans sa largeur.
  public func x(_ date: Date, width: Double, foldWidth: Double) -> Double {
    let available = max(0, width - Double(folds.count) * foldWidth)
    let shown = max(1, shownDuration)
    func run(_ from: Date, _ to: Date) -> Double { to.timeIntervalSince(from) / shown * available }
    var x = 0.0
    var cursor = range.start
    let date = min(max(date, range.start), range.end)
    for fold in folds {
      if date <= fold.shown.start { return x + run(cursor, date) }
      x += run(cursor, fold.shown.start)
      if date < fold.shown.end { return x + foldWidth * date.timeIntervalSince(fold.shown.start) / fold.shown.duration }
      x += foldWidth
      cursor = fold.shown.end
    }
    return min(width, x + run(cursor, date))
  }

  /// L’inverse de `x` : une heure, ou la coupure sous le pointeur.
  public func reading(atX position: Double, width: Double, foldWidth: Double) -> Reading {
    let available = max(0, width - Double(folds.count) * foldWidth)
    let shown = max(1, shownDuration)
    let position = min(max(0, position), width)
    var x = 0.0
    var cursor = range.start
    for fold in folds {
      let segment = fold.shown.start.timeIntervalSince(cursor) / shown * available
      if position <= x + segment {
        return .time(cursor.addingTimeInterval((position - x) / max(1, available) * shown))
      }
      x += segment
      if position < x + foldWidth { return .fold(fold) }
      x += foldWidth
      cursor = fold.shown.end
    }
    return .time(min(range.end, cursor.addingTimeInterval((position - x) / max(1, available) * shown)))
  }

  /// Les graduations horaires hors coupures, une heure sur deux au-delà de 10 h montrées ; chaque tronçon commence par
  /// une graduation libellée.
  public func ticks(width: Double, foldWidth: Double, calendar: Calendar) -> [Tick] {
    let hours = Int((shownDuration / 3600).rounded())
    let step = hours > 10 ? 2 : 1
    let available = max(0, width - Double(folds.count) * foldWidth)
    let every = DayAxis.labelStride(ticks: hours / step + 1, width: available)
    let bounds = [range.start] + folds.map(\.shown.end)
    let ends = folds.map(\.shown.start) + [range.end]
    var ticks: [Tick] = []
    for (from, to) in zip(bounds, ends) {
      var index = 0
      var hour = from
      while hour <= to {
        // L’heure qui précède une coupure se tait : le libellé d’après la touche presque.
        let beforeFold = hour == to && to != range.end
        ticks.append(Tick(date: hour, labeled: !beforeFold && index % every == 0))
        index += 1
        hour = hour.addingTimeInterval(Double(step) * 3600)
      }
      if let last = ticks.last?.date, last < to, to != range.end { ticks.append(Tick(date: to, labeled: false)) }
    }
    return ticks
  }
}
