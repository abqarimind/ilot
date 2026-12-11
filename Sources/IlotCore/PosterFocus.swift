import Foundation

/// Ce que l’affiche met en avant selon ce qu’on survole, ou l’étape que l’explication est en train de jouer. Au repos,
/// tous les outils se voient ; sur une étape, seuls les siens restent, et les fournisseurs concernés montrent leurs
/// modèles ; sur un outil, les étapes où il ne sert pas s’effacent.
public struct PosterFocus: Equatable, Sendable {
  public var hoveredStage: Int?
  /// L’étape que joue l’explication du début ; `nil` une fois finie ou interrompue.
  public var introStage: Int?
  /// Une tuile (outil seul ou fournisseur) survolée.
  public var hoveredGroup: String?
  /// Un modèle survolé, dans un fournisseur ouvert.
  public var hoveredTool: String?
  /// La dernière étape cliquée : le détail la garde quand rien n’est survolé.
  public var selectedStage = 0

  public init() {}

  /// L’étape mise en avant : survolée, sinon jouée par l’explication.
  public var activeStage: Int? { hoveredStage ?? introStage }

  /// L’étape dont le détail s’affiche.
  public var shownStage: Int { activeStage ?? selectedStage }

  /// Une tuile reste visible au repos, et sur une étape seulement si l’étape s’en sert.
  public func isVisible(group id: String, in poster: PlaybookPoster) -> Bool {
    guard let stage = activeStage, poster.stages.indices.contains(stage) else { return true }
    return poster.groupIDs(for: stage).contains(id)
  }

  /// Un fournisseur montre ses modèles quand on le survole, ou quand l’étape mise en avant se sert de l’un d’eux.
  public func isOpen(group: PlaybookPoster.Group, in poster: PlaybookPoster) -> Bool {
    guard group.kind == .provider else { return false }
    if hoveredGroup == group.id || group.members.contains(where: { $0.id == hoveredTool }) { return true }
    guard let stage = activeStage, poster.stages.indices.contains(stage) else { return false }
    return group.members.contains { poster.stages[stage].tools.contains($0.id) }
  }

  /// Un outil est cerclé quand l’étape mise en avant s’en sert, ou quand on le survole.
  public func isLit(tool id: String, in poster: PlaybookPoster) -> Bool {
    if let stage = activeStage, poster.stages.indices.contains(stage) { return poster.stages[stage].tools.contains(id) }
    return hoveredTool == id
  }

  /// Sur un outil ou un fournisseur survolé, les étapes qui ne s’en servent pas s’effacent.
  public func isDimmed(stage index: Int, in poster: PlaybookPoster) -> Bool {
    guard activeStage == nil, let id = hoveredTool ?? hoveredGroup else { return false }
    return !poster.stageIndices(using: id).contains(index)
  }
}
