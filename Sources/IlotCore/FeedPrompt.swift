import Foundation

/// Ce qu’une « demande » du journal est vraiment. Claude Code passe aussi par le hook de demande ses propres messages :
/// une tâche de fond qui revient, une commande tapée, la sortie d’une commande locale. Le fil ne les attribue pas à
/// la personne.
public enum FeedPrompt: Equatable, Sendable {
  /// Une demande tapée, sur une seule ligne.
  case request(String)
  /// Une commande, « /review ».
  case command(String)
  /// Une tâche de fond terminée, que Claude Code rapporte à l’agent.
  case taskNotification
  /// Un autre message de Claude Code (sortie d’une commande locale, rappel…).
  case automatic
  /// Pas de texte.
  case none

  /// Lu par la balise d’ouverture : le journal coupe à 280 caractères, la balise fermante peut manquer.
  public static func read(_ text: String?) -> FeedPrompt {
    let flat = (text ?? "").split(whereSeparator: \.isNewline).joined(separator: " ")
      .trimmingCharacters(in: .whitespaces)
    guard !flat.isEmpty else { return .none }
    guard let tag = openingTag(flat) else { return .request(flat) }
    if let name = content(of: "command-name", in: flat) { return .command(name) }
    return tag == "task-notification" ? .taskNotification : .automatic
  }

  public var isRequest: Bool {
    if case .request = self { true } else { false }
  }

  /// `<nom-de-balise>` en tête du texte, ou rien.
  private static func openingTag(_ text: String) -> String? {
    guard text.hasPrefix("<"), let close = text.firstIndex(of: ">") else { return nil }
    let name = text[text.index(after: text.startIndex)..<close]
    guard !name.isEmpty, name.allSatisfy({ $0.isLowercase || $0 == "-" || $0.isNumber }) else { return nil }
    return String(name)
  }

  /// Le texte d’une balise, jusqu’à sa fermeture ou à la balise suivante.
  private static func content(of tag: String, in text: String) -> String? {
    guard let open = text.range(of: "<" + tag + ">") else { return nil }
    let rest = text[open.upperBound...]
    let value = rest.prefix { $0 != "<" }.trimmingCharacters(in: .whitespaces)
    return value.isEmpty ? nil : value
  }
}

/// Ce que l’agent a répondu : le journal garde le début de sa dernière réponse, souvent en Markdown.
public enum FeedOutcome {
  /// Longueur d’une réponse citée dans le fil.
  public static let limit = 90

  /// La première phrase lisible, sans Markdown ; un titre seul faute de mieux ; rien si la réponse est vide.
  public static func sentence(_ text: String?) -> String? {
    let lines = (text ?? "").split(whereSeparator: \.isNewline).map { plain(String($0)) }
    let body = lines.filter { !$0.text.isEmpty && !$0.heading }.map(\.text)
    // Une ligne à la fois : une liste à puces n’a pas de point entre ses lignes.
    let source = body.first ?? lines.first { !$0.text.isEmpty }?.text
    guard let source else { return nil }
    return AtelierText.clip(firstSentence(source), limit)
  }

  /// Une ligne sans ses marques : titres, puces, citations, gras, italique, code.
  private static func plain(_ line: String) -> (text: String, heading: Bool) {
    var text = line.trimmingCharacters(in: .whitespaces)
    let heading = text.hasPrefix("#")
    while let first = text.first, "#>-*+".contains(first) { text.removeFirst() }
    if let marker = text.range(of: #"^\d+[.)]\s"#, options: .regularExpression) { text.removeSubrange(marker) }
    for mark in ["**", "__", "`"] { text = text.replacingOccurrences(of: mark, with: "") }
    return (text.trimmingCharacters(in: .whitespaces), heading)
  }

  /// Jusqu’au premier « . », « ? » ou « ! » suivi d’un espace : « v2.0 » ne coupe pas.
  private static func firstSentence(_ text: String) -> String {
    guard let end = text.range(of: #"[.?!…](\s|$)"#, options: .regularExpression) else { return text }
    return String(text[..<end.lowerBound]) + String(text[end.lowerBound])
  }
}
