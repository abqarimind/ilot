import Foundation
import Testing
@testable import IlotCore

private let home = "/Users/a"

@Test func `projects of my own brands or my dev folder are for the agency, the rest for clients`() {
  let brands = ["La Ruche", "domaine-etoile"]
  func audience(_ root: String, client: String?) -> ProjectAudience {
    ProjectAudience.proposed(root: root, client: client, agencyBrands: brands, home: home)
  }
  #expect(audience("/Users/a/Documents/Projet/La-Ruche/site", client: "la-ruche") == .agency)
  #expect(audience("/Users/a/Documents/Projet/X/app", client: "Domaine Étoilé") == .agency)
  #expect(audience("/Users/a/dev/ilot", client: nil) == .agency)
  // ~/dev, ce sont mes outils : agence, même quand un client a été deviné d’après le dossier.
  #expect(audience("/Users/a/dev/ilot/ilot", client: "ilot") == .agency)
  #expect(audience("/Users/a/Documents/Projet/DELTA/NORMA", client: "DELTA") == .client)
  #expect(audience("/Users/a/Documents/Travail/CLIENT/kiosque", client: nil) == .client)
  #expect(ProjectAudience.agency.label == "Agence" && ProjectAudience.client.label == "Clients")
}

@Test func `refreshing audiences keeps the choices made by hand`() {
  var store = ProjectStore(cards: [
    ProjectCard(root: "/Users/a/dev/ilot", name: "ilot", client: nil),
    ProjectCard(root: "/Users/a/Documents/Projet/DELTA/x", name: "x", client: "DELTA"),
  ])
  var chosen = store.card("/Users/a/Documents/Projet/DELTA/x")!
  chosen.audience = .agency
  chosen.audienceIsProposed = false
  store.update(chosen)
  let changed = store.refreshAudiences(agencyBrands: [], home: home)
  #expect(changed)
  #expect(store.card("/Users/a/dev/ilot")?.audience == .agency)
  #expect(store.card("/Users/a/Documents/Projet/DELTA/x")?.audience == .agency)
  let again = store.refreshAudiences(agencyBrands: [], home: home)
  #expect(!again)
}

@Test func `passing the last gate starts a new cycle at the first stage`() {
  var card = ProjectCard(root: "/p", name: "p", client: nil, playbook: "developpement", step: "deploy")
  #expect(card.cycle == 1)
  card.pass(gateOf: .development)
  #expect(card.step == "maintain" && card.cycle == 1 && !card.stepIsProposed)
  card.pass(gateOf: .development)
  #expect(card.step == "plan" && card.cycle == 2)
  // Sans étape posée : on commence par la première.
  var fresh = ProjectCard(root: "/q", name: "q", client: nil, playbook: "marque")
  fresh.pass(gateOf: .brand)
  #expect(fresh.step == "diagnostic" && fresh.cycle == 1)
}

@Test func `audience, cycle and agency brands survive their files`() throws {
  var card = ProjectCard(root: "/p", name: "p", client: nil)
  card.audience = .agency
  card.audienceIsProposed = false
  card.cycle = 3
  let again = try JSONDecoder().decode(ProjectCard.self, from: JSONEncoder().encode(card))
  #expect(again.audience == .agency && !again.audienceIsProposed && again.cycle == 3)
  let old = try JSONDecoder().decode(ProjectCard.self, from: Data(#"{"root":"/p","name":"p"}"#.utf8))
  #expect(old.audience == nil && old.audienceIsProposed && old.cycle == 1)
  let prefs = try JSONDecoder().decode(Preferences.self, from: Data("{}".utf8))
  // Aucune marque par défaut : chacun saisit les siennes dans les Réglages.
  #expect(prefs.agencyBrands.isEmpty)
}

@Test func `school projects sit with my own projects, whatever the client`() {
  func audience(_ root: String) -> ProjectAudience {
    ProjectAudience.proposed(root: root, client: ProjectPaths.client(ofRoot: root, home: home), agencyBrands: [], home: home)
  }
  #expect(audience("/Users/a/Desktop/school/2026-2027/algo-tp3") == .agency)
  #expect(audience("/Users/a/Documents/École/L3/projet-web") == .agency)
  #expect(audience("/Users/a/Documents/Projet/DELTA/NORMA") == .client)
}

@Test func `refreshing clients fills the ones guessed late and keeps those typed by hand`() {
  let guessed = ProjectCard(root: "/Users/a/Desktop/school/2026-2027/algo-tp3", name: "algo-tp3", client: nil)
  var typed = ProjectCard(root: "/Users/a/Desktop/school/2026-2027/web", name: "web", client: nil)
  typed.setClient("Mon école")
  var store = ProjectStore(cards: [guessed, typed])
  let changed = store.refreshClients(home: home)
  #expect(changed)
  #expect(store.card(guessed.root)?.client == "school" && store.card(guessed.root)?.clientIsProposed == true)
  #expect(store.card(typed.root)?.client == "Mon école")
  let again = store.refreshClients(home: home)
  #expect(!again)
}
