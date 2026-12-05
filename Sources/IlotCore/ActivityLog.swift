import Foundation

/// Journal durable : un fichier JSONL par jour local, `history/AAAA-MM-JJ.jsonl`. Le spool, lui, est vidé au-delà de 5 Mo.
public struct ActivityLog: Sendable {
  public let directory: URL
  /// Fixe le découpage en jours (fuseau local par défaut).
  public var calendar: Calendar

  public init(directory: URL, calendar: Calendar = .autoupdatingCurrent) {
    self.directory = directory
    self.calendar = calendar
  }

  /// Fichier du jour local de `date`.
  public func fileURL(for date: Date) -> URL {
    let day = calendar.dateComponents([.year, .month, .day], from: date)
    let name = String(format: "%04d-%02d-%02d.jsonl", day.year ?? 0, day.month ?? 0, day.day ?? 0)
    return directory.appendingPathComponent(name)
  }

  /// Ajoute les enregistrements à la fin du fichier de leur jour, dans l’ordre donné.
  public func append(_ records: [ActivityRecord]) throws {
    guard !records.isEmpty else { return }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var byFile: [URL: [ActivityRecord]] = [:]
    var order: [URL] = []
    for record in records {
      let url = fileURL(for: record.at)
      if byFile[url] == nil { order.append(url) }
      byFile[url, default: []].append(record)
    }
    for url in order {
      let lines = byFile[url, default: []].map { $0.jsonLine + "\n" }.joined()
      try appendText(lines, to: url)
    }
  }

  /// Enregistrements du jour local de `day`, dans l’ordre chronologique (ordre du fichier à égalité).
  public func records(on day: Date) -> [ActivityRecord] {
    Self.sorted(read(fileURL(for: day)))
  }

  /// Enregistrements dont l’horodatage tombe dans `interval` (bornes comprises), dans l’ordre chronologique.
  public func records(in interval: DateInterval) -> [ActivityRecord] {
    var result: [ActivityRecord] = []
    var day = calendar.startOfDay(for: interval.start)
    while day <= interval.end {
      result += read(fileURL(for: day)).filter { interval.contains($0.at) }
      guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
      day = next
    }
    return Self.sorted(result)
  }

  /// Le plus récent des enregistrements qui vérifient `predicate`, en partant du fichier du jour le plus récent.
  public func newestRecord(where predicate: (ActivityRecord) -> Bool) -> ActivityRecord? {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
    let days = names.filter { $0.wholeMatch(of: /\d{4}-\d{2}-\d{2}\.jsonl/) != nil }.sorted(by: >)
    for name in days {
      let matching = read(directory.appendingPathComponent(name)).filter(predicate)
      if let newest = matching.max(by: { $0.at < $1.at }) { return newest }
    }
    return nil
  }

  private func read(_ url: URL) -> [ActivityRecord] {
    guard let data = try? Data(contentsOf: url) else { return [] }
    return String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap { ActivityRecord(jsonLine: String($0)) }
  }

  private static func sorted(_ records: [ActivityRecord]) -> [ActivityRecord] {
    records.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
  }

  private func appendText(_ text: String, to url: URL) throws {
    let files = FileManager.default
    if !files.fileExists(atPath: url.path) {
      guard files.createFile(atPath: url.path, contents: nil) else {
        throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path])
      }
    }
    let handle = try FileHandle(forUpdating: url)
    defer { try? handle.close() }
    let size = try handle.seekToEnd()
    var prefix = ""
    // Une ligne coupée (arrêt brutal pendant une écriture) ne doit pas avaler la suivante.
    if size > 0 {
      try handle.seek(toOffset: size - 1)
      if try handle.read(upToCount: 1) != Data([0x0A]) { prefix = "\n" }
      try handle.seekToEnd()
    }
    try handle.write(contentsOf: Data((prefix + text).utf8))
  }
}

/// État persistant de l’app (`state.json`).
public struct AppState: Codable, Equatable, Sendable {
  /// Horodatage du dernier évènement de hook journalisé : la relecture du spool au lancement ne crée pas de doublons.
  public var lastLoggedEvent: Date?

  public init(lastLoggedEvent: Date? = nil) {
    self.lastLoggedEvent = lastLoggedEvent
  }

  /// `nil` si le fichier n’existe pas ; erreur s’il est illisible.
  public static func read(from url: URL) throws -> AppState? {
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .secondsSince1970
    return try decoder.decode(AppState.self, from: Data(contentsOf: url))
  }

  /// État vide si le fichier manque ou est illisible.
  public static func load(from url: URL) -> AppState {
    ((try? read(from: url)) ?? nil) ?? AppState()
  }

  public func save(to url: URL) throws {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .secondsSince1970
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try encoder.encode(self).write(to: url, options: .atomic)
  }
}

/// Journalisation des évènements de hook. La relecture du spool au lancement ne journalise que ce qui est plus récent
/// que le repère tel qu’il était au lancement (`state.json`) ; ensuite, tout ce qui arrive est journalisé, même plus ancien que le repère : l’ordre
/// des lignes du spool n’est pas celui des horodatages (le hook prend l’heure avant de lire son entrée et d’attendre
/// le verrou). Les évènements de l’app (horodatés par l’app elle-même) passent par `recordApp` et ne bougent pas ce repère.
public struct HookJournal: Sendable {
  public let log: ActivityLog
  public let stateURL: URL
  public private(set) var state: AppState
  /// Repère d’avant le lancement : tout ce qui est plus ancien a déjà été journalisé par l’exécution précédente.
  private let launchMark: Date?

  /// Sans `state.json` lisible (absent, ou illisible et mis de côté), le repère est le plus récent évènement de hook
  /// déjà journalisé : la relecture du spool ne double pas l’historique.
  public init(log: ActivityLog, stateURL: URL) {
    self.log = log
    self.stateURL = stateURL
    let loaded: AppState?
    do {
      loaded = try AppState.read(from: stateURL)
    } catch {
      IlotFiles.moveAside(stateURL)
      loaded = nil
    }
    state = loaded ?? AppState(lastLoggedEvent: log.newestRecord(where: \.kind.isHook)?.at)
    launchMark = state.lastLoggedEvent
  }

  /// Journalise les enregistrements de hook, puis avance le repère (sans jamais le reculer). Renvoie ceux qui ont été
  /// écrits. `replay` : relecture du lancement (spool et premier battement), seul ce qui est plus récent que le repère
  /// d’avant le lancement est écrit.
  @discardableResult
  public mutating func record(_ records: [ActivityRecord], replay: Bool) throws -> [ActivityRecord] {
    let mark = state.lastLoggedEvent ?? .distantPast
    let fresh = replay ? records.filter { Self.isNewer($0.at, than: launchMark) } : records
    guard let newest = fresh.map(\.at).max() else { return [] }
    try log.append(fresh)
    if newest > mark {
      state.lastLoggedEvent = newest
      try state.save(to: stateURL)
    }
    return fresh
  }

  /// À la milliseconde, la précision du journal : un repère relu dans l’historique vaut l’évènement qu’il note.
  private static func isNewer(_ date: Date, than mark: Date?) -> Bool {
    guard let mark else { return true }
    func millis(_ date: Date) -> Double { (date.timeIntervalSince1970 * 1000).rounded() }
    return millis(date) > millis(mark)
  }

  public func recordApp(_ record: ActivityRecord) throws {
    try log.append([record])
  }
}
