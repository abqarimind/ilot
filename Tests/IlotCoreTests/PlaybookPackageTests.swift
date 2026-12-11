import Foundation
import Testing
@testable import IlotCore

/// Un `PLAYBOOK.md` inventé, en anglais, dont une étape cite un poste.
let packagePlaybook = """
# Atelier
format: playbook/1
source: Atelier Démo
description: Un atelier inventé.
version: 1.0.0
authors: Atelier Démo
license: MIT
connectors: Figma MCP server (write), Régie (spends money, optional)

## Cadrage
files: atelier-cadrage.md
exit: Le cadrage est signé.
prompt: Cadre la demande.

## Maquette
role: directrice-artistique
files: atelier-maquette.md
exit: La maquette est validée.
prompt: Dessine la maquette.
"""

let packageRole = """
---
name: Directrice artistique
title: Directrice artistique de l’atelier
description: Tient la direction visuelle.
skills:
  - revue-de-marque
---
# Consignes

Lis la stratégie avant tout.
"""

let packageSkill = """
---
name: revue-de-marque
description: Relit une pièce et dit son écart à la marque.
---
Relis la pièce, puis note chaque écart.
"""

/// Écrit un paquet dans un dossier temporaire : chemin relatif → contenu.
func makePackage(_ files: [String: String], name: String = "atelier") throws -> URL {
  let root = FileManager.default.temporaryDirectory
    .appendingPathComponent("ilot-paquet-" + UUID().uuidString).appendingPathComponent(name)
  for (path, text) in files {
    let url = root.appendingPathComponent(path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
  }
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  return root
}

private let complete: [String: String] = [
  "PLAYBOOK.md": packagePlaybook,
  "postes/directrice-artistique/AGENTS.md": packageRole,
  "skills/revue-de-marque/SKILL.md": packageSkill,
  "modeles/atelier-cadrage.md": "# Cadrage\n",
  "LICENCE": "MIT License\n",
]

@Suite("Un paquet lu depuis un dossier")
struct PlaybookPackageTests {
  @Test func `un paquet complet se lit en entier, sans rien écarter`() throws {
    let package = try PlaybookPackage.read(directory: makePackage(complete))
    #expect(package.playbook.id == "atelier")
    #expect(package.playbook.title == "Atelier")
    #expect(package.playbook.stages[1].role == "directrice-artistique")
    #expect(package.roles == [PackageRole(
      slug: "directrice-artistique", name: "Directrice artistique", title: "Directrice artistique de l’atelier",
      description: "Tient la direction visuelle.", skills: ["revue-de-marque"],
      instructions: "# Consignes\n\nLis la stratégie avant tout.")])
    #expect(package.skills == [PackageSkill(slug: "revue-de-marque", name: "revue-de-marque",
                                            description: "Relit une pièce et dit son écart à la marque.",
                                            hasCode: false, files: [])])
    #expect(package.templates == ["atelier-cadrage.md"])
    #expect(package.licenseFile == "LICENCE")
    #expect(package.rejected.isEmpty)
    #expect(package.brokenReferences.isEmpty)
    #expect(Set(package.documents.keys) == ["PLAYBOOK.md", "postes/directrice-artistique/AGENTS.md",
                                            "skills/revue-de-marque/SKILL.md", "modeles/atelier-cadrage.md", "LICENCE"])
  }

  @Test func `les dossiers anglais et LICENSE sont acceptés, l’extension plbk ne compte pas dans l’identifiant`() throws {
    let package = try PlaybookPackage.read(directory: makePackage([
      "PLAYBOOK.md": packagePlaybook,
      "roles/directrice-artistique/AGENTS.md": packageRole,
      "skills/revue-de-marque/SKILL.md": packageSkill,
      "templates/atelier-maquette.md": "# Maquette\n",
      "LICENSE.md": "MIT\n",
    ], name: "Atelier Démo.plbk"))
    #expect(package.playbook.id == "atelier-demo")
    #expect(package.roles.map(\.slug) == ["directrice-artistique"])
    #expect(package.templates == ["atelier-maquette.md"])
    #expect(package.licenseFile == "LICENSE.md")
    #expect(package.rejected.isEmpty && package.brokenReferences.isEmpty)
  }

  @Test func `sans PLAYBOOK.md lisible, pas de paquet`() throws {
    #expect(throws: PackageReadError.missingPlaybook) {
      try PlaybookPackage.read(directory: makePackage(["postes/a/AGENTS.md": packageRole]))
    }
    #expect(throws: PackageReadError.unreadablePlaybook) {
      try PlaybookPackage.read(directory: makePackage(["PLAYBOOK.md": "# Titre sans étape\n"]))
    }
    let binary = try makePackage([:])
    try Data([0xFF, 0xFE, 0x00, 0xC3]).write(to: binary.appendingPathComponent("PLAYBOOK.md"))
    #expect(throws: PackageReadError.unreadablePlaybook) { try PlaybookPackage.read(directory: binary) }
    let file = try makePackage(complete).appendingPathComponent("PLAYBOOK.md")
    #expect(throws: PackageReadError.notADirectory) { try PlaybookPackage.read(directory: file) }
    #expect(throws: PackageReadError.notADirectory) {
      try PlaybookPackage.read(directory: file.deletingLastPathComponent().appendingPathComponent("absent"))
    }
  }

  @Test func `tout fichier inattendu est écarté et jamais lu`() throws {
    var files = complete
    files[".mcp.json"] = #"{"mcpServers":{}}"#
    files["settings.json"] = "{}"
    files["hooks/pre-tool.sh"] = "#!/bin/sh\n"
    files["README.md"] = "# Lisez-moi\n"
    files["postes/notes.md"] = "note"
    files["postes/directrice-artistique/brouillon.md"] = "brouillon"
    files["postes/sans-consignes/notes.md"] = "rien"
    files["skills/sans-fiche/script.sh"] = "#!/bin/sh\n"
    files["skills/revue-de-marque/.mcp.json"] = "{}"
    files["skills/revue-de-marque/settings.json"] = "{}"
    files["skills/revue-de-marque/hooks/post.sh"] = "#!/bin/sh\n"
    files["modeles/logo.png"] = "png"
    files["modeles/.cache.md"] = "cache"
    files["modeles/sous-dossier/a.md"] = "a"
    files["LICENCE.pdf"] = "pdf"
    let package = try PlaybookPackage.read(directory: makePackage(files))
    #expect(package.rejected == [
      ".mcp.json", "LICENCE.pdf", "README.md", "hooks/", "modeles/.cache.md", "modeles/logo.png",
      "modeles/sous-dossier/", "postes/directrice-artistique/brouillon.md", "postes/notes.md",
      "postes/sans-consignes/", "settings.json", "skills/revue-de-marque/.mcp.json",
      "skills/revue-de-marque/hooks/", "skills/revue-de-marque/settings.json", "skills/sans-fiche/",
    ])
    #expect(package.roles.map(\.slug) == ["directrice-artistique"])
    #expect(package.skills.map(\.slug) == ["revue-de-marque"])
    #expect(package.skills[0].files.isEmpty)
    for path in package.rejected {
      #expect(!package.documents.keys.contains { $0.hasPrefix(path) }, "\(path)")
    }
  }

  @Test func `un fichier .DS_Store est ignoré sans bruit`() throws {
    var files = complete
    files[".DS_Store"] = "finder"
    files["skills/revue-de-marque/.DS_Store"] = "finder"
    #expect(try PlaybookPackage.read(directory: makePackage(files)).rejected.isEmpty)
  }

  @Test func `un lien symbolique n’est jamais suivi`() throws {
    let outside = try makePackage(["secret.md": "secret", "dossier/a.md": "a"], name: "ailleurs")
    let root = try makePackage(complete)
    let manager = FileManager.default
    try manager.createSymbolicLink(at: root.appendingPathComponent("lien.md"),
                                   withDestinationURL: outside.appendingPathComponent("secret.md"))
    try manager.createDirectory(at: root.appendingPathComponent("postes/fantome"), withIntermediateDirectories: true)
    try manager.createSymbolicLink(at: root.appendingPathComponent("postes/fantome/AGENTS.md"),
                                   withDestinationURL: outside.appendingPathComponent("secret.md"))
    try manager.createSymbolicLink(at: root.appendingPathComponent("skills/revue-de-marque/references"),
                                   withDestinationURL: outside.appendingPathComponent("dossier"))
    try manager.createSymbolicLink(at: root.appendingPathComponent("modeles/lien.md"),
                                   withDestinationURL: outside.appendingPathComponent("secret.md"))
    let package = try PlaybookPackage.read(directory: root)
    #expect(package.rejected == ["lien.md", "modeles/lien.md", "postes/fantome/",
                                 "skills/revue-de-marque/references"])
    #expect(package.roles.map(\.slug) == ["directrice-artistique"])
    #expect(package.templates == ["atelier-cadrage.md"])
    #expect(!package.documents.values.contains("secret"))
    // Un PLAYBOOK.md qui est un lien : pas de paquet.
    let linked = try makePackage([:])
    try manager.createSymbolicLink(at: linked.appendingPathComponent("PLAYBOOK.md"),
                                   withDestinationURL: root.appendingPathComponent("PLAYBOOK.md"))
    #expect(throws: PackageReadError.missingPlaybook) { try PlaybookPackage.read(directory: linked) }
    // Le dossier du paquet lui-même, s’il est un lien.
    let alias = outside.deletingLastPathComponent().appendingPathComponent("alias")
    try manager.createSymbolicLink(at: alias, withDestinationURL: root)
    #expect(throws: PackageReadError.notADirectory) { try PlaybookPackage.read(directory: alias) }
  }

  @Test func `une skill contient du code par son dossier scripts, un exécutable ou une extension de script`() throws {
    var files = complete
    files["skills/avec-scripts/SKILL.md"] = "---\nname: avec-scripts\n---\n"
    files["skills/avec-scripts/scripts/LISEZ-MOI.md"] = "rien d’exécutable"
    files["skills/avec-python/SKILL.md"] = "---\nname: avec-python\n---\n"
    files["skills/avec-python/references/outil.py"] = "print(1)"
    files["skills/avec-binaire/SKILL.md"] = "---\nname: avec-binaire\n---\n"
    files["skills/avec-binaire/assets/outil"] = "binaire"
    files["skills/sans-code/SKILL.md"] = "Sans en-tête."
    files["skills/sans-code/references/guide.md"] = "guide"
    let root = try makePackage(files)
    try FileManager.default.setAttributes([.posixPermissions: 0o755],
                                          ofItemAtPath: root.appendingPathComponent("skills/avec-binaire/assets/outil").path)
    let package = try PlaybookPackage.read(directory: root)
    let code = Dictionary(uniqueKeysWithValues: package.skills.map { ($0.slug, $0.hasCode) })
    #expect(code == ["avec-binaire": true, "avec-python": true, "avec-scripts": true, "sans-code": false,
                     "revue-de-marque": false])
    let plain = try #require(package.skills.first { $0.slug == "sans-code" })
    #expect(plain.name == "sans-code" && plain.description == nil)
    #expect(plain.files == ["skills/sans-code/references/guide.md"])
    // Les fichiers d’une skill voyagent avec elle, mais ne sont pas lus : seul SKILL.md l’est.
    #expect(!package.documents.keys.contains("skills/sans-code/references/guide.md"))
    #expect(package.rejected.isEmpty)
    for extensionName in ["sh", "py", "js", "ts", "rb", "swift", "command"] {
      #expect(PlaybookPackage.isScript("outil." + extensionName))
    }
    #expect(!PlaybookPackage.isScript("guide.md") && !PlaybookPackage.isScript("sh"))
  }

  @Test func `au-delà des plafonds, le paquet est refusé`() throws {
    let root = try makePackage(complete)
    #expect(throws: PackageReadError.tooManyFiles(limit: 3)) {
      try PlaybookPackage.read(directory: root, limits: .init(maxFiles: 3, maxBytes: 1_000_000))
    }
    #expect(throws: PackageReadError.tooLarge(limit: 100)) {
      try PlaybookPackage.read(directory: root, limits: .init(maxFiles: 100, maxBytes: 100))
    }
    #expect(PlaybookPackage.Limits.standard.maxFiles == 500)
    #expect(PlaybookPackage.Limits.standard.maxBytes == 20 * 1024 * 1024)
  }

  @Test func `les incohérences sont signalées sans planter`() throws {
    var files = complete
    files["PLAYBOOK.md"] = packagePlaybook + """

    ## Relecture
    role: relectrice
    files: atelier-relecture.md
    exit: Tout est relu.
    prompt: Relis.

    ## Envoi
    role: Directrice-Artistique
    files: atelier-envoi.md
    exit: C’est parti.
    prompt: Envoie.
    """
    files["postes/directrice-artistique/AGENTS.md"] = packageRole.replacingOccurrences(
      of: "  - revue-de-marque", with: "  - revue-de-marque\n  - charte-absente")
    let package = try PlaybookPackage.read(directory: makePackage(files))
    #expect(package.brokenReferences == [
      .stageRole(stage: "Relecture", role: "relectrice"),
      .roleSkill(role: "directrice-artistique", skill: "charte-absente"),
    ])
  }

  @Test func `un poste sans en-tête ou illisible ne fait pas planter`() throws {
    var files = complete
    files["postes/sans-entete/AGENTS.md"] = "Fais au mieux.\n"
    let root = try makePackage(files)
    try FileManager.default.createDirectory(at: root.appendingPathComponent("postes/illisible"),
                                            withIntermediateDirectories: true)
    try Data([0xFF, 0xFE, 0xC3]).write(to: root.appendingPathComponent("postes/illisible/AGENTS.md"))
    let package = try PlaybookPackage.read(directory: root)
    let plain = try #require(package.roles.first { $0.slug == "sans-entete" })
    #expect(plain.name == "sans-entete" && plain.title == nil && plain.skills.isEmpty)
    #expect(plain.instructions == "Fais au mieux.")
    #expect(package.rejected == ["postes/illisible/AGENTS.md"])
    #expect(package.roles.map(\.slug) == ["directrice-artistique", "sans-entete"])
  }
}
