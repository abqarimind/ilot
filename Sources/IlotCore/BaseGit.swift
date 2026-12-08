import Foundation

/// Pourquoi l’historique est en pause : le dépôt attend la personne.
public enum BaseGitPause: Equatable, Sendable {
  /// Des fichiers en conflit attendent d’être résolus.
  case conflict
  case rebase
  /// Une fusion (ou une reprise de commit) est en cours.
  case merge
}

/// L’état de l’historique de la base.
public enum BaseGitStatus: Equatable, Sendable {
  /// `git` est introuvable : la base marche sans historique.
  case unavailable
  case noRepository
  case ready
  case paused(BaseGitPause)
}

public enum BaseGitError: Error, Equatable {
  case unavailable
  case noRepository
  case paused(BaseGitPause)
  /// `git` a refusé : sa phrase, telle quelle.
  case failed(String)
}

/// Le nombre de commits de la base et la date du dernier.
public struct BaseHistory: Equatable, Sendable {
  public var commits: Int
  public var last: Date?

  public init(commits: Int, last: Date?) {
    self.commits = commits
    self.last = last
  }
}

/// L’historique git de la base. `git` est lancé directement (jamais par un shell), sans hook, sans éditeur, sans
/// question, et seulement sur des chemins précis : jamais `add -A`, jamais `push`, `pull`, `fetch` ni changement de
/// branche. Toutes les fonctions bloquent : l’app les appelle hors de l’acteur principal.
public struct BaseGit: Sendable {
  public static let standardExecutable = URL(fileURLWithPath: "/usr/bin/git")
  /// L’identité des commits quand la personne n’en a pas.
  public static let fallbackName = "Îlot"
  public static let fallbackEmail = "ilot@localhost"
  /// Options posées sur chaque commande : aucun hook, aucune signature qui demanderait une phrase secrète.
  public static let safety = ["-c", "core.hooksPath=/dev/null", "-c", "commit.gpgsign=false", "-c", "core.quotePath=false"]

  public let root: URL
  public let executable: URL
  /// Variables ajoutées à l’environnement (les tests y mettent un `HOME` vide).
  public let environment: [String: String]

  public init(root: URL, executable: URL = BaseGit.standardExecutable, environment: [String: String] = [:]) {
    self.root = root
    self.executable = executable
    self.environment = environment
  }

  /// `git` peut être lancé. Le `/usr/bin/git` de macOS n’est qu’un relais vers les outils de développement : sans eux,
  /// il proposerait de les installer, alors on demande d’abord à `xcode-select`, qui ne propose rien.
  public var isInstalled: Bool {
    guard FileManager.default.isExecutableFile(atPath: executable.path) else { return false }
    guard executable.path == Self.standardExecutable.path else { return true }
    return GitProcess.run(URL(fileURLWithPath: "/usr/bin/xcode-select"), ["-p"], in: root, environment: [:])?.status == 0
  }

  public func status() -> BaseGitStatus {
    guard isInstalled else { return .unavailable }
    guard let top = run(["rev-parse", "--show-toplevel"]), top.status == 0,
          Self.samePlace(top.output.trimmingCharacters(in: .whitespacesAndNewlines), root.path)
    else { return .noRepository }
    if let unmerged = run(["ls-files", "--unmerged"]), !unmerged.output.isEmpty { return .paused(.conflict) }
    guard let dir = run(["rev-parse", "--absolute-git-dir"]), dir.status == 0 else { return .noRepository }
    let gitDir = URL(fileURLWithPath: dir.output.trimmingCharacters(in: .whitespacesAndNewlines), isDirectory: true)
    let exists = { (name: String) in FileManager.default.fileExists(atPath: gitDir.appendingPathComponent(name).path) }
    if exists("rebase-merge") || exists("rebase-apply") { return .paused(.rebase) }
    if exists("MERGE_HEAD") || exists("CHERRY_PICK_HEAD") || exists("REVERT_HEAD") { return .paused(.merge) }
    return .ready
  }

  /// Crée le dépôt s’il n’y en a pas à la racine de la base. Vrai s’il a été créé ; un dépôt existant est gardé tel quel.
  @discardableResult
  public func initialize() throws(BaseGitError) -> Bool {
    switch status() {
    case .unavailable: throw .unavailable
    case .noRepository:
      guard let result = run(["init", "-q"]) else { throw .unavailable }
      guard result.status == 0 else { throw .failed(result.error) }
      return true
    case .ready, .paused: return false
    }
  }

  /// Commite les chemins donnés (relatifs à la base) et eux seuls : ce que la personne avait préparé reste préparé, ses
  /// fichiers non suivis le restent. Un chemin absent est laissé de côté. Faux s’il n’y avait rien à commiter.
  @discardableResult
  public func commit(_ paths: [String], message: String) throws(BaseGitError) -> Bool {
    switch status() {
    case .unavailable: throw .unavailable
    case .noRepository: throw .noRepository
    case .paused(let pause): throw .paused(pause)
    case .ready: break
    }
    let present = paths.filter { (try? FileManager.default.attributesOfItem(atPath: root.appendingPathComponent($0).path)) != nil }
    guard !present.isEmpty else { return false }
    let commands = Self.commitCommands(paths: present, message: message, identity: identity())
    try execute(commands[0])
    // Sans différence préparée sur ces chemins, pas de commit vide.
    guard let changed = run(commands[1]) else { throw .unavailable }
    guard changed.status == 1 else {
      if changed.status == 0 { return false }
      throw .failed(changed.error)
    }
    try execute(commands[2])
    return true
  }

  /// Le nombre de commits et la date du dernier ; `nil` sans `git` ou sans dépôt.
  public func history() -> BaseHistory? {
    switch status() {
    case .ready, .paused: readHistory()
    case .unavailable, .noRepository: nil
    }
  }

  private func readHistory() -> BaseHistory? {
    guard let count = run(["rev-list", "--count", "HEAD"]), count.status == 0,
          let commits = Int(count.output.trimmingCharacters(in: .whitespacesAndNewlines))
    else { return BaseHistory(commits: 0, last: nil) }
    let stamp = run(["log", "-1", "--format=%ct"]).flatMap { TimeInterval($0.output.trimmingCharacters(in: .whitespacesAndNewlines)) }
    return BaseHistory(commits: commits, last: stamp.map(Date.init(timeIntervalSince1970:)))
  }

  /// Les trois commandes d’un commit : préparer les chemins, voir s’ils ont changé, commiter ces chemins seulement.
  static func commitCommands(paths: [String], message: String, identity: [String]) -> [[String]] {
    [["add", "--"] + paths,
     ["diff", "--cached", "--quiet", "--"] + paths,
     identity + ["commit", "--no-verify", "--quiet", "--only", "--message", message, "--"] + paths]
  }

  /// L’identité à ajouter : rien si la personne a la sienne, « Îlot » sinon.
  static func identity(name: String?, email: String?) -> [String] {
    var arguments: [String] = []
    if name?.isEmpty ?? true {
      arguments += ["-c", "user.name=\(fallbackName)", "-c", "user.email=\(fallbackEmail)"]
    } else if email?.isEmpty ?? true {
      arguments += ["-c", "user.email=\(fallbackEmail)"]
    }
    return arguments
  }

  private func identity() -> [String] {
    let value = { (key: String) -> String? in
      guard let result = run(["config", "--get", key]), result.status == 0 else { return nil }
      return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return Self.identity(name: value("user.name"), email: value("user.email"))
  }

  private func execute(_ arguments: [String]) throws(BaseGitError) {
    guard let result = run(arguments) else { throw .unavailable }
    guard result.status == 0 else { throw .failed(result.error) }
  }

  private func run(_ arguments: [String]) -> GitProcess.Result? {
    GitProcess.run(executable, ["-C", root.path] + Self.safety + arguments, in: root, environment: environment)
  }

  /// Deux chemins désignent-ils le même dossier (liens symboliques résolus, `/private/var` et `/var` compris) ?
  static func samePlace(_ a: String, _ b: String) -> Bool {
    let resolve = { (path: String) in URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path }
    return resolve(a) == resolve(b)
  }
}
