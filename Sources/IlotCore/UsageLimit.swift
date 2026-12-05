import Foundation

/// Limite d’usage de l’abonnement, commune à toutes les sessions : ouverte par un `StopFailure` `rate_limit`.
public struct UsageLimit: Equatable, Sendable {
  /// Premier `StopFailure` de la limite.
  public var since: Date
  /// Heure de reprise annoncée ; `nil` si le message ne la donne pas lisiblement.
  public var resetAt: Date?
  /// Sessions arrêtées par la limite qui ont envoyé une demande depuis : un `Stop` normal de l’une d’elles prouve que
  /// la limite est levée.
  var probes: Set<String> = []

  public init(since: Date, resetAt: Date?) {
    self.since = since
    self.resetAt = resetAt
  }

  public static func == (lhs: UsageLimit, rhs: UsageLimit) -> Bool {
    lhs.since == rhs.since && lhs.resetAt == rhs.resetAt
  }
}

/// Fin d’une limite d’usage.
public struct LimitReset: Equatable, Sendable {
  public enum Cause: Equatable, Sendable {
    /// L’heure de reprise est passée.
    case time
    /// Claude Code a relancé une session (`quota_auto_resume_fired`).
    case autoResume
    /// Une demande envoyée pendant la limite s’est terminée normalement.
    case success
  }

  public var at: Date
  public var cause: Cause
  /// Sessions sorties de l’attente « limite », triées.
  public var sessions: [String]

  public init(at: Date, cause: Cause, sessions: [String]) {
    self.at = at
    self.cause = cause
    self.sessions = sessions
  }
}

/// Heure de reprise annoncée par Claude Code : « resets 2:20am », « resets 14:20 », « 2h20 »,
/// éventuellement précédée d’une date (« resets Dec 7, 9am ») et suivie d’un fuseau (« (Europe/Paris) »).
public enum ResetTime {
  /// Lit le premier texte qui donne une heure lisible.
  public static func parse(_ texts: [String?], after reference: Date, calendar: Calendar = .autoupdatingCurrent) -> Date? {
    for text in texts.compactMap({ $0 }) {
      if let date = parse(text, after: reference, calendar: calendar) { return date }
    }
    return nil
  }

  /// Prochaine occurrence de l’heure lue, strictement après `reference`, en heure locale (ou dans le fuseau indiqué entre
  /// parenthèses, s’il existe). `nil` si le texte ne donne aucune heure lisible, ou un fuseau qu’on ne sait pas lire
  /// (« (UTC) ») : mieux vaut une heure inconnue qu’une heure fausse.
  public static func parse(_ text: String, after reference: Date, calendar: Calendar = .autoupdatingCurrent) -> Date? {
    guard let clock = clock(in: text) else { return nil }
    var calendar = calendar
    switch zone(in: text) {
    case .none: break
    case .known(let zone): calendar.timeZone = zone
    case .unreadable: return nil
    }
    var components = DateComponents(hour: clock.hour, minute: clock.minute, second: 0)
    if let day = clock.day {
      components.month = day.month
      components.day = day.day
    }
    return calendar.nextDate(after: reference, matching: components, matchingPolicy: .nextTime)
  }

  private struct Clock {
    var hour: Int
    var minute: Int
    var day: (month: Int, day: Int)?
  }

  private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

  private static func clock(in text: String) -> Clock? {
    // « resets [Dec 7, ][at ]2:20am » ou « resets 14:20 ».
    let english = /resets?\s+(?:([A-Za-z]{3})[a-z]*\.?\s+(\d{1,2}),?\s+)?(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*([ap]m)?\b/
      .ignoresCase()
    if let match = text.firstMatch(of: english),
       let hour = Int(match.output.3) {
      let minute = match.output.4.flatMap { Int($0) }
      let meridiem = match.output.5.map { $0.lowercased() }
      if let clock = validated(hour: hour, minute: minute, meridiem: meridiem) {
        var result = clock
        if let name = match.output.1, let dayText = match.output.2, let day = Int(dayText),
           let month = months.firstIndex(of: name.lowercased()) {
          result.day = (month + 1, day)
        }
        return result
      }
    }
    // Forme française : « 2h20 », « 16 h 05 ».
    if let match = text.firstMatch(of: /(\d{1,2})\s?h\s?(\d{2})\b/),
       let hour = Int(match.output.1), let minute = Int(match.output.2) {
      return validated(hour: hour, minute: minute, meridiem: nil)
    }
    return nil
  }

  /// Sans « am » ni « pm », les minutes sont exigées : « resets 5 » ne dit rien.
  private static func validated(hour: Int, minute: Int?, meridiem: String?) -> Clock? {
    if meridiem == nil, minute == nil { return nil }
    let minute = minute ?? 0
    guard (0...59).contains(minute) else { return nil }
    switch meridiem {
    case "am":
      guard (1...12).contains(hour) else { return nil }
      return Clock(hour: hour == 12 ? 0 : hour, minute: minute)
    case "pm":
      guard (1...12).contains(hour) else { return nil }
      return Clock(hour: hour == 12 ? 12 : hour + 12, minute: minute)
    default:
      return (0...23).contains(hour) ? Clock(hour: hour, minute: minute) : nil
    }
  }

  private enum Zone {
    case none
    case known(TimeZone)
    case unreadable
  }

  /// Un mot seul entre parenthèses (« (Europe/Paris) », « (UTC) ») est un fuseau : seuls les fuseaux « Région/Ville »
  /// sont lus.
  private static func zone(in text: String) -> Zone {
    guard let match = text.firstMatch(of: /\(([A-Za-z0-9_+\-\/]+)\)/) else { return .none }
    let name = String(match.output.1)
    guard name.contains("/"), let zone = TimeZone(identifier: name) else { return .unreadable }
    return .known(zone)
  }
}
