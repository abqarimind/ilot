import Foundation

/// Une séance de travail bornée : l’îlot ne se montre que pendant une séance.
public struct Seance: Codable, Equatable, Sendable, Identifiable {
  public var start: Date
  public var plannedEnd: Date
  /// `nil` tant que la séance est ouverte.
  public var endedAt: Date?

  public init(start: Date, plannedEnd: Date, endedAt: Date? = nil) {
    self.start = start
    self.plannedEnd = plannedEnd
    self.endedAt = endedAt
  }

  public var id: Date { start }
  public var isOpen: Bool { endedAt == nil }

  /// Durée réelle : jusqu’à la fin, ou jusqu’à `now` tant qu’elle est ouverte.
  public func interval(now: Date) -> DateInterval {
    DateInterval(start: start, end: max(start, endedAt ?? now))
  }
}

/// Historique persistant des séances (`seances.json`) ; au plus une séance ouverte, la dernière.
public struct SeanceHistory: Codable, Equatable, Sendable {
  public private(set) var seances: [Seance]

  /// Délai de réponse à la carte « Séance terminée ».
  public static let answerWindow: TimeInterval = 20
  /// « Prolonger 30 min ».
  public static let extensionStep: TimeInterval = 30 * 60
  /// Fin par défaut quand l’heure demandée est déjà passée.
  public static let fallbackLength: TimeInterval = 2 * 3600

  public init(seances: [Seance] = []) {
    self.seances = seances
  }

  /// La séance ouverte, s’il y en a une.
  public var current: Seance? {
    guard let last = seances.last, last.isOpen else { return nil }
    return last
  }

  /// Démarre une séance ; une séance encore ouverte est d’abord terminée. Une fin déjà passée devient `at` + 2 h.
  public mutating func start(at date: Date, until plannedEnd: Date) {
    if current != nil { end(at: date) }
    let end = plannedEnd > date ? plannedEnd : date.addingTimeInterval(Self.fallbackLength)
    seances.append(Seance(start: date, plannedEnd: end))
  }

  /// Termine la séance ouverte.
  public mutating func end(at date: Date) {
    guard let index = seances.indices.last, seances[index].isOpen else { return }
    seances[index].endedAt = max(seances[index].start, date)
  }

  /// Repousse la fin prévue de `duration` (30 min par défaut, ou la durée choisie à la molette), à partir de
  /// maintenant si elle est déjà passée.
  public mutating func extend(now: Date, by duration: TimeInterval = SeanceHistory.extensionStep) {
    guard let index = seances.indices.last, seances[index].isOpen else { return }
    seances[index].plannedEnd = max(seances[index].plannedEnd, now).addingTimeInterval(duration)
  }

  public enum Due: Equatable, Sendable {
    case none
    /// L’heure de fin est là : montrer la carte « Séance terminée ».
    case showEndCard
    /// La fin est passée depuis plus que le délai de réponse sans que la carte ait été vue (veille, app fermée) :
    /// fermer à l’heure prévue, sans carte.
    case closeSilently
  }

  public func due(now: Date, cardShown: Bool) -> Due {
    guard let current, now >= current.plannedEnd, !cardShown else { return .none }
    return now.timeIntervalSince(current.plannedEnd) > Self.answerWindow ? .closeSilently : .showEndCard
  }

  /// Séances qui recoupent `period`, dans l’ordre.
  public func seances(overlapping period: DateInterval, now: Date) -> [Seance] {
    seances.filter { seance in
      let span = seance.interval(now: now)
      return span.start < period.end && span.end > period.start
    }
  }

  /// Historique vide si le fichier n’existe pas ; erreur s’il est illisible (l’appelant ne l’écrase pas).
  public static func load(from url: URL) throws -> SeanceHistory {
    guard FileManager.default.fileExists(atPath: url.path) else { return SeanceHistory() }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .secondsSince1970
    return try decoder.decode(SeanceHistory.self, from: Data(contentsOf: url))
  }

  public func save(to url: URL) throws {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .secondsSince1970
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try encoder.encode(self).write(to: url, options: .atomic)
  }
}
