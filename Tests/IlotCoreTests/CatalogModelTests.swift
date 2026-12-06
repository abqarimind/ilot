import Foundation
import Testing
@testable import IlotCore

/// Une fiche minimale, à compléter selon le cas testé.
func sampleEntry(_ id: String, _ name: String, kind: String = "connecteur", category: String? = "pilotage",
          tags: String? = nil, verified: String? = nil, extra: String = "", relevance: String = "") -> CatalogEntry {
  var lines = ["# " + name, "type: " + kind]
  if let category { lines.append("catégorie: " + category) }
  if let tags { lines.append("balises: " + tags) }
  if let verified { lines.append("vérifié: " + verified) }
  if !extra.isEmpty { lines.append(extra) }
  if !relevance.isEmpty { lines.append(relevance) }
  return CatalogEntry.parse(markdown: lines.joined(separator: "\n"), id: id, origin: .bundled)!
}

func sampleModel(_ id: String, _ name: String, arrival: String, domains: String = "pilotage",
           tags: String = "") -> CatalogModel {
  CatalogModel.parse(markdown: """
  # \(name)
  genre: texte et code
  arrivée: \(arrival)
  domaines: \(domains)
  balises: \(tags)
  """, id: id)!
}

private func judged(_ model: String, _ effect: String, date: String = "2026-12-04") -> String {
  "## Pertinence\ndate: \(date)\nauteur: Le Rouage\nmodèle: \(model)\neffet: \(effect)\navis: Jugé."
}

private let textX = sampleModel("modele-texte-x", "Modèle Texte X", arrival: "2026-12-03", domains: "pilotage, développement")

@Test func `a model concerns an entry by category or by a shared tag`() {
  let catalog = Catalog(entries: [], models: [textX])
  #expect(catalog.concerns(textX, sampleEntry("ardoise", "Ardoise MCP")))
  #expect(!catalog.concerns(textX, sampleEntry("pinceau", "Pinceau", category: "design et marque")))
  let tagged = sampleModel("modele-image-y", "Modèle Image Y", arrival: "2026-12-01", domains: "", tags: "maquette")
  #expect(catalog.concerns(tagged, sampleEntry("pinceau", "Pinceau", category: "design et marque", tags: "maquette")))
  #expect(!catalog.concerns(tagged, sampleEntry("plume", "Plume", category: nil)))
}

@Test func `an entry verified before a model that concerns it is to review`() {
  let older = sampleModel("modele-ancien", "Modèle Ancien", arrival: "2026-10-01")
  let catalog = Catalog(entries: [], models: [older, textX])
  #expect(catalog.models.map(\.id) == ["modele-texte-x", "modele-ancien"])
  let stale = sampleEntry("ardoise", "Ardoise MCP", verified: "2026-11-15")
  #expect(catalog.pendingReviews(for: stale).map(\.id) == ["modele-texte-x"])
  let sameDay = sampleEntry("ardoise", "Ardoise MCP", verified: "2026-12-03")
  #expect(catalog.pendingReviews(for: sameDay).isEmpty)
  let never = sampleEntry("ardoise", "Ardoise MCP")
  #expect(catalog.pendingReviews(for: never).map(\.id) == ["modele-texte-x", "modele-ancien"])
  #expect(catalog.standing(of: stale, with: textX) == .pending)
}

@Test func `a relevance line that cites the model counts as a review`() throws {
  let catalog = Catalog(entries: [], models: [textX])
  let reviewed = sampleEntry("ardoise", "Ardoise MCP", verified: "2026-11-15",
                      relevance: judged("modele-texte-x", "inchangé", date: "2026-11-01") + "\n"
                        + judged("modele-texte-x", "moins utile", date: "2026-12-04"))
  #expect(catalog.pendingReviews(for: reviewed).isEmpty)
  let standing = catalog.standing(of: reviewed, with: textX)
  guard case .judged(let line) = standing else {
    Issue.record("la fiche devrait être jugée : \(standing)")
    return
  }
  #expect(line.effect == .lessUseful)
  #expect(line.effect?.isDecline == true)
}

@Test func `a model outside the entry’s field leaves it unaffected`() {
  let image = sampleModel("modele-image-y", "Modèle Image Y", arrival: "2026-12-05", domains: "design et marque")
  let catalog = Catalog(entries: [], models: [image])
  let entry = sampleEntry("ardoise", "Ardoise MCP", verified: "2026-11-01")
  #expect(catalog.standing(of: entry, with: image) == .unaffected)
  #expect(catalog.pendingReviews(for: entry).isEmpty)
}

@Test func `the decline effects are the ones that make a tool recede`() {
  let declines = RelevanceEffect.allCases.filter(\.isDecline)
  #expect(declines == [.lessUseful, .partlyReplaced, .replaced])
}

@Test func `a digest sorts every entry concerned by the model`() {
  let entries = [
    sampleEntry("tablier", "Tablier", relevance: judged("modele-texte-x", "renforcé")),
    sampleEntry("ardoise", "Ardoise MCP", relevance: judged("modele-texte-x", "remplacé")),
    sampleEntry("boussole", "Boussole", relevance: judged("modele-texte-x", "remplacé en partie")),
    sampleEntry("carnet", "Carnet", relevance: judged("modele-texte-x", "transformé")),
    sampleEntry("compas", "Compas", relevance: judged("modele-texte-x", "inchangé")),
    sampleEntry("equerre", "Équerre", relevance: "## Pertinence\ndate: 2026-12-04\nauteur: Le Rouage\nmodèle: modele-texte-x\navis: Sans effet."),
    sampleEntry("agenda", "Agenda", verified: "2026-11-01"),
    sampleEntry("pinceau", "Pinceau", category: "design et marque", verified: "2026-11-01"),
  ]
  let catalog = Catalog(entries: entries, models: [textX])
  let digest = catalog.digest(textX)
  #expect(digest.model == textX)
  #expect(digest.reinforced.map(\.id) == ["tablier"])
  #expect(digest.transformed.map(\.id) == ["carnet"])
  #expect(digest.receding.map(\.id) == ["ardoise", "boussole"])
  #expect(digest.unchanged.map(\.id) == ["compas", "equerre"])
  #expect(digest.pending.map(\.id) == ["agenda"])
  #expect(catalog.model("modele-texte-x") == textX)
  #expect(catalog.entry("carnet")?.name == "Carnet")
  #expect(catalog.entry("absent") == nil)
}
