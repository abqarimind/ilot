import Foundation
import Testing
@testable import IlotCore

/// Le rangement de l’affiche : elle doit tenir un petit playbook comme un grand, sans rien couper.
struct PosterLayoutTests {
  @Test func aSmallPlaybookKeepsTheUsualSheet() {
    let layout = PosterLayout(stageCount: 7, modelCounts: [0, 2, 2, 0])
    #expect(layout.sheetWidth == 860)
    #expect(layout.columnWidth == 116)
    #expect(!layout.railScrolls)
    #expect(layout.deckRows == [[0, 1, 2, 3]])
  }

  @Test func theSheetWidensBeforeAColumnGetsTooNarrow() {
    let layout = PosterLayout(stageCount: 10, modelCounts: [])
    #expect(layout.columnWidth == PosterLayout.minColumn)
    #expect(layout.sheetWidth == 10 * PosterLayout.minColumn + 2 * PosterLayout.margin)
    #expect(!layout.railScrolls)
  }

  @Test func pastTheWidestSheetTheRailScrolls() {
    let layout = PosterLayout(stageCount: 14, modelCounts: [])
    #expect(layout.sheetWidth == PosterLayout.maxWidth)
    #expect(layout.columnWidth == PosterLayout.minColumn)
    #expect(layout.railScrolls)
  }

  @Test func tilesWrapSoThatARowFitsEvenWithItsProvidersOpen() {
    // Douze outils seuls : 78 de large, 16 d’écart, dans 812 de large → huit par rangée.
    let alone = PosterLayout(stageCount: 6, modelCounts: Array(repeating: 0, count: 12))
    #expect(alone.deckRows == [Array(0...7), Array(8...11)])
    // Un fournisseur compte pour sa largeur ouverte : il ne pousse jamais ses voisins hors de la feuille.
    let providers = PosterLayout(stageCount: 6, modelCounts: [3, 3, 3])
    #expect(providers.deckRows == [[0, 1], [2]])
    for row in providers.deckRows {
      let width = row.map { PosterLayout.openWidth(models: [3, 3, 3][$0]) }.reduce(0, +)
        + PosterLayout.tileGap * Double(row.count - 1)
      #expect(width <= providers.sheetWidth - 2 * PosterLayout.margin)
    }
  }

  @Test func aTileWiderThanTheSheetStillGetsItsOwnRow() {
    let layout = PosterLayout(stageCount: 3, modelCounts: [0, 12, 0])
    #expect(layout.deckRows == [[0], [1], [2]])
  }

  @Test func anEmptyPlaybookDoesNotCrash() {
    let layout = PosterLayout(stageCount: 0, modelCounts: [])
    #expect(layout.sheetWidth == 860)
    #expect(layout.deckRows.isEmpty)
    #expect(!layout.railScrolls)
  }

  @Test func itReadsItsNumbersFromThePoster() throws {
    let playbook = try #require(Playbook.parse(markdown: posterExample, id: "identite-visuelle"))
    let poster = PlaybookPoster(playbook: playbook)
    let layout = PosterLayout(poster: poster)
    #expect(poster.stages.count == 5)
    #expect(layout == PosterLayout(stageCount: 5, modelCounts: poster.groups.map { $0.kind == .provider ? $0.members.count : 0 }))
    #expect(layout.deckRows == [Array(poster.groups.indices)])
  }
}
