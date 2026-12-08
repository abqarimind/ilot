import Foundation

/// Ce que la carte « Prochaine porte » propose à l’étape en cours : qui décide, les choix (le premier est le geste
/// principal) et la dernière décision qui a laissé l’étape en place. Calculé ici ; la carte ne fait que l’afficher.
public struct GateOptions: Equatable, Sendable {
  public struct Choice: Equatable, Sendable, Identifiable {
    /// Le verdict envoyé au clic.
    public var verdict: Verdict
    /// Le texte du bouton.
    public var title: String
    /// L’aide au survol : ce que le clic va faire.
    public var help: String
    /// Le clic ferme le cycle (un verdict qui avance, à la dernière étape) : l’app demande d’abord la leçon.
    public var closesCycle: Bool = false

    public var id: String { title }
  }

  /// Une personne décide à cette étape (sinon : « Pas de décision à cette étape », et l’on passe à la suite).
  public var decides: Bool
  /// L’étape déclare ses verdicts : la carte les montre en boutons sous la décision, avec le champ du motif. Sinon, un
  /// seul bouton (« Porte franchie », « Étape suivante » ou « Nouveau cycle ») suit « Copier le prompt ».
  public var asksVerdict: Bool
  /// « Décide : … », si un décideur est nommé.
  public var decider: String?
  public var choices: [Choice]
  /// « À corriger, hier : … », si la dernière décision a laissé l’étape en place.
  public var lastDecision: String?

  public init(card: ProjectCard, playbook: Playbook, stage: PlaybookStage, now: Date,
              calendar: Calendar = .autoupdatingCurrent) {
    let next = playbook.stage(after: stage.id)
    let first = playbook.stages.first
    let forward = next.map { "passer à « \($0.title) »" }
      ?? "le projet repart en « \(first?.title ?? stage.title) », cycle \(card.cycle + 1)"
    // Après la dernière étape, avancer fait repartir le playbook : le bouton le dit.
    let advanceTitle = next == nil ? PlaybookText.newCycle : nil
    decides = stage.gate == .human
    asksVerdict = decides && !stage.verdicts.isEmpty
    if decides {
      decider = stage.decider.map(PlaybookText.decider)
      choices = stage.choices.map { verdict in
        let title = stage.verdicts.isEmpty ? advanceTitle ?? verdict.label : verdict.label
        let help = verdict.advances
          ? "Décision prise : " + forward
          : "L’étape reste en place ; la décision et son motif sont notés"
        return Choice(verdict: verdict, title: title, help: help, closesCycle: verdict.advances && next == nil)
      }
      lastDecision = card.pendingDecision.map { PlaybookText.lastDecision($0, now: now, calendar: calendar) }
    } else {
      decider = nil
      let title = advanceTitle ?? PlaybookText.nextStage
      let help = forward.prefix(1).uppercased() + forward.dropFirst()
      choices = [Choice(verdict: Verdict(label: title, advances: true), title: title, help: help,
                        closesCycle: next == nil)]
      lastDecision = nil
    }
  }
}
