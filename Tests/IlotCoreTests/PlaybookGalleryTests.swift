import Foundation
import Testing
@testable import IlotCore

/// `Playbooks/` à la racine du dépôt : la galerie que chacun peut lire, copier et enrichir.
private let gallery = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .appendingPathComponent("Playbooks", isDirectory: true)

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
