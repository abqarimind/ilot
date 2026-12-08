import Foundation

/// Horaires d’une journée, en minutes depuis minuit.
public struct DayHours: Codable, Equatable, Sendable {
  public var start: Int
  public var end: Int

  public init(start: Int, end: Int) {
    self.start = start
    self.end = end
  }
}

/// Horaires souhaités par jour de semaine.
public struct WorkHours: Codable, Equatable, Sendable {
  /// Sept jours, du lundi (0) au dimanche (6) ; `nil` : jour sans travail prévu.
  public var days: [DayHours?]

  /// Toujours sept jours : les jours en trop sont ignorés, ceux qui manquent sont sans travail prévu.
  public init(days: [DayHours?]) {
    self.days = Array(days.prefix(7)) + Array(repeating: nil, count: max(0, 7 - days.count))
  }

  /// Du lundi au vendredi, de 9 h à 18 h.
  public static let standard = WorkHours(days: Array(repeating: DayHours(start: 9 * 60, end: 18 * 60), count: 5) + [nil, nil])

  /// Indice dans `days` du jour de `date` (lundi = 0).
  public static func index(of date: Date, calendar: Calendar) -> Int {
    (calendar.component(.weekday, from: date) + 5) % 7
  }

  public func hours(on date: Date, calendar: Calendar = .autoupdatingCurrent) -> DayHours? {
    let index = Self.index(of: date, calendar: calendar)
    return days.indices.contains(index) ? days[index] : nil
  }

  /// Durée souhaitée pour le jour de `date`.
  public func plannedDuration(on date: Date, calendar: Calendar = .autoupdatingCurrent) -> TimeInterval {
    guard let hours = hours(on: date, calendar: calendar) else { return 0 }
    return TimeInterval(max(0, hours.end - hours.start) * 60)
  }

  /// Fin proposée au démarrage d’une séance : la fin du jour en cours si elle est à venir, sinon maintenant + 2 h.
  public func proposedEnd(now: Date, calendar: Calendar = .autoupdatingCurrent) -> Date {
    if let hours = hours(on: now, calendar: calendar),
       let end = calendar.date(bySettingHour: hours.end / 60, minute: hours.end % 60, second: 0, of: now),
       end > now {
      return end
    }
    return now.addingTimeInterval(SeanceHistory.fallbackLength)
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let days = try container.decode([DayHours?].self, forKey: .days)
    guard days.count == 7 else {
      throw DecodingError.dataCorruptedError(forKey: .days, in: container, debugDescription: "sept jours attendus")
    }
    self.days = days
  }
}

/// Réglages persistés dans `preferences.json`. Une clé absente prend sa valeur par défaut ; un fichier illisible aussi.
public struct Preferences: Codable, Equatable, Sendable {
  public var workHours: WorkHours
  /// Identifiants de bundle des apps de travail (pas de dérive quand l’une d’elles est au premier plan).
  public var workApps: [String]
  /// Délai avant de parler de dérive, en secondes.
  public var driftGrace: TimeInterval
  /// Les marques de l’agence : leurs projets sont rangés côté « Agence ».
  public var agencyBrands: [String]
  /// Le slug du modèle à travers lequel regarder le catalogue ; `nil` : pas encore choisi.
  public var catalogModel: String?
  /// La personne accepte qu’Îlot lise ce qui est installé (skills, plugins, serveurs MCP) ; `nil` : pas encore demandé.
  public var readsEnvironment: Bool?
  /// Le dossier de la base de l’entreprise ; `nil` : pas de base, Îlot garde tout dans son coin.
  public var basePath: String?
  /// Après ce délai, une porte qui attend ta décision rend sa boucle « bloquée » (lot des boucles).
  public var blockedDelay: TimeInterval

  /// Deux jours.
  public static let defaultBlockedDelay: TimeInterval = 2 * 86_400

  public init(workHours: WorkHours = .standard,
              workApps: [String] = IslandPolicy().workBundleIDs.sorted(),
              driftGrace: TimeInterval = IslandPolicy.defaultDriftGrace,
              agencyBrands: [String] = [], catalogModel: String? = nil, readsEnvironment: Bool? = nil,
              basePath: String? = nil, blockedDelay: TimeInterval = Preferences.defaultBlockedDelay) {
    self.workHours = workHours
    self.workApps = workApps
    self.driftGrace = driftGrace
    self.agencyBrands = agencyBrands
    self.catalogModel = catalogModel
    self.readsEnvironment = readsEnvironment
    self.basePath = basePath
    self.blockedDelay = blockedDelay
  }

  public init(from decoder: any Decoder) throws {
    let defaults = Preferences()
    let container = try decoder.container(keyedBy: CodingKeys.self)
    workHours = (try? container.decodeIfPresent(WorkHours.self, forKey: .workHours)) ?? defaults.workHours
    workApps = (try? container.decodeIfPresent([String].self, forKey: .workApps)) ?? defaults.workApps
    driftGrace = (try? container.decodeIfPresent(TimeInterval.self, forKey: .driftGrace)) ?? defaults.driftGrace
    agencyBrands = (try? container.decodeIfPresent([String].self, forKey: .agencyBrands)) ?? defaults.agencyBrands
    catalogModel = try? container.decodeIfPresent(String.self, forKey: .catalogModel)
    readsEnvironment = try? container.decodeIfPresent(Bool.self, forKey: .readsEnvironment)
    let path = (try? container.decodeIfPresent(String.self, forKey: .basePath))?.trimmingCharacters(in: .whitespaces)
    basePath = path?.isEmpty == false ? path : nil
    let delay = try? container.decodeIfPresent(TimeInterval.self, forKey: .blockedDelay)
    blockedDelay = delay.flatMap { $0 > 0 ? $0 : nil } ?? defaults.blockedDelay
  }

  /// Politique de l’îlot qui découle de ces réglages.
  public var policy: IslandPolicy {
    IslandPolicy(driftGrace: driftGrace, workBundleIDs: Set(workApps))
  }

  /// Un fichier illisible est mis de côté (comme `seances.json`) : les réglages par défaut s’appliquent.
  public static func load(from url: URL) -> Preferences {
    guard let data = try? Data(contentsOf: url) else { return Preferences() }
    do {
      return try JSONDecoder().decode(Preferences.self, from: data)
    } catch {
      IlotFiles.moveAside(url)
      return Preferences()
    }
  }

  public func save(to url: URL) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try encoder.encode(self).write(to: url, options: .atomic)
  }
}
