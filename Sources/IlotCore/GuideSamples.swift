import Foundation

/// Les données inventées des schémas des guides. Les étapes viennent du playbook fourni, jamais d’une copie : un
/// guide ne peut pas montrer une étape qui n’existe plus.
public enum GuideSamples {
  /// Le playbook des exemples : la base, « Développement ».
  public static let playbook = Playbook.development

  /// La session qui t’attend dans l’îlot dessiné.
  public static let waitingProject = "La Ruche"
  public static let waitingSubtitle = "Une question t’est posée"
  public static let waitingElapsed = IslandText.elapsed(seconds: 4 * 60)
  public static let brief: [(label: String, text: String)] = [
    ("Objectif", "Migrer les fiches ruchers"),
    ("Fait", "Schéma créé, 412 fiches copiées"),
    ("Ensuite", "Valider les fiches incomplètes"),
  ]

  /// Les sessions du schéma d’ensemble : le nom, et si elle t’attend.
  public static let sessions: [(project: String, waiting: Bool)] = [
    ("Site DELTA", false),
    (waitingProject, true),
    ("CRM DELTA", false),
  ]

  /// L’étape de la prochaine porte, et le cycle de l’anneau.
  public static var gateStage: PlaybookStage { playbook.stages[2] }
  public static let cycle = 2

  /// Le dossier du projet, dans le schéma de la détection.
  public static let projectFolder = "la-ruche"

  /// Un fichier du dossier d’un projet : à la racine, ou dans un sous-dossier que l’app regarde.
  public struct File: Equatable, Sendable {
    public var name: String
    public var folder: String?

    public var path: String { folder.map { $0 + "/" + name } ?? name }
  }

  /// Le dossier d’un projet arrivé au bout de « Design ».
  public static let detectionFiles: [File] = [
    File(name: playbook.stages[0].artifacts[0], folder: "docs"),
    File(name: playbook.stages[1].artifacts[0], folder: "docs"),
    File(name: "README.md", folder: nil),
  ]

  /// L’étape qu’Îlot propose pour ce dossier : celle qui suit la dernière dont le fichier existe.
  public static var proposedStage: PlaybookStage { playbook.stages[2] }

  /// L’étape d’un fichier du dossier, s’il en prouve une.
  public static func stage(proving file: File) -> PlaybookStage? {
    playbook.stages.first { $0.artifacts.contains(file.name) }
  }
}
