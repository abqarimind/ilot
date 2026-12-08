import Foundation
import Testing
@testable import IlotCore

/// Un paquet installé avec deux skills : `revue-de-marque` (du texte) et `export` (du code, laissé de côté).
private func installed() throws -> PlaybookLibrary {
  let source = try makePackage([
    "PLAYBOOK.md": packagePlaybook,
    "skills/revue-de-marque/SKILL.md": packageSkill,
    "skills/revue-de-marque/exemples/bon.md": "# Bon\n",
    "skills/export/SKILL.md": "---\nname: Export\ndescription: Exporte en PDF.\n---\nExporte.\n",
    "skills/export/reference.md": "# Référence\n",
    "skills/export/scripts/export.py": "print(1)\n",
  ])
  let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
  try library.install(try PlaybookPackage.read(directory: source), from: source, approvedCodeSkills: [])
  return library
}

private func files(in folder: URL) -> [String] {
  let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey])
  var found: [String] = []
  while let url = enumerator?.nextObject() as? URL {
    guard (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true else { continue }
    found.append(String(url.standardizedFileURL.path.dropFirst(folder.standardizedFileURL.path.count + 1)))
  }
  return found.sorted()
}

@Suite("Copier une skill d’un paquet installé dans Claude Code")
struct SkillCopyTests {
  @Test func `les skills d’un paquet installé, par playbook`() throws {
    let library = try installed()
    let skills = library.packageSkills()
    #expect(skills["atelier"] == [
      InstalledSkill(slug: "export", name: "Export", description: "Exporte en PDF."),
      InstalledSkill(slug: "revue-de-marque", name: "revue-de-marque",
                     description: "Relit une pièce et dit son écart à la marque."),
    ])
    #expect(skills["developpement"] == nil)
  }

  @Test func `la skill est copiée dans le dossier donné, sous son nom de dossier`() throws {
    let library = try installed()
    let root = temporaryFolder("ilot-claude-skills")
    let copied = try library.copySkill("revue-de-marque", of: "atelier", to: root)
    #expect(copied == root.appendingPathComponent("revue-de-marque", isDirectory: true))
    #expect(files(in: copied) == ["SKILL.md", "exemples/bon.md"])
    #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["revue-de-marque"])
  }

  @Test func `le code laissé de côté reste dehors, même ajouté plus tard`() throws {
    let library = try installed()
    let folder = try #require(library.location(of: "atelier")).deletingLastPathComponent()
    let script = folder.appendingPathComponent("skills/export/scripts/export.py")
    try FileManager.default.createDirectory(at: script.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("print(2)\n".utf8).write(to: script)
    let copied = try library.copySkill("export", of: "atelier", to: temporaryFolder("ilot-claude-skills"))
    #expect(files(in: copied) == ["SKILL.md", "reference.md"])
  }

  @Test func `une skill déjà dans Claude Code n’est jamais écrasée`() throws {
    let library = try installed()
    let root = temporaryFolder("ilot-claude-skills")
    let mine = root.appendingPathComponent("revue-de-marque/SKILL.md")
    try FileManager.default.createDirectory(at: mine.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("la mienne".utf8).write(to: mine)
    #expect(throws: SkillCopyError.exists) {
      try library.copySkill("revue-de-marque", of: "atelier", to: root)
    }
    #expect(try String(contentsOf: mine, encoding: .utf8) == "la mienne")
  }

  @Test func `une skill absente, un nom piégé ou un playbook simple ne copient rien`() throws {
    let library = try installed()
    let root = temporaryFolder("ilot-claude-skills")
    #expect(throws: SkillCopyError.missing) { try library.copySkill("absente", of: "atelier", to: root) }
    #expect(throws: SkillCopyError.missing) { try library.copySkill("../atelier", of: "atelier", to: root) }
    #expect(throws: SkillCopyError.missing) { try library.copySkill("revue-de-marque", of: "developpement", to: root) }
    #expect(!FileManager.default.fileExists(atPath: root.path))
  }

  @Test func `les textes de la copie`() {
    #expect(PackageText.copyToClaude == "Copier dans Claude Code")
    #expect(PackageText.skillCopied == "Copiée")
    #expect(PackageText.skillCopyError(.exists) == "Elle existe déjà dans Claude Code")
    #expect(PackageText.skillCopyError(.missing) == "Cette skill n’est plus dans le paquet installé")
    #expect(PackageText.skillCopyError(.failed) == "La copie n’a pas abouti")
  }
}
