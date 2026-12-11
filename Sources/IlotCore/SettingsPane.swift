import Foundation

/// Les volets de la fenêtre « Réglages », dans l’ordre de sa barre latérale.
public enum SettingsPane: String, CaseIterable, Identifiable, Sendable {
  case general
  case hours
  case drift
  case playbooks
  case base
  case claudeCode
  case shortcuts

  public var id: String { rawValue }

  /// Titre de la ligne et de la fenêtre (le titre suit le volet affiché).
  public var title: String {
    switch self {
    case .general: "Général"
    case .hours: "Horaires"
    case .drift: "Dérive"
    case .playbooks: "Playbooks"
    case .base: "Base"
    case .claudeCode: "Claude Code"
    case .shortcuts: "Raccourcis"
    }
  }

  /// Symbole SF de la ligne.
  public var symbol: String {
    switch self {
    case .general: "gearshape"
    case .hours: "clock"
    case .drift: "hourglass"
    case .playbooks: "list.bullet.rectangle"
    case .base: "building.2"
    case .claudeCode: "terminal"
    case .shortcuts: "keyboard"
    }
  }

  /// Groupes de la barre latérale : ta journée, tes outils, l’aide-mémoire.
  public static let groups: [[SettingsPane]] = [
    [.general, .hours, .drift],
    [.playbooks, .base, .claudeCode],
    [.shortcuts],
  ]

  /// Le dernier volet regardé revient à l’ouverture ; un nom inconnu ramène à « Général ».
  public static func restored(_ raw: String?) -> SettingsPane {
    raw.flatMap(SettingsPane.init(rawValue:)) ?? .general
  }
}

/// Textes des réglages : espace fine insécable avant les unités.
public enum SettingsText {
  /// « 9 h », « 17 h 30 ».
  public static func clock(minutes: Int) -> String {
    let hour = minutes / 60
    let minute = minutes % 60
    return minute == 0 ? "\(hour)\u{202F}h" : "\(hour)\u{202F}h\u{202F}" + String(format: "%02d", minute)
  }

  /// « 45 s », « 2 min », « 2 min 15 s ».
  public static func grace(seconds: TimeInterval) -> String {
    let total = Int(seconds)
    if total < 60 { return "\(total)\u{202F}s" }
    let rest = total % 60
    return "\(total / 60)\u{202F}min" + (rest == 0 ? "" : " \(rest)\u{202F}s")
  }

  /// Minutes de travail prévues dans la semaine.
  public static func weeklyMinutes(_ hours: WorkHours) -> Int {
    hours.days.compactMap { $0 }.reduce(0) { $0 + max(0, $1.end - $1.start) }
  }
}

/// Pas et bornes des réglages : les horaires vont par demi-heure, le délai de dérive par quart de minute.
public enum SettingsBounds {
  /// Un jour coché sans horaire connu : de 9 h à 18 h.
  public static let defaultDay = DayHours(start: 9 * 60, end: 18 * 60)
  public static let hourStep = 30
  public static let graceStep: TimeInterval = 15
  public static let graceRange: ClosedRange<TimeInterval> = 15...(15 * 60)

  /// Le début avance ou recule d’un pas, entre minuit et une demi-heure avant la fin.
  public static func movingStart(_ hours: DayHours, by steps: Int) -> DayHours {
    let start = min(hours.end - hourStep, max(0, hours.start + steps * hourStep))
    return DayHours(start: start, end: hours.end)
  }

  /// La fin avance ou recule d’un pas, entre une demi-heure après le début et minuit.
  public static func movingEnd(_ hours: DayHours, by steps: Int) -> DayHours {
    let end = min(24 * 60, max(hours.start + hourStep, hours.end + steps * hourStep))
    return DayHours(start: hours.start, end: end)
  }

  public static func canMoveStart(_ hours: DayHours, by steps: Int) -> Bool {
    movingStart(hours, by: steps) != hours
  }

  public static func canMoveEnd(_ hours: DayHours, by steps: Int) -> Bool {
    movingEnd(hours, by: steps) != hours
  }

  /// Le délai avance ou recule d’un pas, dans ses bornes.
  public static func movingGrace(_ seconds: TimeInterval, by steps: Int) -> TimeInterval {
    min(graceRange.upperBound, max(graceRange.lowerBound, seconds + Double(steps) * graceStep))
  }
}
