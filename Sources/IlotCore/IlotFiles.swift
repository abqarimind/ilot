import Foundation

/// Fichiers d’Îlot dans `~/Library/Application Support/Ilot` : l’Atelier les lit aux mêmes chemins.
public struct IlotFiles: Sendable {
  public let support: URL

  public init(support: URL) {
    self.support = support
  }

  /// Dossier de l’utilisateur courant (suit `CFFIXED_USER_HOME`).
  public static var standard: IlotFiles {
    IlotFiles(support: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Ilot", isDirectory: true))
  }

  /// Spool des hooks, vidé au-delà de 5 Mo.
  public var spool: URL { support.appendingPathComponent("events.jsonl") }
  /// Historique des séances.
  public var seances: URL { support.appendingPathComponent("seances.json") }
  /// Horaires souhaités, apps de travail, délai de dérive.
  public var preferences: URL { support.appendingPathComponent("preferences.json") }
  /// État de l’app (repère du journal).
  public var state: URL { support.appendingPathComponent("state.json") }
  /// Journal durable, un fichier par jour.
  public var history: URL { support.appendingPathComponent("history", isDirectory: true) }
  /// Fiches projet de l’Atelier.
  public var projects: URL { support.appendingPathComponent("projects.json") }
  /// Playbooks, un fichier Markdown chacun, écrits et modifiés par l’utilisateur.
  public var playbooks: URL { support.appendingPathComponent("playbooks", isDirectory: true) }
  /// Fiches personnelles du catalogue, un fichier Markdown chacune, écrites par l’utilisateur. Îlot les lit
  /// seulement : il n’y écrit jamais rien.
  public var catalogue: URL { support.appendingPathComponent("catalogue", isDirectory: true) }
  /// Marques posées sur les fiches du catalogue (« déjà chez moi », « pas pour moi »).
  public var catalogueMarks: URL { support.appendingPathComponent("catalogue-marks.json") }
  /// Le classement que la personne fait des outils (le mur de classement).
  public var catalogueRanking: URL { support.appendingPathComponent("catalogue-tri.json") }
  /// Réponses de l’IA de l’Atelier, par jour et par projet.
  public var aiCache: URL { support.appendingPathComponent("ai-cache", isDirectory: true) }

  /// Met de côté un fichier illisible (`nom.illisible-<horodatage>`) plutôt que de l’écraser à la prochaine écriture.
  /// Renvoie le nouveau chemin, `nil` si le déplacement a échoué.
  @discardableResult
  public static func moveAside(_ url: URL, now: Date = Date()) -> URL? {
    let aside = url.appendingPathExtension("illisible-\(Int(now.timeIntervalSince1970))")
    do {
      try FileManager.default.moveItem(at: url, to: aside)
      return aside
    } catch {
      return nil
    }
  }
}
