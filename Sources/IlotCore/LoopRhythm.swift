import Foundation

/// Le jour d’un rythme mensuel : un jour de 1 à 28 (il existe dans tous les mois), ou le dernier jour du mois.
public enum MonthDay: Equatable, Hashable, Sendable {
  case day(Int)
  case last
}

/// Le rythme d’une boucle : un projet qui tourne repart à chaque échéance. Sans rythme (`nil` partout où il est
/// facultatif), un projet se finit et n’est pas une boucle.
///
/// Les jours de la semaine suivent `Calendar` : 1 = dimanche, 2 = lundi… 7 = samedi.
public enum LoopRhythm: Equatable, Hashable, Sendable {
  case daily
  case weekly(weekday: Int)
  /// Toutes les deux semaines, tel jour. L’ancre est un jour de la bonne semaine ; sans ancre (un rythme proposé par
  /// un playbook), la semaine est celle où le cycle a commencé.
  case biweekly(weekday: Int, anchor: Date?)
  case monthly(MonthDay)

  /// Du lundi au dimanche, pour les menus.
  public static let weekdays = [2, 3, 4, 5, 6, 7, 1]

  /// « lundi ».
  public static func weekdayName(_ weekday: Int) -> String {
    AtelierText.weekdays[((weekday - 1) % 7 + 7) % 7]
  }

  /// Le même rythme, sans son ancre : ce qu’un playbook peut écrire.
  public var unanchored: LoopRhythm {
    if case .biweekly(let weekday, _) = self { return .biweekly(weekday: weekday, anchor: nil) }
    return self
  }
}

// MARK: Lecture et écriture (clé `rythme:` / `rhythm:` d’un playbook)

public extension LoopRhythm {
  /// Lit un rythme écrit en français ou en anglais, avec tolérance : « chaque jeudi », « every thursday »,
  /// « toutes les deux semaines le lundi », « monthly on the 5th », « le dernier jour du mois »… « aucun », « none »,
  /// un texte vide ou incompris : `nil`. « Chaque semaine » sans jour : le lundi ; « chaque mois » sans jour : le 1er ;
  /// un jour du mois au-delà de 28 : le dernier jour.
  static func parse(_ text: String) -> LoopRhythm? {
    let words = Playbook.slug(text).split(separator: "-").map(String.init)
    guard !words.isEmpty else { return nil }
    let has = { (set: Set<String>) in words.contains(where: set.contains) }
    let weekday = words.lazy.compactMap { Self.weekdayWords[$0] }.first
    if has(["mois", "mensuel", "mensuelle", "mensuellement", "monthly", "month", "months"]) {
      if has(["dernier", "derniere", "last"]) { return .monthly(.last) }
      guard let number = words.lazy.compactMap(Self.number).first else { return .monthly(.day(1)) }
      return .monthly(number > 28 ? .last : .day(max(1, number)))
    }
    let two = has(["deux", "two", "2"]) && has(["semaines", "semaine", "weeks", "week", "sur"])
    if two || has(["quinzaine", "quinze", "biweekly", "fortnightly", "fortnight", "other", "bimensuel"]) {
      return .biweekly(weekday: weekday ?? 2, anchor: nil)
    }
    if let weekday { return .weekly(weekday: weekday) }
    if has(["semaine", "semaines", "hebdomadaire", "hebdo", "weekly", "week"]) { return .weekly(weekday: 2) }
    if has(["jour", "jours", "quotidien", "quotidienne", "quotidiennement", "daily", "day", "days", "everyday"]) {
      return .daily
    }
    return nil
  }

  /// Ce qui s’écrit après `rythme:` (ou `rhythm:`).
  func written(in language: PlaybookKeyLanguage) -> String {
    let english = language == .english
    switch self {
    case .daily:
      return english ? "daily" : "chaque jour"
    case .weekly(let weekday):
      return english ? "every " + Self.englishWeekdays[weekday - 1] : "chaque " + Self.weekdayName(weekday)
    case .biweekly(let weekday, _):
      return english ? "every two weeks on " + Self.englishWeekdays[weekday - 1]
        : "toutes les deux semaines le " + Self.weekdayName(weekday)
    case .monthly(.last):
      return english ? "monthly on the last day" : "chaque mois le dernier jour"
    case .monthly(.day(let day)):
      return english ? "monthly on the " + Self.englishOrdinal(day) : "chaque mois le " + Self.frenchDay(day)
    }
  }

  /// Le texte court de l’interface : « Chaque jeudi », « Un lundi sur deux », « Le 5 de chaque mois ».
  var label: String {
    switch self {
    case .daily: "Chaque jour"
    case .weekly(let weekday): "Chaque " + Self.weekdayName(weekday)
    case .biweekly(let weekday, _): "Un " + Self.weekdayName(weekday) + " sur deux"
    case .monthly(.day(let day)): "Le " + Self.frenchDay(day) + " de chaque mois"
    case .monthly(.last): "Le dernier jour du mois"
    }
  }

  /// « 1er », « 5 ».
  internal static func frenchDay(_ day: Int) -> String {
    day == 1 ? "1er" : String(day)
  }

  private static let englishWeekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

  private static let weekdayWords: [String: Int] = {
    var words: [String: Int] = [:]
    for (index, name) in AtelierText.weekdays.enumerated() {
      words[name] = index + 1
      words[name + "s"] = index + 1
    }
    for (index, name) in englishWeekdays.enumerated() {
      words[name] = index + 1
      words[name + "s"] = index + 1
    }
    return words
  }()

  /// « 5 », « 1er », « 21st », « 5th » ; `nil` pour un mot qui n’est pas un nombre.
  private static func number(_ word: String) -> Int? {
    let digits = word.prefix { $0.isNumber }
    guard !digits.isEmpty, ["", "er", "e", "eme", "st", "nd", "rd", "th"].contains(String(word.dropFirst(digits.count)))
    else { return nil }
    return Int(digits)
  }

  /// « 1st », « 22nd », « 13th ».
  private static func englishOrdinal(_ day: Int) -> String {
    let suffix = switch (day % 10, day % 100) {
    case (_, 11...13): "th"
    case (1, _): "st"
    case (2, _): "nd"
    case (3, _): "rd"
    default: "th"
    }
    return String(day) + suffix
  }
}

// MARK: JSON (`projects.json`)

extension LoopRhythm: Codable {
  private enum CodingKeys: String, CodingKey {
    case kind, weekday, anchor, day
  }

  private struct Unreadable: Error {}

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    func weekday() throws -> Int {
      let value = try container.decode(Int.self, forKey: .weekday)
      guard (1...7).contains(value) else { throw Unreadable() }
      return value
    }
    switch try container.decode(String.self, forKey: .kind) {
    case "daily": self = .daily
    case "weekly": self = .weekly(weekday: try weekday())
    case "biweekly":
      self = .biweekly(weekday: try weekday(), anchor: try container.decodeIfPresent(Date.self, forKey: .anchor))
    case "monthly":
      // Le dernier jour s’écrit 0.
      let day = try container.decode(Int.self, forKey: .day)
      guard (0...28).contains(day) else { throw Unreadable() }
      self = .monthly(day == 0 ? .last : .day(day))
    default: throw Unreadable()
    }
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    switch self {
    case .daily:
      try container.encode("daily", forKey: .kind)
    case .weekly(let weekday):
      try container.encode("weekly", forKey: .kind)
      try container.encode(weekday, forKey: .weekday)
    case .biweekly(let weekday, let anchor):
      try container.encode("biweekly", forKey: .kind)
      try container.encode(weekday, forKey: .weekday)
      try container.encodeIfPresent(anchor, forKey: .anchor)
    case .monthly(let day):
      try container.encode("monthly", forKey: .kind)
      if case .day(let number) = day {
        try container.encode(number, forKey: .day)
      } else {
        try container.encode(0, forKey: .day)
      }
    }
  }
}
