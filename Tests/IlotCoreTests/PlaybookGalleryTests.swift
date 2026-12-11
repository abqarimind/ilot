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
  let entries = try FileManager.default.contentsOfDirectory(atPath: gallery.path)
  // Seuls les fichiers `.md` à la racine sont des playbooks : les paquets de `paquets/` ont leur propre test.
  let files = entries.filter { $0.hasSuffix(".md") && $0 != "README.md" }
  #expect(entries.contains("paquets") && !files.contains("paquets"))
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

// MARK: Le paquet d’exemple

/// `Playbooks/paquets/marque/` : le playbook « Marque » en paquet, avec un poste et une skill.
private let brandPackage = gallery.appendingPathComponent("paquets/marque", isDirectory: true)

@Test func `the example package is the brand playbook, written in English, with a role and a skill`() throws {
  let package = try PlaybookPackage.read(directory: brandPackage)
  let playbook = package.playbook
  #expect(playbook.id == "marque" && playbook.title == Playbook.brand.title && playbook.source == Playbook.brand.source)
  // Mêmes étapes, mêmes fichiers, mêmes prompts : seul le poste de la direction artistique s’ajoute.
  var stages = Playbook.brand.stages
  stages[2].role = "directrice-artistique"
  #expect(playbook.stages == stages)
  #expect(playbook.formatVersion == "playbook/1" && playbook.version == "1.0.0")
  #expect(playbook.description?.isEmpty == false)
  #expect(playbook.authors == ["Le Rouage"] && playbook.license == "MIT")
  #expect(playbook.connectors.map(\.name) == ["Exa MCP", "Figma MCP server", "Mobbin MCP"])
  // Chaque connecteur a sa fiche, et l’étiquette du paquet est celle de la fiche.
  for connector in playbook.connectors {
    let url = catalogue.appendingPathComponent(Playbook.slug(connector.name) + ".md")
    let text = try String(contentsOf: url, encoding: .utf8)
    let entry = try #require(CatalogEntry.parse(markdown: text, id: Playbook.slug(connector.name), origin: .bundled))
    if case .connector(let access, _, _, _) = entry.details { #expect(access == connector.access, "\(connector.name)") }
  }
  // Le fichier est écrit comme Îlot l’écrirait en anglais, au caractère près.
  let text = try String(contentsOf: brandPackage.appendingPathComponent("PLAYBOOK.md"), encoding: .utf8)
  #expect(text == playbook.markdown(language: .english))

  #expect(package.roles.map(\.slug) == ["directrice-artistique"])
  #expect(package.roles.first?.skills == ["revue-de-marque"])
  #expect(package.roles.first?.instructions.isEmpty == false)
  // Format Agent Skills : le nom de la skill est celui de son dossier.
  #expect(package.skills.map(\.slug) == ["revue-de-marque"] && package.skills.map(\.name) == ["revue-de-marque"])
  #expect(package.skills.first?.description?.isEmpty == false && package.skills.first?.hasCode == false)
  #expect(package.licenseFile == "LICENCE")
  #expect(package.rejected.isEmpty && package.brokenReferences.isEmpty)
  // Le seul signal attendu : la recherche par Exa est payante.
  #expect(PackageAudit.audit(package, installed: []).signals == [.spendsMoney("Exa MCP")])
  for (path, text) in package.documents where path.hasSuffix(".md") {
    #expect(!text.contains("'"), "\(path) : apostrophe droite.")
  }
}

@Test func `the example package travels as a .plbk archive and installs as a folder that reads back the same`() throws {
  let archive = temporaryFolder().appendingPathComponent("marque.plbk")
  try PackageArchive.create(from: brandPackage, at: archive)
  let opened = try PackageArchive.load(archive, into: temporaryFolder())
  #expect(opened.package == (try PlaybookPackage.read(directory: brandPackage)))
  let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
  let installed = try library.install(opened.package, from: opened.root, approvedCodeSkills: [])
  #expect(library.load().first { $0.id == "marque" } == opened.package.playbook)
  #expect(PackageInstallRecord.read(from: installed)?.codeLeftOut == [])
}
