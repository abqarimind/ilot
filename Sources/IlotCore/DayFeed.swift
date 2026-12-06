import Foundation

/// Un évènement lisible du « fil » de la journée.
public struct FeedEvent: Equatable, Sendable, Identifiable {
  public enum Kind: Equatable, Sendable {
    /// Une demande. `first` : la première connue de la session ; `worked` : le travail de l’agent jusqu’à la demande
    /// suivante (ou maintenant) ; `ongoing` : l’agent y travaille encore.
    case prompt(text: String?, first: Bool, worked: TimeInterval, ongoing: Bool)
    case permission(tool: String?)
    case question
    case limit
    case seanceStart(until: Date?)
    case seanceEnd
    /// Une décision à la porte d’une étape (le projet est dans `project`).
    case gate(verdict: String, advanced: Bool)
  }

  public var at: Date
  /// Clé du projet ; `nil` pour un évènement de séance.
  public var project: String?
  public var session: String?
  public var kind: Kind
  /// Pour une demande : le début de la dernière réponse de l’agent (brut, souvent en Markdown ; voir `FeedOutcome`).
  public var outcome: String?
  /// L’heure de cette réponse.
  public var answeredAt: Date?

  public init(at: Date, project: String?, session: String?, kind: Kind, outcome: String? = nil,
              answeredAt: Date? = nil) {
    self.at = at
    self.project = project
    self.session = session
    self.kind = kind
    self.outcome = outcome
    self.answeredAt = answeredAt
  }

  public var id: String {
    let tag = switch kind {
    case .prompt: "p"
    case .permission: "a"
    case .question: "q"
    case .limit: "l"
    case .seanceStart: "s"
    case .seanceEnd: "e"
    case .gate: "g"
    }
    return ActivityRecord.timestamp(at) + tag + (session ?? project ?? "")
  }
}

/// La journée racontée à partir du journal (spec E2, « Le fil »). Pur.
public enum DayFeed {
  /// Évènements de la période, dans l’ordre chronologique. Les enregistrements d’avant la période servent à savoir
  /// si une demande est la première de sa session.
  public static func events(records: [ActivityRecord], period: DateInterval, now: Date,
                            projectKey: (String) -> String = { $0 }) -> [FeedEvent] {
    let ordered = records.enumerated()
      .sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }
      .map(\.element)
    let end = min(period.end, now)

    struct Track {
      var cwd: String?
      var last: Date
      var workingSince: Date?
      /// Indice dans `events` de la dernière demande de la session.
      var request: Int?
    }
    var tracks: [String: Track] = [:]
    var events: [FeedEvent] = []
    var worked: [Int: TimeInterval] = [:]

    func inPeriod(_ date: Date) -> Bool { date >= period.start && date <= end }

    func stopWorking(_ track: inout Track, at date: Date) {
      guard let since = track.workingSince else { return }
      if let request = track.request { worked[request, default: 0] += max(0, date.timeIntervalSince(since)) }
      track.workingSince = nil
    }

    for record in ordered {
      switch record.kind {
      case .seanceStart:
        guard inPeriod(record.at) else { continue }
        let until = record.extra.flatMap(Double.init).map { Date(timeIntervalSince1970: $0) }
        events.append(FeedEvent(at: record.at, project: nil, session: nil, kind: .seanceStart(until: until)))
        continue
      case .seanceEnd:
        guard inPeriod(record.at) else { continue }
        events.append(FeedEvent(at: record.at, project: nil, session: nil, kind: .seanceEnd))
        continue
      case .gate:
        // Le motif reste sur la fiche : le fil ne dit que le verdict et le projet.
        guard inPeriod(record.at), let decision = GateRecord.decision(record) else { continue }
        events.append(FeedEvent(at: record.at, project: record.cwd.map(projectKey), session: nil,
                                kind: .gate(verdict: decision.verdict, advanced: decision.advanced)))
        continue
      case .front, .resume, .snooze, .look, .sleep, .wake:
        continue
      case .prompt, .stop, .permission, .question, .idle, .limit, .end, .work, .reset:
        break
      }
      guard let id = record.session, record.at <= end else { continue }
      let known = tracks[id] != nil
      var track = tracks[id] ?? Track(last: record.at)
      if record.at.timeIntervalSince(track.last) > ActivityStats.staleAfter {
        stopWorking(&track, at: track.last.addingTimeInterval(ActivityStats.staleAfter))
      }
      if let cwd = record.cwd { track.cwd = cwd }
      let project = track.cwd.map(projectKey)
      func add(_ kind: FeedEvent.Kind) -> Int? {
        guard inPeriod(record.at) else { return nil }
        events.append(FeedEvent(at: record.at, project: project, session: id, kind: kind))
        return events.count - 1
      }
      switch record.kind {
      case .prompt:
        stopWorking(&track, at: record.at)
        track.request = add(.prompt(text: record.text, first: !known, worked: 0, ongoing: false))
        track.workingSince = record.at
      case .work:
        if track.workingSince == nil { track.workingSince = record.at }
      case .stop:
        stopWorking(&track, at: record.at)
        if let request = track.request, let text = record.text {
          events[request].outcome = text
          events[request].answeredAt = record.at
        }
      case .idle, .reset:
        stopWorking(&track, at: record.at)
      case .permission:
        stopWorking(&track, at: record.at)
        _ = add(.permission(tool: record.extra))
      case .question:
        stopWorking(&track, at: record.at)
        _ = add(.question)
      case .limit:
        stopWorking(&track, at: record.at)
        _ = add(.limit)
      case .end:
        stopWorking(&track, at: record.at)
        track.request = nil
      default:
        break
      }
      track.last = record.at
      tracks[id] = track
    }

    // Les sessions qui travaillent encore : jusqu’à maintenant, ou 8 h après leur dernier signe.
    var ongoing: Set<Int> = []
    for (_, var track) in tracks where track.workingSince != nil {
      let request = track.request
      let silent = end.timeIntervalSince(track.last) > ActivityStats.staleAfter
      stopWorking(&track, at: silent ? track.last.addingTimeInterval(ActivityStats.staleAfter) : end)
      if let request, !silent { ongoing.insert(request) }
    }
    // Un évènement compte pour le projet où sa session finit, comme son couloir (`DayTimeline`).
    for index in events.indices {
      guard let id = events[index].session, let cwd = tracks[id]?.cwd else { continue }
      events[index].project = projectKey(cwd)
    }
    for index in events.indices {
      guard case .prompt(let text, let first, _, _) = events[index].kind else { continue }
      events[index].kind = .prompt(text: text, first: first, worked: worked[index, default: 0],
                                   ongoing: ongoing.contains(index))
    }
    return events
  }
}
