import Foundation
import Testing
@testable import IlotCore

private func file(_ path: String, _ action: PackageUpdatePlan.Action, skill: String? = nil,
                  code: Bool = false) -> PackageUpdatePlan.File {
  PackageUpdatePlan.File(path: path, action: action, skill: skill, isCode: code, base: "o", yours: "y", theirs: "n")
}

private func plan(_ outcome: PackageUpdatePlan.Outcome, files: [PackageUpdatePlan.File] = [],
                  codeSkills: [String] = []) -> PackageUpdatePlan {
  PackageUpdatePlan(title: "Atelier", folder: URL(fileURLWithPath: "/tmp/atelier", isDirectory: true),
                    installedVersion: "1.0", offeredVersion: "1.1", outcome: outcome, files: files,
                    codeSkills: codeSkills)
}

private func package() -> PlaybookPackage {
  var playbook = Playbook(id: "atelier", title: "Atelier", stages: [
    PlaybookStage(id: "cadrage", title: "Cadrage", artifacts: ["a.md"], exit: "Le cadrage est signé.", prompt: "Cadre."),
  ])
  playbook.version = "1.1"
  return PlaybookPackage(playbook: playbook,
                         skills: [PackageSkill(slug: "outil", name: "Outil", hasCode: true,
                                               files: ["skills/outil/scripts/outil.py"]),
                                  PackageSkill(slug: "export", name: "Export", hasCode: true,
                                               files: ["skills/export/scripts/export.py"])])
}

private let busyFiles = [
  file("PLAYBOOK.md", .replace), file("modeles/a.md", .replace), file("modeles/b.md", .replace),
  file("modeles/c.md", .keepYours), file("modeles/d.md", .compare), file("modeles/e.md", .add),
  file("modeles/f.md", .removedUpstream), file("postes/x/AGENTS.md", .unchanged),
  file("skills/outil/scripts/outil.py", .replace, skill: "outil", code: true),
]

@Suite("L’écran d’une mise à jour")
struct PackageUpdateScreenTests {
  @Test func `sans plan, l’écran installe ; avec un plan, il met à jour, dit déjà à jour, ou refuse`() {
    #expect(PackageInstallScreen(package(), installed: [], origin: nil).mode == .install)
    let update = PackageInstallScreen(package(), installed: [], origin: nil, plan: plan(.update, files: busyFiles))
    #expect(update.mode == .update)
    #expect(update.action == "Mettre à jour")
    #expect(update.versionLine == "Version 1.0 → 1.1")
    // La version est dite une fois, dans l’en-tête de la mise à jour.
    #expect(update.byline?.contains("version") != true)
    #expect(PackageInstallScreen(package(), installed: [], origin: nil).byline == "version 1.1")
    let upToDate = PackageInstallScreen(package(), installed: [], origin: nil, plan: plan(.upToDate))
    #expect(upToDate.mode == .upToDate)
    #expect(upToDate.upToDateText == PackageText.upToDate(title: "Atelier", version: "1.1"))
    #expect(upToDate.byline == nil)
    let refused = PackageInstallScreen(package(), installed: [], origin: nil,
                                       plan: plan(.refused(.otherAuthors(title: "Atelier"))))
    #expect(refused.mode == .refused(PackageText.updateRefused(.otherAuthors(title: "Atelier"))))
    #expect(PackageInstallScreen(package(), installed: [], origin: nil).action == "Installer")
  }

  @Test func `ce qui change, en lignes courtes ; le code compte seulement s’il est accepté`() {
    let screen = PackageInstallScreen(package(), installed: [], origin: nil, plan: plan(.update, files: busyFiles))
    #expect(screen.changeLines(approved: []) == [
      "3 fichiers remplacés",
      "1 fichier ajouté",
      "1 gardé\u{202F}: tu l’avais modifié",
      "1 retiré de la nouvelle version\u{202F}: gardé chez toi",
      // En dernier : les fichiers à comparer se lisent juste dessous.
      "1 à comparer\u{202F}: ta version reste, la nouvelle est posée à côté",
    ])
    #expect(screen.changeLines(approved: ["outil"]).first == "4 fichiers remplacés")
    #expect(screen.comparisons.map(\.path) == ["modeles/d.md"])
  }

  @Test func `en mise à jour, seules les skills au code nouveau ou changé ont leur case`() {
    let screen = PackageInstallScreen(package(), installed: [], origin: nil,
                                      plan: plan(.update, files: busyFiles, codeSkills: ["outil"]))
    #expect(screen.codeSkills.map(\.slug) == ["outil"])
    #expect(PackageInstallScreen(package(), installed: [], origin: nil).codeSkills.map(\.slug) == ["outil", "export"])
  }

  @Test func `les textes d’une mise à jour`() {
    #expect(PackageText.versionChange(from: "1.0", to: "1.1") == "Version 1.0 → 1.1")
    #expect(PackageText.versionChange(from: "1.1", to: "1.1") == "Version 1.1")
    #expect(PackageText.versionChange(from: nil, to: "1.1") == "Version 1.1")
    #expect(PackageText.versionChange(from: nil, to: nil) == nil)
    #expect(PackageText.changes(.replace, count: 1) == "1 fichier remplacé")
    #expect(PackageText.changes(.add, count: 2) == "2 fichiers ajoutés")
    #expect(PackageText.changes(.keepYours, count: 2) == "2 gardés\u{202F}: tu les avais modifiés")
    #expect(PackageText.changes(.compare, count: 2)
      == "2 à comparer\u{202F}: ta version reste, la nouvelle est posée à côté")
    #expect(PackageText.changes(.removedUpstream, count: 2)
      == "2 retirés de la nouvelle version\u{202F}: gardés chez toi")
    #expect(PackageText.changes(.unchanged, count: 3) == nil)
    #expect(PackageText.upToDate(title: "Atelier", version: "1.1")
      == "Tu as déjà «\u{202F}Atelier\u{202F}» en version 1.1\u{202F}: rien à changer.")
    #expect(PackageText.updateRefused(.older(title: "Atelier", installed: "1.2", offered: "1.1"))
      == "Tu as «\u{202F}Atelier\u{202F}» en version 1.2. Ce paquet apporte la version 1.1, plus ancienne\u{202F}: Îlot ne revient pas en arrière.")
    #expect(PackageText.updateRefused(.exists(title: "Atelier")) == PackageText.installError(.alreadyExists(title: "Atelier")))
    #expect(PackageText.updated("Atelier", toCompare: 0) == "«\u{202F}Atelier\u{202F}» est à jour.")
    #expect(PackageText.updated("Atelier", toCompare: 1).hasPrefix("«\u{202F}Atelier\u{202F}» est à jour. "))
    #expect(PackageInstallScreen.updateNote(approvedCode: false) == PackageText.updateNote)
    #expect(PackageInstallScreen.updateNote(approvedCode: true) == PackageText.updateNoteWithCode)
  }
}
