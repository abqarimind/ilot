import Foundation
import IlotCore

/// Ce que l’Atelier lit pour se remplir : journal, séances, réglages, fiches, découverte et sessions en direct.
/// Les mêmes calculs servent à la fenêtre et au banc de rendu.
nonisolated struct AtelierInputs {
  var now: Date
  var calendar: Calendar = .autoupdatingCurrent
  /// Journal du jour, avec les 8 h qui précèdent minuit (l’état des sessions au début de la journée).
  var dayRecords: [ActivityRecord]
  /// Journal de la semaine en cours, avec les 8 h qui précèdent lundi.
  var weekRecords: [ActivityRecord]
  /// Semaine affichée (lundi) et son journal, quand ce n’est pas la semaine en cours.
  var shownWeek: (start: Date, records: [ActivityRecord])?
  var seances: [Seance]
  var preferences: Preferences
  var cards: [ProjectCard]
  var discovered: [DiscoveredProject]
  /// Sessions de l’îlot (tableau en direct).
  var live: [Session]
  /// Dossier d’une session → clé de projet (sa racine, sinon le dossier lui-même).
  var projectKey: (String) -> String
  /// Racine d’un projet → le fichier de son étape en cours, s’il existe (lu sur le disque par `AtelierRefresh`).
  var stageFiles: [String: StageFile] = [:]
}

/// Tout ce que l’Atelier calcule à partir de ses entrées : fait hors de l’acteur principal, appliqué d’un bloc.
nonisolated struct AtelierSnapshot: Sendable {
  var now: Date
  var calendar: Calendar
  var preferences: Preferences
  var seance: Seance?
  /// Fin proposée d’une séance, si celle choisie est déjà passée.
  var proposedEnd: Date
  var workdayEnd: Date?
  var stats: ActivityStats?
  var timeline: DayTimeline?
  var feed: [FeedEvent]
  var episodes: [DayEpisode]
  var threadScale: ThreadScale?
  var waiting: [WaitingItem]
  var workingCount: Int
  var projects: [ProjectItem]
  var week: WeekData
  /// Le rapport du matin : calculé à part (il lit le journal depuis le dernier rapport), `nil` sans boucle.
  var morningReport: MorningReport?

  init(_ inputs: AtelierInputs) {
    let now = inputs.now
    let calendar = inputs.calendar
    let workApps = Set(inputs.preferences.workApps)
    let grace = inputs.preferences.driftGrace
    let key = inputs.projectKey
    self.now = now
    self.calendar = calendar
    preferences = inputs.preferences

    // Séance.
    seance = inputs.seances.last.flatMap { $0.isOpen ? $0 : nil }
    proposedEnd = inputs.preferences.workHours.proposedEnd(now: now, calendar: calendar)
    workdayEnd = inputs.preferences.workHours.hours(on: now, calendar: calendar).flatMap { hours in
      calendar.date(bySettingHour: hours.end / 60, minute: hours.end % 60, second: 0, of: now)
    }.flatMap { $0 > now ? $0 : nil }

    // Journée.
    let dayStart = calendar.startOfDay(for: now)
    let day = DateInterval(start: dayStart, end: calendar.date(byAdding: .day, value: 1, to: dayStart) ?? now)
    let todaysSeances = inputs.seances.filter { $0.interval(now: now).intersects(day) }
    stats = ActivityStats.compute(records: inputs.dayRecords, period: seance?.interval(now: now) ?? day,
                                  seances: todaysSeances, workApps: workApps, driftGrace: grace, now: now,
                                  projectKey: key)
    timeline = DayTimeline.compute(records: inputs.dayRecords, period: day, seances: todaysSeances,
                                   workApps: workApps, driftGrace: grace, now: now, projectKey: key)
    let feed = DayFeed.events(records: inputs.dayRecords, period: day, now: now, projectKey: key)
    self.feed = feed
    episodes = DayEpisodes.group(feed, now: now)
    let plannedEnd = seance?.plannedEnd
    threadScale = timeline.map { timeline in
      ThreadScale.day(working: timeline.lanes.flatMap(\.working), seances: timeline.seances, moments: feed.map(\.at),
                      plannedEnd: plannedEnd, now: now, calendar: calendar)
    }

    // En direct.
    let cardNames = Dictionary(inputs.cards.map { ($0.root, $0.name) }, uniquingKeysWith: { first, _ in first })
    func name(_ cwd: String) -> String {
      let root = key(cwd)
      return cardNames[root] ?? ProjectPaths.name(ofRoot: root)
    }
    waiting = inputs.live.compactMap { session in
      guard case .waiting(let reason, let since) = session.phase else { return nil }
      let summary = (session.lastAssistantMessage ?? session.lastPrompt).map {
        AtelierText.clip(firstSentence($0), 140)
      }
      return WaitingItem(id: session.id, project: name(session.cwd), since: since, reason: reason, summary: summary)
    }
    .sorted { ($0.reason.rawValue, $0.since) < ($1.reason.rawValue, $1.since) }
    workingCount = inputs.live.filter { if case .working = $0.phase { true } else { false } }.count

    // Projets.
    let weekStart = AtelierState.monday(of: now, calendar: calendar)
    let thisWeek = ActivityStats.compute(
      records: inputs.weekRecords,
      period: DateInterval(start: weekStart, end: calendar.date(byAdding: .day, value: 7, to: weekStart) ?? now),
      seances: inputs.seances, workApps: workApps, driftGrace: grace, now: now, projectKey: key)
    let weekByProject = Dictionary(thisWeek.projects.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    let found = Dictionary(inputs.discovered.map { ($0.root, $0) }, uniquingKeysWith: { first, _ in first })
    var lastRecord: [String: Date] = [:]
    for record in inputs.weekRecords where record.kind.isHook {
      guard let cwd = record.cwd else { continue }
      let root = key(cwd)
      lastRecord[root] = max(lastRecord[root] ?? record.at, record.at)
    }
    projects = inputs.cards.map { card in
      let sessions = inputs.live.filter { key($0.cwd) == card.root }
      let live: LiveState = if sessions.contains(where: { if case .working = $0.phase { true } else { false } }) {
        .working
      } else if sessions.contains(where: { if case .waiting = $0.phase { true } else { false } }) {
        .waiting
      } else {
        .idle
      }
      let dates = [found[card.root]?.lastActivity, lastRecord[card.root]].compactMap { $0 }
      return ProjectItem(card: card, sessions: found[card.root]?.sessions ?? [], lastActivity: dates.max(), live: live,
                         weekAgentTime: weekByProject[card.root]?.agentTime ?? 0,
                         weekPrompts: weekByProject[card.root]?.prompts ?? 0, stageFile: inputs.stageFiles[card.root])
    }

    // Semaine affichée.
    let shownStart = inputs.shownWeek?.start ?? weekStart
    let shownRecords = inputs.shownWeek?.records ?? inputs.weekRecords
    let days = ActivityStats.week(containing: shownStart, records: shownRecords, seances: inputs.seances,
                                  workApps: workApps, driftGrace: grace, now: now, calendar: calendar,
                                  projectKey: key)
    let planned = days.map { inputs.preferences.workHours.plannedDuration(on: $0.period.start, calendar: calendar) }
    let clients = Dictionary(inputs.cards.map { ($0.root, $0.client?.nilIfEmpty ?? "Sans client") },
                             uniquingKeysWith: { first, _ in first })
    // « Mon Agence » et « mon-agence » sont le même client : une seule ligne, à la première orthographe rencontrée.
    var byClient: [String: TimeInterval] = [:]
    var spelling: [String: String] = [:]
    for day in days {
      for project in day.projects where project.agentTime > 0 {
        let client = clients[project.key] ?? "Sans client"
        let clientKey = ProjectPaths.clientKey(client)
        if spelling[clientKey] == nil { spelling[clientKey] = client }
        byClient[clientKey, default: 0] += project.agentTime
      }
    }
    week = WeekData(start: shownStart, days: days, planned: planned,
                    byClient: byClient.map { (spelling[$0.key] ?? $0.key, $0.value) }.sorted { ($1.1, $0.0) < ($0.1, $1.0) })
  }
}

extension AtelierState {
  /// Calcule et applique sur place (banc de rendu).
  func apply(_ inputs: AtelierInputs) {
    apply(AtelierSnapshot(inputs))
  }

  /// Seules les valeurs qui changent sont écrites : une vue ne se redessine que si ce qu’elle lit a changé.
  func apply(_ snapshot: AtelierSnapshot) {
    set(\.now, snapshot.now)
    set(\.calendar, snapshot.calendar)
    set(\.preferences, snapshot.preferences)
    set(\.seance, snapshot.seance)
    if plannedEnd <= snapshot.now { plannedEnd = snapshot.proposedEnd }
    set(\.workdayEnd, snapshot.workdayEnd)
    set(\.stats, snapshot.stats)
    set(\.timeline, snapshot.timeline)
    set(\.feed, snapshot.feed)
    set(\.episodes, snapshot.episodes)
    set(\.threadScale, snapshot.threadScale)
    set(\.waiting, snapshot.waiting)
    set(\.workingCount, snapshot.workingCount)
    set(\.projects, snapshot.projects)
    set(\.week, snapshot.week)
    set(\.morningReport, snapshot.morningReport)
  }

  private func set<Value: Equatable>(_ keyPath: ReferenceWritableKeyPath<AtelierState, Value>, _ value: Value) {
    if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
  }

  nonisolated static func monday(of date: Date, calendar: Calendar) -> Date {
    let today = calendar.startOfDay(for: date)
    return calendar.date(byAdding: .day, value: -WorkHours.index(of: date, calendar: calendar), to: today) ?? today
  }
}

/// Première phrase d’un texte, sur sa première ligne.
nonisolated func firstSentence(_ text: String) -> String {
  let line = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
  guard let end = line.range(of: ". ") else { return line }
  return String(line[..<end.lowerBound]) + "."
}
