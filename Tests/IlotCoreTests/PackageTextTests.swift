import Foundation
import Testing
@testable import IlotCore

@Suite("Les textes de l’écran d’installation d’un paquet")
struct PackageTextTests {
  private let signals: [PackageSignal] = [
    .skillHasCode("revue-de-marque"), .spendsMoney("Régie publicitaire"),
    .invisibleCharacters("postes/directrice-artistique/AGENTS.md"), .rejectedFiles([".mcp.json"]),
    .rejectedFiles([".mcp.json", "hooks/", "settings.json", "README.md", "binaire"]),
    .brokenReference(.stageRole(stage: "Relecture", role: "relectrice")),
    .brokenReference(.roleSkill(role: "directrice-artistique", skill: "charte")),
  ]

  @Test func `les sections et les boutons`() {
    #expect(PackageText.whoAndWhat == "Qui et quoi")
    #expect(PackageText.brings == "Ce qu’il apporte")
    #expect(PackageText.asks == "Ce qu’il te demandera de brancher")
    #expect(PackageText.attention == "Ce qui mérite ton attention")
    #expect(PackageText.install == "Installer" && PackageText.cancel == "Annuler")
    #expect(PackageText.installNote == "Installer copie du texte. Rien n’est branché ni lancé.")
  }

  @Test func `ce qu’il apporte se compte au singulier et au pluriel`() {
    #expect(PackageText.stagesAndGates(stages: 6, gates: 5) == "6 étapes · 5 portes")
    #expect(PackageText.stagesAndGates(stages: 1, gates: 1) == "1 étape · 1 porte")
    #expect(PackageText.stagesAndGates(stages: 3, gates: 0) == "3 étapes · aucune porte")
    #expect(PackageText.roles(0) == "Aucun poste" && PackageText.roles(1) == "1 poste" && PackageText.roles(2) == "2 postes")
    #expect(PackageText.skills(0) == "Aucune skill" && PackageText.skills(1) == "1 skill"
      && PackageText.skills(3) == "3 skills")
    #expect(PackageText.skillsWithCode(0) == nil)
    #expect(PackageText.skillsWithCode(1) == "1 contient du code")
    #expect(PackageText.skillsWithCode(2) == "2 contiennent du code")
  }

  @Test func `un connecteur dit son accès, s’il est facultatif, et s’il est déjà là`() {
    let figma = PackageConnector(name: "Figma MCP server", access: .write, optional: false, presence: .present)
    let regie = PackageConnector(name: "Régie", access: .spendsMoney, optional: true, presence: .missing)
    let carnet = PackageConnector(name: "Carnet", access: nil, optional: false, presence: .missing)
    #expect(PackageText.connector(figma) == "Figma MCP server · écriture")
    #expect(PackageText.connector(regie) == "Régie · engage de l’argent · facultatif")
    #expect(PackageText.connector(carnet) == "Carnet")
    #expect(PackageText.presence(.present) == "Déjà chez toi")
    #expect(PackageText.presence(.missing) == "Il te manque")
  }

  @Test func `chaque signal est une phrase qui dit un fait`() {
    #expect(signals.map(PackageText.signal) == [
      "La skill «\u{202F}revue-de-marque\u{202F}» contient du code. Son code ne sera copié qu’avec ton accord.",
      "«\u{202F}Régie publicitaire\u{202F}» peut engager de l’argent.",
      "«\u{202F}postes/directrice-artistique/AGENTS.md\u{202F}» contient des caractères invisibles.",
      "1 fichier inattendu a été écarté\u{202F}: .mcp.json",
      "5 fichiers inattendus ont été écartés\u{202F}: .mcp.json, hooks/, settings.json et 2 autres",
      "L’étape «\u{202F}Relecture\u{202F}» cite le poste «\u{202F}relectrice\u{202F}», absent du paquet.",
      "Le poste «\u{202F}directrice-artistique\u{202F}» cite la skill «\u{202F}charte\u{202F}», absente du paquet.",
    ])
    #expect(PackageText.signal(.rejectedFiles(["a", "b"])) == "2 fichiers inattendus ont été écartés\u{202F}: a et b")
  }

  @Test func `un dossier refusé dit pourquoi`() {
    #expect(PackageText.readError(.notADirectory) == "Ce n’est pas le dossier d’un paquet.")
    #expect(PackageText.readError(.missingPlaybook) == "Le paquet n’a pas de PLAYBOOK.md.")
    #expect(PackageText.readError(.unreadablePlaybook)
      == "PLAYBOOK.md est illisible\u{202F}: il lui faut un titre et au moins une étape.")
    #expect(PackageText.readError(.tooManyFiles(limit: 500)) == "Le paquet dépasse 500 fichiers.")
    #expect(PackageText.readError(.tooLarge(limit: 20 * 1024 * 1024)) == "Le paquet dépasse 20\u{202F}Mo.")
    #expect(PackageText.readError(.tooLarge(limit: 100)) == "Le paquet dépasse 1\u{202F}ko.")
  }

  @Test func `ce qu’il apporte, ligne par ligne`() {
    #expect(PackageText.stagesAndDecisions(stages: 3, decisions: 2) == "3 étapes · 2 se ferment par ta décision")
    #expect(PackageText.stagesAndDecisions(stages: 1, decisions: 1) == "1 étape · 1 se ferme par ta décision")
    #expect(PackageText.stagesAndDecisions(stages: 2, decisions: 0) == "2 étapes · aucune ne se ferme par ta décision")
    #expect(PackageText.rolesLine(["Directrice artistique"]) == "1 poste · Directrice artistique")
    #expect(PackageText.rolesLine(["A", "B", "C", "D"]) == "4 postes · A, B, C et 1 autre")
    #expect(PackageText.rolesLine([]) == "Aucun poste")
    #expect(PackageText.skillsLine(count: 2, withCode: 1) == "2 skills · dont 1 avec du code")
    #expect(PackageText.skillsLine(count: 3, withCode: 0) == "3 skills")
    #expect(PackageText.skillsLine(count: 0, withCode: 0) == "Aucune skill")
    #expect(PackageText.copyCode(of: "Export") == "Copier aussi le code de «\u{202F}Export\u{202F}»")
  }

  @Test func `une archive refusée et une installation impossible disent pourquoi`() {
    #expect(PackageText.archiveError(.notAnArchive) == "Ce fichier n’est pas une archive de paquet lisible.")
    #expect(PackageText.archiveError(.unsafePath("../evil"))
      == "L’archive contient un chemin qui sort de son dossier\u{202F}: «\u{202F}../evil\u{202F}». Îlot ne l’ouvre pas.")
    #expect(PackageText.archiveError(.symbolicLink("lien"))
      == "L’archive contient un lien symbolique\u{202F}: «\u{202F}lien\u{202F}». Îlot ne l’ouvre pas.")
    #expect(PackageText.archiveError(.tooManyEntries(limit: 500)) == "L’archive dépasse 500 fichiers.")
    #expect(PackageText.archiveError(.tooLarge(limit: 20 * 1024 * 1024)) == "L’archive dépasse 20\u{202F}Mo une fois ouverte.")
    #expect(PackageText.archiveError(.package(.missingPlaybook)) == PackageText.readError(.missingPlaybook))
    #expect(PackageText.installError(.alreadyExists(title: "Marque")) == "Un playbook “Marque” existe déjà.")
    #expect(PackageText.installed("Marque") == "«\u{202F}Marque\u{202F}» est installé. Choisis-le dans la fiche d’un projet.")
  }

  @Test func `la typographie est soignée`() {
    let connectors = [PackageConnector(name: "Régie", access: .spendsMoney, optional: true, presence: .missing)]
    let texts = [PackageText.whoAndWhat, PackageText.brings, PackageText.asks, PackageText.attention,
                 PackageText.authors, PackageText.version, PackageText.license, PackageText.stages,
                 PackageText.rolesTitle, PackageText.skillsTitle, PackageText.connectorsTitle, PackageText.containsCode,
                 PackageText.install, PackageText.cancel, PackageText.installNote, PackageText.factsNote,
                 PackageText.noConnector, PackageText.stagesAndGates(stages: 2, gates: 0), PackageText.roles(0),
                 PackageText.skills(2), PackageText.skillsWithCode(3)!, PackageText.presence(.present),
                 PackageText.presence(.missing)]
      + connectors.map(PackageText.connector) + signals.map(PackageText.signal)
      + [PackageReadError.notADirectory, .missingPlaybook, .unreadablePlaybook, .tooManyFiles(limit: 2),
         .tooLarge(limit: 3_000_000)].map(PackageText.readError)
      + [PackageArchiveError.notAnArchive, .unsafePath("/a"), .symbolicLink("b"), .tooManyEntries(limit: 2),
         .tooLarge(limit: 2), .noPackage, .extractionFailed, .destinationExists, .creationFailed,
         .package(.notADirectory)].map(PackageText.archiveError)
      + [PackageInstallError.alreadyExists(title: "Marque"), .invalidName, .copyFailed].map(PackageText.installError)
      + [PackageText.read, PackageText.hide, PackageText.openPrompt, PackageText.choosePackageHelp,
         PackageText.receivedPackage, PackageText.receivedPackageDetail,
         PackageText.installNoteWithCode, PackageText.copyCode(of: "Export"), PackageText.close, PackageText.openFailed,
         PackageText.choosePackage, PackageText.noDecision, PackageText.installed("Marque"),
         PackageText.stagesAndDecisions(stages: 2, decisions: 1), PackageText.rolesLine(["A"]),
         PackageText.skillsLine(count: 2, withCode: 1), PackageText.origin(PackageOrigin(agent: "Safari", host: "a.fr"))]
    for text in texts {
      #expect(!text.isEmpty)
      #expect(!text.contains("'"), "apostrophe droite : \(text)")
      #expect(!text.contains("  "), "double espace : \(text)")
      #expect(!text.contains(" :"), "espace ordinaire avant deux-points : \(text)")
      #expect(!text.contains("« ") && !text.contains(" »"), "espace ordinaire dans les guillemets : \(text)")
    }
  }
}
