import Foundation

/// Une réponse de l’IA et l’heure à laquelle elle a été obtenue.
public struct CachedAnswer<Value: Codable & Sendable & Equatable>: Codable, Sendable, Equatable {
  public var createdAt: Date
  public var value: Value

  public init(createdAt: Date, value: Value) {
    self.createdAt = createdAt
    self.value = value
  }
}

/// Réponses de l’IA gardées pour la journée (`ai-cache/`) : une par jour pour « Faire le point », une par projet et
/// par jour pour « Où on en est ». Rien n’est redemandé sans un clic ; au-delà de 30 jours, elles sont effacées.
public struct AICache: Sendable {
  public let directory: URL
  public var calendar: Calendar

  public init(directory: URL, calendar: Calendar = .autoupdatingCurrent) {
    self.directory = directory
    self.calendar = calendar
  }

  public func dayURL(for day: Date) -> URL {
    directory.appendingPathComponent("jour-\(stamp(day)).json")
  }

  /// Nom lisible et empreinte du chemin : deux projets de même nom ne se mélangent pas.
  public func projectURL(root: String, day: Date) -> URL {
    let name = ProjectPaths.name(ofRoot: root).lowercased().filter { $0.isLetter || $0.isNumber }.prefix(24)
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for byte in root.utf8 {
      hash ^= UInt64(byte)
      hash = hash &* 0x0000_0100_0000_01b3
    }
    let print = String(hash, radix: 16).prefix(10)
    return directory.appendingPathComponent("projet-\(name)-\(print)-\(stamp(day)).json")
  }

  public func load<Value: Codable & Sendable & Equatable>(_ type: Value.Type, from url: URL) -> CachedAnswer<Value>? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .secondsSince1970
    return try? decoder.decode(CachedAnswer<Value>.self, from: data)
  }

  public func save<Value: Codable & Sendable & Equatable>(_ value: Value, at date: Date, to url: URL) throws {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .secondsSince1970
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try encoder.encode(CachedAnswer(createdAt: date, value: value)).write(to: url, options: .atomic)
  }

  /// Efface les réponses de plus de `keepDays` jours, d’après la date de leur nom ; les autres fichiers restent.
  /// Renvoie le nombre de fichiers effacés.
  @discardableResult
  public func prune(now: Date, keepDays: Int = 30) -> Int {
    guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path),
          let limit = calendar.date(byAdding: .day, value: -keepDays, to: calendar.startOfDay(for: now))
    else { return 0 }
    var removed = 0
    for name in names where name.hasPrefix("jour-") || name.hasPrefix("projet-") {
      guard let match = name.firstMatch(of: /(\d{4})-(\d{2})-(\d{2})\.json$/),
            let day = calendar.date(from: DateComponents(year: Int(match.1), month: Int(match.2), day: Int(match.3))),
            day < limit
      else { continue }
      if (try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))) != nil { removed += 1 }
    }
    return removed
  }

  private func stamp(_ day: Date) -> String {
    let parts = calendar.dateComponents([.year, .month, .day], from: day)
    return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
  }
}
