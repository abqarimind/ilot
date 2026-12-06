import Foundation

/// La voie suivie par un projet : toutes les étapes du playbook, ou seulement celles marquées `voie: courte`.
public enum PlaybookLane: String, Codable, Sendable, CaseIterable {
  case full
  case short
}

public extension Playbook {
  /// Au moins une étape porte `voie: courte`.
  var hasShortLane: Bool {
    stages.contains(where: \.inShortLane)
  }

  /// Le playbook réduit aux étapes de la voie. La voie complète garde tout ; un playbook sans voie courte aussi.
  func following(_ lane: PlaybookLane) -> Playbook {
    guard lane == .short, hasShortLane else { return self }
    var copy = self
    copy.stages = stages.filter(\.inShortLane)
    return copy
  }

  /// L’étape de la voie qui tient lieu de `stepID` : elle-même si la voie la garde, sinon la suivante de la voie la plus
  /// proche dans l’ordre du playbook, et à défaut (après la dernière) la précédente la plus proche. Une étape absente
  /// du playbook, ou `nil`, est rendue telle quelle : rien n’est inventé.
  func laneStep(for stepID: String?, in lane: PlaybookLane) -> String? {
    let kept = Set(following(lane).stages.map(\.id))
    guard let stepID, let index = index(of: stepID), !kept.contains(stepID) else { return stepID }
    if let next = stages[index...].first(where: { kept.contains($0.id) }) { return next.id }
    return stages[..<index].last { kept.contains($0.id) }?.id ?? stepID
  }
}

/// Ce que suit une fiche : son playbook réduit à sa voie, et la fiche dont l’étape est ramenée dans cette voie. L’anneau,
/// la porte, les décisions et le prompt partent de là.
public struct FollowedPlaybook: Equatable, Sendable {
  public var playbook: Playbook
  public var card: ProjectCard
  /// La voie réellement suivie : la voie courte seulement si le playbook en a une.
  public var lane: PlaybookLane

  /// L’étape en cours dans la voie ; `nil` sans étape posée.
  public var stage: PlaybookStage? {
    playbook.stage(card.step)
  }
}

public extension ProjectCard {
  /// Le playbook `full` (le playbook complet de la fiche) tel que la fiche le suit.
  func following(_ full: Playbook) -> FollowedPlaybook {
    let lane: PlaybookLane = self.lane == .short && full.hasShortLane ? .short : .full
    var card = self
    card.step = full.laneStep(for: step, in: lane)
    return FollowedPlaybook(playbook: full.following(lane), card: card, lane: lane)
  }

  /// La fiche propose « Voie complète / Voie courte » au début d’un cycle (aucune étape posée, ou la première), et
  /// seulement si le playbook a une voie courte.
  func offersLaneChoice(_ full: Playbook) -> Bool {
    guard full.hasShortLane else { return false }
    guard let step else { return true }
    return step == full.stages.first?.id || step == full.following(.short).stages.first?.id
  }

  /// Choisit la voie : le playbook devient un choix de l’utilisateur, et l’étape est ramenée dans la voie.
  mutating func setLane(_ lane: PlaybookLane, of full: Playbook) {
    self.lane = lane
    step = full.laneStep(for: step, in: lane)
    stepIsProposed = false
  }
}
