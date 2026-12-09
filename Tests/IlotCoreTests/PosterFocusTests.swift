import Foundation
import Testing
@testable import IlotCore

@Suite("L’affiche au survol : seuls les outils de l’étape restent")
struct PosterFocusTests {
  private func poster() throws -> PlaybookPoster {
    PlaybookPoster(playbook: try #require(Playbook.parse(markdown: posterExample, id: "identite")))
  }

  @Test func `au repos, tout se voit, rien n’est ouvert ni effacé`() throws {
    let poster = try poster()
    let focus = PosterFocus()
    #expect(poster.groups.allSatisfy { focus.isVisible(group: $0.id, in: poster) && !focus.isOpen(group: $0, in: poster) })
    #expect(poster.stages.indices.allSatisfy { !focus.isDimmed(stage: $0, in: poster) })
    #expect(focus.shownStage == 0)
  }

  @Test func `sur une étape, seules ses tuiles restent, et ses fournisseurs s’ouvrent`() throws {
    let poster = try poster()
    var focus = PosterFocus()
    focus.hoveredStage = 2   // Vectorisation : Recraft V3, via fal.ai
    #expect(poster.groups.filter { focus.isVisible(group: $0.id, in: poster) }.map(\.id) == ["fal-ai"])
    #expect(poster.groups.filter { focus.isOpen(group: $0, in: poster) }.map(\.id) == ["fal-ai"])
    #expect(focus.isLit(tool: "recraft-v3", in: poster) && !focus.isLit(tool: "nano-banana-pro", in: poster))
    #expect(focus.shownStage == 2)
  }

  @Test func `l’explication met en avant l’étape qu’elle joue ; le survol passe devant`() throws {
    let poster = try poster()
    var focus = PosterFocus()
    focus.introStage = 3
    #expect(focus.activeStage == 3)
    #expect(poster.groups.filter { focus.isVisible(group: $0.id, in: poster) }.map(\.id) == ["claude", "fal-ai", "canva"])
    focus.hoveredStage = 0
    #expect(focus.activeStage == 0)
  }

  @Test func `sur un outil, les étapes qui ne s’en servent pas s’effacent`() throws {
    let poster = try poster()
    var focus = PosterFocus()
    focus.hoveredTool = "opus-5-5"
    #expect(poster.stages.indices.filter { focus.isDimmed(stage: $0, in: poster) } == [0, 2])
    #expect(focus.isLit(tool: "opus-5-5", in: poster))
    // Le fournisseur survolé : ses modèles se montrent, et les étapes de tous ses modèles restent.
    focus = PosterFocus()
    focus.hoveredGroup = "fal-ai"
    #expect(focus.isOpen(group: poster.groups[2], in: poster))
    #expect(poster.stages.indices.filter { focus.isDimmed(stage: $0, in: poster) } == [0, 4])
  }

  @Test func `le clic garde une étape dans le détail`() {
    var focus = PosterFocus()
    focus.selectedStage = 4
    #expect(focus.shownStage == 4)
    focus.hoveredStage = 1
    #expect(focus.shownStage == 1)
  }
}
