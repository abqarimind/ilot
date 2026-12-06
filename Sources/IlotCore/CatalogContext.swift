import Foundation

/// Pourquoi Îlot sait que l’outil est déjà là.
public enum Presence: Equatable, Sendable {
  /// La personne l’a marqué « déjà chez moi ».
  case marked
  /// Îlot l’a vu installé : « skill », « plugin », « serveur MCP », « connecteur claude.ai », « application ».
  case installed(label: String)
}

/// Ce qu’Îlot sait au moment de conseiller : le projet ouvert, son étape, le modèle choisi, ce qui est déjà là.
public struct CatalogContext: Sendable {
  /// Le nom du projet ouvert.
  public var project: String?
  /// L’identifiant du playbook du projet.
  public var playbook: String?
  /// L’identifiant de l’étape en cours.
  public var stage: String?
  /// Les identifiants des fiches prévues par `outils:` à l’étape en cours (voir `plannedIDs`).
  public var planned: [String]
  /// Le modèle à travers lequel regarder le catalogue.
  public var model: CatalogModel?
  /// Le modèle n’a pas été choisi : Îlot suppose le plus récent.
  public var modelIsAssumed: Bool
  /// Par identifiant de fiche : ce qui est déjà là (voir `presence(marks:installed:)`).
  public var presence: [String: Presence]
  public var marks: CatalogMarks
  public var today: CatalogDay

  public init(project: String? = nil, playbook: String? = nil, stage: String? = nil, planned: [String] = [],
              model: CatalogModel? = nil, modelIsAssumed: Bool = false, presence: [String: Presence] = [:],
              marks: CatalogMarks = CatalogMarks(), today: CatalogDay = CatalogDay(date: Date())) {
    self.project = project
    self.playbook = playbook
    self.stage = stage
    self.planned = planned
    self.model = model
    self.modelIsAssumed = modelIsAssumed
    self.presence = presence
    self.marks = marks
    self.today = today
  }

  /// Ce qui est déjà là : ce qu’Îlot a vu installé (identifiant de fiche → libellé), sinon ce que la personne a
  /// marqué « déjà chez moi ». « Pas pour moi » ne dit rien de la présence.
  public static func presence(marks: CatalogMarks, installed: [String: String]) -> [String: Presence] {
    var presence = installed.mapValues { Presence.installed(label: $0) }
    for (id, record) in marks.records where record.mark == .have && presence[id] == nil {
      presence[id] = .marked
    }
    return presence
  }

  /// Les fiches prévues par une étape : ses outils dont le nom, passé en slug, est l’identifiant d’une fiche (la
  /// correspondance de `StageTools`), sans doublon.
  public static func plannedIDs(stage: PlaybookStage, catalog: Catalog) -> [String] {
    var seen: Set<String> = []
    return StageTools(stage: stage, catalog: catalog).items.compactMap(\.entry?.id).filter { seen.insert($0).inserted }
  }

  /// Le titre d’un playbook, son identifiant s’il est inconnu.
  public static func playbookTitle(_ id: String, in playbooks: [Playbook]) -> String {
    playbooks.first { $0.id == id }?.title ?? id
  }

  /// Le titre d’une étape d’un playbook, son identifiant si elle est inconnue.
  public static func stageTitle(_ id: String, playbook: String?, in playbooks: [Playbook]) -> String {
    playbooks.first { $0.id == playbook }?.stage(id)?.title ?? id
  }
}
