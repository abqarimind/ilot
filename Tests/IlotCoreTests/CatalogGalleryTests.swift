import Foundation
import Testing
@testable import IlotCore

/// `Catalogue/` à la racine du dépôt : les fiches publiques, copiées dans l’app à la compilation.
private let catalogue = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .appendingPathComponent("Catalogue", isDirectory: true)

private let playbooks = catalogue.deletingLastPathComponent().appendingPathComponent("Playbooks", isDirectory: true)

/// Les clés écrites en tête d’un fichier, passées en slug comme le fait le parseur.
private func headerKeys(_ text: String) -> Set<String> {
  var keys: Set<String> = []
  for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
    if line.hasPrefix("## ") { break }
    guard let first = line.first, !first.isWhitespace, let colon = line.firstIndex(of: ":") else { continue }
    keys.insert(Playbook.slug(String(line[..<colon])))
  }
  return keys
}

private func markdownFiles(in folder: URL) throws -> [String] {
  try FileManager.default.contentsOfDirectory(atPath: folder.path)
    .filter { $0.hasSuffix(".md") && $0 != "README.md" }.sorted()
}

/// Le jour où ce test tourne : aucune date du catalogue ne peut être dans le futur.
private let today = CatalogDay(date: Date())

/// Tout le catalogue public se charge, sans fichier rejeté.
@Test func `the public catalogue loads without rejecting a file`() throws {
  let load = CatalogLibrary(bundled: catalogue, personal: nil).load()
  #expect(load.rejected.isEmpty, "Fichiers rejetés : \(load.rejected.joined(separator: ", ")).")
  #expect(!load.catalog.entries.isEmpty, "Le catalogue public est vide.")
}

/// Une fiche proposée par la communauté doit être complète et datée : c’est le contrôle à passer avant une PR.
@Test func `every entry of the catalogue is complete and dated`() throws {
  let models = CatalogLibrary(bundled: catalogue, personal: nil).load().catalog.models
  let modelIDs = Set(models.map(\.id))
  let playbookIDs = Set(try markdownFiles(in: playbooks).map { String($0.dropLast(3)) })
  let required = ["type", "categorie", "resume", "lien", "prix", "editeur", "open-source", "statut", "verifie"]
  for file in try markdownFiles(in: catalogue) {
    let text = try String(contentsOf: catalogue.appendingPathComponent(file), encoding: .utf8)
    let id = String(file.dropLast(3))
    #expect(id == Playbook.slug(id), "\(file) : nom en minuscules, sans accents, avec des tirets.")
    #expect(!text.contains("'"), "\(file) : apostrophe typographique ’, pas d’apostrophe droite.")
    #expect(!text.contains("  "), "\(file) : double espace.")
    let keys = headerKeys(text)
    for key in required where !keys.contains(key) {
      Issue.record("\(file) : la clé « \(key) » manque.")
    }
    guard let entry = CatalogEntry.parse(markdown: text, id: id, origin: .bundled) else {
      Issue.record("\(file) : il faut un titre « # … » et un type connu.")
      continue
    }
    #expect(entry.unknownKeys.isEmpty, "\(file) : clés inconnues \(entry.unknownKeys).")
    #expect(entry.category != nil, "\(file) : catégorie inconnue.")
    #expect(entry.link != nil, "\(file) : le lien doit être en https.")
    #expect(entry.price != nil, "\(file) : prix inconnu.")
    #expect(entry.publisher != nil, "\(file) : éditeur inconnu.")
    #expect(entry.openSource != nil, "\(file) : « open source » vaut oui ou non.")
    #expect(!entry.summary.isEmpty && entry.summary.count <= 140, "\(file) : un résumé de 140 caractères au plus.")
    #expect(entry.tags.count <= 6, "\(file) : six balises au plus.")
    #expect(entry.tags.allSatisfy { $0 == Playbook.slug($0) }, "\(file) : balises en minuscules, avec des tirets.")
    if entry.price != .free, entry.amount != nil {
      #expect(entry.amountDate != nil, "\(file) : un montant se date avec « relevé ».")
    }
    guard let verified = entry.verified else {
      Issue.record("\(file) : « vérifié » doit être une date AAAA-MM-JJ.")
      continue
    }
    #expect(verified <= today, "\(file) : « vérifié » est dans le futur.")
    #expect(!entry.relevance.isEmpty, "\(file) : au moins un avis « ## Pertinence » avec date, auteur et avis.")
    for line in entry.relevance {
      #expect(!line.author.contains("@"), "\(file) : un auteur est un nom public, jamais un e-mail.")
      #expect(line.date <= today, "\(file) : un avis daté dans le futur.")
      #expect(line.date <= verified, "\(file) : « vérifié » doit suivre le dernier avis.")
      guard let model = line.model else { continue }
      #expect(modelIDs.contains(model), "\(file) : le modèle « \(model) » n’existe pas dans Catalogue/modeles/.")
      #expect(line.effect != nil, "\(file) : un avis sur un modèle dit son effet.")
      if let arrival = models.first(where: { $0.id == model })?.arrival {
        #expect(line.date >= arrival, "\(file) : un avis sur « \(model) » précède son arrivée.")
      }
    }
    if case .playbook(let playbook, _) = entry.details, let playbook {
      #expect(playbookIDs.contains(playbook), "\(file) : le playbook « \(playbook) » n’existe pas dans Playbooks/.")
    }
  }
}

/// Un modèle marquant porte sa date d’arrivée et les domaines qu’il touche.
@Test func `every model of the catalogue is complete`() throws {
  let folder = catalogue.appendingPathComponent("modeles", isDirectory: true)
  for file in try markdownFiles(in: folder) {
    let text = try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8)
    let id = String(file.dropLast(3))
    #expect(id == Playbook.slug(id), "modeles/\(file) : nom en minuscules, sans accents, avec des tirets.")
    #expect(!text.contains("'"), "modeles/\(file) : apostrophe typographique ’.")
    guard let model = CatalogModel.parse(markdown: text, id: id) else {
      Issue.record("modeles/\(file) : il faut un titre, un genre connu et une date d’arrivée.")
      continue
    }
    #expect(!model.publisher.isEmpty, "modeles/\(file) : l’éditeur manque.")
    #expect(!model.change.isEmpty, "modeles/\(file) : dis ce que le modèle a changé.")
    #expect(!model.categories.isEmpty || !model.tags.isEmpty, "modeles/\(file) : au moins un domaine ou une balise.")
    #expect(model.arrival <= today, "modeles/\(file) : arrivée dans le futur.")
  }
}

/// Chaque fiche dit pourquoi elle est là et quand elle ne l’est pas, et vise des étapes qui existent.
@Test func `every entry says why, when not, and where it helps`() throws {
  let catalog = CatalogLibrary(bundled: catalogue, personal: nil).load().catalog
  let shipped = Playbook.defaults + Playbook.examples
  for entry in catalog.entries {
    #expect(entry.latestWhy != nil, "\(entry.id) : il manque « pourquoi: » dans un avis.")
    #expect(entry.latestNotIf != nil, "\(entry.id) : il manque « pas si: » dans un avis.")
    if let why = entry.latestWhy?.why { #expect(why.count <= 90, "\(entry.id) : « pourquoi » dépasse 90 signes.") }
    #expect(entry.role != nil, "\(entry.id) : il manque « rôle: ».")
    #expect(!entry.stages.isEmpty, "\(entry.id) : il manque « étapes conseillées: ».")
    for ref in entry.stages where !ref.isEverywhere {
      let playbook = shipped.first { $0.id == ref.playbook }
      #expect(playbook != nil, "\(entry.id) : le playbook « \(ref.text) » n’existe pas.")
      if let stage = ref.stage, let playbook {
        #expect(playbook.stages.contains { $0.id == stage }, "\(entry.id) : l’étape « \(ref.text) » n’existe pas.")
      }
    }
  }
}

/// Chaque outil prévu par un playbook fourni a sa fiche au catalogue.
@Test func `every tool planned by a shipped playbook has an entry`() throws {
  let catalog = CatalogLibrary(bundled: catalogue, personal: nil).load().catalog
  for playbook in Playbook.defaults + Playbook.examples {
    for stage in playbook.stages {
      for tool in stage.tools {
        #expect(catalog.entry(Playbook.slug(tool.name)) != nil,
                "\(playbook.id)/\(stage.id) : « \(tool.name) » n’a pas de fiche.")
      }
    }
  }
}
