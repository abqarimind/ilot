import Foundation
import Testing
@testable import IlotCore

@Suite("Décortiquer une session : le prompt qui range un savoir-faire en skills et en étapes")
struct DissectionPromptTests {
  private let marque = Playbook(id: "marque", title: "Marque", source: nil, method: nil,
                                stages: [PlaybookStage(id: "diagnostic", title: "Diagnostic", artifacts: ["diag.md"],
                                                       exit: "", prompt: "")])

  private func prompt(existing: [Playbook] = []) -> String {
    PlaybookPrompt.dissecting(playbooks: "/base/playbooks", skills: "/base/skills", existing: existing)
  }

  @Test func `il nomme les deux dossiers où écrire`() {
    let text = prompt()
    #expect(text.contains("« /base/skills/<nom>/SKILL.md »"))
    #expect(text.contains("« /base/playbooks »"))
  }

  @Test func `il donne la règle de tri : seul, une skill ; une décision, une étape`() {
    let text = prompt()
    #expect(text.contains("ce que l’agent peut refaire seul est un savoir-faire"))
    #expect(text.contains("ce qui demande une décision de ma part est une étape de playbook"))
    #expect(text.contains("Responsabilités"))
  }

  @Test func `il propose avant d’écrire, et sépare l’avéré du déduit`() {
    let text = prompt()
    #expect(text.contains("sans rien écrire"))
    #expect(text.contains("avéré dans la session ou déduit par toi"))
    #expect(text.contains("Ne modifie jamais un playbook existant"))
  }

  @Test func `une skill suit le format Agent Skills`() {
    let text = prompt()
    #expect(text.contains("name: nom-en-minuscules-avec-tirets"))
    #expect(text.contains("description: Ce qu’elle fait et quand s’en servir"))
    #expect(text.contains("moins de 500 lignes"))
  }

  @Test func `un geste qui engage de l’argent est marqué dans l’étape`() {
    #expect(prompt().contains("(engage de l’argent)"))
  }

  @Test func `il cite mes playbooks pour rattacher ce qu’il trouve`() {
    #expect(prompt(existing: [marque]).contains("Marque (marque.md)"))
    #expect(prompt().contains("Je n’ai encore aucun playbook"))
  }

  @Test func `il protège les secrets et les clients`() {
    let text = prompt()
    #expect(text.contains("Ni secret, ni clé, ni mot de passe"))
    #expect(text.contains("« Client A »"))
  }
}

@Suite("Les skills de la base")
struct BaseSkillsFolderTests {
  @Test func `la base a un dossier skills, créé avec les autres et décrit dans le LISEZ-MOI`() throws {
    let root = try scratchFolder("base-skills").appendingPathComponent("La Ruche", isDirectory: true)
    let base = CompanyBase(root: root)
    _ = try base.prepare()
    var isFolder: ObjCBool = false
    #expect(FileManager.default.fileExists(atPath: base.skills.path, isDirectory: &isFolder) && isFolder.boolValue)
    #expect(CompanyBase.readmeText.contains("`skills/`"))
  }

  @Test func `sans base, les skills vont dans le dossier d’Îlot`() {
    let files = IlotFiles(support: URL(fileURLWithPath: "/tmp/ilot-test", isDirectory: true))
    #expect(files.skillFolder(base: nil).path == "/tmp/ilot-test/skills")
    let base = CompanyBase(root: URL(fileURLWithPath: "/tmp/la-ruche", isDirectory: true))
    #expect(files.skillFolder(base: base) == base.skills)
  }
}
