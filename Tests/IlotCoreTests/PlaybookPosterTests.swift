import Foundation
import Testing
@testable import IlotCore

/// Un playbook inventé, à l’image de l’affiche maquettée : sept étapes, deux fournisseurs, des interventions.
let posterExample = """
  # Identité visuelle
  description: Un logo, ses icônes et sa palette, prêts à livrer.
  version: 1.0.0
  auteurs: Atelier Fanal

  ## Inspirations
  porte: aucune
  geste: en parallèle
  interventions: orienter (Ton intention)
  outils: Rebrand (lecture), Fable 5.2 (via Claude, pour planifier)
  fichiers: inspirations.md
  prompt: Cherche des références.

  ## Pistes de logo
  geste: confronter
  interventions: décider (Tu choisis)
  outils: Nano Banana Pro (via fal.ai, pour générer), Opus 5.5 (via Claude, pour exécuter)
  fichiers: pistes.md
  sortie: Une piste est choisie.
  prompt: Propose et critique.

  ## Vectorisation
  porte: aucune
  geste: enchaîner
  interventions: connexion (Clé fal), payer (Crédits fal)
  outils: Recraft V3 (via fal.ai, pour vectoriser, engage de l’argent)
  fichiers: logo.svg
  prompt: Vectorise.

  ## Compositions
  porte: aucune
  geste: orchestrer
  interventions: compte (Compte Canva)
  outils: Opus 5.5 (via Claude, pour exécuter), Canva (écriture), Nano Banana Pro (via fal.ai, pour générer)
  fichiers: planche.md
  prompt: Compose la planche.

  ## Revue de marque
  geste: confronter
  outils: Rebrand (lecture), Opus 5.5 (via Claude, pour exécuter)
  fichiers: revue.md
  sortie: La marque est validée.
  prompt: Confronte la planche.
  """

@Suite("L’affiche d’un playbook : ce qui se voit d’un coup d’œil")
struct PlaybookPosterTests {
  private func poster() throws -> PlaybookPoster {
    PlaybookPoster(playbook: try #require(Playbook.parse(markdown: posterExample, id: "identite")))
  }

  @Test func `l’en-tête dit la promesse, la version et l’auteur`() throws {
    let poster = try poster()
    #expect(poster.title == "Identité visuelle")
    #expect(poster.promise == "Un logo, ses icônes et sa palette, prêts à livrer.")
    #expect(poster.kicker == "Playbook · v1.0.0 · Atelier Fanal")
  }

  @Test func `les modèles se rangent derrière leur fournisseur, dans l’ordre d’apparition`() throws {
    let groups = try poster().groups
    #expect(groups.map(\.name) == ["Rebrand", "Claude", "fal.ai", "Canva"])
    #expect(groups.map(\.kind) == [.tool, .provider, .provider, .tool])
    #expect(groups[1].members.map(\.name) == ["Fable 5.2", "Opus 5.5"])
    #expect(groups[1].members.map(\.purpose) == ["planifier", "exécuter"])
    #expect(groups[2].members.map(\.name) == ["Nano Banana Pro", "Recraft V3"])
    #expect(groups[2].members[1].spendsMoney)
  }

  @Test func `départ et arrivée sont marqués, le geste est dit`() throws {
    let stages = try poster().stages
    #expect(stages.map(\.mark) == [.start, .middle, .middle, .middle, .end])
    #expect(stages.map(\.pattern) == [.parallel, .confront, .chain, .orchestrate, .confront])
  }

  @Test func `deux lignes d’outils au plus : au-delà, le premier et « +N »`() throws {
    let stages = try poster().stages
    #expect(stages[1].shownTools == ["nano-banana-pro", "opus-5-5"])
    #expect(stages[1].hiddenToolCount == 0)
    #expect(stages[3].tools == ["opus-5-5", "canva", "nano-banana-pro"])
    #expect(stages[3].shownTools == ["opus-5-5"])
    #expect(stages[3].hiddenToolCount == 2)
  }

  @Test func `une balise à plat, les autres derrière « +N »`() throws {
    let stages = try poster().stages
    #expect(stages[2].acts.map(\.kind) == [.signIn, .pay])
    #expect(stages[2].shownAct == HumanAct(kind: .signIn, label: "Clé fal"))
    #expect(stages[2].hiddenActCount == 1)
  }

  @Test func `une porte humaine est une décision, même sans interventions`() throws {
    let stages = try poster().stages
    // « Revue de marque » n’a pas d’interventions mais une porte : tu décides.
    #expect(stages[4].acts == [HumanAct(kind: .decide)])
    // « Pistes de logo » dit déjà sa décision : elle n’est pas comptée deux fois.
    #expect(stages[1].acts == [HumanAct(kind: .decide, label: "Tu choisis")])
    // Une étape sans porte ni intervention n’a pas de balise.
    let plain = PlaybookPoster(playbook: Playbook(id: "p", title: "P", stages: [
      PlaybookStage(id: "a", title: "A", artifacts: ["a.md"], exit: "", prompt: "", gate: .none),
    ]))
    #expect(plain.stages[0].acts.isEmpty && plain.stages[0].shownAct == nil)
  }

  @Test func `le compte dit combien de fois tu interviens, et comment`() throws {
    let counts = try poster().counts
    #expect(counts.stages == 5)
    #expect(counts.decisions == 2 && counts.steers == 1 && counts.payments == 1 && counts.accesses == 2)
    #expect(counts.total == 6)
  }

  @Test func `un outil sait dans quelles étapes il sert`() throws {
    let poster = try poster()
    #expect(poster.stageIndices(using: "opus-5-5") == [1, 3, 4])
    #expect(poster.stageIndices(using: "recraft-v3") == [2])
    // Le fournisseur rassemble ses modèles.
    #expect(poster.stageIndices(using: "fal-ai") == [1, 2, 3])
    #expect(poster.groupIDs(for: 2) == ["fal-ai"])
    #expect(poster.groupIDs(for: 3) == ["claude", "fal-ai", "canva"])
  }

  @Test func `sans geste dit, l’étape enchaîne ; sans description, pas de promesse`() {
    let poster = PlaybookPoster(playbook: .development)
    #expect(poster.stages.allSatisfy { $0.pattern == .chain && !$0.patternDeclared })
    #expect(poster.promise == nil)
    #expect(poster.kicker == "Playbook")
  }
}
