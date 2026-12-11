import Foundation

/// Une décision prise à la porte d’une étape : quel verdict, sur quelle étape de quel cycle, avec quel motif. La
/// dernière est gardée sur la fiche (`ProjectCard.lastDecision`) ; chacune est aussi écrite dans le journal.
/// Le motif reste sur le Mac : aucun prompt envoyé à l’IA ne le lit.
public struct GateDecision: Codable, Equatable, Sendable {
  public var playbook: String
  public var stage: String
  public var cycle: Int
  /// Le libellé du verdict.
  public var verdict: String
  /// L’étape a avancé (premier verdict, ou verdict « (suite) »).
  public var advanced: Bool
  /// Motif facultatif, sur une ligne, coupé à 280 caractères.
  public var reason: String?
  public var date: Date

  public init(playbook: String, stage: String, cycle: Int, verdict: String, advanced: Bool, reason: String?,
              date: Date) {
    self.playbook = playbook
    self.stage = stage
    self.cycle = cycle
    self.verdict = verdict
    self.advanced = advanced
    self.reason = reason
    self.date = date
  }

  /// Longueur maximale du motif.
  public static let reasonLimit = ActivityRecord.textLimit
}

public extension ProjectCard {
  /// Décide à la porte de l’étape en cours. Un verdict qui avance fait comme « Porte franchie » (étape suivante, ou
  /// nouveau cycle après la dernière) ; un autre laisse l’étape en place. Dans les deux cas l’étape devient le choix de
  /// l’utilisateur (une proposition ne la déplacerait plus) et la décision est gardée sur la fiche. Quand la décision
  /// ferme le cycle, `lesson` est la réponse à « Ce que tu retiens de ce cycle ? » : sans réponse, le cycle s’est fermé
  /// sans leçon.
  @discardableResult
  mutating func decide(_ verdict: Verdict, of playbook: Playbook, reason: String?, at date: Date,
                       lesson: LessonAnswer? = nil) -> GateDecision {
    let decision = GateDecision(
      playbook: playbook.id, stage: step ?? playbook.stages.first?.id ?? "", cycle: cycle, verdict: verdict.label,
      advanced: verdict.advances, reason: ActivityRecord.clip(reason, GateDecision.reasonLimit), date: date)
    if verdict.advances {
      let closing = cycle
      pass(gateOf: playbook, at: date)
      if cycle > closing, let lesson { lastLesson = CycleLesson(cycle: closing, answer: lesson, date: date) }
    } else {
      stepIsProposed = false
    }
    lastDecision = decision
    return decision
  }

  /// La dernière décision, si elle a laissé l’étape en cours à sa place : elle se rappelle sur la carte de la porte.
  var pendingDecision: GateDecision? {
    guard let decision = lastDecision, !decision.advanced, decision.playbook == playbook, decision.stage == step,
          decision.cycle == cycle else { return nil }
    return decision
  }
}

/// Une décision dans le journal : `{"k":"gate","cwd":<racine>,"t":<motif>,"x":"playbook/étape/cycle/suite|reste/libellé"}`.
/// Ce n’est pas un évènement de hook : ni le temps d’agents, ni les attentes, ni les résumés par l’IA ne la lisent.
public enum GateRecord {
  static let advanced = "suite"
  static let stayed = "reste"

  public static func record(_ decision: GateDecision, root: String) -> ActivityRecord {
    let extra = [decision.playbook, decision.stage, String(decision.cycle),
                 decision.advanced ? advanced : stayed, decision.verdict].joined(separator: "/")
    return ActivityRecord(at: decision.date, kind: .gate, cwd: root, text: decision.reason, extra: extra)
  }

  /// La décision d’un enregistrement `gate` ; `nil` pour un autre type ou un complément illisible. Le libellé, en
  /// dernier, peut contenir des barres obliques.
  public static func decision(_ record: ActivityRecord) -> GateDecision? {
    guard record.kind == .gate, let extra = record.extra else { return nil }
    let parts = extra.split(separator: "/", maxSplits: 4, omittingEmptySubsequences: false).map(String.init)
    guard parts.count == 5, let cycle = Int(parts[2]), [advanced, stayed].contains(parts[3]), !parts[4].isEmpty
    else { return nil }
    return GateDecision(playbook: parts[0], stage: parts[1], cycle: cycle, verdict: parts[4],
                        advanced: parts[3] == advanced, reason: record.text, date: record.at)
  }
}
