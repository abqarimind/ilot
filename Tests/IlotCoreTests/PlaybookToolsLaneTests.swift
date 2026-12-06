import Foundation
import Testing
@testable import IlotCore

/// Un playbook inventé qui déclare des outils et une voie courte.
private let atelier = Playbook(id: "atelier", title: "Atelier", source: "Atelier Démo", stages: [
  PlaybookStage(id: "cadrage", title: "Cadrage", artifacts: ["atelier-cadrage.md"], exit: "Le cadrage est signé.",
                prompt: "Cadre la demande.", inShortLane: true),
  PlaybookStage(id: "recherche", title: "Recherche", artifacts: ["atelier-recherche.md"], exit: "Les sources sont là.",
                prompt: "Cherche les sources.",
                tools: [StageTool(name: "context7", access: .read), StageTool(name: "Moteur maison")]),
  PlaybookStage(id: "maquette", title: "Maquette", artifacts: ["atelier-maquette.md"], exit: "La maquette est validée.",
                prompt: "Dessine la maquette.\nGarde la charte.", decider: "La directrice artistique",
                inShortLane: true,
                tools: [StageTool(name: "context7", access: .read), StageTool(name: "figma-mcp-server", access: .write),
                        StageTool(name: "Régie publicitaire", access: .spendsMoney)]),
  PlaybookStage(id: "relecture", title: "Relecture", artifacts: ["atelier-relecture.md"], exit: "Tout est relu.",
                prompt: "Relis tout."),
  PlaybookStage(id: "envoi", title: "Envoi", artifacts: ["atelier-envoi.md"], exit: "",
                prompt: "Envoie.", gate: .none, inShortLane: true),
])

/// Un catalogue inventé : un connecteur qui écrit, une skill.
private let catalog: Catalog = {
  let tableau = CatalogEntry.parse(markdown: """
    # Tableau MCP
    type: connecteur
    catégorie: pilotage
    résumé: Met à jour un tableau de suivi.
    accès: écriture
    """, id: "tableau-mcp", origin: .bundled)!
  let docs = CatalogEntry(id: "context7", name: "Context7", kind: .connector,
                          details: .connector(access: .read, hosting: nil, account: nil, quota: nil))
  let skill = CatalogEntry(id: "pinceau", name: "Pinceau", kind: .skill, details: .skill(trigger: nil, replacedBy: nil))
  return Catalog(entries: [tableau, docs, skill], models: [])
}()

// MARK: Markdown

@Test func `tools and the short lane are written only when present, just under the stage title`() throws {
  let lines = atelier.markdown.components(separatedBy: "\n")
  let mockup = try #require(lines.firstIndex(of: "## Maquette"))
  #expect(Array(lines[mockup...].prefix(5)) == [
    "## Maquette",
    "décideur: La directrice artistique",
    "voie: courte",
    "outils: context7 (lecture), figma-mcp-server (écriture), Régie publicitaire (engage de l’argent)",
    "fichiers: atelier-maquette.md",
  ])
  let research = try #require(lines.firstIndex(of: "## Recherche"))
  #expect(Array(lines[research...].prefix(3))
    == ["## Recherche", "outils: context7 (lecture), Moteur maison", "fichiers: atelier-recherche.md"])
  let review = try #require(lines.firstIndex(of: "## Relecture"))
  #expect(lines[review + 1] == "fichiers: atelier-relecture.md")
  // Une étape sans porte et sans décision n’écrit pas de « sortie: » vide.
  let send = try #require(lines.firstIndex(of: "## Envoi"))
  #expect(Array(lines[send...].prefix(5))
    == ["## Envoi", "porte: aucune", "voie: courte", "fichiers: atelier-envoi.md", "prompt: Envoie."])
  // Les playbooks fournis n’ont pas de voie courte ; leurs outils, quand ils en ont, sont juste sous le titre.
  for playbook in Playbook.defaults + Playbook.examples {
    #expect(!playbook.markdown.contains("voie:"))
    let lines = playbook.markdown.components(separatedBy: "\n")
    for (index, line) in lines.enumerated() where line.hasPrefix("outils:") {
      #expect(lines[index - 1].hasPrefix("## "))
    }
  }
}

@Test func `a playbook with tools and a short lane survives its markdown`() {
  #expect(Playbook.parse(markdown: atelier.markdown, id: atelier.id) == atelier)
}

@Test func `an older reader ignores tools and lane without polluting files, exit or prompt`() {
  let stages = olderStages(atelier.markdown)
  #expect(stages.map(\.title) == atelier.stages.map(\.title))
  for (old, stage) in zip(stages, atelier.stages) {
    #expect(old.files == stage.artifacts.joined(separator: ", "))
    #expect(old.exit == stage.exit)
    #expect(old.prompt == stage.prompt)
  }
}

@Test func `tool labels are read with tolerance, an unknown label gives none`() {
  let text = """
  # Atelier
  ## Recherche
  Outils : context7 (Lecture), figma-mcp-server ( ecriture ), Régie (engage de l'argent), , Figma (bureau), carnet
  Voie: Courte
  fichiers: a.md
  ## Calage
  voie: longue
  fichiers: b.md
  """
  let playbook = Playbook.parse(markdown: text, id: "atelier")
  let tools = playbook?.stages[0].tools
  #expect(tools == [
    StageTool(name: "context7", access: .read), StageTool(name: "figma-mcp-server", access: .write),
    StageTool(name: "Régie", access: .spendsMoney), StageTool(name: "Figma (bureau)", access: nil),
    StageTool(name: "carnet", access: nil),
  ])
  #expect(playbook?.stages[0].inShortLane == true)
  #expect(playbook?.stages[1].inShortLane == false)
  #expect(playbook?.stages[1].tools == [])
}

// MARK: Outils et catalogue

@Test func `a tool named like a catalog entry finds it, and inherits a connector access`() {
  var stage = atelier.stages[2]
  stage.tools = [StageTool(name: "Tableau MCP"), StageTool(name: "context7", access: .write),
                 StageTool(name: "pinceau"), StageTool(name: "Inconnu", access: .spendsMoney)]
  let tools = StageTools(stage: stage, catalog: catalog)
  #expect(tools.items.map { $0.entry?.id } == ["tableau-mcp", "context7", "pinceau", nil])
  // L’étiquette du playbook prime ; sinon celle du connecteur ; une skill n’en a pas.
  #expect(tools.items.map(\.access) == [.write, .write, nil, .spendsMoney])
  #expect(tools.items.map(\.title) == ["Tableau MCP · écriture", "Context7 · écriture", "Pinceau",
                                       "Inconnu · engage de l’argent"])
  #expect(tools.summary == "4 outils · 2 écrivent · 1 engage de l’argent")
}

@Test func `the stage summary counts the tools, those that write and those that spend money`() {
  #expect(StageTools(stage: atelier.stages[2], catalog: catalog).summary
    == "3 outils · 1 écrit · 1 engage de l’argent")
  #expect(StageTools(stage: atelier.stages[1], catalog: catalog).summary == "2 outils")
  #expect(StageTools(stage: atelier.stages[0], catalog: catalog).summary == nil)
  #expect(StageTools(stage: atelier.stages[0], catalog: catalog).items.isEmpty)
  #expect(PlaybookText.toolsSummary(count: 1, writes: 0, spends: 2) == "1 outil · 2 engagent de l’argent")
}

// MARK: Prompt

@Test func `the stage prompt lists the planned tools and guards money`() {
  let mockup = PlaybookPrompt.text(project: "Lune", playbook: atelier, stage: atelier.stages[2])
  #expect(mockup.contains("Outils prévus pour cette étape : context7 (lecture), figma-mcp-server (écriture), "
    + "Régie publicitaire (engage de l’argent). N’en utilise pas d’autre sans me demander."))
  #expect(mockup.contains("Ne déclenche aucune action qui engage de l’argent sans mon accord explicite."))
  let research = PlaybookPrompt.text(project: "Lune", playbook: atelier, stage: atelier.stages[1])
  #expect(research.contains("Outils prévus pour cette étape : context7 (lecture), Moteur maison."))
  #expect(!research.contains("engage de l’argent"))
  let plain = PlaybookPrompt.text(project: "Lune", playbook: atelier, stage: atelier.stages[3])
  #expect(!plain.contains("Outils prévus") && !plain.contains("Voie courte"))
  let short = PlaybookPrompt.text(project: "Lune", playbook: atelier.following(.short), stage: atelier.stages[0],
                                  lane: .short)
  #expect(short.contains("Voie courte : va à l’essentiel, sans livrable intermédiaire."))
}

@Test func `the authoring prompt documents tools and the short lane`() {
  let authoring = PlaybookPrompt.authoring(directory: "/dossier/playbooks")
  #expect(authoring.contains("outils:") && authoring.contains("voie: courte"))
  #expect(authoring.contains("engage de l’argent"))
  #expect(authoring.contains("Cadrer → Réunir les preuves → Produire → Décider → Contrôler → Approuver → Tirer les leçons"))
}

// MARK: Voie courte

@Test func `following the short lane keeps only its stages, the full lane keeps them all`() {
  #expect(atelier.hasShortLane)
  #expect(atelier.following(.short).stages.map(\.id) == ["cadrage", "maquette", "envoi"])
  #expect(atelier.following(.full) == atelier)
  // Sans voie courte, la voie courte est le playbook entier.
  #expect(!Playbook.development.hasShortLane)
  #expect(Playbook.development.following(.short) == Playbook.development)
  let short = atelier.following(.short)
  #expect(short.stage(after: "cadrage")?.id == "maquette")
  #expect(short.stage(after: "envoi") == nil)
}

@Test func `a card follows its lane, and a stage outside it moves to the nearest next one`() {
  var card = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "atelier", step: "recherche")
  #expect(card.following(atelier).lane == .full && card.following(atelier).card.step == "recherche")
  card.lane = .short
  let followed = card.following(atelier)
  #expect(followed.lane == .short)
  #expect(followed.playbook.stages.map(\.id) == ["cadrage", "maquette", "envoi"])
  #expect(followed.card.step == "maquette")
  #expect(followed.stage?.id == "maquette")
  // Après la dernière étape de la voie : la plus proche, avant elle.
  var late = Playbook(id: "atelier", title: "Atelier", stages: atelier.stages)
  late.stages[4].inShortLane = false
  card.step = "relecture"
  #expect(card.following(late).card.step == "maquette")
  // Sans étape, ou une étape inconnue : rien n’est inventé.
  card.step = nil
  #expect(card.following(atelier).card.step == nil)
  card.step = "disparue"
  #expect(card.following(atelier).card.step == "disparue")
  // Une voie courte demandée sur un playbook qui n’en a pas : la voie complète.
  var development = ProjectCard(root: "/u/a", name: "a", client: nil, playbook: "developpement", step: "test", lane: .short)
  #expect(development.following(.development).lane == .full)
  #expect(development.following(.development).card.step == "test")
  development.lane = nil
  #expect(development.following(.development).playbook == .development)
}

@Test func `deciding in the short lane skips the stages outside it`() {
  let card = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "atelier", step: "recherche",
                         lane: .short)
  let followed = card.following(atelier)
  var moved = followed.card
  moved.decide(.gatePassed, of: followed.playbook, reason: nil, at: Date(timeIntervalSince1970: 0))
  #expect(moved.step == "envoi")
  var last = moved
  last.pass(gateOf: followed.playbook)
  #expect(last.step == "cadrage" && last.cycle == 2)
}

@Test func `the lane is offered at the start of a cycle, only when the playbook has a short lane`() {
  var card = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "atelier")
  #expect(card.offersLaneChoice(atelier))
  card.step = "cadrage"
  #expect(card.offersLaneChoice(atelier))
  card.step = "maquette"
  #expect(!card.offersLaneChoice(atelier))
  card.step = nil
  #expect(!card.offersLaneChoice(.development))
}

@Test func `choosing a lane confirms the playbook and moves the step into the lane`() {
  var card = ProjectCard(root: "/u/lune", name: "Lune", client: nil, playbook: "atelier", step: "recherche")
  card.setLane(.short, of: atelier)
  #expect(card.lane == .short && card.step == "maquette" && !card.stepIsProposed)
  card.setLane(.full, of: atelier)
  #expect(card.lane == .full && card.step == "maquette")
}

@Test func `older cards without a lane load in the full lane`() throws {
  let old = #"{"root":"/u/lune","name":"Lune","playbook":"atelier","step":"recherche","stepIsProposed":false}"#
  let card = try JSONDecoder().decode(ProjectCard.self, from: Data(old.utf8))
  #expect(card.lane == nil && card.following(atelier).lane == .full)
  let broken = #"{"root":"/u/lune","name":"Lune","lane":"tres-courte"}"#
  #expect(try JSONDecoder().decode(ProjectCard.self, from: Data(broken.utf8)).lane == nil)
  var chosen = card
  chosen.lane = .short
  let again = try JSONDecoder().decode(ProjectCard.self, from: JSONEncoder().encode(chosen))
  #expect(again.lane == .short && again == chosen)
}

// MARK: Le modèle en sept cases

@Test func `the template has seven stages with its gate keys and a short lane`() {
  let template = Playbook.template(title: "Audit")
  #expect(template.stages.map(\.title)
    == ["Cadrer", "Réunir les preuves", "Produire", "Décider", "Contrôler", "Approuver", "Tirer les leçons"])
  #expect(template.stages.map { $0.artifacts.first }
    == ["audit-cadrage.md", "audit-preuves.md", "audit-brouillons.md", "audit-decisions.md", "audit-controle.md",
        "audit-version-approuvee.md", "audit-lecons.md"])
  #expect(template.following(.short).stages.map(\.title) == ["Cadrer", "Produire", "Contrôler", "Approuver"])
  let control = template.stages[4]
  #expect(control.verdicts.map(\.label) == ["Conforme", "À corriger", "Arbitrage requis"])
  #expect(control.verdicts.map(\.advances) == [true, false, false])
  #expect(template.stages[5].decider == "La personne qui signe")
  #expect(template.stages[6].gate == GateKind.none)
  #expect(template.stages.filter { $0.gate == .human }.allSatisfy { !$0.exit.isEmpty })
  // Chaque prompt dit quel fichier lire (sauf le premier) et ce que l’agent ne fait pas seul.
  for stage in template.stages.dropFirst() {
    #expect(stage.prompt.contains("Lis audit-"), "\(stage.title)")
  }
  #expect(template.stages[5].prompt.contains("audit-version-approuvee.md"))
  #expect(Playbook.parse(markdown: template.markdown, id: template.id) == template)
}

// MARK: Typographie

@Test func `tool and lane texts use typographic apostrophes and no straight quote`() {
  let texts = [
    PlaybookText.toolsHeader, PlaybookText.laneLabel, PlaybookText.lane(.full), PlaybookText.lane(.short),
    PlaybookText.toolsSummary(count: 3, writes: 1, spends: 1), PlaybookText.toolsSummary(count: 2, writes: 2, spends: 2),
    PlaybookText.tool(name: "Régie", access: .spendsMoney), PlaybookText.toolHelp(entry: "Context7"),
    PlaybookText.toolOutsideCatalog, PlaybookText.toolAccess(.spendsMoney),
    PlaybookText.gateDetail(playbook: "Atelier", number: 2, count: 3, cycle: 1, lane: .short),
    PlaybookPrompt.text(project: "Lune", playbook: atelier, stage: atelier.stages[2], lane: .short),
    Playbook.template(title: "Audit").markdown,
  ]
  for text in texts {
    #expect(!text.contains("'"), "\(text)")
    #expect(!text.contains("  "), "\(text)")
  }
  #expect(PlaybookText.toolAccess(.spendsMoney) == "engage de l’argent")
  #expect(PlaybookText.lane(.short) == "Voie courte" && PlaybookText.lane(.full) == "Voie complète")
  #expect(PlaybookText.gateDetail(playbook: "Atelier", number: 2, count: 3, cycle: 1, lane: .short)
    == "Atelier · voie courte · étape 2 sur 3 · cycle 1")
  #expect(PlaybookText.gateDetail(playbook: "Atelier", number: 2, count: 5, cycle: 2, lane: .full)
    == "Atelier · étape 2 sur 5 · cycle 2")
}
