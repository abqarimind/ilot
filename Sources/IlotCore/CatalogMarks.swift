import Foundation

/// Ce que la personne dit d’un outil du catalogue, faute qu’Îlot puisse le voir lui-même.
public enum CatalogMark: String, Codable, Sendable {
  /// « Je l’ai déjà ».
  case have
  /// « Pas pour moi » : l’outil ne revient plus dans les conseils.
  case notForMe
}

/// Les marques posées sur les fiches, par identifiant de fiche, avec le jour où elles l’ont été. Enregistrées dans
/// `catalogue-marks.json` :
///
/// ```json
/// { "marks": { "pinceau": { "day": "2026-12-06", "mark": "have" } } }
/// ```
///
/// Lecture tolérante : une marque inconnue (écrite par une version plus récente) est ignorée sans perdre les autres,
/// un jour illisible reste vide, un fichier illisible est mis de côté.
public struct CatalogMarks: Codable, Equatable, Sendable {
  public struct Record: Codable, Equatable, Sendable {
    public var mark: CatalogMark
    /// `nil` si le fichier ne le dit pas lisiblement.
    public var day: CatalogDay?

    public init(mark: CatalogMark, day: CatalogDay?) {
      self.mark = mark
      self.day = day
    }

    private enum CodingKeys: String, CodingKey {
      case mark
      case day
    }

    public init(from decoder: any Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      mark = try container.decode(CatalogMark.self, forKey: .mark)
      day = (try? container.decodeIfPresent(String.self, forKey: .day)).flatMap(CatalogDay.init(iso:))
    }

    public func encode(to encoder: any Encoder) throws {
      var container = encoder.container(keyedBy: CodingKeys.self)
      try container.encode(mark, forKey: .mark)
      try container.encodeIfPresent(day?.iso, forKey: .day)
    }
  }

  public private(set) var records: [String: Record]

  public init(records: [String: Record] = [:]) {
    self.records = records
  }

  public mutating func mark(_ id: String, as mark: CatalogMark, on day: CatalogDay) {
    records[id] = Record(mark: mark, day: day)
  }

  public mutating func clear(_ id: String) {
    records[id] = nil
  }

  public func mark(for id: String) -> CatalogMark? {
    records[id]?.mark
  }

  /// Le jour où la marque a été posée.
  public func day(for id: String) -> CatalogDay? {
    records[id]?.day
  }

  // MARK: Fichier

  private enum CodingKeys: String, CodingKey {
    case marks
  }

  /// Une marque qui ne se lit pas devient `nil` au lieu de faire échouer tout le fichier.
  private struct LooseRecord: Decodable {
    var record: Record?

    init(from decoder: any Decoder) throws {
      record = try? Record(from: decoder)
    }
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let loose = try? container.decodeIfPresent([String: LooseRecord].self, forKey: .marks)
    records = (loose ?? [:]).compactMapValues(\.record)
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(records, forKey: .marks)
  }

  /// Aucune marque si le fichier manque ; un fichier illisible est mis de côté, jamais écrasé.
  public static func load(from url: URL) -> CatalogMarks {
    guard let data = try? Data(contentsOf: url) else { return CatalogMarks() }
    do {
      return try JSONDecoder().decode(CatalogMarks.self, from: data)
    } catch {
      IlotFiles.moveAside(url)
      return CatalogMarks()
    }
  }

  public func save(to url: URL) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try encoder.encode(self).write(to: url, options: .atomic)
  }
}
