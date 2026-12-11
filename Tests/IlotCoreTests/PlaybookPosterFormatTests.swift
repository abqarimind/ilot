import Foundation
import Testing
@testable import IlotCore

@Suite("L’affiche dans le format : le geste des agents, tes interventions, le fournisseur d’un outil")
struct PlaybookPosterFormatTests {
  private let french = """
    # Identité visuelle
    description: Un logo, ses icônes et sa palette, prêts à livrer.

    ## Pistes de logo
    geste: confronter
    interventions: orienter (Ton intention), payer (Crédits fal)
    outils: Nano Banana Pro (via fal.ai, pour générer), Opus 5.5 (via Claude, pour exécuter), Rebrand (lecture)
    fichiers: pistes.md
    sortie: Une piste est choisie.
    prompt: Propose douze pistes, critique-les, garde les trois meilleures.

    ## Vectorisation
    porte: aucune
    geste: enchaîner
    outils: Recraft V3 (via fal.ai, pour vectoriser, engage de l’argent)
    fichiers: logo.svg
    prompt: Vectorise la piste choisie.
    """

  private let english = """
    # Brand identity
    format: playbook/1

    ## Compositions
    pattern: orchestrate
    interventions: account (Canva account), sign-in (fal key), decide
    tools: Opus 5.5 (via Claude, to execute), Canva (write, optional)
    files: board.md
    exit: The board is approved.
    prompt: Lay out the poster, the card and the home page.
    """

  @Test func `une étape dit son geste, en français ou en anglais`() throws {
    let playbook = try #require(Playbook.parse(markdown: french, id: "identite"))
    #expect(playbook.stages.map(\.pattern) == [.confront, .chain])
    let other = try #require(Playbook.parse(markdown: english, id: "brand"))
    #expect(other.stages[0].pattern == .orchestrate)
  }

  @Test func `chaque geste se lit sous ses deux noms`() {
    let pairs: [(String, AgentPattern)] = [
      ("enchaîner", .chain), ("chain", .chain), ("en parallèle", .parallel), ("parallel", .parallel),
      ("aiguiller", .route), ("route", .route), ("orchestrer", .orchestrate), ("orchestrate", .orchestrate),
      ("confronter", .confront), ("confront", .confront), ("réflexion", .confront), ("Reflection", .confront),
    ]
    for (written, pattern) in pairs { #expect(AgentPattern(written: written) == pattern, "\(written)") }
    #expect(AgentPattern(written: "danser") == nil)
  }

  @Test func `les interventions disent ton geste et son libellé`() throws {
    let playbook = try #require(Playbook.parse(markdown: french, id: "identite"))
    #expect(playbook.stages[0].interventions == [
      HumanAct(kind: .steer, label: "Ton intention"), HumanAct(kind: .pay, label: "Crédits fal"),
    ])
    let other = try #require(Playbook.parse(markdown: english, id: "brand"))
    #expect(other.stages[0].interventions == [
      HumanAct(kind: .account, label: "Canva account"), HumanAct(kind: .signIn, label: "fal key"), HumanAct(kind: .decide),
    ])
  }

  @Test func `une intervention inconnue est laissée de côté, sans rien casser`() throws {
    let markdown = "# A\n\n## B\ninterventions: danser, payer\nfichiers: b.md\nsortie: ok\nprompt: p\n"
    let playbook = try #require(Playbook.parse(markdown: markdown, id: "a"))
    #expect(playbook.stages[0].interventions == [HumanAct(kind: .pay)])
  }

  @Test func `un outil dit par qui il passe et à quoi il sert`() throws {
    let playbook = try #require(Playbook.parse(markdown: french, id: "identite"))
    let tools = playbook.stages[0].tools
    #expect(tools[0] == StageTool(name: "Nano Banana Pro", provider: "fal.ai", purpose: "générer"))
    #expect(tools[1] == StageTool(name: "Opus 5.5", provider: "Claude", purpose: "exécuter"))
    #expect(tools[2] == StageTool(name: "Rebrand", access: .read))
    #expect(playbook.stages[1].tools[0]
      == StageTool(name: "Recraft V3", access: .spendsMoney, provider: "fal.ai", purpose: "vectoriser"))
    let other = try #require(Playbook.parse(markdown: english, id: "brand"))
    #expect(other.stages[0].tools[0] == StageTool(name: "Opus 5.5", provider: "Claude", purpose: "execute"))
  }

  @Test func `une étiquette inconnue garde toujours la parenthèse dans le nom`() {
    #expect(Playbook.tools("Carnet (bleu)") == [StageTool(name: "Carnet (bleu)")])
    #expect(Playbook.tools("Carnet (via)") == [StageTool(name: "Carnet (via)")])
  }

  @Test func `le Markdown réécrit garde tout, dans les deux langues`() throws {
    for source in [french, english] {
      let playbook = try #require(Playbook.parse(markdown: source, id: "x"))
      for language in PlaybookKeyLanguage.allCases {
        let again = try #require(Playbook.parse(markdown: playbook.markdown(language: language), id: "x"))
        #expect(again.stages == playbook.stages, "\(language)")
      }
    }
  }

  @Test func `les nouvelles clés s’écrivent avant fichiers, pour les versions d’Îlot qui ne les connaissent pas`() throws {
    let playbook = try #require(Playbook.parse(markdown: french, id: "identite"))
    let written = playbook.markdown(language: .french)
    let stage = try #require(written.components(separatedBy: "## Pistes de logo\n").last)
    let lines = stage.components(separatedBy: "\n")
    let files = try #require(lines.firstIndex { $0.hasPrefix("fichiers:") })
    #expect(lines.firstIndex { $0 == "geste: confronter" }.map { $0 < files } == true)
    #expect(lines.firstIndex { $0 == "interventions: orienter (Ton intention), payer (Crédits fal)" }.map { $0 < files } == true)
    #expect(written.contains("outils: Nano Banana Pro (via fal.ai, pour générer)"))
    let inEnglish = playbook.markdown(language: .english)
    #expect(inEnglish.contains("pattern: confront"))
    #expect(inEnglish.contains("interventions: steer (Ton intention), pay (Crédits fal)"))
    #expect(inEnglish.contains("tools: Nano Banana Pro (via fal.ai, to générer)"))
  }

  @Test func `un playbook sans ces clés ne change pas`() throws {
    let playbook = Playbook.development
    #expect(playbook.stages.allSatisfy { $0.pattern == nil && $0.interventions.isEmpty })
    #expect(!playbook.markdown.contains("geste:") && !playbook.markdown.contains("interventions:"))
  }
}
