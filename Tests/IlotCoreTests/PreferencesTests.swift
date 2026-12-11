import Foundation
import Testing
@testable import IlotCore

@Suite("Réglages du catalogue dans preferences.json")
struct PreferencesTests {
  private func tempURL() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-prefs-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder.appendingPathComponent("preferences.json")
  }

  @Test func `un ancien fichier sans modèle ni lecture de l’installation se lit « pas encore demandé »`() throws {
    let url = try tempURL()
    try Data(#"{"driftGrace": 90, "agencyBrands": ["La Ruche"]}"#.utf8).write(to: url)
    let preferences = Preferences.load(from: url)
    #expect(preferences.driftGrace == 90)
    #expect(preferences.agencyBrands == ["La Ruche"])
    #expect(preferences.catalogModel == nil)
    #expect(preferences.readsEnvironment == nil)
    #expect(Preferences().catalogModel == nil)
    #expect(Preferences().readsEnvironment == nil)
  }

  @Test func `le modèle choisi et la réponse sur l’installation s’enregistrent`() throws {
    let url = try tempURL()
    var preferences = Preferences()
    preferences.catalogModel = "modele-texte-5-5"
    preferences.readsEnvironment = false
    try preferences.save(to: url)
    let loaded = Preferences.load(from: url)
    #expect(loaded == preferences)
    #expect(loaded.catalogModel == "modele-texte-5-5")
    #expect(loaded.readsEnvironment == false)
  }

  @Test func `une valeur du mauvais type prend la valeur par défaut sans perdre le reste`() throws {
    let url = try tempURL()
    try Data(#"{"driftGrace": 90, "catalogModel": 12, "readsEnvironment": "oui"}"#.utf8).write(to: url)
    let preferences = Preferences.load(from: url)
    #expect(preferences.driftGrace == 90)
    #expect(preferences.catalogModel == nil)
    #expect(preferences.readsEnvironment == nil)
    #expect(FileManager.default.fileExists(atPath: url.path))
  }

  @Test func `sans base choisie, le chemin est vide et le délai « bloquée » vaut deux jours`() throws {
    let url = try tempURL()
    try Data(#"{"driftGrace": 90}"#.utf8).write(to: url)
    let preferences = Preferences.load(from: url)
    #expect(preferences.basePath == nil)
    #expect(preferences.blockedDelay == 2 * 86_400)
    #expect(Preferences().blockedDelay == Preferences.defaultBlockedDelay)
  }

  @Test func `le chemin de la base et le délai s’enregistrent ; une valeur absurde reprend sa valeur par défaut`() throws {
    let url = try tempURL()
    var preferences = Preferences()
    preferences.basePath = "/Users/exemple/Documents/La Ruche"
    preferences.blockedDelay = 3 * 86_400
    try preferences.save(to: url)
    #expect(Preferences.load(from: url) == preferences)
    try Data(#"{"basePath": 12, "blockedDelay": -5}"#.utf8).write(to: url)
    let odd = Preferences.load(from: url)
    #expect(odd.basePath == nil)
    #expect(odd.blockedDelay == Preferences.defaultBlockedDelay)
    try Data(#"{"basePath": "  "}"#.utf8).write(to: url)
    #expect(Preferences.load(from: url).basePath == nil)
  }
}

