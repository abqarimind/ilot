import Foundation

/// La porte qui ferme une étape : une personne décide (`porte: humaine`, par défaut), ou l’étape n’a pas de décision
/// (`porte: aucune`) et l’on passe simplement à la suivante.
public enum GateKind: String, Equatable, Sendable {
  case human
  case none
}

/// Un verdict possible à la porte d’une étape (`verdicts:`). Le premier déclaré fait avancer l’étape ; un autre aussi
/// s’il est marqué « (suite) » ; les autres laissent l’étape en place.
public struct Verdict: Equatable, Sendable {
  /// Le libellé, sans le marqueur « (suite) ».
  public var label: String
  public var advances: Bool

  public init(label: String, advances: Bool) {
    self.label = label
    self.advances = advances
  }

  /// Le seul verdict d’une étape qui n’en déclare aucun.
  public static let gatePassed = Verdict(label: PlaybookText.gatePassed, advances: true)

  /// La règle des verdicts : le premier fait toujours avancer.
  static func normalized(_ verdicts: [Verdict]) -> [Verdict] {
    var verdicts = verdicts
    if !verdicts.isEmpty { verdicts[0].advances = true }
    return verdicts
  }
}

/// Un outil prévu pour une étape (`outils:`), ou un connecteur demandé par le playbook (`connecteurs:`) : son nom, tel
/// qu’écrit, ce qu’il a le droit de faire s’il est dit, et s’il est facultatif. Un nom qui, passé en slug, est
/// l’identifiant d’une fiche du catalogue désigne cet outil (voir `StageTools`).
public struct StageTool: Equatable, Sendable {
  public var name: String
  /// Lecture, écriture ou engage de l’argent ; `nil` si le playbook ne le dit pas (ou dit autre chose).
  public var access: ToolAccess?
  /// Le playbook s’en passe : « (facultatif) », « (optional) ».
  public var optional: Bool
  /// Le fournisseur qui donne accès à l’outil, souvent un modèle : « (via fal.ai) », « (via Claude) ».
  public var provider: String?
  /// À quoi il sert dans l’étape : « (pour vectoriser) », « (to execute) ».
  public var purpose: String?

  public init(name: String, access: ToolAccess? = nil, optional: Bool = false, provider: String? = nil,
              purpose: String? = nil) {
    self.name = name
    self.access = access
    self.optional = optional
    self.provider = provider
    self.purpose = purpose
  }

  /// « context7 (lecture) », « Régie (engage de l’argent, facultatif) », ou le nom seul : tel qu’il s’écrit dans le
  /// Markdown et dans le prompt.
  public var written: String {
    written(in: .french)
  }

  /// Le même, avec les étiquettes dans la langue demandée : « Régie (spends money, optional) ».
  public func written(in language: PlaybookKeyLanguage) -> String {
    var labels: [String] = []
    if let provider { labels.append(PlaybookKeys.viaPrefix + provider) }
    if let purpose { labels.append(PlaybookKeys.purposePrefix(in: language) + purpose) }
    if let access { labels.append(PlaybookKeys.access(access, in: language)) }
    if optional { labels.append(PlaybookKeys.optional(in: language)) }
    return labels.isEmpty ? name : name + " (" + labels.joined(separator: ", ") + ")"
  }
}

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
  /// Une personne décide à la sortie (par défaut), ou l’étape n’a pas de décision.
  public var gate: GateKind
  /// La personne ou le rôle qui prend la décision de sortie, s’il est nommé.
  public var decider: String?
  /// Les verdicts déclarés ; vide, l’app propose « Porte franchie ». Le premier fait toujours avancer.
  public var verdicts: [Verdict]
  /// L’étape est gardée dans la voie courte (`voie: courte`).
  public var inShortLane: Bool
  /// Les outils prévus pour l’étape (`outils:`), dans l’ordre écrit.
  public var tools: [StageTool]
  /// Le poste qui fait l’étape (`poste:`), par son nom de dossier dans le paquet (`postes/<nom>/AGENTS.md`).
  public var role: String?
  /// Comment les agents travaillent pendant l’étape (`geste:`) ; `nil` si le playbook ne le dit pas.
  public var pattern: AgentPattern?
  /// Les gestes que seule une personne peut faire pendant l’étape (`interventions:`), dans l’ordre écrit.
  public var interventions: [HumanAct]

  public init(id: String, title: String, artifacts: [String], exit: String, prompt: String, gate: GateKind = .human,
              decider: String? = nil, verdicts: [Verdict] = [], inShortLane: Bool = false, tools: [StageTool] = [],
              role: String? = nil, pattern: AgentPattern? = nil, interventions: [HumanAct] = []) {
    self.pattern = pattern
    self.interventions = interventions
    self.id = id
    self.title = title
    self.artifacts = artifacts
    self.exit = exit
    self.prompt = prompt
    self.gate = gate
    // Un décideur vide n’est pas un décideur : il ne s’écrit pas dans le Markdown.
    self.decider = decider?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? decider : nil
    self.verdicts = Verdict.normalized(verdicts)
    self.inShortLane = inShortLane
    self.tools = tools
    self.role = role?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? role : nil
  }

  /// Les choix à la porte : les verdicts déclarés, ou le seul « Porte franchie ».
  public var choices: [Verdict] {
    verdicts.isEmpty ? [.gatePassed] : verdicts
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
/// décideur: Le responsable produit        (facultatif, juste sous le titre, comme `poste:`, `porte:`,
///                                          `verdicts:`, `voie: courte` et `outils:`)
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
  /// La version du format (`format: playbook/1`), si le fichier la dit.
  public var formatVersion: String?
  /// Une phrase, affichée à l’installation et dans la galerie.
  public var description: String?
  /// La version du playbook, par exemple « 1.2.0 ».
  public var version: String?
  /// Des noms publics, jamais un e-mail.
  public var authors: [String]
  /// Par exemple « MIT », ou « tous droits réservés ».
  public var license: String?
  /// Les connecteurs que le playbook demande, sans jamais les installer (`connecteurs:`).
  public var connectors: [StageTool]
  /// Le rythme proposé aux projets qui le suivent (`rythme: chaque jeudi`) ; `nil` : un projet qui se finit.
  public var rhythm: LoopRhythm?

  public init(id: String, title: String, source: String? = nil, method: String? = nil, stages: [PlaybookStage],
              formatVersion: String? = nil, description: String? = nil, version: String? = nil, authors: [String] = [],
              license: String? = nil, connectors: [StageTool] = [], rhythm: LoopRhythm? = nil) {
    self.id = id
    self.title = title
    self.source = source
    self.method = method
    self.stages = stages
    self.formatVersion = formatVersion
    self.description = description
    self.version = version
    self.authors = authors
    self.license = license
    self.connectors = connectors
    // Un playbook ne connaît pas tes dates : son rythme n’a pas d’ancre.
    self.rhythm = rhythm?.unanchored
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

  /// Identifiant stable d’un titre : minuscules, sans accents, tirets.
  public static func slug(_ title: String) -> String {
    let folded = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
    let parts = folded.lowercased().split { !$0.isLetter && !$0.isNumber }
    return parts.joined(separator: "-")
  }
}
