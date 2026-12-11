import Foundation

/// Une ligne de la liste du fil : une séquence d’échanges sur un projet, une porte ou une limite.
public struct DayEpisode: Equatable, Sendable, Identifiable {
  public enum Kind: Equatable, Sendable {
    /// Des demandes et ce qui les a interrompues (autorisations, questions).
    case exchanges
    case gate(verdict: String, advanced: Bool)
    case limit
  }

  public var kind: Kind
  public var project: String?
  /// Les évènements de la séquence, dans l’ordre.
  public var events: [FeedEvent]
  public var start: Date
  /// La fin du dernier travail de l’agent, ou maintenant s’il travaille encore.
  public var end: Date

  public var id: String { (events.first?.id ?? "") + "·" + String(describing: kind) }

  /// Les demandes, dans l’ordre.
  public var exchanges: [FeedEvent] {
    events.filter { if case .prompt = $0.kind { true } else { false } }
  }

  public var worked: TimeInterval {
    exchanges.reduce(0) { total, event in
      if case .prompt(_, _, let worked, _) = event.kind { total + worked } else { total }
    }
  }

  /// L’agent travaille encore sur la dernière demande.
  public var ongoing: Bool {
    guard case .prompt(_, _, _, let ongoing) = exchanges.last?.kind else { return false }
    return ongoing
  }

  /// L’outil par lequel Claude Code pose une question : sa demande d’autorisation est une question.
  public static let questionTool = "AskUserQuestion"

  public var permissions: Int {
    events.count { if case .permission(let tool) = $0.kind { tool != Self.questionTool } else { false } }
  }

  public var questions: Int {
    events.count { $0.kind == .question || $0.kind == .permission(tool: Self.questionTool) }
  }

  /// La première demande tapée ; à défaut, la première commande ou le premier message de Claude Code.
  public var lead: FeedPrompt {
    let prompts = exchanges.map { event -> FeedPrompt in
      if case .prompt(let text, _, _, _) = event.kind { FeedPrompt.read(text) } else { .none }
    }
    return prompts.first(where: \.isRequest) ?? prompts.first { $0 != .none } ?? .none
  }

  /// La dernière réponse connue de l’agent, brute (voir `FeedOutcome`).
  public var outcome: String? {
    exchanges.last { $0.outcome != nil }?.outcome
  }
}

/// La liste du fil en séquences plutôt qu’en évènements (DESIGN_SPEC.md § 6, « Le fil »). Pur.
public enum DayEpisodes {
  /// Au-delà de ce silence entre la fin du travail de l’agent et l’évènement suivant, une nouvelle séquence commence.
  public static let pause: TimeInterval = 30 * 60

  /// Les séquences, la plus récente d’abord. Les séances n’y sont pas : la frise les montre.
  public static func group(_ events: [FeedEvent], now: Date) -> [DayEpisode] {
    var episodes: [DayEpisode] = []
    /// Indice de la séquence ouverte de chaque projet.
    var open: [String: Int] = [:]
    for event in events.sorted(by: { $0.at < $1.at }) {
      let project = event.project ?? ""
      switch event.kind {
      case .seanceStart, .seanceEnd:
        continue
      case .gate(let verdict, let advanced):
        episodes.append(DayEpisode(kind: .gate(verdict: verdict, advanced: advanced), project: event.project,
                                   events: [event], start: event.at, end: event.at))
        continue
      case .limit:
        // La limite coupe la séquence : ce qui suit est une reprise.
        open[project] = nil
        episodes.append(DayEpisode(kind: .limit, project: event.project, events: [event], start: event.at, end: event.at))
        continue
      case .prompt, .permission, .question:
        break
      }
      let reach = until(event, now: now)
      if let index = open[project], event.at.timeIntervalSince(episodes[index].end) <= pause {
        episodes[index].events.append(event)
        episodes[index].end = max(episodes[index].end, reach)
      } else {
        open[project] = episodes.count
        episodes.append(DayEpisode(kind: .exchanges, project: event.project, events: [event], start: event.at,
                                   end: reach))
      }
    }
    return episodes.sorted { $0.start > $1.start }
  }

  public enum Status: Equatable, Sendable {
    case working
    case waiting
    case done
  }

  /// L’état en direct d’un projet ne se lit que sur sa séquence la plus récente : les autres sont finies.
  public static func status(_ episode: DayEpisode, in episodes: [DayEpisode], lanes: [ProjectLane]) -> Status {
    guard episode.kind == .exchanges,
          episodes.first(where: { $0.kind == .exchanges && $0.project == episode.project })?.id == episode.id,
          let lane = lanes.first(where: { $0.key == episode.project }) else { return .done }
    return lane.workingNow ? .working : lane.waitingNow ? .waiting : .done
  }

  /// Jusqu’où va un évènement : la fin du travail qu’il a lancé, ou maintenant.
  private static func until(_ event: FeedEvent, now: Date) -> Date {
    guard case .prompt(_, _, let worked, let ongoing) = event.kind else { return event.at }
    return ongoing ? max(now, event.at) : event.at.addingTimeInterval(worked)
  }
}

extension ProjectLane {
  /// Le temps d’agents du projet sur la période.
  public var worked: TimeInterval {
    working.reduce(0) { $0 + $1.duration }
  }
}
