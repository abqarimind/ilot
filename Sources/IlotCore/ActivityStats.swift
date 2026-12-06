import Foundation

/// Les trois chiffres de la carte « Séance terminée ».
public struct SeanceSummary: Equatable, Sendable {
  public var usefulWork: TimeInterval
  /// Nombre de reprises : demandes envoyées après un `stop` (ou `idle`), dans la période.
  public var resumes: Int
  public var drift: TimeInterval

  public init(usefulWork: TimeInterval, resumes: Int, drift: TimeInterval) {
    self.usefulWork = usefulWork
    self.resumes = resumes
    self.drift = drift
  }
}

/// Activité d’un projet (ou d’un client, selon la clé de regroupement) sur la période.
public struct ProjectStats: Equatable, Sendable {
  /// Le `cwd` des sessions, ou la clé donnée par `projectKey`.
  public var key: String
  /// Union des intervalles où au moins une session du projet travaille.
  public var agentTime: TimeInterval
  /// Demandes envoyées dans la période.
  public var prompts: Int
  /// Sessions actives dans la période.
  public var sessions: Int

  public init(key: String, agentTime: TimeInterval, prompts: Int, sessions: Int) {
    self.key = key
    self.agentTime = agentTime
    self.prompts = prompts
    self.sessions = sessions
  }
}

/// Statistiques d’une séance ou d’une journée, calculées uniquement à partir du journal (spec D5). Pur et sans état.
public struct ActivityStats: Equatable, Sendable {
  /// Période mesurée, arrêtée à `now`.
  public var period: DateInterval
  /// Temps de séance dans la période, veille exclue.
  public var seanceTime: TimeInterval
  /// Agents au travail : union des intervalles où au moins une session travaille (demande → stop, fin ou limite).
  public var agentsWorking: TimeInterval
  /// À toi : union des intervalles où au moins une session attend.
  public var yourTurn: TimeInterval
  /// Dérive, comme sur l’îlot : temps de séance où une session attend depuis plus que le délai de dérive, hors
  /// « Dans 10 min », pendant qu’une autre app que celles de travail est au premier plan.
  public var drift: TimeInterval
  /// Travail utile : temps de séance moins la dérive.
  public var usefulWork: TimeInterval
  /// Délais stop → demande suivante, par ordre croissant, pour les reprises tombées dans la période.
  public var resumeLatencies: [TimeInterval]
  /// Par projet, du plus de temps d’agents au moins.
  public var projects: [ProjectStats]

  public var resumes: Int { resumeLatencies.count }

  /// Latence de reprise : médiane des délais ; `nil` sans reprise.
  public var resumeLatency: TimeInterval? {
    guard !resumeLatencies.isEmpty else { return nil }
    let middle = resumeLatencies.count / 2
    if resumeLatencies.count % 2 == 1 { return resumeLatencies[middle] }
    return (resumeLatencies[middle - 1] + resumeLatencies[middle]) / 2
  }

  public var summary: SeanceSummary {
    SeanceSummary(usefulWork: usefulWork, resumes: resumes, drift: drift)
  }

  /// Une session sans nouvel enregistrement pendant 8 h ne compte plus (même règle que le tableau des sessions).
  public static let staleAfter: TimeInterval = 8 * 3600

  /// - Parameters:
  ///   - records: le journal, y compris un peu avant la période pour connaître l’état de chaque session à son début.
  ///   - seances: les séances (seules celles qui recoupent la période comptent).
  ///   - driftGrace: délai avant de parler de dérive (`Preferences.driftGrace`), comme sur l’îlot.
  ///   - projectKey: regroupe les `cwd` (par défaut, un projet par `cwd` ; l’Atelier peut passer la racine ou le client).
  public static func compute(records: [ActivityRecord], period: DateInterval, seances: [Seance], workApps: Set<String>,
                             driftGrace: TimeInterval = 0, now: Date,
                             projectKey: (String) -> String = { $0 }) -> ActivityStats {
    let end = max(period.start, min(period.end, now))
    let bound = IntervalSet.Span(start: period.start.timeIntervalSince1970, end: end.timeIntervalSince1970)
    let ordered = chronological(records)
    let sessions = SessionTimelines.build(ordered, bound: bound)

    let working = IntervalSet(spans: sessions.working.values.flatMap { $0 }).clipped(to: bound)
    let waiting = IntervalSet(spans: sessions.waiting.values.flatMap { $0 }).clipped(to: bound)
    let seanceSet = seanceSpans(seances, records: ordered, now: now, bound: bound)
    let drift = driftSpans(sessions, records: ordered, seanceSet: seanceSet, workApps: workApps, driftGrace: driftGrace,
                           bound: bound).total

    return ActivityStats(
      period: DateInterval(start: period.start, end: end),
      seanceTime: seanceSet.total,
      agentsWorking: working.total,
      yourTurn: waiting.total,
      drift: drift,
      usefulWork: seanceSet.total - drift,
      resumeLatencies: sessions.latencies.sorted(),
      projects: projects(sessions, bound: bound, key: projectKey))
  }

  /// Les sept jours (du lundi au dimanche) de la semaine de `day`.
  public static func week(containing day: Date, records: [ActivityRecord], seances: [Seance], workApps: Set<String>,
                          driftGrace: TimeInterval = 0, now: Date, calendar: Calendar = .autoupdatingCurrent,
                          projectKey: (String) -> String = { $0 }) -> [ActivityStats] {
    let today = calendar.startOfDay(for: day)
    guard let monday = calendar.date(byAdding: .day, value: -WorkHours.index(of: day, calendar: calendar), to: today)
    else { return [] }
    return (0..<7).compactMap { offset in
      guard let start = calendar.date(byAdding: .day, value: offset, to: monday),
            let next = calendar.date(byAdding: .day, value: 1, to: start)
      else { return nil }
      return compute(records: records, period: DateInterval(start: start, end: next), seances: seances,
                     workApps: workApps, driftGrace: driftGrace, now: now, projectKey: projectKey)
    }
  }

  /// Journal trié par horodatage, l’ordre du fichier départageant les égalités.
  static func chronological(_ records: [ActivityRecord]) -> [ActivityRecord] {
    records.enumerated()
      .sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }
      .map(\.element)
  }

  /// Intervalles où l’app au premier plan (enregistrements `front`) n’est pas une app de travail. Avant le premier
  /// enregistrement, l’app est inconnue : jamais de dérive. Un `front` sans app (l’app quitte) clôt l’intervalle.
  static func elsewhereSpans(_ records: [ActivityRecord], workApps: Set<String>, end: Double) -> IntervalSet {
    let fronts = records.filter { $0.kind == .front }
    var spans: [IntervalSet.Span] = []
    for (index, front) in fronts.enumerated() {
      guard let app = front.app, !workApps.contains(app) else { continue }
      let until = index + 1 < fronts.count ? fronts[index + 1].at.timeIntervalSince1970 : end
      spans.append(.init(start: front.at.timeIntervalSince1970, end: until))
    }
    return IntervalSet(spans: spans)
  }

  /// Veille : de chaque `sleep` au `wake` suivant (à la fin de la période s’il n’y en a pas).
  static func asleepSpans(_ records: [ActivityRecord], end: Double) -> IntervalSet {
    var spans: [IntervalSet.Span] = []
    var since: Double?
    for record in records {
      switch record.kind {
      case .sleep:
        if since == nil { since = record.at.timeIntervalSince1970 }
      case .wake:
        if let start = since { spans.append(.init(start: start, end: record.at.timeIntervalSince1970)) }
        since = nil
      default:
        break
      }
    }
    if let start = since { spans.append(.init(start: start, end: end)) }
    return IntervalSet(spans: spans)
  }

  /// Temps de séance dans la période, moins la veille.
  static func seanceSpans(_ seances: [Seance], records: [ActivityRecord], now: Date,
                          bound: IntervalSet.Span) -> IntervalSet {
    IntervalSet(spans: seances.map { seance in
      let span = seance.interval(now: now)
      return IntervalSet.Span(start: span.start.timeIntervalSince1970, end: span.end.timeIntervalSince1970)
    })
    .clipped(to: bound)
    .subtracting(asleepSpans(records, end: bound.end))
  }

  /// Dérive, avec les règles de l’îlot : une attente ne compte qu’après le délai de dérive, et pas pendant un
  /// « Dans 10 min » posé sur elle ; il faut aussi une autre app que celles de travail au premier plan, en séance.
  static func driftSpans(_ sessions: SessionTimelines, records: [ActivityRecord], seanceSet: IntervalSet,
                         workApps: Set<String>, driftGrace: TimeInterval, bound: IntervalSet.Span) -> IntervalSet {
    let late = sessions.waiting.flatMap { id, spans in
      let waits = IntervalSet(spans: spans.map { .init(start: $0.start + driftGrace, end: $0.end) })
      return waits.subtracting(IntervalSet(spans: sessions.snoozed[id, default: []])).spans
    }
    let elsewhere = elsewhereSpans(records, workApps: workApps, end: bound.end)
    return IntervalSet(spans: late).clipped(to: bound).intersection(elsewhere).intersection(seanceSet)
  }

  private static func projects(_ sessions: SessionTimelines, bound: IntervalSet.Span,
                               key: (String) -> String) -> [ProjectStats] {
    var groups: [String: [String]] = [:]
    for id in sessions.known {
      let active = sessions.touched.contains(id)
        || IntervalSet(spans: sessions.working[id, default: []] + sessions.waiting[id, default: []]).clipped(to: bound).total > 0
      guard active else { continue }
      groups[key(sessions.cwd[id] ?? ""), default: []].append(id)
    }
    return groups.map { name, ids in
      ProjectStats(
        key: name,
        agentTime: IntervalSet(spans: ids.flatMap { sessions.working[$0, default: []] }).clipped(to: bound).total,
        prompts: ids.reduce(0) { $0 + sessions.prompts[$1, default: 0] },
        sessions: ids.count)
    }
    .sorted { ($1.agentTime, $0.key) < ($0.agentTime, $1.key) }
  }
}

/// Phases de chaque session reconstruites depuis le journal.
struct SessionTimelines {
  struct Track {
    var last: Double
    var workingSince: Double?
    var waitingSince: Double?
    /// L’attente en cours vient d’un `stop`, d’un `idle` ou d’un `reset` (et non d’une autorisation ou d’une question).
    var finishedWait = false
    /// « Dans 10 min » posé sur l’attente en cours : depuis quand, jusqu’à quand.
    var snooze: (since: Double, until: Double)?
  }

  let bound: IntervalSet.Span
  var tracks: [String: Track] = [:]
  var working: [String: [IntervalSet.Span]] = [:]
  var waiting: [String: [IntervalSet.Span]] = [:]
  /// Part des attentes couverte par un « Dans 10 min » (jusqu’à sa fin ou la fin de l’attente).
  var snoozed: [String: [IntervalSet.Span]] = [:]
  var cwd: [String: String] = [:]
  var prompts: [String: Int] = [:]
  var touched: Set<String> = []
  var known: Set<String> = []
  var latencies: [TimeInterval] = []

  init(bound: IntervalSet.Span) {
    self.bound = bound
  }

  /// Rejoue le journal trié (hooks et « Dans 10 min ») et ferme ce qui reste ouvert à la fin de la période.
  static func build(_ ordered: [ActivityRecord], bound: IntervalSet.Span) -> SessionTimelines {
    var sessions = SessionTimelines(bound: bound)
    for record in ordered { sessions.apply(record) }
    sessions.finish(at: bound.end)
    return sessions
  }

  private func inBound(_ time: Double) -> Bool { time >= bound.start && time <= bound.end }

  mutating func apply(_ record: ActivityRecord) {
    guard let id = record.session else { return }
    let time = record.at.timeIntervalSince1970
    if record.kind == .snooze {
      // Ne vaut que pour l’attente en cours, comme sur l’îlot.
      guard var track = tracks[id], track.waitingSince != nil,
            let until = record.extra.flatMap(Double.init), until > time else { return }
      track.snooze = (time, until)
      tracks[id] = track
      return
    }
    guard record.kind.isHook else { return }
    var track = tracks[id] ?? Track(last: time)
    if time - track.last > ActivityStats.staleAfter {
      // Session muette trop longtemps : ce qui était ouvert s’arrête 8 h après son dernier signe.
      closeWorking(&track, id, at: track.last + ActivityStats.staleAfter)
      closeWaiting(&track, id, at: track.last + ActivityStats.staleAfter)
    }
    known.insert(id)
    if let path = record.cwd { cwd[id] = path }
    if inBound(time) { touched.insert(id) }

    switch record.kind {
    case .prompt:
      if let since = track.waitingSince, track.finishedWait, inBound(time) { latencies.append(time - since) }
      closeWaiting(&track, id, at: time)
      if track.workingSince == nil { track.workingSince = time }
      if inBound(time) { prompts[id, default: 0] += 1 }
    case .work:
      closeWaiting(&track, id, at: time)
      if track.workingSince == nil { track.workingSince = time }
    case .stop, .idle, .reset:
      closeWorking(&track, id, at: time)
      if track.waitingSince == nil { track.waitingSince = time }
      track.finishedWait = true
    case .permission, .question:
      closeWorking(&track, id, at: time)
      if track.waitingSince == nil {
        track.waitingSince = time
        track.finishedWait = false
      }
    case .limit, .end:
      closeWorking(&track, id, at: time)
      closeWaiting(&track, id, at: time)
    case .front, .seanceStart, .seanceEnd, .resume, .snooze, .look, .sleep, .wake, .gate:
      return
    }
    track.last = time
    tracks[id] = record.kind == .end ? nil : track
  }

  /// Ferme ce qui reste ouvert à la fin de la période (ou 8 h après le dernier signe, si c’est plus tôt).
  mutating func finish(at end: Double) {
    for (id, var track) in tracks {
      let until = min(end, track.last + ActivityStats.staleAfter)
      closeWorking(&track, id, at: until)
      closeWaiting(&track, id, at: until)
    }
    tracks = [:]
  }

  private mutating func closeWorking(_ track: inout Track, _ id: String, at time: Double) {
    guard let since = track.workingSince else { return }
    working[id, default: []].append(.init(start: since, end: time))
    track.workingSince = nil
  }

  private mutating func closeWaiting(_ track: inout Track, _ id: String, at time: Double) {
    guard let since = track.waitingSince else { return }
    waiting[id, default: []].append(.init(start: since, end: time))
    if let snooze = track.snooze {
      snoozed[id, default: []].append(.init(start: snooze.since, end: min(snooze.until, time)))
    }
    track.waitingSince = nil
    track.finishedWait = false
    track.snooze = nil
  }
}
