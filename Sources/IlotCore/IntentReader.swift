import Foundation

/// Intention proposée pour un projet, et le fichier d’où elle vient.
public struct IntentProposal: Equatable, Sendable {
  public var text: String
  public var source: String

  public init(text: String, source: String) {
    self.text = text
    self.source = source
  }
}

/// Propose une intention à partir du premier paragraphe utile de `intent.md`, sinon `CLAUDE.md`, sinon `README.md`.
public enum IntentReader {
  public static let files = ["intent.md", "CLAUDE.md", "README.md"]
  public static let limit = 300
  /// En deçà, un paragraphe ne dit rien du projet (« WIP », « À venir »).
  static let minimumLength = 24
  /// Lus au plus : un README de plusieurs mégaoctets n’a rien de plus à dire dans son début.
  static let readLimit = 64 * 1024

  /// Paragraphes génériques écrits par des outils, jamais une intention.
  /// Débuts de paragraphe qui parlent du fichier lui-même ou s’adressent à l’agent, pas du projet.
  private static let boilerplate = [
    "this file ", "ce fichier ", "this project was bootstrapped with",
    "you are ", "you're ", "tu es ", "tu opères ", "tu travailles ",
  ]

  public static func proposal(inFolder folder: URL) -> IntentProposal? {
    for name in files {
      guard let handle = try? FileHandle(forReadingFrom: folder.appendingPathComponent(name)) else { continue }
      let data = (try? handle.read(upToCount: readLimit)) ?? nil
      try? handle.close()
      guard let data, let text = firstUsefulParagraph(String(decoding: data, as: UTF8.self)) else { continue }
      return IntentProposal(text: text, source: name)
    }
    return nil
  }

  /// Premier paragraphe de prose : sans titres, badges, images, HTML, blocs de code, listes, tableaux ni texte
  /// d’outil ; mise en forme Markdown retirée ; 300 caractères au plus, coupé sur un mot.
  public static func firstUsefulParagraph(_ markdown: String) -> String? {
    var lines = markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
    // En-tête YAML.
    if lines.first?.trimmingCharacters(in: .whitespaces) == "---",
       let end = lines.dropFirst().firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "---" }) {
      lines.removeSubrange(0...end)
    }
    var paragraphs: [[String]] = []
    var current: [String] = []
    var inFence = false
    for raw in lines {
      let line = raw.trimmingCharacters(in: .whitespaces)
      if line.hasPrefix("```") || line.hasPrefix("~~~") {
        inFence.toggle()
        if !current.isEmpty { paragraphs.append(current); current = [] }
        continue
      }
      if inFence { continue }
      if line.isEmpty || line.hasPrefix("#") || isRule(line) {
        if !current.isEmpty { paragraphs.append(current); current = [] }
        continue
      }
      // Les lignes de citation gardent leur texte, sans le chevron.
      current.append(line.hasPrefix(">") ? String(line.dropFirst()).trimmingCharacters(in: .whitespaces) : line)
    }
    if !current.isEmpty { paragraphs.append(current) }

    for paragraph in paragraphs {
      guard !paragraph.contains(where: isStructural) else { continue }
      let text = clean(paragraph.joined(separator: " "))
      guard text.count >= minimumLength,
            !boilerplate.contains(where: { text.lowercased().hasPrefix($0) })
      else { continue }
      return clip(text)
    }
    return nil
  }

  private static func isRule(_ line: String) -> Bool {
    let symbols = line.filter { !$0.isWhitespace }
    return symbols.count >= 3 && Set(symbols).count == 1 && "-*_=".contains(symbols.first!)
  }

  /// Listes, tableaux, citations d’outil, HTML : pas de la prose d’intention.
  private static func isStructural(_ line: String) -> Bool {
    if line.hasPrefix("|") || line.hasPrefix("<") { return true }
    if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") { return true }
    if line.firstMatch(of: #/^\d+[.)] /#) != nil { return true }
    return false
  }

  private static func clean(_ text: String) -> String {
    var text = text
    text = text.replacing(/!\[[^\]]*\]\([^)]*\)/, with: "")
    text = text.replacing(/\[([^\]]*)\]\([^)]*\)/) { String($0.output.1) }
    text = text.replacing(/<[^>]+>/, with: "")
    text = text.replacing(/(\*\*|__|`)/, with: "")
    // Italique : `*mot*` ou `_mot_` précédé d’un blanc, sans toucher à `snake_case`.
    text = text.replacing(/(^|[\s(])[*_]([^*_\s][^*_]*?)[*_](?=[\s.,;:!?)]|$)/) { $0.output.1 + $0.output.2 }
    text = text.replacing(/\s+/, with: " ")
    return text.trimmingCharacters(in: .whitespaces)
  }

  private static func clip(_ text: String) -> String {
    guard text.count > limit else { return text }
    let head = String(text.prefix(limit - 1))
    let cut = head.lastIndex(of: " ").map { String(head[..<$0]) } ?? head
    return cut.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:")) + "…"
  }
}
