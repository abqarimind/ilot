import Foundation
import Testing
@testable import IlotCore

private func found(_ root: String, client: String?) -> DiscoveredProject {
  DiscoveredProject(root: root, name: ProjectPaths.name(ofRoot: root), client: client, sessions: [], lastActivity: nil)
}

@Test func `merge adds new projects with a proposed intent and keeps client spellings together`() {
  var store = ProjectStore()
  var asked: [String] = []
  let added = store.merge([
    found("/u/Projet/La-Ruche/site", client: "La-Ruche"),
    found("/u/dev/la-ruche/crm", client: "la-ruche"),
    found("/u/Projet/DELTA/terminal", client: "DELTA"),
  ]) { root in
    asked.append(root)
    return root.hasSuffix("crm") ? IntentProposal(text: "Le CRM de l’agence.", source: "CLAUDE.md") : nil
  }
  #expect(added == ["/u/Projet/La-Ruche/site", "/u/dev/la-ruche/crm", "/u/Projet/DELTA/terminal"])
  #expect(asked.count == 3)
  let crm = store.card("/u/dev/la-ruche/crm")
  #expect(crm?.client == "La-Ruche")
  #expect(crm?.intent == "Le CRM de l’agence." && crm?.intentSource == "CLAUDE.md")
  #expect(crm?.nature == nil && crm?.playbook == nil && crm?.step == nil && crm?.milestones == [] && crm?.archived == false)
}

@Test func `user edits always win over rediscovery, and the intent is read once`() {
  var store = ProjectStore()
  store.merge([found("/u/dev/x/crm", client: "x")]) { _ in nil }
  var card = store.card("/u/dev/x/crm")!
  card.name = "CRM Ruche"
  card.client = "La Ruche"
  card.playbook = "developpement"
  card.step = "build"
  store.update(card)
  var asked = 0
  let added = store.merge([found("/u/dev/x/crm", client: "x")]) { _ in
    asked += 1
    return IntentProposal(text: "Nouvelle intention", source: "intent.md")
  }
  #expect(added.isEmpty && asked == 0)
  #expect(store.card("/u/dev/x/crm") == card)
}

@Test func `a discovered client stays proposed until it is edited`() throws {
  var store = ProjectStore()
  store.merge([found("/u/Projet/DELTA/terminal", client: "DELTA"), found("/u/dev/outil", client: nil)]) { _ in nil }
  var card = try #require(store.card("/u/Projet/DELTA/terminal"))
  #expect(card.client == "DELTA" && card.clientIsProposed)
  card.setClient("Groupe Delta")
  #expect(card.client == "Groupe Delta" && !card.clientIsProposed)
  // Confirmer la proposition telle quelle l’adopte aussi ; effacer le client aussi.
  var same = try #require(store.card("/u/Projet/DELTA/terminal"))
  same.setClient("DELTA")
  #expect(same.client == "DELTA" && !same.clientIsProposed)
  var cleared = try #require(store.card("/u/Projet/DELTA/terminal"))
  cleared.setClient(nil)
  #expect(cleared.client == nil && !cleared.clientIsProposed)
  store.update(card)
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-projects-\(UUID().uuidString).json")
  defer { try? FileManager.default.removeItem(at: url) }
  try store.save(to: url)
  #expect(try ProjectStore.load(from: url).card("/u/Projet/DELTA/terminal")?.clientIsProposed == false)
  // Une fiche d’avant ce réglage : son client reste une proposition.
  try Data(#"{"cards":[{"root":"/u/a","name":"a","client":"Acme"}]}"#.utf8).write(to: url)
  #expect(try ProjectStore.load(from: url).card("/u/a")?.clientIsProposed == true)
}

@Test func `progress only exists with milestones`() {
  var card = ProjectCard(root: "/u/dev/x/crm", name: "crm", client: nil)
  #expect(card.progress == nil)
  card.milestones = [Milestone(title: "Maquette", done: true), Milestone(title: "Recette", done: false),
                     Milestone(title: "Mise en ligne", done: false), Milestone(title: "Bilan", done: true)]
  #expect(card.progress == 0.5)
  #expect(card.doneCount == 2)
}

@Test func `the store round-trips, tolerates missing keys and refuses a corrupt file`() throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-projects-\(UUID().uuidString).json")
  defer { try? FileManager.default.removeItem(at: url) }
  #expect(try ProjectStore.load(from: url) == ProjectStore())
  var store = ProjectStore()
  store.merge([found("/u/dev/x/crm", client: "x")]) { _ in IntentProposal(text: "Intention", source: "README.md") }
  var card = store.card("/u/dev/x/crm")!
  card.nature = .evolution
  card.milestones = [Milestone(title: "Lot 1", done: true)]
  store.update(card)
  try store.save(to: url)
  #expect(try ProjectStore.load(from: url) == store)
  try Data(#"{"cards":[{"root":"/u/a","name":"a"}]}"#.utf8).write(to: url)
  let sparse = try ProjectStore.load(from: url)
  #expect(sparse.cards == [ProjectCard(root: "/u/a", name: "a", client: nil)])
  try Data("pas du json".utf8).write(to: url)
  #expect(throws: (any Error).self) { try ProjectStore.load(from: url) }
}

@Test func `natures have french labels`() {
  #expect(ProjectNature.allCases.map(\.label) == ["Nouveau", "Évolution"])
}
