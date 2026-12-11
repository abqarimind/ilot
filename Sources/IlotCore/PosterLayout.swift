import Foundation

/// Le rangement de l’affiche selon la taille du playbook. Un petit playbook garde la feuille habituelle ; un grand
/// l’élargit, puis fait défiler le parcours plutôt que d’écraser ses colonnes. Les tuiles d’outils passent à la ligne,
/// et chaque rangée tient même quand ses fournisseurs étalent leurs modèles : rien ne saute au survol.
public struct PosterLayout: Equatable, Sendable {
  public static let baseWidth = 860.0
  /// Au-delà, la feuille dépasserait une fenêtre ordinaire.
  public static let maxWidth = 1160.0
  public static let margin = 24.0
  /// En dessous, un titre d’étape de deux mots ne tient plus sur deux lignes.
  public static let minColumn = 108.0
  /// Une tuile, le pas entre deux cartes étalées, l’écart entre deux tuiles.
  public static let tile = 78.0
  public static let tileStep = 86.0
  public static let tileGap = 16.0

  public let sheetWidth: Double
  public let columnWidth: Double
  /// Le parcours est plus large que la feuille : il défile à l’horizontale.
  public let railScrolls: Bool
  /// Les tuiles (indices dans `PlaybookPoster.groups`), rangée par rangée.
  public let deckRows: [[Int]]

  public init(poster: PlaybookPoster) {
    self.init(stageCount: poster.stages.count,
              modelCounts: poster.groups.map { $0.kind == .provider ? $0.members.count : 0 })
  }

  /// `modelCounts` : pour chaque tuile, le nombre de modèles cachés derrière elle (zéro pour un outil seul).
  public init(stageCount: Int, modelCounts: [Int]) {
    let count = Double(max(stageCount, 1))
    let wanted = count * Self.minColumn + 2 * Self.margin
    sheetWidth = min(max(Self.baseWidth, wanted), Self.maxWidth)
    let inner = sheetWidth - 2 * Self.margin
    columnWidth = max(Self.minColumn, inner / count)
    railScrolls = columnWidth * count > inner + 0.5

    var rows: [[Int]] = []
    var current: [Int] = []
    var used = 0.0
    for (index, models) in modelCounts.enumerated() {
      let width = Self.openWidth(models: models)
      let needed = current.isEmpty ? width : used + Self.tileGap + width
      if needed > inner, !current.isEmpty {
        rows.append(current)
        current = []
        used = width
      } else {
        used = needed
      }
      current.append(index)
    }
    if !current.isEmpty { rows.append(current) }
    deckRows = rows
  }

  /// La largeur d’une tuile quand elle étale ses modèles.
  public static func openWidth(models: Int) -> Double { tile + tileStep * Double(max(models, 0)) }
}
