import Foundation

/// Textes de l’Atelier, en français soigné : apostrophe typographique, espace fine insécable avant les unités.
public enum AtelierText {
  /// Une ligne du fil, en trois morceaux pour la mise en page.
  public struct FeedLine: Equatable, Sendable {
    /// « 10 h 42 ».
    public var time: String
    /// « tu as relancé “Ajoute l’export…” ».
    public var text: String
    /// « l’agent a travaillé 6 min », l’outil d’une autorisation, ou rien.
    public var detail: String?
  }

  /// Longueur d’une demande citée dans le fil.
  public static let quoteLimit = 48

  public static func feedLine(_ event: FeedEvent, calendar: Calendar = .autoupdatingCurrent) -> FeedLine {
    let time = IslandText.clock(event.at, calendar: calendar)
    switch event.kind {
    case .prompt(let text, let first, let worked, let ongoing):
      let verb = first ? "tu as lancé" : "tu as relancé"
      let what = text.map { "“" + clip($0, quoteLimit) + "”" } ?? (first ? "une demande" : "l’agent")
      let detail: String? = if ongoing {
        "l’agent travaille"
      } else if worked >= 60 {
        "l’agent a travaillé " + IslandText.duration(seconds: worked)
      } else if worked > 0 {
        "l’agent a travaillé moins d’une minute"
      } else {
        nil
      }
      return FeedLine(time: time, text: verb + " " + what, detail: detail)
    case .permission(let tool):
      return FeedLine(time: time, text: "l’agent demande une autorisation", detail: tool)
    case .question:
      return FeedLine(time: time, text: "l’agent te pose une question", detail: nil)
    case .limit:
      return FeedLine(time: time, text: "limite d’usage atteinte", detail: nil)
    case .seanceStart(let until):
      let text = until.map { "séance démarrée, jusqu’à " + IslandText.clock($0, calendar: calendar) } ?? "séance démarrée"
      return FeedLine(time: time, text: text, detail: nil)
    case .seanceEnd:
      return FeedLine(time: time, text: "séance terminée", detail: nil)
    case .gate(let verdict, _):
      return FeedLine(time: time, text: PlaybookText.feed(verdict: verdict), detail: nil)
    }
  }

  /// Coupe sur un mot, avec « … ».
  public static func clip(_ text: String, _ limit: Int) -> String {
    let flat = text.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
    guard flat.count > limit else { return flat }
    var head = String(flat.prefix(limit))
    let next = flat[flat.index(flat.startIndex, offsetBy: limit)]
    if !next.isWhitespace, let space = head.lastIndex(of: " ") { head = String(head[..<space]) }
    return head.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:.")) + "…"
  }

  static let weekdays = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
  static let months = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre",
                       "octobre", "novembre", "décembre"]

  public static func weekday(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    weekdays[(calendar.component(.weekday, from: date) - 1) % 7]
  }

  /// « lun. », « mar. »…
  public static func weekdayShort(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    String(weekday(date, calendar: calendar).prefix(3)) + "."
  }

  /// « 17 novembre ».
  public static func dayMonth(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.day, .month], from: date)
    return "\(parts.day ?? 1) " + months[((parts.month ?? 1) - 1) % 12]
  }

  /// « lundi 7 décembre ».
  public static func dayTitle(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    weekday(date, calendar: calendar) + " " + dayMonth(date, calendar: calendar)
  }

  /// « du 7 au 13 décembre », « du 30 novembre au 6 décembre ».
  public static func weekRange(start: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
    let sameMonth = calendar.component(.month, from: start) == calendar.component(.month, from: end)
    let from = sameMonth ? "\(calendar.component(.day, from: start))" : dayMonth(start, calendar: calendar)
    return "du " + from + " au " + dayMonth(end, calendar: calendar)
  }

  /// « à l’instant », « il y a 5 min », « il y a 2 h », « hier », « vendredi », « 17 novembre ».
  public static func relative(_ date: Date, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let seconds = now.timeIntervalSince(date)
    if calendar.isDate(date, inSameDayAs: now) || seconds < 3600 {
      if seconds < 60 { return "à l’instant" }
      if seconds < 3600 { return "il y a \(Int(seconds / 60))\u{202F}min" }
      return "il y a \(Int(seconds / 3600))\u{202F}h"
    }
    let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
    if days == 1 { return "hier" }
    if days > 1, days < 7 { return weekday(date, calendar: calendar) }
    return dayMonth(date, calendar: calendar)
  }

  /// « 10 h », pour les graduations.
  public static func hour(_ hour: Int) -> String {
    "\(hour)\u{202F}h"
  }
}
