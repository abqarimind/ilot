import Foundation

public struct ContextBrief: Equatable, Sendable {
  public var objective: String
  public var done: String
  public var nextMove: String
  public var isAI: Bool

  public init(objective: String, done: String, nextMove: String, isAI: Bool) {
    self.objective = objective
    self.done = done
    self.nextMove = nextMove
    self.isAI = isAI
  }

  /// Résumé instantané, sans IA : affiché tout de suite, remplacé par la synthèse quand elle arrive.
  public static func heuristic(session: Session, digest: TranscriptDigest?) -> ContextBrief {
    let objective = digest?.firstPrompt ?? session.firstPrompt ?? session.lastPrompt ?? session.projectName
    let answer = session.lastAssistantMessage ?? digest?.lastAssistantText ?? "Pas encore de réponse."
    let next: String
    switch session.phase {
    case .waiting(.permission, _): next = "Autoriser ou refuser l’action demandée."
    case .waiting(.question, _): next = "Répondre à la question posée."
    case .waiting(.finished, _): next = "Relire le résultat et donner la suite."
    case .working: next = "Rien pour l’instant, l’agent travaille."
    case .limited: next = "Attendre la fin de la limite d’usage."
    }
    return ContextBrief(objective: clip(objective, 140), done: clip(firstSentence(answer), 160), nextMove: next, isAI: false)
  }

  static func clip(_ text: String, _ limit: Int) -> String {
    let flat = text.split(whereSeparator: \.isNewline).joined(separator: " ")
    return flat.count <= limit ? flat : String(flat.prefix(limit - 1)) + "…"
  }

  static func firstSentence(_ text: String) -> String {
    let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
    guard let end = firstLine.range(of: ". ") else { return firstLine }
    return String(firstLine[..<end.lowerBound]) + "."
  }
}
