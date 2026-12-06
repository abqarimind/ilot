import Foundation
import Testing
@testable import IlotCore

// MARK: Fixtures partagées avec CatalogShelvesTests

private func stage(_ id: String, _ title: String, tools: [String] = []) -> PlaybookStage {
  PlaybookStage(id: id, title: title, artifacts: ["\(id).md"], exit: "C’est fait.", prompt: "Fais-le.",
                tools: tools.map { StageTool(name: $0) })
}

/// Deux playbooks inventés : Développement (Design prévoit Ardoise) et Marque.
let devPlaybook = Playbook(id: "developpement", title: "Développement", stages: [
  stage("design", "Design", tools: ["Ardoise", "Moteur maison"]),
  stage("build", "Build"),
])
let brandPlaybook = Playbook(id: "marque", title: "Marque", stages: [stage("diagnostic", "Diagnostic")])
let fixturePlaybooks = [devPlaybook, brandPlaybook]

/// Une fiche inventée par ses étapes conseillées et quelques lignes en plus.
func fiche(_ id: String, _ name: String, stages: String? = nil, extra: String = "",
           relevance: String = "") -> CatalogEntry {
  let lines = [stages.map { "étapes conseillées: " + $0 }, extra.isEmpty ? nil : extra].compactMap(\.self)
  return sampleEntry(id, name, extra: lines.joined(separator: "\n"), relevance: relevance)
}

/// Le projet La Ruche, à l’étape Design du playbook Développement.
func designContext(model: CatalogModel? = texte55, marks: CatalogMarks = CatalogMarks(),
                   installed: [String: String] = [:]) -> CatalogContext {
  CatalogContext(project: "La Ruche", playbook: "developpement", stage: "design", planned: ["ardoise"], model: model,
                 presence: CatalogContext.presence(marks: marks, installed: installed), marks: marks,
                 today: CatalogDay(iso: "2026-12-06")!)
}

private let fitCatalog = Catalog(entries: [
  fiche("ardoise", "Ardoise", stages: "developpement/design"),
  fiche("pinceau", "Pinceau", stages: "developpement/design"),
  fiche("malle", "Malle", stages: "developpement"),
  fiche("boussole", "Boussole", stages: "*"),
  fiche("tampon", "Tampon", stages: "marque/diagnostic"),
  fiche("plume", "Plume", stages: "developpement/build"),
  fiche("galet", "Galet"),
], models: [texte5, texte55, imageY])

private func pick(_ id: String, _ catalog: Catalog, _ context: CatalogContext) -> CatalogPick {
  CatalogRelevance.pick(catalog.entry(id)!, in: catalog, playbooks: fixturePlaybooks, context: context)
}

// MARK: Place

@Suite("Pertinence d’une fiche pour un projet")
struct CatalogRelevanceTests {
  @Test(arguments: [
    ("ardoise", StageFit.planned), ("pinceau", .stage), ("malle", .playbook), ("boussole", .everywhere),
    ("tampon", .none), ("plume", .none), ("galet", .none),
  ])
  func `la place d’une fiche à l’étape Design`(id: String, fit: StageFit) {
    #expect(pick(id, fitCatalog, designContext()).fit == fit)
  }

  @Test func `prévu par le playbook bat conseillé pour l’étape`() {
    let ardoise = pick("ardoise", fitCatalog, designContext())
    #expect(ardoise.fit == .planned)
    #expect(ardoise.reasons.first == .planned(stage: "Design"))
    #expect(StageFit.planned < .stage && StageFit.stage < .playbook && StageFit.everywhere < StageFit.none)
  }

  @Test func `sans étape, toute étape du playbook convient ; sans projet, seul « partout » compte`() {
    let playbookOnly = CatalogContext(playbook: "developpement")
    #expect(pick("pinceau", fitCatalog, playbookOnly).fit == .stage)
    #expect(pick("plume", fitCatalog, playbookOnly).fit == .stage)
    #expect(pick("malle", fitCatalog, playbookOnly).fit == .playbook)
    #expect(pick("plume", fitCatalog, playbookOnly).reasons.first == .fitsStage(stage: "Build"))
    #expect(pick("malle", fitCatalog, playbookOnly).reasons.first == .fitsPlaybook("Développement"))
    let none = CatalogContext()
    #expect(pick("boussole", fitCatalog, none).fit == .everywhere)
    #expect(pick("boussole", fitCatalog, none).reasons.first == .everywhere)
    #expect(pick("pinceau", fitCatalog, none).fit == .none)
    #expect(pick("galet", fitCatalog, none).reasons.isEmpty)
  }

  @Test func `les fiches prévues sont les outils de l’étape qui ont une fiche`() {
    #expect(CatalogContext.plannedIDs(stage: devPlaybook.stages[0], catalog: fitCatalog) == ["ardoise"])
    #expect(CatalogContext.plannedIDs(stage: devPlaybook.stages[1], catalog: fitCatalog).isEmpty)
  }

  @Test func `la présence vient de l’installation, sinon d’une marque « déjà chez moi »`() {
    var marks = CatalogMarks()
    marks.mark("pinceau", as: .have, on: CatalogDay(iso: "2026-12-06")!)
    marks.mark("plume", as: .notForMe, on: CatalogDay(iso: "2026-12-06")!)
    marks.mark("ardoise", as: .have, on: CatalogDay(iso: "2026-12-06")!)
    let presence = CatalogContext.presence(marks: marks, installed: ["ardoise": "serveur MCP", "malle": "plugin"])
    #expect(presence == ["ardoise": .installed(label: "serveur MCP"), "malle": .installed(label: "plugin"),
                         "pinceau": .marked])
  }
}

// MARK: Verdict

struct VerdictCase: Sendable, CustomTestStringConvertible {
  var label: String
  var id: String
  var marks: [String: CatalogMark] = [:]
  var installed: [String: String] = [:]
  var expected: PickVerdict
  var testDescription: String { label }
}

private let verdictCatalog = Catalog(entries: [
  fiche("figma-mcp", "Figma MCP", extra: "rôle: maquette"),
  fiche("pinceau", "Pinceau", stages: "developpement/design", extra: "rôle: Maquette"),
  fiche("plume", "Plume", stages: "developpement/design",
        relevance: judgedWith("modele-texte-5-5", "remplacé", date: "2026-12-03")),
  fiche("ardoise", "Ardoise", stages: "developpement/design"),
], models: [texte5, texte55, imageY])

private let verdictCases: [VerdictCase] = [
  VerdictCase(label: "rien → à considérer", id: "ardoise", expected: .consider),
  VerdictCase(label: "installé → déjà chez toi", id: "ardoise", installed: ["ardoise": "skill"], expected: .alreadyHave),
  VerdictCase(label: "marqué → déjà chez toi", id: "ardoise", marks: ["ardoise": .have], expected: .alreadyHave),
  VerdictCase(label: "même rôle installé → doublon", id: "pinceau", installed: ["figma-mcp": "serveur MCP"],
              expected: .overlaps("Figma MCP")),
  VerdictCase(label: "même rôle marqué → doublon", id: "pinceau", marks: ["figma-mcp": .have],
              expected: .overlaps("Figma MCP")),
  VerdictCase(label: "même rôle absent → à considérer", id: "pinceau", expected: .consider),
  VerdictCase(label: "sans rôle, pas de doublon", id: "ardoise", installed: ["figma-mcp": "serveur MCP"],
              expected: .consider),
  VerdictCase(label: "le doublon lui-même est déjà chez toi", id: "figma-mcp", installed: ["figma-mcp": "serveur MCP"],
              expected: .alreadyHave),
  VerdictCase(label: "remplacé → plus besoin", id: "plume", expected: .noLongerNeeded),
  VerdictCase(label: "remplacé même installé → plus besoin", id: "plume", installed: ["plume": "skill"],
              expected: .noLongerNeeded),
  VerdictCase(label: "pas pour moi l’emporte sur tout", id: "plume", marks: ["plume": .notForMe],
              installed: ["plume": "skill"], expected: .notForMe),
]

@Test(arguments: verdictCases)
func `le verdict d’une fiche`(_ testCase: VerdictCase) {
  var marks = CatalogMarks()
  for (id, mark) in testCase.marks { marks.mark(id, as: mark, on: CatalogDay(iso: "2026-12-06")!) }
  let context = designContext(marks: marks, installed: testCase.installed)
  #expect(pick(testCase.id, verdictCatalog, context).verdict == testCase.expected)
}

// MARK: Effet et raisons

@Test func `l’effet jugé avec Modèle Texte 5 est hérité pour Modèle Texte 5.5`() throws {
  let catalog = Catalog(entries: [
    fiche("ancre", "Ancre", stages: "developpement/design",
          relevance: judgedWith("modele-texte-5", "renforcé", date: "2026-10-05")),
  ], models: [texte5, texte55, imageY])
  let ancre = pick("ancre", catalog, designContext())
  let effect = try #require(ancre.effect)
  #expect(effect.judgedWith == texte5)
  #expect(!effect.isDirect)
  #expect(ancre.reasons.contains(.effect(effect, model: texte55)))
  #expect(!ancre.reasons.contains(.notYetJudged(texte55)))
  #expect(pick("ancre", catalog, designContext(model: nil)).effect == nil)
}

@Test func `un modèle d’image n’hérite pas son effet à un modèle de texte`() {
  let catalog = Catalog(entries: [
    fiche("ancre", "Ancre", stages: "developpement/design",
          relevance: judgedWith("modele-image-y", "remplacé", date: "2026-11-20")),
  ], models: [texte5, texte55, imageY])
  let ancre = pick("ancre", catalog, designContext())
  #expect(ancre.effect == nil)
  #expect(ancre.verdict == .consider)
  #expect(ancre.reasons.contains(.notYetJudged(texte55)))
}

@Test func `les raisons disent la place, pourquoi, pas si, l’effet, le statut et l’avis à valider, dans cet ordre`() throws {
  let catalog = Catalog(entries: [
    fiche("croquis", "Croquis", stages: "developpement/design", extra: "statut: recommandé", relevance: """
    ## Pertinence
    date: 2026-12-04
    auteur: Claude, à valider
    avis: Un avis.
    pourquoi: Tient les maquettes à jour.
    pas si: tu travailles seul.
    """),
  ], models: [texte5, texte55, imageY])
  let croquis = pick("croquis", catalog, designContext())
  let line = try #require(catalog.entry("croquis")?.relevance.first)
  #expect(croquis.reasons == [.fitsStage(stage: "Design"), .why(line), .notIf(line), .notYetJudged(texte55),
                              .status(.recommended), .unverified])
}

@Test func `les raisons disent aussi ce que tu as déjà et le doublon`() {
  var marks = CatalogMarks()
  marks.mark("ardoise", as: .have, on: CatalogDay(iso: "2026-12-06")!)
  let context = designContext(marks: marks, installed: ["figma-mcp": "serveur MCP"])
  #expect(pick("ardoise", verdictCatalog, context).reasons.contains(.present(.marked)))
  #expect(pick("figma-mcp", verdictCatalog, context).reasons.contains(.present(.installed(label: "serveur MCP"))))
  #expect(pick("pinceau", verdictCatalog, context).reasons.contains(.overlaps("Figma MCP")))
  #expect(!pick("ardoise", verdictCatalog, context).reasons.contains(.status(.toTry)))
}

// MARK: Ordre

@Test func `l’ordre suit la place, l’effet, le statut, l’open source puis le nom, toujours le même`() {
  func card(_ id: String, _ name: String, stages: String, effect: String? = nil, extra: String = "") -> CatalogEntry {
    fiche(id, name, stages: stages, extra: extra,
          relevance: effect.map { judgedWith("modele-texte-5-5", $0, date: "2026-12-03") } ?? "")
  }
  let entries = [
    card("a", "Zinc", stages: "developpement/design", effect: "renforcé"),
    card("b", "Yeuse", stages: "developpement/design", extra: "statut: recommandé"),
    card("c", "Cèdre", stages: "developpement/design", extra: "open source: oui"),
    card("d", "Abricot", stages: "developpement/design", extra: "open source: non"),
    card("ardoise", "Xylo", stages: "developpement/build", effect: "moins utile"),
    card("f", "Wapiti", stages: "developpement", effect: "renforcé"),
    card("g", "Vigne", stages: "developpement/design", effect: "remplacé"),
    card("h", "Érable", stages: "developpement/design"),
    card("i", "Bouleau", stages: "developpement/design"),
  ]
  let catalog = Catalog(entries: entries, models: [texte5, texte55, imageY])
  let picks = entries.map { CatalogRelevance.pick($0, in: catalog, playbooks: fixturePlaybooks, context: designContext()) }
  let expected = ["ardoise", "a", "b", "c", "d", "i", "h", "g", "f"]
  #expect(CatalogRelevance.ordered(picks).map(\.id) == expected)
  #expect(CatalogRelevance.ordered(picks.reversed()).map(\.id) == expected)
  for _ in 0..<5 {
    #expect(CatalogRelevance.ordered(picks.shuffled()).map(\.id) == expected)
  }
}
