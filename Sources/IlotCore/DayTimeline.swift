import Foundation

/// Une ligne du « fil » en couloirs : un projet, ses agents au travail et ses attentes.
public struct ProjectLane: Equatable, Sendable {
  /// Clé du projet (racine, ou ce que donne `projectKey`).
  public var key: String
  /// Union des intervalles où au moins une session du projet travaille.
  public var working: [DateInterval]
  /// Union des intervalles où au moins une session du projet t’attend.
  public var waiting: [DateInterval]
  /// À la fin de la période, une session du projet travaille encore.
  public var workingNow: Bool
  /// À la fin de la période, une session du projet t’attend encore.
  public var waitingNow: Bool

  public init(key: String, working: [DateInterval], waiting: [DateInterval], workingNow: Bool, waitingNow: Bool) {
    self.key = key
    self.working = working
    self.waiting = waiting
    self.workingNow = workingNow
    self.waitingNow = waitingNow
  }
}

/// La journée en couloirs (une ligne par projet), avec les séances et la dérive. Mêmes règles que `ActivityStats`.
public struct DayTimeline: Equatable, Sendable {
  /// Période mesurée, arrêtée à `now`.
  public var period: DateInterval
  /// Dans l’ordre de la première activité de la période.
  public var lanes: [ProjectLane]
  /// Séances, veille exclue.
  public var seances: [DateInterval]
  /// Dérive, comme dans `ActivityStats` (délai de dérive, « Dans 10 min », veille exclus).
  public var drift: [DateInterval]

  public init(period: DateInterval, lanes: [ProjectLane], seances: [DateInterval], drift: [DateInterval]) {
    self.period = period
    self.lanes = lanes
    self.seances = seances
    self.drift = drift
  }

  public var isEmpty: Bool { lanes.isEmpty && seances.isEmpty }

  /// - Parameters:
  ///   - records: le journal, y compris un peu avant la période pour l’état des sessions à son début.
  ///   - driftGrace: délai avant de parler de dérive, comme pour `ActivityStats`.
  public static func compute(records: [ActivityRecord], period: DateInterval, seances: [Seance], workApps: Set<String>,
                             driftGrace: TimeInterval = 0, now: Date,
                             projectKey: (String) -> String = { $0 }) -> DayTimeline {
    let end = max(period.start, min(period.end, now))
    let bound = IntervalSet.Span(start: period.start.timeIntervalSince1970, end: end.timeIntervalSince1970)
    let ordered = ActivityStats.chronological(records)

    var sessions = SessionTimelines(bound: bound)
    for record in ordered { sessions.apply(record) }
    // Ce qui est encore ouvert à la fin de la période, sauf une session muette depuis plus de 8 h.
    let live = sessions.tracks.filter { bound.end - $0.value.last <= ActivityStats.staleAfter }
    let workingNow = Set(live.filter { $0.value.workingSince != nil }.keys)
    let waitingNow = Set(live.filter { $0.value.waitingSince != nil }.keys)
    sessions.finish(at: bound.end)

    var groups: [String: [String]] = [:]
    var first: [String: Double] = [:]
    for id in sessions.known {
      let working = IntervalSet(spans: sessions.working[id, default: []]).clipped(to: bound)
      let waiting = IntervalSet(spans: sessions.waiting[id, default: []]).clipped(to: bound)
      let starts = (working.spans + waiting.spans).map(\.start)
      guard let start = starts.min() else { continue }
      let key = projectKey(sessions.cwd[id] ?? "")
      groups[key, default: []].append(id)
      first[key] = min(first[key] ?? start, start)
    }
    let lanes = groups.map { key, ids in
      ProjectLane(
        key: key,
        working: intervals(IntervalSet(spans: ids.flatMap { sessions.working[$0, default: []] }).clipped(to: bound)),
        waiting: intervals(IntervalSet(spans: ids.flatMap { sessions.waiting[$0, default: []] }).clipped(to: bound)),
        workingNow: ids.contains(where: workingNow.contains),
        waitingNow: ids.contains(where: waitingNow.contains))
    }
    .sorted { (first[$0.key] ?? 0, $0.key) < (first[$1.key] ?? 0, $1.key) }

    // Mêmes séances (veille exclue) et même dérive que les statistiques.
    let seanceSet = ActivityStats.seanceSpans(seances, records: ordered, now: now, bound: bound)
    let drift = ActivityStats.driftSpans(sessions, records: ordered, seanceSet: seanceSet, workApps: workApps,
                                         driftGrace: driftGrace, bound: bound)

    return DayTimeline(period: DateInterval(start: period.start, end: end), lanes: lanes,
                       seances: intervals(seanceSet), drift: intervals(drift))
  }

  private static func intervals(_ set: IntervalSet) -> [DateInterval] {
    set.spans.map { DateInterval(start: Date(timeIntervalSince1970: $0.start), end: Date(timeIntervalSince1970: $0.end)) }
  }
}
