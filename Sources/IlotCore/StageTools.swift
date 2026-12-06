import Foundation

/// Un outil prévu pour une étape, rapproché du catalogue : la fiche s’il en a une, et ce qu’il a le droit de faire.
public struct StageToolItem: Equatable, Sendable, Identifiable {
  public var tool: StageTool
  /// La fiche du catalogue dont l’identifiant est le slug du nom ; `nil` hors du catalogue.
  public var entry: CatalogEntry?
  /// L’étiquette du playbook, sinon l’accès de la fiche si c’est un connecteur.
  public var access: ToolAccess?

  public var id: String { tool.name }

  /// « Context7 · lecture » : le nom de la fiche s’il y en a une, sinon celui du playbook.
  public var title: String {
    PlaybookText.tool(name: entry?.name ?? tool.name, access: access)
  }
}

/// Les outils d’une étape, prêts à afficher sous la décision de la carte « Prochaine porte », avec leur résumé.
public struct StageTools: Equatable, Sendable {
  public var items: [StageToolItem]
  /// « 2 outils · 1 écrit · 1 engage de l’argent » ; `nil` sans outil.
  public var summary: String?

  public init(stage: PlaybookStage, catalog: Catalog) {
    items = stage.tools.map { tool in
      let entry = catalog.entry(Playbook.slug(tool.name))
      var inherited: ToolAccess?
      if case .connector(let access, _, _, _)? = entry?.details { inherited = access }
      return StageToolItem(tool: tool, entry: entry, access: tool.access ?? inherited)
    }
    summary = items.isEmpty ? nil : PlaybookText.toolsSummary(
      count: items.count, writes: items.filter { $0.access == .write }.count,
      spends: items.filter { $0.access == .spendsMoney }.count)
  }
}
