import Foundation

/// Le rapport du matin dans la base : un fichier par jour, `rapports/AAAA-MM-JJ.md`, écrit au premier calcul de la
/// journée puis commité. Un rapport du jour déjà là n’est jamais réécrit.
public extension MorningReport {
  /// « 2026-12-08 » : le nom du fichier du jour, et la clé du jour où la carte a été lue.
  static func dayKey(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 1, parts.day ?? 1)
  }

  /// « rapports/2026-12-08.md ».
  static func relativePath(for date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    "rapports/" + dayKey(date, calendar: calendar) + ".md"
  }

  /// « # Rapport du matin du 8 décembre 2026 ».
  static func title(for date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    "# Rapport du matin du " + BaseText.day(date, calendar: calendar)
  }

  /// « Rapport du matin du 8 décembre ».
  static func commitMessage(for date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let day = calendar.component(.day, from: date)
    return "Rapport du matin du " + LoopRhythm.frenchDay(day) + " "
      + AtelierText.months[(calendar.component(.month, from: date) - 1) % 12]
  }

  /// Le rapport de ce jour existe déjà dans la base.
  static func exists(for date: Date, in base: CompanyBase, calendar: Calendar = .autoupdatingCurrent) -> Bool {
    (try? FileManager.default.attributesOfItem(
      atPath: base.root.appendingPathComponent(relativePath(for: date, calendar: calendar)).path)) != nil
  }

  /// Depuis quand raconter : le dernier rapport d’avant aujourd’hui (nom de fichier → date de modification). Écrit le
  /// jour de son nom, depuis l’heure où il l’a été ; recopié plus tard, depuis le début de son jour. Sans rapport,
  /// depuis 24 h. Jamais plus d’une semaine en arrière.
  static func since(reports: [String: Date], now: Date, calendar: Calendar = .autoupdatingCurrent) -> Date {
    let today = calendar.startOfDay(for: now)
    let floor = calendar.date(byAdding: .day, value: -7, to: today) ?? today
    let dated = reports.compactMap { name, modified -> Date? in
      guard name.hasSuffix(".md") else { return nil }
      let parts = name.dropLast(3).split(separator: "-").compactMap { Int($0) }
      guard parts.count == 3,
            let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
            dayKey(day, calendar: calendar) + ".md" == name, day < today else { return nil }
      return calendar.isDate(modified, inSameDayAs: day) ? modified : day
    }
    guard let last = dated.max() else { return max(floor, now.addingTimeInterval(-86_400)) }
    return max(floor, last)
  }

  /// `since(reports:)`, d’après le dossier `rapports/` de la base.
  static func since(in base: CompanyBase, now: Date, calendar: Calendar = .autoupdatingCurrent) -> Date {
    let manager = FileManager.default
    let names = (try? manager.contentsOfDirectory(atPath: base.rapports.path)) ?? []
    var reports: [String: Date] = [:]
    for name in names {
      let path = base.rapports.appendingPathComponent(name).path
      reports[name] = (try? manager.attributesOfItem(atPath: path))?[.modificationDate] as? Date ?? .distantPast
    }
    return since(reports: reports, now: now, calendar: calendar)
  }

  /// Écrit le rapport du jour s’il n’existe pas encore, puis le commite, lui seul. Déjà là : rien n’est touché
  /// (`.unchanged`). Une écriture ratée ne bloque rien : le rapport reste affiché dans l’Atelier.
  @discardableResult
  static func write(_ report: MorningReport, to base: CompanyBase, git: BaseGit,
                    calendar: Calendar = .autoupdatingCurrent) -> BaseWriteOutcome {
    let path = relativePath(for: report.date, calendar: calendar)
    guard !exists(for: report.date, in: base, calendar: calendar) else { return .unchanged }
    let url = base.root.appendingPathComponent(path)
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try Data(report.markdown(calendar: calendar).utf8).write(to: url, options: .withoutOverwriting)
    } catch {
      return exists(for: report.date, in: base, calendar: calendar) ? .unchanged : .notWritten
    }
    return base.commit([path], message: commitMessage(for: report.date, calendar: calendar), git: git)
  }
}
