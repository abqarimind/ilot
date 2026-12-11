import Foundation

/// L’en-tête `---` … `---` d’un `AGENTS.md` (format Agent Companies) ou d’un `SKILL.md` (format Agent Skills), et le
/// corps Markdown qui le suit.
///
/// Seul un petit morceau de YAML est compris : `clé: valeur` (guillemets simples ou doubles retirés), une liste en
/// ligne `[a, b]`, une liste en tirets sous une clé, `null`, et les blocs `|` et `>`. Le reste (un objet imbriqué,
/// par exemple) est gardé en texte brut sous sa clé ; une ligne incomprise est ignorée. Rien ne fait planter la lecture.
public struct Frontmatter: Equatable, Sendable {
  /// Une valeur lue.
  public enum Value: Equatable, Sendable {
    case text(String)
    case list([String])
    case null
  }

  /// Les clés de l’en-tête, telles qu’écrites. Une clé répétée garde sa dernière valeur.
  public var fields: [String: Value]
  /// Le texte qui suit l’en-tête ; sans en-tête, le texte entier.
  public var body: String
  /// Le texte commence par un en-tête fermé.
  public var hasHeader: Bool

  public init(fields: [String: Value] = [:], body: String, hasHeader: Bool = false) {
    self.fields = fields
    self.body = body
    self.hasHeader = hasHeader
  }

  /// Le texte d’une clé ; une liste est rendue « a, b ». `nil` si la clé manque, est nulle ou vide.
  public func text(_ key: String) -> String? {
    switch fields[key] {
    case .text(let text): text.isEmpty ? nil : text
    case .list(let items): items.isEmpty ? nil : items.joined(separator: ", ")
    case .null, nil: nil
    }
  }

  /// Les éléments d’une clé ; un texte se coupe aux virgules.
  public func list(_ key: String) -> [String] {
    switch fields[key] {
    case .list(let items): items
    case .text(let text): Playbook.names(text)
    case .null, nil: []
    }
  }

  /// Lit l’en-tête d’un texte. Sans en-tête fermé, aucune clé et tout le texte en corps.
  public static func parse(_ text: String) -> Frontmatter {
    var normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
    if normalized.unicodeScalars.first == "\u{FEFF}" { normalized.unicodeScalars.removeFirst() }
    var lines = normalized.components(separatedBy: "\n")
    guard lines.first.map(trimmedEnd) == "---",
          let close = lines.dropFirst().firstIndex(where: { ["---", "..."].contains(trimmedEnd($0)) }) else {
      return Frontmatter(body: text)
    }
    let header = Array(lines[1..<close])
    lines.removeSubrange(0...close)
    return Frontmatter(fields: fields(header), body: lines.joined(separator: "\n"), hasHeader: true)
  }

  // MARK: Lecture

  /// Une clé ouverte sans valeur sur sa ligne : ce qui suit, indenté ou en tirets, lui appartient.
  private struct Pending {
    var key: String
    /// `|` ou `>` (avec un éventuel `-` ou `+`), pour un bloc ; `nil` pour une liste ou un objet.
    var block: Character?
    var lines: [String] = []
  }

  private static func fields(_ lines: [String]) -> [String: Value] {
    var fields: [String: Value] = [:]
    var pending: Pending?

    func closePending() {
      guard let open = pending else { return }
      fields[open.key] = value(of: open)
      pending = nil
    }

    for line in lines {
      let indented = line.first?.isWhitespace == true
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if pending != nil, indented || trimmed.isEmpty || (pending?.block == nil && trimmed.hasPrefix("-")) {
        pending?.lines.append(line)
        continue
      }
      closePending()
      guard !indented, !trimmed.isEmpty, !trimmed.hasPrefix("#"), let pair = split(trimmed) else { continue }
      let (key, raw) = pair
      if raw.isEmpty {
        pending = Pending(key: key, block: nil)
      } else if let first = raw.first, "|>".contains(first), raw.count <= 2, raw.dropFirst().allSatisfy({ "-+".contains($0) }) {
        pending = Pending(key: key, block: first)
      } else {
        fields[key] = scalar(raw)
      }
    }
    closePending()
    return fields
  }

  /// « clé: valeur » : la clé avant le premier deux-points suivi d’une espace (ou en fin de ligne).
  private static func split(_ line: String) -> (key: String, value: String)? {
    let colon = line.range(of: ": ")?.lowerBound ?? (line.hasSuffix(":") ? line.index(before: line.endIndex) : nil)
    guard let colon else { return nil }
    let key = line[..<colon].trimmingCharacters(in: .whitespaces)
    guard !key.isEmpty, !key.hasPrefix("-") else { return nil }
    return (key, line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces))
  }

  /// Une valeur sur sa ligne : nulle, liste en ligne, ou texte sans ses guillemets.
  private static func scalar(_ raw: String) -> Value {
    if ["null", "~"].contains(raw.lowercased()) { return .null }
    if raw.hasPrefix("["), raw.hasSuffix("]") {
      let inner = raw.dropFirst().dropLast()
      return .list(inner.split(separator: ",").map { unquoted($0.trimmingCharacters(in: .whitespaces)) }
        .filter { !$0.isEmpty })
    }
    return .text(unquoted(raw))
  }

  private static func unquoted(_ raw: String) -> String {
    guard raw.count >= 2, let first = raw.first, first == raw.last, first == "\"" || first == "'" else { return raw }
    let inner = String(raw.dropFirst().dropLast())
    if first == "'" { return inner.replacingOccurrences(of: "''", with: "'") }
    var result = ""
    var escaped = false
    for character in inner {
      if escaped {
        switch character {
        case "n": result.append("\n")
        case "t": result.append("\t")
        default: result.append(character)
        }
        escaped = false
      } else if character == "\\" {
        escaped = true
      } else {
        result.append(character)
      }
    }
    return result
  }

  /// Ce qu’une clé ouverte a reçu : un bloc, une liste en tirets, un objet gardé en texte brut, ou rien.
  private static func value(of pending: Pending) -> Value {
    let lines = dedented(pending.lines)
    if let block = pending.block {
      if block == "|" { return .text(lines.joined(separator: "\n").trimmingCharacters(in: .newlines)) }
      // Replié : les lignes d’un paragraphe se joignent par une espace, les paragraphes par un retour à la ligne.
      let paragraphs = lines.split(separator: "", omittingEmptySubsequences: true)
      return .text(paragraphs.map { $0.joined(separator: " ") }.joined(separator: "\n"))
    }
    let filled = lines.filter { !$0.isEmpty }
    guard !filled.isEmpty else { return .null }
    let items = filled.map { $0.trimmingCharacters(in: .whitespaces) }
    if items.allSatisfy({ $0 == "-" || $0.hasPrefix("- ") }) {
      return .list(items.map { unquoted($0.dropFirst().trimmingCharacters(in: .whitespaces)) }.filter { !$0.isEmpty })
    }
    return .text(filled.joined(separator: "\n"))
  }

  /// Les lignes sans leur indentation commune, sans espaces de fin ; une ligne vide reste vide.
  private static func dedented(_ lines: [String]) -> [String] {
    let indents = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
      .map { $0.prefix { $0.isWhitespace }.count }
    let common = indents.min() ?? 0
    return lines.map { line in
      line.trimmingCharacters(in: .whitespaces).isEmpty ? "" : trimmedEnd(String(line.dropFirst(common)))
    }
  }

  private static func trimmedEnd(_ line: String) -> String {
    var line = line
    while line.last?.isWhitespace == true { line.removeLast() }
    return line
  }
}
