import Foundation
import Testing
@testable import IlotCore

private let day = Date(timeIntervalSince1970: 1_796_601_600)
private let later = Date(timeIntervalSince1970: 1_799_193_600)

/// Le `PLAYBOOK.md` d’« Atelier » à une version et pour des auteurs donnés.
func atelierPlaybook(version: String?, authors: String = "Atelier Démo", stage: String = "Cadrage") -> String {
  var lines = ["# Atelier", "format: playbook/1"]
  if let version { lines.append("version: " + version) }
  lines += ["authors: " + authors, "", "## " + stage, "files: atelier-cadrage.md", "exit: Le cadrage est signé.",
            "prompt: Cadre la demande."]
  return lines.joined(separator: "\n") + "\n"
}

/// La version 1.0.0 : un poste, une skill, trois modèles.
private func version1() -> [String: String] {
  [
    "PLAYBOOK.md": atelierPlaybook(version: "1.0.0"),
    "postes/directrice-artistique/AGENTS.md": packageRole,
    "skills/revue-de-marque/SKILL.md": packageSkill,
    "modeles/a.md": "# A\n",
    "modeles/b.md": "# B\n",
    "modeles/c.md": "# C\n",
  ]
}

/// La version 1.1.0 : le playbook change, `a` est retiré, `c` change, `d` arrive ; le reste ne bouge pas.
private func version2() -> [String: String] {
  var files = version1()
  files["PLAYBOOK.md"] = atelierPlaybook(version: "1.1.0", stage: "Cadrage signé")
  files["modeles/a.md"] = nil
  files["modeles/c.md"] = "# C, nouvelle version\n"
  files["modeles/d.md"] = "# D\n"
  return files
}

private func write(_ text: String, _ path: String, in folder: URL) throws {
  let url = folder.appendingPathComponent(path)
  try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  try Data(text.utf8).write(to: url)
}

private func text(_ path: String, in folder: URL) -> String? {
  try? String(contentsOf: folder.appendingPathComponent(path), encoding: .utf8)
}

/// Installe la version 1, puis tu modifies `b` et `c` et tu ajoutes ton propre modèle.
private func installedAndEdited() throws -> (library: PlaybookLibrary, folder: URL) {
  let source = try makePackage(version1())
  let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
  let folder = try library.install(try PlaybookPackage.read(directory: source), from: source, approvedCodeSkills: [],
                                   now: day)
  try write("# B à moi\n", "modeles/b.md", in: folder)
  try write("# C à moi\n", "modeles/c.md", in: folder)
  try write("# Le mien\n", "modeles/perso.md", in: folder)
  return (library, folder)
}

private func actions(_ plan: PackageUpdatePlan) -> [String: PackageUpdatePlan.Action] {
  Dictionary(plan.files.map { ($0.path, $0.action) }, uniquingKeysWith: { first, _ in first })
}

@Suite("Le calcul d’une mise à jour")
struct PackageUpdatePlanTests {
  @Test func `chaque fichier suit le tableau des mises à jour`() {
    typealias Plan = PackageUpdatePlan
    // Ta copie intacte, la nouvelle version changée : remplacer.
    #expect(Plan.decide(base: "o", yours: "o", theirs: "n") == .replace)
    // Ta copie modifiée, la nouvelle version inchangée : garder la tienne.
    #expect(Plan.decide(base: "o", yours: "m", theirs: "o") == .keepYours)
    // Les deux ont changé, différemment : garder la tienne, poser la nouvelle à côté.
    #expect(Plan.decide(base: "o", yours: "m", theirs: "n") == .compare)
    // Les deux ont changé de la même façon : rien à faire.
    #expect(Plan.decide(base: "o", yours: "n", theirs: "n") == .unchanged)
    #expect(Plan.decide(base: "o", yours: "o", theirs: "o") == .unchanged)
    // Absent de l’ancienne version, nouveau : ajouter ; sauf si un fichier à toi est déjà là.
    #expect(Plan.decide(base: nil, yours: nil, theirs: "n") == .add)
    #expect(Plan.decide(base: nil, yours: "m", theirs: "n") == .compare)
    #expect(Plan.decide(base: nil, yours: "n", theirs: "n") == .unchanged)
    // Un fichier que tu as effacé reste effacé ; s’il change en amont, la nouvelle version est posée à côté.
    #expect(Plan.decide(base: "o", yours: nil, theirs: "o") == .keepYours)
    #expect(Plan.decide(base: "o", yours: nil, theirs: "n") == .compare)
  }

  @Test func `les versions se comparent nombre par nombre`() {
    #expect(PackageVersion.compare("1.10", "1.9") == .orderedDescending)
    #expect(PackageVersion.compare("1.9", "1.10") == .orderedAscending)
    #expect(PackageVersion.compare("1.0", "1.0.0") == .orderedSame)
    #expect(PackageVersion.compare("2", "1.9.9") == .orderedDescending)
    #expect(PackageVersion.compare("v1.2", "1.2") == .orderedSame)
    #expect(PackageVersion.compare(nil, "1.0") == nil)
    #expect(PackageVersion.compare("bêta", "1.0") == nil)
  }

  @Test func `une nouvelle version : remplacer, garder, comparer, ajouter, signaler un retrait`() throws {
    let (library, _) = try installedAndEdited()
    let source = try makePackage(version2())
    let plan = try #require(library.updatePlan(for: try PlaybookPackage.read(directory: source), from: source))
    #expect(plan.outcome == .update)
    #expect(plan.installedVersion == "1.0.0")
    #expect(plan.offeredVersion == "1.1.0")
    #expect(actions(plan) == [
      "PLAYBOOK.md": .replace,
      "postes/directrice-artistique/AGENTS.md": .unchanged,
      "skills/revue-de-marque/SKILL.md": .unchanged,
      "modeles/a.md": .removedUpstream,
      "modeles/b.md": .keepYours,
      "modeles/c.md": .compare,
      "modeles/d.md": .add,
    ])
    // Ton propre modèle n’est jamais dans le plan.
    #expect(plan.codeSkills.isEmpty)
  }

  @Test func `même version et rien de changé en amont : déjà à jour, même si tu as modifié un fichier`() throws {
    let (library, _) = try installedAndEdited()
    let source = try makePackage(version1())
    let plan = try #require(library.updatePlan(for: try PlaybookPackage.read(directory: source), from: source))
    #expect(plan.outcome == .upToDate)
  }

  @Test func `une version plus ancienne est refusée`() throws {
    let (library, _) = try installedAndEdited()
    var files = version1()
    files["PLAYBOOK.md"] = atelierPlaybook(version: "0.9")
    let source = try makePackage(files)
    let plan = try #require(library.updatePlan(for: try PlaybookPackage.read(directory: source), from: source))
    #expect(plan.outcome == .refused(.older(title: "Atelier", installed: "1.0.0", offered: "0.9")))
  }

  @Test func `d’autres auteurs ne mettent pas à jour : ce n’est pas le même paquet`() throws {
    let (library, _) = try installedAndEdited()
    var files = version2()
    files["PLAYBOOK.md"] = atelierPlaybook(version: "2.0", authors: "Studio Brume")
    let source = try makePackage(files)
    let plan = try #require(library.updatePlan(for: try PlaybookPackage.read(directory: source), from: source))
    #expect(plan.outcome == .refused(.otherAuthors(title: "Atelier")))
  }

  @Test func `un playbook .md, la base intégrée ou un dossier sans fiche d’installation ne sont jamais mis à jour`() throws {
    let source = try makePackage(version2())
    let package = try PlaybookPackage.read(directory: source)
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    // Rien d’installé : une installation, pas une mise à jour.
    #expect(library.updatePlan(for: package, from: source) == nil)

    try FileManager.default.createDirectory(at: library.directory, withIntermediateDirectories: true)
    try Data("# Atelier à moi\n\n## Étape\nfichiers: a.md\n".utf8).write(to: library.file("atelier"))
    #expect(library.updatePlan(for: package, from: source)?.outcome == .refused(.exists(title: "Atelier")))

    let base = try makePackage(["PLAYBOOK.md": atelierPlaybook(version: "1.0")], name: "developpement")
    #expect(library.updatePlan(for: try PlaybookPackage.read(directory: base), from: base)?.outcome
      == .refused(.exists(title: "Atelier")))

    let other = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    try write(atelierPlaybook(version: "1.0.0"), "atelier/PLAYBOOK.md", in: other.directory)
    #expect(other.updatePlan(for: package, from: source)?.outcome == .refused(.exists(title: "Atelier")))
  }

  @Test func `installé avant les empreintes : identique, inchangé ; différent, on compare ; absent, on ajoute`() throws {
    let (library, folder) = try installedAndEdited()
    var record = try #require(PackageInstallRecord.read(from: folder))
    record.files = nil
    record.authors = nil
    try record.data().write(to: folder.appendingPathComponent(PackageInstallRecord.fileName))
    let source = try makePackage(version2())
    let plan = try #require(library.updatePlan(for: try PlaybookPackage.read(directory: source), from: source))
    #expect(plan.outcome == .update)
    let found = actions(plan)
    #expect(found["postes/directrice-artistique/AGENTS.md"] == .unchanged)
    #expect(found["PLAYBOOK.md"] == .compare)
    #expect(found["modeles/b.md"] == .compare)
    #expect(found["modeles/d.md"] == .add)
    // Sans empreinte, Îlot ne sait pas ce qui venait du paquet : il ne signale aucun retrait.
    #expect(found["modeles/a.md"] == nil)
  }

  @Test func `le code laissé de côté reste dehors ; le code nouveau ou changé demande ton accord`() throws {
    var files = version1()
    files["skills/export/SKILL.md"] = "---\nname: Export\n---\nExporte.\n"
    files["skills/export/scripts/export.py"] = "print(1)\n"
    files["skills/outil/SKILL.md"] = "---\nname: Outil\n---\nOutille.\n"
    files["skills/outil/scripts/outil.py"] = "print(1)\n"
    let v1 = try makePackage(files)
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    try library.install(try PlaybookPackage.read(directory: v1), from: v1, approvedCodeSkills: ["outil"], now: day)

    files["PLAYBOOK.md"] = atelierPlaybook(version: "1.1.0")
    files["skills/export/scripts/export.py"] = "print(2)\n"
    files["skills/outil/scripts/outil.py"] = "print(2)\n"
    files["skills/neuve/SKILL.md"] = "---\nname: Neuve\n---\nNeuve.\n"
    files["skills/neuve/scripts/neuve.sh"] = "echo 1\n"
    let v2 = try makePackage(files)
    let plan = try #require(library.updatePlan(for: try PlaybookPackage.read(directory: v2), from: v2))
    let found = actions(plan)
    #expect(found["skills/export/scripts/export.py"] == nil)
    #expect(found["skills/export/SKILL.md"] == .unchanged)
    #expect(found["skills/outil/scripts/outil.py"] == .replace)
    #expect(found["skills/neuve/scripts/neuve.sh"] == .add)
    #expect(plan.codeSkills == ["neuve", "outil"])
  }
}

@Suite("Appliquer une mise à jour")
struct PackageUpdaterTests {
  @Test func `la mise à jour remplace, ajoute, garde la tienne et pose la nouvelle à côté pour comparer`() throws {
    let (library, folder) = try installedAndEdited()
    let source = try makePackage(version2())
    let package = try PlaybookPackage.read(directory: source)
    let updated = try library.update(package, from: source, approvedCodeSkills: [], now: later)
    #expect(updated == folder)
    #expect(text("PLAYBOOK.md", in: folder) == atelierPlaybook(version: "1.1.0", stage: "Cadrage signé"))
    #expect(text("modeles/d.md", in: folder) == "# D\n")
    #expect(text("modeles/b.md", in: folder) == "# B à moi\n")
    #expect(text("modeles/c.md", in: folder) == "# C à moi\n")
    #expect(text(PackageLock.proposedFolder + "/modeles/c.md", in: folder) == "# C, nouvelle version\n")
    // Retiré de la nouvelle version : gardé chez toi. Ton propre fichier : jamais touché.
    #expect(text("modeles/a.md", in: folder) == "# A\n")
    #expect(text("modeles/perso.md", in: folder) == "# Le mien\n")

    let record = try #require(PackageInstallRecord.read(from: folder))
    #expect(record.version == "1.1.0")
    #expect(record.installedAt == later)
    let upstream = version2()
    #expect(record.files == upstream.mapValues { PackageLock.digest(of: Data($0.utf8)) })
    for (path, content) in upstream {
      #expect(text(PackageLock.originFolder + "/" + path, in: folder) == content, "\(path) dans la copie d’origine")
    }
    #expect(text(PackageLock.originFolder + "/modeles/a.md", in: folder) == nil)
    // Aucun dossier de travail ne traîne, et la même version se relit « déjà à jour ».
    #expect(try FileManager.default.contentsOfDirectory(atPath: library.directory.path) == ["atelier"])
    #expect(library.updatePlan(for: package, from: source)?.outcome == .upToDate)
    #expect(library.load().first { $0.id == "atelier" } == package.playbook)
  }

  @Test func `le code changé n’arrive qu’avec ton accord`() throws {
    var files = version1()
    files["skills/outil/SKILL.md"] = "---\nname: Outil\n---\nOutille.\n"
    files["skills/outil/scripts/outil.py"] = "print(1)\n"
    files["skills/neuve/SKILL.md"] = "---\nname: Neuve\n---\nNeuve.\n"
    let v1 = try makePackage(files)
    let library = PlaybookLibrary(directory: temporaryFolder("ilot-playbooks"))
    let folder = try library.install(try PlaybookPackage.read(directory: v1), from: v1, approvedCodeSkills: ["outil"],
                                     now: day)
    let before = try #require(PackageInstallRecord.read(from: folder)?.files?["skills/outil/scripts/outil.py"])

    files["PLAYBOOK.md"] = atelierPlaybook(version: "1.1.0")
    files["skills/outil/scripts/outil.py"] = "print(2)\n"
    files["skills/neuve/scripts/neuve.sh"] = "echo 1\n"
    let v2 = try makePackage(files)
    try library.update(try PlaybookPackage.read(directory: v2), from: v2, approvedCodeSkills: [], now: later)
    #expect(text("skills/outil/scripts/outil.py", in: folder) == "print(1)\n")
    #expect(text("skills/neuve/scripts/neuve.sh", in: folder) == nil)
    #expect(text("skills/neuve/SKILL.md", in: folder) != nil)
    let record = try #require(PackageInstallRecord.read(from: folder))
    // Le code refusé garde son ancienne empreinte : la prochaine mise à jour le proposera encore.
    #expect(record.files?["skills/outil/scripts/outil.py"] == before)
    #expect(record.codeLeftOut == ["neuve"])

    files["PLAYBOOK.md"] = atelierPlaybook(version: "1.2.0")
    let v3 = try makePackage(files)
    try library.update(try PlaybookPackage.read(directory: v3), from: v3, approvedCodeSkills: ["outil"], now: later)
    #expect(text("skills/outil/scripts/outil.py", in: folder) == "print(2)\n")
    #expect(text("skills/neuve/scripts/neuve.sh", in: folder) == nil)
  }

  @Test func `une mise à jour ratée laisse l’ancien dossier intact`() throws {
    let (library, folder) = try installedAndEdited()
    let source = try makePackage(version2())
    let package = try PlaybookPackage.read(directory: source)
    // Un fichier disparaît entre la lecture et la copie.
    try FileManager.default.removeItem(at: source.appendingPathComponent("modeles/d.md"))
    #expect(throws: PackageInstallError.copyFailed) {
      try library.update(package, from: source, approvedCodeSkills: [], now: later)
    }
    #expect(text("PLAYBOOK.md", in: folder) == atelierPlaybook(version: "1.0.0"))
    #expect(text("modeles/b.md", in: folder) == "# B à moi\n")
    #expect(PackageInstallRecord.read(from: folder)?.version == "1.0.0")
    #expect(try FileManager.default.contentsOfDirectory(atPath: library.directory.path) == ["atelier"])

    // Un fichier à toi qui ne se lit pas : la copie cachée échoue, rien ne change.
    let intact = try makePackage(version2())
    let mine = folder.appendingPathComponent("modeles/perso.md")
    try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: mine.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: mine.path) }
    #expect(throws: PackageInstallError.copyFailed) {
      try library.update(try PlaybookPackage.read(directory: intact), from: intact, approvedCodeSkills: [], now: later)
    }
    #expect(PackageInstallRecord.read(from: folder)?.version == "1.0.0")
    #expect(try FileManager.default.contentsOfDirectory(atPath: library.directory.path) == ["atelier"])
  }

  @Test func `un paquet refusé ou déjà à jour ne touche à rien`() throws {
    let (library, folder) = try installedAndEdited()
    let same = try makePackage(version1())
    #expect(throws: PackageInstallError.upToDate(title: "Atelier")) {
      try library.update(try PlaybookPackage.read(directory: same), from: same, approvedCodeSkills: [])
    }
    var files = version2()
    files["PLAYBOOK.md"] = atelierPlaybook(version: "2.0", authors: "Studio Brume")
    let other = try makePackage(files)
    #expect(throws: PackageInstallError.updateRefused(.otherAuthors(title: "Atelier"))) {
      try library.update(try PlaybookPackage.read(directory: other), from: other, approvedCodeSkills: [])
    }
    #expect(text("modeles/c.md", in: folder) == "# C à moi\n")
  }
}
