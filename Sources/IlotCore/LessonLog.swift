import Foundation

/// La leçon d’un cycle fermé, avec les noms à écrire dans la base : le projet et le playbook tels que la personne les
/// lit.
public struct LessonEntry: Equatable, Sendable {
  public var lesson: CycleLesson
  public var project: String
  public var playbook: String

  public init(lesson: CycleLesson, project: String, playbook: String) {
    self.lesson = lesson
    self.project = project
    self.playbook = playbook
  }

  public init(_ lesson: CycleLesson, project: String, in playbook: Playbook) {
    self.init(lesson: lesson, project: project, playbook: playbook.title)
  }
}

/// Les leçons dans la base : une section Markdown par fin de cycle, ajoutée au fichier du mois (`lecons/AAAA-MM.md`),
/// puis un commit. Comme les décisions, elles deviennent lisibles hors d’Îlot ; Îlot ne les envoie à aucun modèle.
public enum LessonLog {
  /// « lecons/2026-12.md ».
  public static func relativePath(for date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.year, .month], from: date)
    return "lecons/" + String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 1) + ".md"
  }

  /// « # Leçons de décembre 2026 », « # Leçons d’avril 2027 ».
  public static func title(for date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    "# Leçons " + BaseText.ofMonth(date, calendar: calendar)
  }

  /// La section d’une leçon :
  ///
  ///     ## 8 décembre 2026 · Lettre du jeudi, cycle 12
  ///     Ce que je retiens : …
  ///     Playbook : Lettre du jeudi
  ///
  /// « Rien à retenir » s’écrit `Rien à retenir.`. Une leçon sur plusieurs lignes garde ses lignes, sans les vides ;
  /// une ligne qui commencerait par « # » est échappée, pour ne pas devenir un titre.
  public static func section(_ entry: LessonEntry, calendar: Calendar = .autoupdatingCurrent) -> String {
    let lesson = entry.lesson
    var lines = ["## \(BaseText.day(lesson.date, calendar: calendar)) · \(entry.project), cycle \(lesson.cycle)"]
    if let text = lesson.text {
      let body = text.components(separatedBy: .newlines)
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.isEmpty }
        .map { $0.hasPrefix("#") ? "\\" + $0 : $0 }
      lines.append("Ce que je retiens : " + body.joined(separator: "\n"))
    } else {
      lines.append(LessonText.nothingWritten)
    }
    lines.append("Playbook : \(entry.playbook)")
    return lines.joined(separator: "\n")
  }

  /// « Leçon : Lettre du jeudi, cycle 12 ».
  public static func commitMessage(_ entry: LessonEntry) -> String {
    "Leçon : \(entry.project), cycle \(entry.lesson.cycle)"
  }

  /// Ajoute la section au fichier du mois, créé avec son titre s’il manque. Rend son chemin relatif à la base.
  @discardableResult
  public static func append(_ entry: LessonEntry, to base: CompanyBase,
                            calendar: Calendar = .autoupdatingCurrent) throws -> String {
    let path = relativePath(for: entry.lesson.date, calendar: calendar)
    try BaseFile.append(section(entry, calendar: calendar), to: base.root.appendingPathComponent(path),
                        title: title(for: entry.lesson.date, calendar: calendar))
    return path
  }

  /// Écrit la leçon puis la commite. Une écriture ratée ne bloque jamais le nouveau cycle : la leçon reste sur la fiche.
  @discardableResult
  public static func record(_ entry: LessonEntry, in base: CompanyBase, git: BaseGit,
                            calendar: Calendar = .autoupdatingCurrent) -> BaseWriteOutcome {
    guard let path = try? append(entry, to: base, calendar: calendar) else { return .notWritten }
    return base.commit([path], message: commitMessage(entry), git: git)
  }
}

/// Les textes de la leçon de fin de cycle, dans l’app et dans la base.
public enum LessonText {
  /// Le titre de la feuille.
  public static let question = "Ce que tu retiens de ce cycle ?"
  public static let placeholder = "Une phrase suffit"
  public static let record = "Noter et recommencer"
  public static let nothing = "Rien à retenir"
  public static let cancel = "Annuler"
  /// Ce qui s’écrit dans la base pour « Rien à retenir ».
  public static let nothingWritten = "Rien à retenir."

  /// « Lettre du jeudi · cycle 12 », sous le titre de la feuille.
  public static func detail(project: String, cycle: Int) -> String {
    "\(project) · cycle \(cycle)"
  }

  /// Ce que dit la feuille sous la question : où va la leçon.
  public static func note(hasBase: Bool) -> String {
    hasBase
      ? "Ta leçon va dans ta base, avec les autres leçons du mois. Le cycle suivant repart ensuite de la première étape."
      : "Ta leçon reste sur la fiche du projet. Le cycle suivant repart ensuite de la première étape."
  }
}
