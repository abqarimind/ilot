import Foundation
import Testing
@testable import IlotCore

/// Un vrai `git`, dans un dossier temporaire, avec un `HOME` et une configuration globale vides : rien de la
/// configuration du Mac n’entre dans les tests, aucun réseau.
struct GitSandbox {
  let root: URL
  let home: URL

  init(repository: Bool = true) throws {
    let folder = try scratchFolder("git")
    root = folder.appendingPathComponent("La Ruche", isDirectory: true)
    home = folder.appendingPathComponent("home", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    if repository { try git("init", "-q") }
  }

  var environment: [String: String] {
    ["HOME": home.path, "GIT_CONFIG_GLOBAL": home.appendingPathComponent(".gitconfig").path,
     "GIT_CONFIG_NOSYSTEM": "1"]
  }

  var base: BaseGit { BaseGit(root: root, environment: environment) }

  /// Lance `git` dans la base, comme le ferait la personne dans son terminal.
  @discardableResult
  func git(_ arguments: String...) throws -> String { try git(arguments) }

  @discardableResult
  func git(_ arguments: [String]) throws -> String {
    let process = Process()
    process.executableURL = BaseGit.standardExecutable
    process.arguments = ["-C", root.path] + arguments
    process.environment = ProcessInfo.processInfo.environment.merging(environment) { $1 }
    let output = Pipe()
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  func write(_ path: String, _ text: String) throws {
    let url = root.appendingPathComponent(path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
  }
}

@Suite("L’historique git de la base : commits de chemins précis, jamais de push")
struct BaseGitTests {
  @Test func `sans git, la base marche sans historique`() throws {
    let sandbox = try GitSandbox(repository: false)
    let git = BaseGit(root: sandbox.root, executable: URL(fileURLWithPath: "/chemin/introuvable/git"))
    #expect(!git.isInstalled)
    #expect(git.status() == .unavailable)
    #expect(throws: BaseGitError.unavailable) { try git.initialize() }
    #expect(throws: BaseGitError.unavailable) { try git.commit(["LISEZ-MOI.md"], message: "Base créée") }
    #expect(git.history() == nil)
  }

  @Test func `sans dépôt, Îlot en crée un ; un dépôt existant est gardé`() throws {
    let sandbox = try GitSandbox(repository: false)
    let git = sandbox.base
    #expect(git.status() == .noRepository)
    #expect(try git.initialize())
    #expect(git.status() == .ready)
    try sandbox.write("notes.md", "# Notes\n")
    try git.commit(["notes.md"], message: "Notes")
    #expect(try git.initialize() == false)
    #expect(try sandbox.git("log", "--format=%s") == "Notes")
  }

  @Test func `un dossier dans le dépôt d’un autre projet reçoit son propre dépôt`() throws {
    let sandbox = try GitSandbox()
    let inner = sandbox.root.appendingPathComponent("Mon entreprise", isDirectory: true)
    try FileManager.default.createDirectory(at: inner, withIntermediateDirectories: true)
    let git = BaseGit(root: inner, environment: sandbox.environment)
    #expect(git.status() == .noRepository)
    #expect(try git.initialize())
    #expect(FileManager.default.fileExists(atPath: inner.appendingPathComponent(".git").path))
  }

  @Test func `le commit ne contient que les chemins donnés, le travail en cours reste où il est`() throws {
    let sandbox = try GitSandbox()
    try sandbox.write("brouillon.md", "v1\n")
    try sandbox.git("add", "brouillon.md")
    try sandbox.git("-c", "user.name=Moi", "-c", "user.email=moi@exemple.test", "commit", "-q", "-m", "Départ")
    try sandbox.write("brouillon.md", "v2 en cours\n")
    try sandbox.git("add", "brouillon.md")
    try sandbox.write("idee.md", "pas encore\n")
    try sandbox.write("decisions/2026-12.md", "# Décisions de décembre 2026\n")
    let committed = try sandbox.base.commit(["decisions/2026-12.md"], message: "Décision : La Ruche › Plateforme, Validé")
    #expect(committed)
    #expect(try sandbox.git("log", "-1", "--format=%s") == "Décision : La Ruche › Plateforme, Validé")
    #expect(try sandbox.git("show", "--name-only", "--format=", "HEAD") == "decisions/2026-12.md")
    // La modification préparée reste préparée, le fichier non suivi reste non suivi.
    #expect(try sandbox.git("diff", "--cached", "--name-only") == "brouillon.md")
    #expect(try sandbox.git("ls-files", "--others", "--exclude-standard") == "idee.md")
  }

  @Test func `le premier commit d’un dépôt vide passe aussi`() throws {
    let sandbox = try GitSandbox()
    try sandbox.write("LISEZ-MOI.md", "# Base\n")
    try sandbox.write(".gitignore", ".DS_Store\n")
    #expect(try sandbox.base.commit(["LISEZ-MOI.md", ".gitignore"], message: "Base de l’entreprise créée"))
    #expect(try sandbox.git("show", "--name-only", "--format=", "HEAD") == ".gitignore\nLISEZ-MOI.md")
  }

  @Test func `rien de changé : pas de commit ; un chemin absent est laissé de côté`() throws {
    let sandbox = try GitSandbox()
    try sandbox.write("notes.md", "# Notes\n")
    #expect(try sandbox.base.commit(["notes.md"], message: "Notes"))
    #expect(try sandbox.base.commit(["notes.md"], message: "Encore") == false)
    #expect(try sandbox.base.commit(["absent.md"], message: "Rien") == false)
    #expect(try sandbox.git("rev-list", "--count", "HEAD") == "1")
  }

  @Test func `un dossier commité emporte ses fichiers retirés`() throws {
    let sandbox = try GitSandbox()
    try sandbox.write("playbooks/marque/PLAYBOOK.md", "# Marque\n")
    try sandbox.write("playbooks/marque/ancien.md", "ancien\n")
    try sandbox.base.commit(["playbooks/marque"], message: "Playbook installé : Marque 1.0.0")
    try FileManager.default.removeItem(at: sandbox.root.appendingPathComponent("playbooks/marque/ancien.md"))
    try sandbox.write("playbooks/marque/PLAYBOOK.md", "# Marque 2\n")
    #expect(try sandbox.base.commit(["playbooks/marque"], message: "Playbook mis à jour : Marque 1.1.0"))
    #expect(try sandbox.git("ls-files") == "playbooks/marque/PLAYBOOK.md")
  }

  @Test func `sans identité git, l’auteur est Îlot ; sinon c’est la tienne`() throws {
    let sandbox = try GitSandbox()
    try sandbox.write("a.md", "a\n")
    try sandbox.base.commit(["a.md"], message: "A")
    #expect(try sandbox.git("log", "-1", "--format=%an <%ae>") == "Îlot <ilot@localhost>")
    try sandbox.git("config", "user.name", "Camille Ruche")
    try sandbox.git("config", "user.email", "camille@exemple.test")
    try sandbox.write("b.md", "b\n")
    try sandbox.base.commit(["b.md"], message: "B")
    #expect(try sandbox.git("log", "-1", "--format=%an <%ae>") == "Camille Ruche <camille@exemple.test>")
  }

  @Test func `les hooks du dépôt ne se déclenchent pas`() throws {
    let sandbox = try GitSandbox()
    let hooks = sandbox.root.appendingPathComponent("mes-hooks", isDirectory: true)
    try FileManager.default.createDirectory(at: hooks, withIntermediateDirectories: true)
    for folder in [hooks, sandbox.root.appendingPathComponent(".git/hooks", isDirectory: true)] {
      let hook = folder.appendingPathComponent("pre-commit")
      try Data("#!/bin/sh\nexit 1\n".utf8).write(to: hook)
      try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hook.path)
    }
    try sandbox.write("a.md", "a\n")
    #expect(try sandbox.base.commit(["a.md"], message: "A"))
    try sandbox.git("config", "core.hooksPath", hooks.path)
    try sandbox.write("b.md", "b\n")
    #expect(try sandbox.base.commit(["b.md"], message: "B"))
  }

  @Test func `en plein conflit, l’historique se met en pause et rien n’est commité`() throws {
    let sandbox = try GitSandbox()
    let me = ["-c", "user.name=Moi", "-c", "user.email=moi@exemple.test"]
    try sandbox.write("a.md", "départ\n")
    try sandbox.git("add", "a.md")
    try sandbox.git(me + ["commit", "-q", "-m", "Départ"])
    let main = try sandbox.git("branch", "--show-current")
    try sandbox.git("checkout", "-q", "-b", "autre")
    try sandbox.write("a.md", "autre\n")
    try sandbox.git(me + ["commit", "-q", "-am", "Autre"])
    try sandbox.git("checkout", "-q", main)
    try sandbox.write("a.md", "principal\n")
    try sandbox.git(me + ["commit", "-q", "-am", "Principal"])
    try sandbox.git(me + ["merge", "autre"])
    #expect(sandbox.base.status() == .paused(.conflict))
    try sandbox.write("decisions/2026-12.md", "# Décisions\n")
    #expect(throws: BaseGitError.paused(.conflict)) {
      try sandbox.base.commit(["decisions/2026-12.md"], message: "Décision")
    }
    #expect(try sandbox.git("rev-list", "--count", "HEAD") == "2")
  }

  @Test func `un rebase ou une fusion en cours mettent aussi l’historique en pause`() throws {
    let sandbox = try GitSandbox()
    try sandbox.write("a.md", "a\n")
    try sandbox.base.commit(["a.md"], message: "A")
    let gitDir = sandbox.root.appendingPathComponent(".git", isDirectory: true)
    try Data((try sandbox.git("rev-parse", "HEAD") + "\n").utf8).write(to: gitDir.appendingPathComponent("MERGE_HEAD"))
    #expect(sandbox.base.status() == .paused(.merge))
    try FileManager.default.createDirectory(at: gitDir.appendingPathComponent("rebase-merge"),
                                            withIntermediateDirectories: true)
    #expect(sandbox.base.status() == .paused(.rebase))
  }

  @Test func `l’historique compte les commits et date le dernier`() throws {
    let sandbox = try GitSandbox()
    #expect(sandbox.base.history() == BaseHistory(commits: 0, last: nil))
    try sandbox.write("a.md", "a\n")
    try sandbox.base.commit(["a.md"], message: "A")
    try sandbox.write("b.md", "b\n")
    try sandbox.base.commit(["b.md"], message: "B")
    let history = try #require(sandbox.base.history())
    #expect(history.commits == 2)
    #expect(abs((history.last ?? .distantPast).timeIntervalSinceNow) < 120)
  }

  @Test func `les commandes lancées n’ajoutent jamais tout, ne poussent ni ne tirent`() {
    let commands = BaseGit.commitCommands(paths: ["decisions/2026-12.md"], message: "Décision", identity: [])
    let flat = commands.flatMap { $0 }
    for forbidden in ["-A", "--all", "push", "pull", "fetch", "checkout", "switch", "reset", "."] {
      #expect(!flat.contains(forbidden), "\(forbidden) dans \(commands)")
    }
    #expect(commands.allSatisfy { $0.suffix(2) == ["--", "decisions/2026-12.md"] })
    #expect(BaseGit.safety.contains("core.hooksPath=/dev/null"))
    #expect(BaseGit.identity(name: nil, email: nil) == ["-c", "user.name=Îlot", "-c", "user.email=ilot@localhost"])
    #expect(BaseGit.identity(name: "Camille", email: "c@exemple.test").isEmpty)
    #expect(BaseGit.identity(name: "Camille", email: nil) == ["-c", "user.email=ilot@localhost"])
  }
}
