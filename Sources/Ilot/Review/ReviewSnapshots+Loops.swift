#if DEBUG
import Foundation
import IlotCore

/// Les scènes des boucles : la fiche d’une boucle dans chaque état de santé, la feuille de leçon, et Projets.
extension ReviewSnapshots {
  static func prepareLoops(_ scene: Scene, state: AtelierState) {
    let fixtures = ReviewFixtures.self
    state.place = .projects
    // La base existe : la feuille de leçon dit où va la leçon, le prompt nomme ses dossiers.
    state.base.summary = fixtures.baseSummary
    switch scene {
    case .loopProjects: break
    case .loopCycles: state.projectsLayout = .cycles
    case .loopLesson:
      state.projectPath = [fixtures.lettre]
      let verdict = fixtures.letter.stages[1].choices[0]
      state.lessonRequest = LessonRequest(root: fixtures.lettre, verdict: verdict, reason: nil,
                                          project: "Lettre du jeudi", cycle: 12)
    default:
      let roots: [Scene: String] = [.loopBlocked: fixtures.lettre, .loopLate: fixtures.veille,
                                    .loopSilent: fixtures.point, .loopNoLesson: fixtures.facture,
                                    .loopFine: fixtures.revue]
      state.projectPath = [roots[scene] ?? fixtures.lettre]
    }
  }
}
#endif
