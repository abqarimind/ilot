import Foundation
import Testing
@testable import IlotCore

/// `Playbooks/` à la racine du dépôt : la galerie que chacun peut lire, copier et enrichir.
private let gallery = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .appendingPathComponent("Playbooks", isDirectory: true)

/// `Catalogue/` à la racine du dépôt : les fiches d’outils fournies avec l’app.
private let catalogue = gallery.deletingLastPathComponent().appendingPathComponent("Catalogue", isDirectory: true)

/// Un nom d’outil écrit comme l’identifiant d’une fiche : en slug, donc sans espace ni majuscule.
private func looksLikeID(_ name: String) -> Bool {
  !name.contains(where: \.isWhitespace) && name == Playbook.slug(name)
}

/// Les playbooks fournis par l’app et leur fichier dans la galerie.
private let published: [(file: String, playbook: Playbook)] =
  (Playbook.defaults + Playbook.examples).map { ($0.id + ".md", $0) } + [("modele.md", .template(title: "Mon playbook"))]

/// `make playbooks` réécrit les fichiers de la galerie d’après le code ; sinon le test vérifie qu’ils sont à jour.
@Test func `the gallery publishes the playbooks shipped with the app`() throws {
  let rewrite = ProcessInfo.processInfo.environment["ILOT_WRITE_GALLERY"] != nil
  for (file, playbook) in published {
    let url = gallery.appendingPathComponent(file)
    if rewrite { try Data(playbook.markdown.utf8).write(to: url, options: .atomic) }
    let text = try String(contentsOf: url, encoding: .utf8)
    #expect(text == playbook.markdown, "\(file) n’est plus à jour : lance `make playbooks`.")
  }
}

/// Un playbook proposé par la communauté doit être complet pour être utile : c’est le contrôle à passer avant une PR.
@Test func `every playbook of the gallery is complete`() throws {
  let files = try FileManager.default.contentsOfDirectory(atPath: gallery.path)
    .filter { $0.hasSuffix(".md") && $0 != "README.md" }
  #expect(files.count >= published.count)
  var owners: [String: String] = [:]
  for file in files.sorted() {
    let text = try String(contentsOf: gallery.appendingPathComponent(file), encoding: .utf8)
    let id = String(file.dropLast(3))
    #expect(id == Playbook.slug(id), "\(file) : nom en minuscules, sans accents, avec des tirets.")
    guard let playbook = Playbook.parse(markdown: text, id: id) else {
      Issue.record("\(file) : il faut un titre « # … » et au moins une étape « ## … ».")
      continue
    }
    #expect(playbook.source != nil, "\(file) : indique la source (auteur ou lien).")
    #expect(playbook.stages.count >= 2, "\(file) : au moins deux étapes.")
    #expect(Set(playbook.stages.map(\.id)).count == playbook.stages.count, "\(file) : deux étapes portent le même titre.")
    for stage in playbook.stages {
      #expect(!stage.artifacts.isEmpty, "\(file) · \(stage.title) : il manque « fichiers: ».")
      // Une étape sans porte (`porte: aucune`) n’a pas de décision de sortie à écrire.
      if stage.gate == .human {
        #expect(!stage.exit.isEmpty, "\(file) · \(stage.title) : il manque « sortie: ».")
      }
      #expect(!stage.prompt.isEmpty, "\(file) · \(stage.title) : il manque « prompt: ».")
      // Un outil écrit comme un identifiant (« context7 ») désigne une fiche du catalogue : elle doit exister. Un nom
      // libre (« Régie publicitaire »), lui, peut rester hors du catalogue ; toute étiquette connue est acceptée,
      // « engage de l’argent » comprise.
      for tool in stage.tools where looksLikeID(tool.name) {
        #expect(FileManager.default.fileExists(atPath: catalogue.appendingPathComponent(tool.name + ".md").path),
                "\(file) · \(stage.title) : l’outil « \(tool.name) » n’a pas de fiche dans Catalogue/.")
      }
      // Deux playbooks qui produisent le même fichier rendraient l’étape d’un projet impossible à deviner.
      for artifact in stage.artifacts.map({ $0.lowercased() }) {
        if let other = owners[artifact], other != file {
          Issue.record("\(file) · \(stage.title) : « \(artifact) » est déjà produit par \(other).")
        }
        owners[artifact] = file
      }
    }
  }
}

@Test func `a gallery tool written like an id must have a catalog entry, a free name and money are accepted`() throws {
  let stage = try #require(Playbook.parse(markdown: """
    # Essai
    ## Recherche
    outils: context7 (lecture), figma-mcp-server (écriture), Régie publicitaire (engage de l’argent), outil-absent
    fichiers: essai.md
    """, id: "essai")?.stages.first)
  let checked = stage.tools.filter { looksLikeID($0.name) }.map(\.name)
  #expect(checked == ["context7", "figma-mcp-server", "outil-absent"])
  let missing = checked.filter {
    !FileManager.default.fileExists(atPath: catalogue.appendingPathComponent($0 + ".md").path)
  }
  #expect(missing == ["outil-absent"])
  #expect(stage.tools[2].access == .spendsMoney)
}
