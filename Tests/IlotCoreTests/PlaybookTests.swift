import Foundation
import Testing
@testable import IlotCore

/// La base installée au départ, plus les exemples à ajouter.
private let provided = Playbook.defaults + Playbook.examples

@Test func `the base and the examples have six stages, each with an artifact, an exit and a prompt`() {
  #expect(Playbook.defaults.map(\.title) == ["Développement"])
  #expect(Playbook.examples.map(\.title) == ["Marque", "Campagne"])
  #expect(Playbook.development.stages.map(\.title) == ["Plan", "Design", "Build", "Test", "Deploy", "Maintain"])
  #expect(Playbook.brand.stages.map(\.title)
    == ["Diagnostic", "Plateforme", "Direction artistique", "Identité verbale", "Crash-test", "Livraison"])
  #expect(Playbook.campaign.stages.map(\.title)
    == ["Brief", "Concepts", "Production", "Contrôle qualité", "Lancement", "Data"])
  for playbook in provided + [Playbook.template(title: "Cybersécurité")] {
    for stage in playbook.stages {
      // Une étape sans porte (la dernière du modèle) n’a pas de décision de sortie.
      #expect(!stage.artifacts.isEmpty && (!stage.exit.isEmpty || stage.gate == .none) && !stage.prompt.isEmpty)
      #expect(stage.id == Playbook.slug(stage.title))
    }
  }
}

@Test func `a playbook survives its markdown`() {
  for playbook in provided + [Playbook.template(title: "Cybersécurité")] {
    #expect(Playbook.parse(markdown: playbook.markdown, id: playbook.id) == playbook)
  }
}

@Test func `markdown edits by hand are read, with multi-line values`() {
  let text = """
  # Cybersécurité
  source: avec un partenaire expert

  Je pars toujours des actifs, jamais des outils.
  Rien ne sort sans relecture humaine.

  ## Cartographie
  fichiers: threat-model.md, assets.md
  sortie: Les actifs critiques sont listés.
  prompt: Liste les actifs.
    Puis classe les menaces.

  ## Durcissement
  fichiers: hardening.md
  """
  let playbook = Playbook.parse(markdown: text, id: "cybersecurite")
  #expect(playbook?.title == "Cybersécurité")
  #expect(playbook?.source == "avec un partenaire expert")
  #expect(playbook?.method == "Je pars toujours des actifs, jamais des outils.\nRien ne sort sans relecture humaine.")
  #expect(playbook?.stages.map(\.id) == ["cartographie", "durcissement"])
  #expect(playbook?.stages.first?.artifacts == ["threat-model.md", "assets.md"])
  #expect(playbook?.stages.first?.prompt == "Liste les actifs.\nPuis classe les menaces.")
  #expect(playbook?.stages.last?.exit == "")
  #expect(Playbook.parse(markdown: "## Étape sans titre de playbook", id: "x") == nil)
  #expect(Playbook.parse(markdown: "# Titre sans étape", id: "x") == nil)
}

@Test func `the stage in progress follows the last artifact present`() {
  let all = provided
  #expect(PlaybookDetector.guess(files: ["intent.md", "README.md"], playbooks: all)
    == .init(playbook: "developpement", stage: "design"))
  #expect(PlaybookDetector.guess(files: ["Intent.md", "SPEC.md", "plan.md"], playbooks: all)
    == .init(playbook: "developpement", stage: "test"))
  // Un artefact oublié en route ne fait pas reculer : c’est le dernier présent qui compte.
  #expect(PlaybookDetector.guess(files: ["spec.md"], playbooks: all)
    == .init(playbook: "developpement", stage: "build"))
  // Dernière étape faite : on y reste.
  #expect(PlaybookDetector.guess(files: ["incidents.md"], playbooks: all)
    == .init(playbook: "developpement", stage: "maintain"))
  #expect(PlaybookDetector.guess(files: ["discovery.md", "strategy.md"], playbooks: all)
    == .init(playbook: "marque", stage: "direction-artistique"))
  #expect(PlaybookDetector.guess(files: ["brief.md", "concept.md", "assets.json"], playbooks: all)
    == .init(playbook: "campagne", stage: "controle-qualite"))
}

@Test func `without any artifact, code means development and nothing else is guessed`() {
  let all = provided
  #expect(PlaybookDetector.guess(files: ["Package.swift", "Sources"], playbooks: all)
    == .init(playbook: "developpement", stage: nil))
  #expect(PlaybookDetector.guess(files: ["App.xcodeproj"], playbooks: all)
    == .init(playbook: "developpement", stage: nil))
  #expect(PlaybookDetector.guess(files: ["notes.txt", "logo.png"], playbooks: all) == nil)
}

@Test func `artifacts are found at the root and in the usual subfolders`() throws {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-pb-" + UUID().uuidString)
  try FileManager.default.createDirectory(at: root.appendingPathComponent("docs"), withIntermediateDirectories: true)
  try FileManager.default.createDirectory(at: root.appendingPathComponent("other"), withIntermediateDirectories: true)
  try Data().write(to: root.appendingPathComponent("intent.md"))
  try Data().write(to: root.appendingPathComponent("docs/spec.md"))
  try Data().write(to: root.appendingPathComponent("other/plan.md"))
  let files = PlaybookDetector.files(in: root)
  #expect(files.isSuperset(of: ["intent.md", "spec.md", "docs", "other"]))
  #expect(!files.contains("plan.md"))
  #expect(PlaybookDetector.files(in: root.appendingPathComponent("absent")).isEmpty)
}

@Test func `the library writes the base once, keeps edits and reads added playbooks`() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-lib-" + UUID().uuidString)
  let library = PlaybookLibrary(directory: folder)
  #expect(library.installDefaults() == Playbook.defaults.map(\.id))
  #expect(library.load() == Playbook.defaults)
  #expect(library.installDefaults().isEmpty)
  // Un playbook de départ modifié à la main : la version modifiée est gardée, même après une nouvelle installation.
  let edited = Playbook.development.markdown.replacingOccurrences(of: "## Plan", with: "## Cadrage")
  try Data(edited.utf8).write(to: folder.appendingPathComponent("developpement.md"))
  library.installDefaults()
  #expect(library.load()[0].stages.first?.title == "Cadrage")
  // Un fichier ajouté devient un playbook de plus, après la base, par titre.
  try Data("# Cybersécurité\n## Cartographie\nfichiers: threat-model.md\n".utf8)
    .write(to: folder.appendingPathComponent("cybersecurite.md"))
  #expect(library.load().map(\.id) == ["developpement", "cybersecurite"])
  // Un fichier de départ cassé est remplacé par sa version intégrée.
  try Data("rien d’utile".utf8).write(to: folder.appendingPathComponent("developpement.md"))
  #expect(library.load()[0] == Playbook.development)
}

@Test func `an example is added on request and never overwrites a file`() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-lib-" + UUID().uuidString)
  let library = PlaybookLibrary(directory: folder)
  #expect(library.install(.brand))
  #expect(library.load().map(\.id) == ["developpement", "marque"])
  let edited = Playbook.brand.markdown.replacingOccurrences(of: "## Diagnostic", with: "## Immersion")
  try Data(edited.utf8).write(to: library.file("marque"))
  #expect(!library.install(.brand))
  #expect(library.load()[1].stages.first?.title == "Immersion")
}

@Test func `a new playbook starts from the template, under its own name`() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-lib-" + UUID().uuidString)
  let library = PlaybookLibrary(directory: folder)
  let url = try #require(library.create(title: "  Cybersécurité "))
  #expect(url.lastPathComponent == "cybersecurite.md")
  let created = try #require(library.load().first { $0.id == "cybersecurite" })
  #expect(created.title == "Cybersécurité")
  #expect(created.stages.map(\.title)
    == ["Cadrer", "Réunir les preuves", "Produire", "Décider", "Contrôler", "Approuver", "Tirer les leçons"])
  // Ses fichiers portent son nom : l’étape d’un projet se devine sans confusion avec un autre playbook.
  #expect(created.stages.allSatisfy { $0.artifacts.allSatisfy { $0.hasPrefix("cybersecurite-") } })
  #expect(PlaybookDetector.guess(files: ["cybersecurite-cadrage.md"], playbooks: library.load())
    == .init(playbook: "cybersecurite", stage: "reunir-les-preuves"))
  // Même nom, ou nom vide : rien n’est écrit.
  #expect(library.create(title: "cybersécurité") == nil)
  #expect(library.create(title: "  ") == nil)
}

@Test func `the working method is recalled in every stage prompt`() {
  var playbook = Playbook.template(title: "Compta")
  playbook.method = "Je valide chaque écriture moi-même."
  let text = PlaybookPrompt.text(project: "cabinet", playbook: playbook, stage: playbook.stages[0])
  #expect(text.contains("Ma façon de travailler : Je valide chaque écriture moi-même."))
  let authoring = PlaybookPrompt.authoring(directory: "/dossier/playbooks")
  #expect(authoring.contains("« /dossier/playbooks »"))
  #expect(authoring.contains("Plan → Design → Build → Test → Deploy → Maintain"))
  #expect(authoring.contains("fichiers:") && authoring.contains("sortie:") && authoring.contains("prompt:"))
}

@Test func `the stage prompt names the project, the artifact and the exit decision`() {
  let stage = Playbook.development.stages[1]
  let text = PlaybookPrompt.text(project: "ruche-crm", playbook: .development, stage: stage)
  #expect(text.hasPrefix("Projet : ruche-crm. Playbook Développement, étape « Design »."))
  #expect(text.contains("Termine en écrivant spec.md à la racine du projet."))
  #expect(text.contains("Décision de sortie à préparer pour moi : spec.md est validé"))
}

@Test func `steps found in the folder update proposed cards only`() {
  var store = ProjectStore(cards: [
    ProjectCard(root: "/p/a", name: "a", client: nil),
    ProjectCard(root: "/p/b", name: "b", client: nil),
  ])
  var chosen = store.card("/p/b")!
  chosen.playbook = "marque"
  chosen.step = "plateforme"
  chosen.stepIsProposed = false
  store.update(chosen)
  let changed = store.refreshSteps([
    "/p/a": .init(playbook: "developpement", stage: "design"),
    "/p/b": .init(playbook: "developpement", stage: "build"),
  ])
  #expect(changed)
  #expect(store.card("/p/a")?.playbook == "developpement" && store.card("/p/a")?.step == "design")
  #expect(store.card("/p/a")?.stepIsProposed == true)
  #expect(store.card("/p/b")?.playbook == "marque" && store.card("/p/b")?.step == "plateforme")
  let again = store.refreshSteps(["/p/a": .init(playbook: "developpement", stage: "design")])
  #expect(!again)
}

@Test func `cards saved before playbooks load as proposed and without a step`() throws {
  let json = #"{"root":"/u/dev/crm","name":"crm","stage":"usinage","phase":"tests"}"#
  let card = try JSONDecoder().decode(ProjectCard.self, from: Data(json.utf8))
  #expect(card.playbook == nil && card.step == nil && card.stepIsProposed)
  var chosen = card
  chosen.playbook = "developpement"
  chosen.step = "test"
  chosen.stepIsProposed = false
  let again = try JSONDecoder().decode(ProjectCard.self, from: JSONEncoder().encode(chosen))
  #expect(again.playbook == "developpement" && again.step == "test" && !again.stepIsProposed)
}
