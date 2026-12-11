import Foundation

/// Ce que montre la frise du fil à un instant, pour la bulle du survol : la séance, la dérive, et chaque projet qui
/// travaillait ou attendait, avec la demande en cours.
public struct ThreadMoment: Equatable, Sendable {
  public enum State: Equatable, Sendable {
    case working(since: Date)
    case waiting(since: Date)
  }

  public struct Lane: Equatable, Sendable {
    public var key: String
    public var state: State
    /// La dernière demande du projet à cet instant.
    public var request: FeedPrompt
    /// Quand le projet attend : ce que l’agent a répondu en dernier (brut, voir `FeedOutcome`).
    public var outcome: String?

    public init(key: String, state: State, request: FeedPrompt, outcome: String?) {
      self.key = key
      self.state = state
      self.request = request
      self.outcome = outcome
    }
  }

  public var at: Date
  public var seance: DateInterval?
  public var drift: Bool
  /// Les projets au travail d’abord, puis ceux qui attendent ; dans l’ordre des couloirs.
  public var lanes: [Lane]

  /// Assez de place pour une seconde ligne par projet : la demande de ceux qui travaillent, toujours ; la réponse de
  /// ceux qui attendent, tant que la bulle reste courte.
  public func showsDetail(_ lane: Lane) -> Bool {
    if case .working = lane.state { return true }
    return lanes.count <= 3
  }

  public static func at(_ date: Date, timeline: DayTimeline, feed: [FeedEvent]) -> ThreadMoment {
    func covering(_ intervals: [DateInterval]) -> DateInterval? {
      intervals.first { $0.start <= date && date < $0.end }
    }
    var working: [Lane] = []
    var waiting: [Lane] = []
    for lane in timeline.lanes {
      let last = feed.last { event in
        guard event.project == lane.key, event.at <= date, case .prompt = event.kind else { return false }
        return true
      }
      let request: FeedPrompt = if case .prompt(let text, _, _, _) = last?.kind { .read(text) } else { .none }
      if let work = covering(lane.working) {
        working.append(Lane(key: lane.key, state: .working(since: work.start), request: request, outcome: nil))
      } else if let wait = covering(lane.waiting) {
        // Une réponse donnée plus tard ne se lit pas à cet instant.
        let answered = last?.answeredAt.map { $0 <= date } ?? false
        // Une autre session du projet a pu travailler depuis : l’attente se compte depuis ce travail, sinon la bulle
        // dirait « depuis 11 h 22 » à côté d’un travail fini à 14 h.
        let lastWork = lane.working.map(\.end).filter { $0 <= date }.max()
        let since = max(wait.start, lastWork ?? wait.start)
        waiting.append(Lane(key: lane.key, state: .waiting(since: since), request: request,
                            outcome: answered ? last?.outcome : nil))
      }
    }
    return ThreadMoment(at: date, seance: covering(timeline.seances), drift: covering(timeline.drift) != nil,
                        lanes: working + waiting)
  }
}
