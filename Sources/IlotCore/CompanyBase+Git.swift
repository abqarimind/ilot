import Foundation

/// Ce qu’a donné une écriture dans la base : commitée, inchangée, écrite sans historique (git absent, en pause ou en
/// échec), ou pas écrite du tout.
public enum BaseWriteOutcome: Equatable, Sendable {
  case committed
  case unchanged
  case writtenWithoutHistory(BaseGitError)
  case notWritten
}

public extension CompanyBase {
  /// Le message du premier commit, celui de la création.
  static let creationMessage = "Base de l’entreprise créée"

  /// Commite les chemins qu’Îlot vient d’écrire, et eux seuls. Sans dépôt, Îlot en crée un ; sans `git`, ou dépôt en
  /// pause, le fichier reste écrit sans commit.
  func commit(_ paths: [String], message: String, git: BaseGit) -> BaseWriteOutcome {
    do {
      if git.status() == .noRepository { try git.initialize() }
      return try git.commit(paths, message: message) ? .committed : .unchanged
    } catch {
      return .writtenWithoutHistory(error)
    }
  }

  /// Met la base en place : l’arborescence et les fichiers qui manquent, le dépôt s’il n’y en a pas, et un premier
  /// commit des seuls fichiers écrits. Sans rien à écrire, l’historique n’est pas touché (un dépôt manquant est créé).
  @discardableResult
  func setUp(git: BaseGit) throws(PrepareError) -> BaseWriteOutcome {
    let written = try prepare()
    guard !written.isEmpty else {
      if git.status() == .noRepository { _ = try? git.initialize() }
      return .unchanged
    }
    return commit(written, message: Self.creationMessage, git: git)
  }
}
