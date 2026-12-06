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
  /// Le nom du projet seul, à choisir dans un menu après `CatalogShelfText.projectLead`.
  public var projectName: String?
  /// Le nom du modèle seul, à choisir dans un menu après `CatalogShelfText.modelLead`.
  public var modelName: String?

  /// « avec » après un projet ; « Avec » quand la barre commence par le modèle (aucun projet).
  public var modelLead: String {
    projectName == nil ? CatalogShelfText.modelLead.capitalized : CatalogShelfText.modelLead
  }

  /// « (supposé) », posé après le nom du modèle.
  public var assumptionNote: String? {
    assumption.map { "(\($0))" }
  }

  /// Les morceaux présents, dans l’ordre.
  public var parts: [String] {
    [project, place, model, assumption].compactMap(\.self)
  }
}

/// Un morceau de phrase : du texte, ou le nom d’une fiche qui mène à elle.
public enum CatalogTextPiece: Equatable, Sendable {
  case text(String)
  case entry(id: String, name: String)
}

/// Les titres et phrases des étagères du catalogue, en français soigné.
public enum CatalogShelfText {
  public static let noProject = "Ouvre un projet pour des conseils à son étape"
  public static let noProjectDetail = "Un projet suivi avec un playbook reçoit ici les outils de son étape en cours."
  /// Les mots qui amorcent les menus de la barre de contexte : « Pour La Ruche », « avec Modèle Texte 5.5 ».
  public static let projectLead = "Pour"
  public static let modelLead = "avec"
  public static let projectMenu = "Projet regardé"
  public static let modelMenu = "Modèle regardé"
  /// Rendre le choix du modèle à Îlot : le modèle vu en dernier, sinon le plus récent.
  public static let modelAutomatic = "Laisser Îlot choisir"

  /// « Pour ce projet » sans aucun outil pour l’étape.
  public static let forProjectEmpty = "Rien de conseillé pour cette étape pour l’instant."
  public static let allCatalog = "Tout le catalogue"
  /// Le bouton qui replie les outils dépliés d’une étagère.
  public static let collapse = "Replier"
  /// Depuis la liste complète, retour aux étagères.
  public static let backToShelves = "Retour aux conseils"

  // MARK: Ta trousse

  public static let kitInvite =
    "Îlot peut lire les noms de tes skills, plugins et connecteurs, jamais leur contenu ni tes clés. Rien ne quitte ton Mac."
  public static let readInstallation = "Lire mon installation"
  public static let later = "Plus tard"
  public static let unreadable = "Certaines listes n’ont pas pu être lues"
  /// Une trousse vide, sans lecture de l’installation.
  public static let kitEmpty = "Marque « Je l’ai » sur une fiche pour la retrouver ici."

  // MARK: Fiche

  public static let forYouHere = "Pour toi, ici"
  public static let haveIt = "Je l’ai"
  public static let notForMe = "Pas pour moi"
  public static let haveItHelp = "Le ranger dans ta trousse"
  public static let notForMeHelp = "Ne plus le voir dans les conseils"

  /// « Pour ce projet », « Ta trousse », le titre du playbook, « Partout ».
  public static func title(_ kind: CatalogShelf.Kind, playbooks: [Playbook]) -> String {
    switch kind {
    case .forProject: "Pour ce projet"
    case .kit: "Ta trousse"
    case .playbook(let id): CatalogContext.playbookTitle(id, in: playbooks)
    case .everywhere: "Partout"
    }
  }

  /// La ligne sous le titre : « Du plus utile au moins utile à l’étape Design », « Ce que tu as déjà, vu avec Modèle Texte 5.5 »…
  public static func subtitle(_ kind: CatalogShelf.Kind, context: CatalogContext, playbooks: [Playbook]) -> String {
    switch kind {
    case .forProject:
      guard let stage = context.stage else { return "Du plus utile au moins utile dans ce playbook" }
      return "Du plus utile au moins utile à l’étape " + CatalogContext.stageTitle(stage, playbook: context.playbook, in: playbooks)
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

  /// La puce d’une carte, seulement quand le verdict n’est pas celui qu’on attend sur cette étagère : « à considérer »
  /// sur les étagères de conseils, « déjà chez toi » dans la trousse.
  public static func cardVerdict(_ pick: CatalogPick, on kind: CatalogShelf.Kind, model: CatalogModel?) -> String? {
    let expected: PickVerdict = kind == .kit ? .alreadyHave : .consider
    return pick.verdict == expected ? nil : CatalogReasonText.verdict(pick.verdict, model: model)
  }

  /// La même phrase que `alreadyHave`, en morceaux : chaque nom mène à sa fiche.
  public static func alreadyHavePieces(_ items: [(id: String, name: String)]) -> [CatalogTextPiece] {
    guard !items.isEmpty else { return [] }
    var pieces: [CatalogTextPiece] = [.text("Déjà chez toi\u{202F}: ")]
    for (index, item) in items.enumerated() {
      if index > 0 { pieces.append(.text(index == items.count - 1 ? " et " : ", ")) }
      pieces.append(.entry(id: item.id, name: item.name))
    }
    return pieces
  }

  public static func contextBar(_ context: CatalogContext, playbooks: [Playbook]) -> CatalogContextBar {
    var place: String?
    if let playbook = context.playbook {
      place = CatalogContext.playbookTitle(playbook, in: playbooks)
      if let stage = context.stage {
        place = (place ?? "") + " › " + CatalogContext.stageTitle(stage, playbook: playbook, in: playbooks)
      }
    }
    return CatalogContextBar(project: context.project.map { projectLead + " " + $0 }, place: place,
                             model: context.model.map { modelLead + " " + $0.name },
                             assumption: context.model != nil && context.modelIsAssumed ? "supposé" : nil,
                             projectName: context.project, modelName: context.model?.name)
  }
}
