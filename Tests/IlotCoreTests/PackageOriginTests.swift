import Foundation
import Testing
@testable import IlotCore

@Suite("D’où vient un paquet")
struct PackageOriginTests {
  @Test func `l’agent et l’hôte de l’URL d’origine, rien de plus`() {
    let origin = PackageOrigin(quarantine: [
      "LSQuarantineAgentName": "Safari",
      "LSQuarantineOriginURL": URL(string: "https://www.exemple.fr/paquets?jeton=secret")!,
      "LSQuarantineDataURL": URL(string: "https://cdn.exemple.net/marque.plbk")!,
    ])
    #expect(origin == PackageOrigin(agent: "Safari", host: "exemple.fr"))
    #expect(origin.map(PackageText.origin) == "reçu par Safari depuis exemple.fr")
  }

  @Test func `sans URL d’origine, l’hôte du fichier lui-même ; une URL écrite en texte se lit aussi`() {
    let origin = PackageOrigin(quarantine: ["LSQuarantineDataURL": "https://cdn.exemple.net/marque.plbk"])
    #expect(origin == PackageOrigin(agent: nil, host: "cdn.exemple.net"))
    #expect(origin.map(PackageText.origin) == "reçu depuis cdn.exemple.net")
  }

  @Test func `l’agent seul, puis rien quand macOS ne sait rien`() {
    let origin = PackageOrigin(quarantine: ["LSQuarantineAgentName": "Messages", "LSQuarantineOriginURL": "pas une url"])
    #expect(origin.map(PackageText.origin) == "reçu par Messages")
    #expect(PackageOrigin(quarantine: nil) == nil)
    #expect(PackageOrigin(quarantine: [:]) == nil)
    #expect(PackageOrigin(quarantine: ["LSQuarantineAgentName": "  ", "LSQuarantineType": "LSQuarantineTypeWebDownload"])
      == nil)
  }

  @Test func `un fichier local n’a pas de provenance`() throws {
    let folder = temporaryFolder()
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent("local.plbk")
    try Data().write(to: file)
    #expect(PackageOrigin.read(file) == nil)
  }
}
