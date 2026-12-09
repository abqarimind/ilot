import Foundation

/// L’affiche d’un playbook : ce qu’un humain doit saisir d’un coup d’œil, comme un agent lit le nom et la description
/// d’une skill. La promesse, les outils (les modèles rangés derrière leur fournisseur), puis chaque étape avec le geste
/// des agents et ce que toi seul fais. Tout est calculé ici ; la vue ne fait que le dessiner.
public struct PlaybookPoster: Equatable, Sendable {
  /// Un outil de l’affiche : un connecteur, une app, ou un modèle servi par un fournisseur.
  public struct Tool: Equatable, Sendable, Identifiable {
    /// Le slug du nom : l’identifiant qui relie l’outil aux étapes et à son logo.
    public var id: String
    public var name: String
    /// À quoi il sert (« vectoriser ») ; `nil` si le playbook ne le dit pas.
    public var purpose: String?
    public var spendsMoney: Bool
  }

  /// Une tuile de la rangée d’outils : un outil seul, ou un fournisseur avec ses modèles cachés derrière lui.
  public struct Group: Equatable, Sendable, Identifiable {
    public enum Kind: Equatable, Sendable { case tool, provider }
    public var id: String
    public var name: String
    public var kind: Kind
    /// Les modèles d’un fournisseur ; l’outil lui-même pour une tuile seule.
    public var members: [Tool]
  }

  /// Une colonne du parcours.
  public struct Stage: Equatable, Sendable, Identifiable {
    public enum Mark: Equatable, Sendable { case start, middle, end }
    public var id: String
    public var number: Int
    public var title: String
    public var mark: Mark
    /// Le geste dessiné : celui du playbook, sinon « enchaîner ».
    public var pattern: AgentPattern
    /// Le playbook a dit le geste (`geste:`).
    public var patternDeclared: Bool
    /// Les outils de l’étape, par identifiant, dans l’ordre écrit.
    public var tools: [String]
    /// Deux lignes au plus : deux outils, ou le premier puis « +N ».
    public var shownTools: [String]
    public var hiddenToolCount: Int
    /// Ce que toi seul fais : les interventions écrites, puis la décision de la porte si elle n’y est pas déjà.
    public var acts: [HumanAct]
    /// Une ligne : la première balise, les autres derrière « +N ».
    public var shownAct: HumanAct?
    public var hiddenActCount: Int
    /// La décision de sortie, et qui la prend.
    public var exit: String
    public var decider: String?
    /// Le fichier que l’étape produit.
    public var artifact: String?
  }

  /// Combien de fois tu interviens, et comment.
  public struct Counts: Equatable, Sendable {
    public var stages: Int
    public var decisions: Int
    public var steers: Int
    public var payments: Int
    /// Comptes à créer et connexions.
    public var accesses: Int
    public var total: Int { decisions + steers + payments + accesses }
  }

  public var playbookID: String
  public var title: String
  /// La promesse en une phrase (`description:`) ; `nil` si le playbook n’en a pas.
  public var promise: String?
  /// « Playbook · v1.0.0 · Atelier Fanal ».
  public var kicker: String
  public var groups: [Group]
  public var stages: [Stage]
  public var counts: Counts

  public init(playbook: Playbook) {
    playbookID = playbook.id
    title = playbook.title
    promise = playbook.description
    kicker = PosterText.kicker(version: playbook.version, authors: playbook.authors, source: playbook.source)
    groups = Self.groups(of: playbook)
    let last = playbook.stages.count - 1
    stages = playbook.stages.enumerated().map { index, stage in
      let tools = stage.tools.map { Playbook.slug($0.name) }
      let shown = tools.count > 2 ? Array(tools.prefix(1)) : tools
      var acts = stage.interventions
      if stage.gate == .human, !acts.contains(where: { $0.kind == .decide }) { acts.append(HumanAct(kind: .decide)) }
      return Stage(id: stage.id, number: index + 1, title: stage.title,
                   mark: index == 0 ? .start : index == last ? .end : .middle,
                   pattern: stage.pattern ?? .chain, patternDeclared: stage.pattern != nil,
                   tools: tools, shownTools: shown, hiddenToolCount: tools.count - shown.count,
                   acts: acts, shownAct: acts.first, hiddenActCount: max(0, acts.count - 1),
                   exit: stage.exit, decider: stage.decider, artifact: stage.artifacts.first)
    }
    let acts = stages.flatMap(\.acts).map(\.kind)
    counts = Counts(stages: stages.count, decisions: acts.filter { $0 == .decide }.count,
                    steers: acts.filter { $0 == .steer }.count, payments: acts.filter { $0 == .pay }.count,
                    accesses: acts.filter { $0 == .account || $0 == .signIn }.count)
  }

  /// Les étapes (indices) où sert un outil, ou l’un des modèles d’un fournisseur.
  public func stageIndices(using id: String) -> [Int] {
    let ids = Set(groups.first { $0.id == id }.map { $0.members.map(\.id) + [$0.id] } ?? [id])
    return stages.indices.filter { !ids.isDisjoint(with: stages[$0].tools) }
  }

  /// Le nom écrit d’un outil, d’un modèle ou d’un fournisseur, d’après son identifiant.
  public func toolName(_ id: String) -> String {
    for group in groups {
      if group.id == id { return group.name }
      if let member = group.members.first(where: { $0.id == id }) { return member.name }
    }
    return id
  }

  /// Les outils d’une étape, avec leur nom et leur rôle, pour la phrase « Avec … ».
  public func tools(of stageIndex: Int) -> [Tool] {
    stages[stageIndex].tools.compactMap { id in groups.lazy.flatMap(\.members).first { $0.id == id } }
  }

  /// Les tuiles qu’utilise une étape, dans l’ordre de la rangée.
  public func groupIDs(for stageIndex: Int) -> [String] {
    let used = Set(stages[stageIndex].tools)
    return groups.filter { group in group.members.contains { used.contains($0.id) } || used.contains(group.id) }.map(\.id)
  }

  /// Les tuiles dans l’ordre où les outils apparaissent ; les modèles derrière leur fournisseur, puis les connecteurs
  /// du playbook qu’aucune étape ne cite.
  private static func groups(of playbook: Playbook) -> [Group] {
    var groups: [Group] = []
    func add(_ tool: StageTool) {
      let member = Tool(id: Playbook.slug(tool.name), name: tool.name, purpose: tool.purpose,
                        spendsMoney: tool.access == .spendsMoney)
      if let provider = tool.provider {
        let id = Playbook.slug(provider)
        if let index = groups.firstIndex(where: { $0.id == id }) {
          if groups[index].kind == .tool { groups[index] = Group(id: id, name: provider, kind: .provider, members: []) }
          if !groups[index].members.contains(where: { $0.id == member.id }) { groups[index].members.append(member) }
        } else {
          groups.append(Group(id: id, name: provider, kind: .provider, members: [member]))
        }
      } else if !groups.contains(where: { $0.id == member.id || $0.members.contains { $0.id == member.id } }) {
        groups.append(Group(id: member.id, name: tool.name, kind: .tool, members: [member]))
      }
    }
    playbook.stages.flatMap(\.tools).forEach(add)
    playbook.connectors.forEach(add)
    return groups
  }
}
