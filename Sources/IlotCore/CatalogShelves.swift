import Foundation

/// Une étagère du catalogue : quelques outils montrés, les autres repliés, et ce que la personne a déjà, à part.
public struct CatalogShelf: Identifiable, Equatable, Sendable {
  public enum Kind: Hashable, Sendable {
    /// L’étape en cours du projet ouvert.
    case forProject
    /// Ce qui est déjà là.
    case kit
    /// Un playbook, par son identifiant.
    case playbook(String)
    /// Les outils conseillés partout.
    case everywhere
  }

  public var kind: Kind
  /// Au plus le quota, dans l’ordre de `CatalogRelevance.ordered`.
  public var shown: [CatalogPick]
  /// Au-delà du quota, les doublons et ce dont on n’a plus besoin.
  public var hidden: [CatalogPick]
  /// Ce que la personne a déjà, hors quota.
  public var alreadyHave: [CatalogPick]

  public var id: Kind { kind }

  public var isEmpty: Bool {
    shown.isEmpty && hidden.isEmpty && alreadyHave.isEmpty
  }
}

/// Range le catalogue en étagères : pour ce projet, ta trousse, un playbook après l’autre, partout.
public enum CatalogShelves {
  /// « Pour ce projet » seulement avec un playbook dans le contexte (même vide) ; les autres étagères sont omises
  /// quand elles sont vides. Une fiche marquée « pas pour moi » n’apparaît nulle part.
  public static func shelves(_ catalog: Catalog, playbooks: [Playbook], context: CatalogContext,
                             cap: Int = 7) -> [CatalogShelf] {
    func picks(_ context: CatalogContext, where keep: (CatalogEntry) -> Bool = { _ in true }) -> [CatalogPick] {
      catalog.entries.filter(keep)
        .map { CatalogRelevance.pick($0, in: catalog, playbooks: playbooks, context: context) }
        .filter { $0.verdict != .notForMe }
    }

    var shelves: [CatalogShelf] = []
    if context.playbook != nil {
      let near: Set<StageFit> = [.planned, .stage, .playbook]
      shelves.append(split(.forProject, picks(context).filter { near.contains($0.fit) }, cap: cap))
    }

    let kit = kit(picks(context) { context.presence[$0.id] != nil }, cap: cap)
    if !kit.isEmpty { shelves.append(kit) }

    for playbook in playbooks {
      var scope = context
      scope.playbook = playbook.id
      scope.stage = nil
      scope.planned = []
      let shelf = split(.playbook(playbook.id), picks(scope).filter { $0.fit == .stage || $0.fit == .playbook },
                        cap: cap)
      if !shelf.isEmpty { shelves.append(shelf) }
    }

    var anywhere = context
    anywhere.playbook = nil
    anywhere.stage = nil
    anywhere.planned = []
    let everywhere = split(.everywhere, picks(anywhere) { $0.stages.contains(.everywhere) }, cap: cap)
    if !everywhere.isEmpty { shelves.append(everywhere) }
    return shelves
  }

  /// Tant que la lecture de l’installation n’est pas acceptée, « Ta trousse » garde sa place, vide au besoin : juste
  /// après « Pour ce projet », sinon en tête. Elle y porte l’invitation, ou le lien qui la relance.
  public static func keepingKit(_ shelves: [CatalogShelf], readsEnvironment: Bool?) -> [CatalogShelf] {
    guard readsEnvironment != true, !shelves.contains(where: { $0.kind == .kit }) else { return shelves }
    var arranged = shelves
    let index = arranged.first?.kind == .forProject ? 1 : 0
    arranged.insert(CatalogShelf(kind: .kit, shown: [], hidden: [], alreadyHave: []), at: index)
    return arranged
  }

  /// Ce qui est déjà là va à part ; les `cap` premiers à considérer sont montrés ; le reste est replié.
  private static func split(_ kind: CatalogShelf.Kind, _ picks: [CatalogPick], cap: Int) -> CatalogShelf {
    let ordered = CatalogRelevance.ordered(picks)
    let consider = ordered.filter { $0.verdict == .consider }
    let others = ordered.filter { $0.verdict != .consider && $0.verdict != .alreadyHave }
    return CatalogShelf(kind: kind, shown: Array(consider.prefix(max(cap, 0))),
                        hidden: Array(consider.dropFirst(max(cap, 0))) + others,
                        alreadyHave: ordered.filter { $0.verdict == .alreadyHave })
  }

  /// Ta trousse : ce qui recule d’abord (plus besoin, remplacé en partie, moins utile), puis l’ordre habituel.
  /// Tout y est déjà là : rien ne va dans `alreadyHave`.
  private static func kit(_ picks: [CatalogPick], cap: Int) -> CatalogShelf {
    let ordered = CatalogRelevance.ordered(picks).enumerated().sorted { lhs, rhs in
      (recession(lhs.element), lhs.offset) < (recession(rhs.element), rhs.offset)
    }.map(\.element)
    return CatalogShelf(kind: .kit, shown: Array(ordered.prefix(max(cap, 0))),
                        hidden: Array(ordered.dropFirst(max(cap, 0))), alreadyHave: [])
  }

  private static func recession(_ pick: CatalogPick) -> Int {
    if pick.verdict == .noLongerNeeded { return 0 }
    switch pick.effect?.effect {
    case .replaced?: return 0
    case .partlyReplaced?: return 1
    case .lessUseful?: return 2
    default: return 3
    }
  }
}
