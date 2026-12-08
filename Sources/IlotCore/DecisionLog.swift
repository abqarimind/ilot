import Foundation

/// Une décision prise à une porte, avec les noms à écrire dans la base : le projet, l’étape et le playbook tels que la
/// personne les lit.
public struct DecisionEntry: Equatable, Sendable {
  public var decision: GateDecision
  public var project: String
  public var stage: String
  public var playbook: String

  public init(decision: GateDecision, project: String, stage: String, playbook: String) {
    self.decision = decision
    self.project = project
    self.stage = stage
    self.playbook = playbook
  }

  /// D’après le playbook suivi : le titre de l’étape décidée (son identifiant si elle a disparu) et celui du playbook.
  public init(_ decision: GateDecision, project: String, in playbook: Playbook) {
    self.init(decision: decision, project: project,
              stage: playbook.stage(decision.stage)?.title ?? decision.stage, playbook: playbook.title)
  }
}

/// Les décisions dans la base : une section Markdown par décision, ajoutée au fichier du mois
/// (`decisions/AAAA-MM.md`), puis un commit. Le motif devient lisible hors d’Îlot ; Îlot ne l’envoie à aucun modèle.
public enum DecisionLog {
  /// « decisions/2026-12.md ».
  public static func relativePath(for date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.year, .month], from: date)
    return "decisions/" + String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 1) + ".md"
  }

  /// « # Décisions de décembre 2026 », « # Décisions d’avril 2027 ».
  public static func title(for date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    "# Décisions " + BaseText.ofMonth(date, calendar: calendar)
  }

  /// La section d’une décision :
  ///
  ///     ## 8 décembre 2026, 10 h 42 · La Ruche › Plateforme
  ///     Verdict : Validé
  ///     Motif : Le territoire « artisan exigeant » tient sur les trois écrans.
  ///     Cycle : 2 · Playbook : Marque
  ///
  /// Sans motif, sa ligne n’est pas écrite.
  public static func section(_ entry: DecisionEntry, calendar: Calendar = .autoupdatingCurrent) -> String {
    let decision = entry.decision
    var lines = ["## \(BaseText.dateAndTime(decision.date, calendar: calendar)) · \(entry.project) › \(entry.stage)",
                 "Verdict : \(decision.verdict)"]
    if let reason = decision.reason?.trimmingCharacters(in: .whitespacesAndNewlines), !reason.isEmpty {
      lines.append("Motif : \(reason)")
    }
    lines.append("Cycle : \(decision.cycle) · Playbook : \(entry.playbook)")
    return lines.joined(separator: "\n")
  }

  /// « Décision : La Ruche › Plateforme, Validé ».
  public static func commitMessage(_ entry: DecisionEntry) -> String {
    "Décision : \(entry.project) › \(entry.stage), \(entry.decision.verdict)"
  }

  /// Ajoute la section au fichier du mois, créé avec son titre s’il manque ; un fichier existant n’est que complété.
  /// Rend son chemin relatif à la base.
  @discardableResult
  public static func append(_ entry: DecisionEntry, to base: CompanyBase,
                            calendar: Calendar = .autoupdatingCurrent) throws -> String {
    let path = relativePath(for: entry.decision.date, calendar: calendar)
    try BaseFile.append(section(entry, calendar: calendar), to: base.root.appendingPathComponent(path),
                        title: title(for: entry.decision.date, calendar: calendar))
    return path
  }

  /// Écrit la décision puis la commite. Une écriture ratée ne bloque jamais la décision : l’Atelier l’a déjà gardée sur
  /// la fiche et dans le journal.
  @discardableResult
  public static func record(_ entry: DecisionEntry, in base: CompanyBase, git: BaseGit,
                            calendar: Calendar = .autoupdatingCurrent) -> BaseWriteOutcome {
    guard let path = try? append(entry, to: base, calendar: calendar) else { return .notWritten }
    return base.commit([path], message: commitMessage(entry), git: git)
  }
}

/// L’ajout d’une section à un fichier Markdown de la base (décisions, et bientôt leçons).
enum BaseFile {
  /// Ajoute `section` à la fin du fichier, séparée par une ligne vide ; le fichier est créé avec `title` s’il manque.
  static func append(_ section: String, to url: URL, title: String) throws {
    let manager = FileManager.default
    try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard manager.fileExists(atPath: url.path) else {
      try Data((title + "\n\n" + section + "\n").utf8).write(to: url, options: .withoutOverwriting)
      return
    }
    let handle = try FileHandle(forUpdating: url)
    defer { try? handle.close() }
    let end = try handle.seekToEnd()
    var prefix = "\n"
    if end > 0 {
      try handle.seek(toOffset: end - 1)
      if handle.readData(ofLength: 1) != Data("\n".utf8) { prefix = "\n\n" }
      try handle.seekToEnd()
    } else {
      prefix = ""
    }
    try handle.write(contentsOf: Data((prefix + section + "\n").utf8))
  }
}
