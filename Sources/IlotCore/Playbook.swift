import Foundation

/// Une étape d’un playbook : elle se termine par un fichier (l’artefact que l’étape suivante lit) et par une décision
/// de sortie prise par une personne.
public struct PlaybookStage: Equatable, Sendable, Identifiable {
  public var id: String
  public var title: String
  /// Noms de fichier qui prouvent que l’étape est faite (le premier est celui à produire).
  public var artifacts: [String]
  /// La question à trancher avant de passer à l’étape suivante.
  public var exit: String
  /// Prompt maître à donner à l’agent pour faire l’étape.
  public var prompt: String

  public init(id: String, title: String, artifacts: [String], exit: String, prompt: String) {
    self.id = id
    self.title = title
    self.artifacts = artifacts
    self.exit = exit
    self.prompt = prompt
  }
}

/// Une façon de mener un projet (développement, marque, cybersécurité, comptabilité…), en étapes ordonnées. Chaque
/// playbook est un fichier Markdown que chacun écrit et fait évoluer ; Îlot écrit celui de départ s’il manque.
/// Le format complet est décrit dans `docs/playbooks.md`.
///
/// ```
/// # Développement
/// source: https://…
///
/// Quelques lignes libres : ta façon de travailler, rappelée à l’agent à chaque étape.
///
/// ## Plan
/// fichiers: intent.md
/// sortie: Le responsable produit a accepté l’intention.
/// prompt: Pose-moi tes questions d’analyste…
///   (une ligne sans « clé: » continue la valeur précédente)
/// ```
public struct Playbook: Equatable, Sendable, Identifiable {
  public var id: String
  public var title: String
  /// D’où vient la méthode : un lien, un auteur.
  public var source: String?
  /// La façon de travailler, en texte libre sous le titre : elle accompagne le prompt de chaque étape.
  public var method: String?
  public var stages: [PlaybookStage]

  public init(id: String, title: String, source: String? = nil, method: String? = nil, stages: [PlaybookStage]) {
    self.id = id
    self.title = title
    self.source = source
    self.method = method
    self.stages = stages
  }

  public func stage(_ id: String?) -> PlaybookStage? {
    guard let id else { return nil }
    return stages.first { $0.id == id }
  }

  public func index(of stageID: String?) -> Int? {
    stages.firstIndex { $0.id == stageID }
  }

  /// L’étape qui suit `stageID` ; `nil` après la dernière.
  public func stage(after stageID: String) -> PlaybookStage? {
    guard let index = index(of: stageID), index + 1 < stages.count else { return nil }
    return stages[index + 1]
  }

  // MARK: Markdown

  /// Lit un playbook ; `nil` sans titre ou sans étape.
  public static func parse(markdown: String, id: String) -> Playbook? {
    var title: String?
    var source: String?
    var method: [String] = []
    var stages: [PlaybookStage] = []
    var current: [String: String] = [:]
    var currentTitle: String?
    var lastKey: String?

    func closeStage() {
      guard let stageTitle = currentTitle else { return }
      let files = (current["fichiers"] ?? "").split(separator: ",")
        .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
      stages.append(PlaybookStage(id: slug(stageTitle), title: stageTitle, artifacts: files,
                                  exit: current["sortie"] ?? "", prompt: current["prompt"] ?? ""))
      current = [:]
      currentTitle = nil
      lastKey = nil
    }

    for raw in markdown.components(separatedBy: .newlines) {
      let line = raw.trimmingCharacters(in: .whitespaces)
      if line.hasPrefix("## ") {
        closeStage()
        currentTitle = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
      } else if line.hasPrefix("# ") {
        title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
      } else if line.isEmpty {
        continue
      } else if let colon = line.firstIndex(of: ":"),
                case let key = line[..<colon].lowercased().trimmingCharacters(in: .whitespaces),
                ["fichiers", "sortie", "prompt", "source"].contains(key) {
        let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        if currentTitle == nil {
          if key == "source" { source = value }
        } else {
          current[key] = value
          lastKey = key
        }
      } else if currentTitle != nil, let lastKey {
        current[lastKey, default: ""] += "\n" + line
      } else if currentTitle == nil, title != nil {
        // Texte libre entre le titre et la première étape : la façon de travailler.
        method.append(line)
      }
    }
    closeStage()
    guard let title, !stages.isEmpty else { return nil }
    return Playbook(id: id, title: title, source: source,
                    method: method.isEmpty ? nil : method.joined(separator: "\n"), stages: stages)
  }

  public var markdown: String {
    var lines = ["# " + title]
    if let source { lines.append("source: " + source) }
    if let method {
      lines.append("")
      lines.append(method)
    }
    for stage in stages {
      lines.append("")
      lines.append("## " + stage.title)
      lines.append("fichiers: " + stage.artifacts.joined(separator: ", "))
      lines.append("sortie: " + stage.exit)
      lines.append("prompt: " + stage.prompt.replacingOccurrences(of: "\n", with: "\n  "))
    }
    return lines.joined(separator: "\n") + "\n"
  }

  /// Identifiant stable d’un titre : minuscules, sans accents, tirets.
  public static func slug(_ title: String) -> String {
    let folded = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
    let parts = folded.lowercased().split { !$0.isLetter && !$0.isNumber }
    return parts.joined(separator: "-")
  }
}

/// Le prompt à copier pour lancer une étape dans Claude Code.
public enum PlaybookPrompt {
  public static func text(project: String, playbook: Playbook, stage: PlaybookStage) -> String {
    var lines = ["Projet : \(project). Playbook \(playbook.title), étape « \(stage.title) »."]
    if let method = playbook.method { lines.append("Ma façon de travailler : " + method) }
    if !stage.prompt.isEmpty { lines.append(stage.prompt) }
    if let artifact = stage.artifacts.first {
      lines.append("Termine en écrivant \(artifact) à la racine du projet.")
    }
    if !stage.exit.isEmpty { lines.append("Décision de sortie à préparer pour moi : \(stage.exit)") }
    return lines.joined(separator: "\n")
  }

  /// Le prompt à donner à Claude Code pour écrire un nouveau playbook : l’agent interroge la personne sur son métier,
  /// puis écrit le fichier au bon format dans le dossier des playbooks.
  public static func authoring(directory: String, base: Playbook = .development) -> String {
    """
    Aide-moi à écrire mon playbook pour Îlot : ma façon de mener un type de projet avec des agents, étape par étape.

    1. Pose-moi tes questions une à la fois : mon métier, le type de projet, ce que je livre, qui décide quoi, \
    ce qui rate le plus souvent.
    2. Propose 4 à 7 étapes dans l’ordre. Tu peux te calquer sur la base « \(base.title) » \
    (\(base.stages.map(\.title).joined(separator: " → "))) et l’adapter à mon métier.
    3. Pour chaque étape, trois choses : le fichier qu’elle produit (la suivante le lit), la décision de sortie \
    qu’une personne nommée prend, et le prompt qui lance l’étape.
    4. Quand je suis d’accord, écris le fichier dans « \(directory) », nommé d’après le titre \
    (minuscules, sans accents, tirets, extension .md), exactement à ce format :

    # Titre du playbook
    source: qui a écrit cette méthode, ou un lien

    Deux ou trois phrases : ma façon de travailler, rappelée à l’agent à chaque étape.

    ## Titre de l’étape
    fichiers: nom-du-fichier.md
    sortie: La décision qui ferme l’étape, et qui la prend.
    prompt: Ce que l’agent doit faire, lire et écrire pendant l’étape.

    Les noms de fichier ne doivent pas être ceux d’un autre playbook du dossier : Îlot devine l’étape d’un projet \
    d’après les fichiers présents dans son dossier.
    """
  }
}
