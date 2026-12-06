import Foundation

/// La place d’un outil dans le projet, de la plus proche à la plus lointaine (l’ordre sert au tri).
public enum StageFit: Int, Comparable, Sendable {
  /// Le playbook le prévoit à l’étape en cours (`outils:`).
  case planned
  /// La fiche le conseille pour l’étape en cours ; sans étape, pour une étape du playbook.
  case stage
  /// La fiche le conseille pour tout le playbook.
  case playbook
  /// La fiche le conseille partout.
  case everywhere
  case none

  public static func < (lhs: StageFit, rhs: StageFit) -> Bool {
    lhs.rawValue < rhs.rawValue
  }
}

/// Ce que la personne a à faire de l’outil.
public enum PickVerdict: Equatable, Sendable {
  case consider
  case alreadyHave
  /// Un outil de même rôle est déjà là : son nom.
  case overlaps(String)
  /// Le modèle choisi le remplace.
  case noLongerNeeded
  /// Marqué « pas pour moi ».
  case notForMe
}

/// Une raison de la place et du verdict d’un outil, mise en phrase par `CatalogReasonText`.
public enum CatalogReason: Equatable, Sendable {
  /// Le titre de l’étape en cours.
  case planned(stage: String)
  /// Le titre de l’étape conseillée.
  case fitsStage(stage: String)
  /// Le titre du playbook.
  case fitsPlaybook(String)
  case everywhere
  /// L’avis le plus récent qui dit pourquoi.
  case why(RelevanceLine)
  /// L’avis le plus récent qui dit quand s’en passer.
  case notIf(RelevanceLine)
  /// L’effet du modèle choisi, jugé avec lui ou hérité d’un modèle plus ancien.
  case effect(InheritedEffect, model: CatalogModel)
  /// Le modèle choisi concerne l’outil, et personne ne l’a encore jugé avec lui ni avec un modèle plus ancien.
  case notYetJudged(CatalogModel)
  case present(Presence)
  /// Le nom de l’outil de même rôle déjà là.
  case overlaps(String)
  /// Le statut, s’il n’est pas « à essayer ».
  case status(CatalogStatus)
  /// L’avis qui dit pourquoi est signé « à valider ».
  case unverified
}

/// Un outil jugé pour un contexte : sa place, son verdict, l’effet du modèle choisi et les raisons, la première
/// expliquant la place.
public struct CatalogPick: Identifiable, Equatable, Sendable {
  public var entry: CatalogEntry
  public var fit: StageFit
  public var verdict: PickVerdict
  public var effect: InheritedEffect?
  public var reasons: [CatalogReason]

  public var id: String { entry.id }

  /// La raison au pied d’une carte : sa place si elle en a une, sinon ce qui est déjà là. Dans la trousse, regardée à
  /// travers un modèle : l’effet de ce modèle d’abord (sauf s’il est déjà dit par « Plus besoin »), puis ce qui est là.
  public func footnote(on kind: CatalogShelf.Kind) -> CatalogReason? {
    let place = reasons.first { reason in
      switch reason {
      case .planned, .fitsStage, .fitsPlaybook, .everywhere: true
      default: false
      }
    }
    let presence = reasons.first { if case .present = $0 { true } else { false } }
    guard kind == .kit else { return place ?? presence }
    let effect = verdict == .noLongerNeeded ? nil : reasons.first { if case .effect = $0 { true } else { false } }
    return effect ?? presence ?? place
  }
}

/// Juge et range les outils du catalogue pour un projet.
public enum CatalogRelevance {
  public static func pick(_ entry: CatalogEntry, in catalog: Catalog, playbooks: [Playbook],
                          context: CatalogContext) -> CatalogPick {
    let (fit, stageID) = placement(entry, context)
    let effect = context.model.flatMap { catalog.effect(of: entry, for: $0) }
    let verdict = judge(entry, effect: effect, catalog: catalog, context: context)

    var reasons: [CatalogReason] = []
    switch fit {
    case .planned:
      reasons.append(.planned(stage: context.stage.map {
        CatalogContext.stageTitle($0, playbook: context.playbook, in: playbooks)
      } ?? ""))
    case .stage:
      reasons.append(.fitsStage(stage: CatalogContext.stageTitle(stageID ?? "", playbook: context.playbook,
                                                                  in: playbooks)))
    case .playbook:
      reasons.append(.fitsPlaybook(CatalogContext.playbookTitle(context.playbook ?? "", in: playbooks)))
    case .everywhere:
      reasons.append(.everywhere)
    case .none:
      break
    }
    if let line = entry.latestWhy { reasons.append(.why(line)) }
    if let line = entry.latestNotIf { reasons.append(.notIf(line)) }
    if let model = context.model {
      if let effect {
        reasons.append(.effect(effect, model: model))
      } else if catalog.concerns(model, entry) {
        reasons.append(.notYetJudged(model))
      }
    }
    if let presence = context.presence[entry.id] { reasons.append(.present(presence)) }
    if case .overlaps(let name) = verdict { reasons.append(.overlaps(name)) }
    if entry.status != .toTry { reasons.append(.status(entry.status)) }
    if let line = entry.latestWhy, CatalogReasonText.isUnverified(line) { reasons.append(.unverified) }

    return CatalogPick(entry: entry, fit: fit, verdict: verdict, effect: effect, reasons: reasons)
  }

  /// La place, puis l’effet (renforcé d’abord, remplacé en dernier), le statut, l’open source d’abord, le nom et
  /// enfin l’identifiant : le même ordre quel que soit l’ordre reçu.
  public static func ordered(_ picks: [CatalogPick]) -> [CatalogPick] {
    picks.sorted { lhs, rhs in
      let left = key(lhs), right = key(rhs)
      if left != right { return left < right }
      switch lhs.entry.name.localizedStandardCompare(rhs.entry.name) {
      case .orderedAscending: return true
      case .orderedDescending: return false
      case .orderedSame: return lhs.id < rhs.id
      }
    }
  }

  /// Du plus utile au moins utile : renforcé 0 ; inchangé, transformé ou sans effet 1 ; moins utile 2 ; remplacé en
  /// partie 3 ; remplacé 4.
  public static func effectRank(_ effect: RelevanceEffect?) -> Int {
    switch effect {
    case .reinforced?: 0
    case .unchanged?, .transformed?, nil: 1
    case .lessUseful?: 2
    case .partlyReplaced?: 3
    case .replaced?: 4
    }
  }

  private static func key(_ pick: CatalogPick) -> (Int, Int, Int, Int) {
    let status = CatalogStatus.allCases.firstIndex(of: pick.entry.status) ?? 0
    return (pick.fit.rawValue, effectRank(pick.effect?.effect), status, pick.entry.openSource == true ? 0 : 1)
  }

  /// La place la plus proche que donnent le plan de l’étape et les étapes conseillées, et l’étape conseillée qui la
  /// donne. Sans étape dans le contexte, toute étape du playbook convient (étagère d’un playbook).
  static func placement(_ entry: CatalogEntry, _ context: CatalogContext) -> (StageFit, stage: String?) {
    if context.planned.contains(entry.id) { return (.planned, context.stage) }
    var best: (fit: StageFit, stage: String?) = (.none, nil)
    for ref in entry.stages {
      let fit: StageFit
      if ref.isEverywhere {
        fit = .everywhere
      } else if let playbook = context.playbook, ref.playbook == playbook {
        if ref.stage == nil {
          fit = .playbook
        } else if context.stage == nil || ref.covers(playbook: playbook, stage: context.stage) {
          fit = .stage
        } else {
          continue
        }
      } else {
        continue
      }
      if fit < best.fit { best = (fit, ref.stage) }
    }
    return best
  }

  /// Dans l’ordre : pas pour moi, plus besoin, déjà là, doublon d’un outil de même rôle déjà là, à considérer.
  static func judge(_ entry: CatalogEntry, effect: InheritedEffect?, catalog: Catalog,
                    context: CatalogContext) -> PickVerdict {
    if context.marks.mark(for: entry.id) == .notForMe { return .notForMe }
    if effect?.effect == .replaced { return .noLongerNeeded }
    if context.presence[entry.id] != nil { return .alreadyHave }
    if let role = entry.role {
      let twin = catalog.entries
        .filter { $0.id != entry.id && $0.role == role && context.presence[$0.id] != nil }
        .min { lhs, rhs in
          let order = lhs.name.localizedStandardCompare(rhs.name)
          return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
      if let twin { return .overlaps(twin.name) }
    }
    return .consider
  }
}
