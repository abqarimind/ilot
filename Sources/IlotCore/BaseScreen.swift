import Foundation

/// Ce que le volet Base sait de la base, lu sur le disque hors de l’acteur principal.
public struct BaseSummary: Equatable, Sendable {
  /// Le chemin enregistré dans les préférences.
  public var path: String
  /// Le dossier existe encore.
  public var found: Bool
  public var git: BaseGitStatus
  public var history: BaseHistory?
  /// Ce qui attend encore dans l’ancien dossier des playbooks d’Îlot.
  public var pendingPlaybooks: [String]

  public init(path: String, found: Bool, git: BaseGitStatus, history: BaseHistory?, pendingPlaybooks: [String]) {
    self.path = path
    self.found = found
    self.git = git
    self.history = history
    self.pendingPlaybooks = pendingPlaybooks
  }

  /// Lit le dossier, l’historique et l’ancien dossier des playbooks. Lance `git` : jamais sur l’acteur principal.
  public static func read(path: String, oldPlaybooks: URL,
                          git makeGit: (URL) -> BaseGit = { BaseGit(root: $0) }) -> BaseSummary {
    guard let base = CompanyBase.existing(path: path) else {
      return BaseSummary(path: path, found: false, git: .noRepository, history: nil, pendingPlaybooks: [])
    }
    let git = makeGit(base.root)
    return BaseSummary(path: path, found: true, git: git.status(), history: git.history(),
                       pendingPlaybooks: PlaybookMove.pending(from: oldPlaybooks, to: base))
  }
}

/// Le volet Réglages › Base, calculé : la vue l’affiche tel quel.
public struct BaseScreen: Equatable, Sendable {
  public enum Tone: Equatable, Sendable {
    case calm
    /// Le dépôt attend la personne (conflit, rebase, fusion).
    case paused
    /// Pas d’historique du tout.
    case off
  }

  public struct History: Equatable, Sendable {
    public var text: String
    public var tone: Tone

    public init(text: String, tone: Tone) {
      self.text = text
      self.tone = tone
    }
  }

  /// Le chemin de la base, abrégé avec `~` ; `nil` sans base.
  public var path: String?
  /// Le dossier enregistré a disparu (un disque débranché).
  public var missing: Bool
  public var history: History?
  /// « 2 playbooks attendent dans le dossier d’Îlot. » ; `nil` : rien à déménager.
  public var move: String?

  public init(summary: BaseSummary?, home: String, now: Date, calendar: Calendar = .autoupdatingCurrent) {
    guard let summary else {
      path = nil
      missing = false
      history = nil
      move = nil
      return
    }
    path = BaseText.abbreviated(summary.path, home: home)
    missing = !summary.found
    guard summary.found else {
      history = nil
      move = nil
      return
    }
    history = BaseText.history(summary.git, summary.history, now: now, calendar: calendar)
    move = summary.pendingPlaybooks.isEmpty ? nil : BaseText.pending(summary.pendingPlaybooks.count)
  }
}
