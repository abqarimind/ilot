import Foundation

/// La barre de contexte au-dessus des étagères : chaque morceau est `nil` s’il n’y a rien à dire.
public struct CatalogContextBar: Equatable, Sendable {
  /// « Pour La Ruche ».
  public var project: String?
  /// « Développement › Design », ou le playbook seul.
  public var place: String?
  /// « avec Modèle Texte 5.5 ».
  public var model: String?
  /// « supposé » quand le modèle n’a pas été choisi.
  public var assumption: String?

  /// Les morceaux présents, dans l’ordre.
  public var parts: [String] {
    [project, place, model, assumption].compactMap(\.self)
  }
}

/// Les titres et phrases des étagères du catalogue, en français soigné.
public enum CatalogShelfText {
  public static let noProject = "Ouvre un projet pour des conseils à son étape"

  /// « Pour ce projet », « Ta trousse », le titre du playbook, « Partout ».
  public static func title(_ kind: CatalogShelf.Kind, playbooks: [Playbook]) -> String {
    switch kind {
    case .forProject: "Pour ce projet"
    case .kit: "Ta trousse"
    case .playbook(let id): CatalogContext.playbookTitle(id, in: playbooks)
    case .everywhere: "Partout"
    }
  }

  /// La ligne sous le titre : « Pour La Ruche, étape Design », « Ce que tu as déjà, vu avec Modèle Texte 5.5 »…
  public static func subtitle(_ kind: CatalogShelf.Kind, context: CatalogContext, playbooks: [Playbook]) -> String {
    switch kind {
    case .forProject:
      let project = "Pour " + (context.project ?? "ce projet")
      guard let stage = context.stage else { return project }
      return project + ", étape " + CatalogContext.stageTitle(stage, playbook: context.playbook, in: playbooks)
    case .kit:
      return "Ce que tu as déjà" + (context.model.map { ", vu avec \($0.name)" } ?? "")
    case .playbook:
      return "Conseillé à ses étapes"
    case .everywhere:
      return "Utile quel que soit le projet"
    }
  }

  /// « 1 autre, moins utile ici », « 4 autres, moins utiles ici » ; `nil` sans outil replié.
  public static func hidden(_ count: Int) -> String? {
    switch count {
    case ..<1: nil
    case 1: "1 autre, moins utile ici"
    default: "\(count) autres, moins utiles ici"
    }
  }

  /// « Déjà chez toi : A, B et C » ; `nil` sans nom.
  public static func alreadyHave(_ names: [String]) -> String? {
    guard let last = names.last else { return nil }
    let list = names.count == 1 ? last : names.dropLast().joined(separator: ", ") + " et " + last
    return "Déjà chez toi\u{202F}: " + list
  }

  public static func contextBar(_ context: CatalogContext, playbooks: [Playbook]) -> CatalogContextBar {
    var place: String?
    if let playbook = context.playbook {
      place = CatalogContext.playbookTitle(playbook, in: playbooks)
      if let stage = context.stage {
        place = (place ?? "") + " › " + CatalogContext.stageTitle(stage, playbook: playbook, in: playbooks)
      }
    }
    return CatalogContextBar(project: context.project.map { "Pour " + $0 }, place: place,
                             model: context.model.map { "avec " + $0.name },
                             assumption: context.model != nil && context.modelIsAssumed ? "supposé" : nil)
  }
}
