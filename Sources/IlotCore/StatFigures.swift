import Foundation

/// Un chiffre de la bande d’« Aujourd’hui » ou de « Semaine » : un libellé, une valeur, une légende qui dit d’où elle
/// vient. Sans mesure possible, pas de valeur : la vue affiche un tiret, jamais un zéro inventé.
public struct StatFigure: Equatable, Sendable {
  /// Une pastille à côté du libellé : des agents travaillent, ou de la dérive à regarder.
  public enum Mark: Equatable, Sendable {
    case none
    case working
    case waiting
  }

  public var label: String
  public var value: String?
  public var caption: String
  public var mark: Mark

  public init(label: String, value: String?, caption: String, mark: Mark = .none) {
    self.label = label
    self.value = value
    self.caption = caption
    self.mark = mark
  }
}

public enum StatFigures {
  /// Seuil au-delà duquel la dérive mérite une pastille.
  static let driftMark: TimeInterval = 60

  /// Aujourd’hui : travail utile, agents au travail, latence de reprise, dérive.
  public static func today(_ stats: ActivityStats?, working: Int) -> [StatFigure] {
    let seance = stats?.seanceTime ?? 0
    let inSeance = seance > 0
    let drift = stats?.drift ?? 0
    let prompts = stats?.projects.reduce(0) { $0 + $1.prompts } ?? 0
    let projects = stats?.projects.count ?? 0
    let agentsCaption = prompts > 0 || projects > 0
      ? count(prompts, "demande", "demandes") + " · " + count(projects, "projet", "projets")
      : "aucune demande"
    return [
      StatFigure(label: "Travail utile",
                 value: inSeance ? duration(stats?.usefulWork ?? 0) : nil,
                 caption: inSeance ? "sur " + duration(seance) + " de séance" : "pas de séance aujourd’hui"),
      StatFigure(label: "Agents au travail", value: duration(stats?.agentsWorking ?? 0), caption: agentsCaption,
                 mark: working > 0 ? .working : .none),
      StatFigure(label: "Latence de reprise", value: stats?.resumeLatency.map(duration),
                 caption: resumes(stats?.resumes ?? 0)),
      StatFigure(label: "Dérive", value: inSeance ? duration(drift) : nil,
                 caption: inSeance ? "ailleurs pendant une attente" : "mesurée pendant une séance",
                 mark: inSeance && drift >= driftMark ? .waiting : .none),
    ]
  }

  /// Semaine : séances face aux heures souhaitées, agents au travail, dérive, latence de reprise.
  public static func week(days: [ActivityStats], planned: [TimeInterval]) -> [StatFigure] {
    let seance = days.reduce(0) { $0 + $1.seanceTime }
    let wanted = planned.reduce(0, +)
    let agents = days.reduce(0) { $0 + $1.agentsWorking }
    let drift = days.reduce(0) { $0 + $1.drift }
    let prompts = days.reduce(0) { $0 + $1.projects.reduce(0) { $0 + $1.prompts } }
    let latencies = days.flatMap(\.resumeLatencies).sorted()
    return [
      StatFigure(label: "Séances", value: seance > 0 ? duration(seance) : nil,
                 caption: wanted > 0 ? "pour " + duration(wanted) + " souhaitées" : "aucune heure souhaitée"),
      StatFigure(label: "Agents au travail", value: duration(agents),
                 caption: prompts > 0 ? count(prompts, "demande", "demandes") : "aucune demande"),
      StatFigure(label: "Dérive", value: seance > 0 ? duration(drift) : nil,
                 caption: seance > 0 ? percent(drift, of: seance) + " du temps de séance" : "mesurée pendant une séance",
                 mark: drift >= driftMark ? .waiting : .none),
      StatFigure(label: "Latence de reprise", value: median(latencies).map(duration), caption: resumes(latencies.count)),
    ]
  }

  private static func duration(_ seconds: TimeInterval) -> String {
    IslandText.duration(seconds: seconds)
  }

  private static func count(_ value: Int, _ one: String, _ many: String) -> String {
    "\(value) " + (value == 1 ? one : many)
  }

  private static func resumes(_ count: Int) -> String {
    switch count {
    case 0: "aucune reprise"
    case 1: "sur 1 reprise"
    default: "médiane sur \(count) reprises"
    }
  }

  private static func percent(_ part: TimeInterval, of total: TimeInterval) -> String {
    "\(Int((part / total * 100).rounded()))\u{202F}%"
  }

  static func median(_ sorted: [TimeInterval]) -> TimeInterval? {
    guard !sorted.isEmpty else { return nil }
    let middle = sorted.count / 2
    return sorted.count % 2 == 1 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2
  }
}
