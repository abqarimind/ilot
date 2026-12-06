import Foundation

/// L’effet d’un modèle sur un outil, tel qu’on peut le dire aujourd’hui : jugé avec ce modèle même, ou hérité du
/// plus récent modèle du même genre, arrivé avant, avec lequel quelqu’un a jugé l’outil.
public struct InheritedEffect: Equatable, Sendable {
  public var effect: RelevanceEffect
  /// Le modèle cité par l’avis retenu.
  public var judgedWith: CatalogModel
  /// L’avis retenu.
  public var line: RelevanceLine
  /// Vrai si l’avis cite le modèle demandé lui-même.
  public var isDirect: Bool

  public init(effect: RelevanceEffect, judgedWith: CatalogModel, line: RelevanceLine, isDirect: Bool) {
    self.effect = effect
    self.judgedWith = judgedWith
    self.line = line
    self.isDirect = isDirect
  }
}

public extension Catalog {
  /// Les modèles de texte et de code, du plus récent au plus ancien : ceux qu’on peut choisir pour regarder le
  /// catalogue.
  var textModels: [CatalogModel] {
    models.filter { $0.genre == .textCode }
  }

  /// Parmi les avis qui citent un modèle connu et portent un effet, ceux d’un modèle du même genre que `model` et
  /// arrivé au plus tard avec lui ; l’emporte le modèle le plus récent (le modèle demandé lui-même à arrivée égale),
  /// puis l’avis le plus récent, puis le dernier écrit. `nil` si aucun avis ne convient.
  func effect(of entry: CatalogEntry, for model: CatalogModel) -> InheritedEffect? {
    typealias Candidate = (model: CatalogModel, line: RelevanceLine, effect: RelevanceEffect, offset: Int)
    let candidates: [Candidate] = entry.relevance.enumerated().compactMap { offset, line in
      guard let effect = line.effect, let cited = line.model.flatMap(self.model),
            cited.genre == model.genre, cited.arrival <= model.arrival else { return nil }
      return (cited, line, effect, offset)
    }
    func key(_ candidate: Candidate) -> (CatalogDay, Int, CatalogDay, Int) {
      (candidate.model.arrival, candidate.model.id == model.id ? 1 : 0, candidate.line.date, candidate.offset)
    }
    guard let best = candidates.max(by: { key($0) < key($1) }) else { return nil }
    return InheritedEffect(effect: best.effect, judgedWith: best.model, line: best.line,
                           isDirect: best.model.id == model.id)
  }
}
