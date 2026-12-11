import Foundation

/// Une valeur d’export, écrite à l’identique en YAML (en-têtes des `SKILL.md`, `AGENTS.md`, `COMPANY.md`…) et en JSON
/// (`plugin.json`). Les objets s’écrivent clés triées.
public enum ExportValue: Equatable, Sendable, Encodable {
  case text(String)
  case flag(Bool)
  case number(Int)
  case list([ExportValue])
  case map([String: ExportValue])

  private struct Key: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
  }

  public func encode(to encoder: any Encoder) throws {
    switch self {
    case .text(let text):
      var container = encoder.singleValueContainer()
      try container.encode(text)
    case .flag(let flag):
      var container = encoder.singleValueContainer()
      try container.encode(flag)
    case .number(let number):
      var container = encoder.singleValueContainer()
      try container.encode(number)
    case .list(let items):
      var container = encoder.unkeyedContainer()
      for item in items { try container.encode(item) }
    case .map(let fields):
      var container = encoder.container(keyedBy: Key.self)
      for (key, value) in fields { try container.encode(value, forKey: Key(stringValue: key)) }
    }
  }
}

/// Un en-tête YAML écrit à la main, sans dépendance : chaque texte entre guillemets doubles, échappé (deux-points,
/// guillemets, retours à la ligne, caractères de contrôle), les listes et les objets en blocs indentés de deux espaces.
/// `Frontmatter` le relit.
enum ExportYAML {
  /// « --- », les champs dans l’ordre donné, « --- », puis un retour à la ligne.
  static func header(_ fields: [(String, ExportValue)]) -> String {
    (["---"] + fields.flatMap { lines(key: $0.0, value: $0.1, indent: "") } + ["---"]).joined(separator: "\n") + "\n"
  }

  /// Une chaîne YAML entre guillemets doubles.
  static func quoted(_ text: String) -> String {
    var result = "\""
    for scalar in text.unicodeScalars {
      switch scalar {
      case "\\": result += "\\\\"
      case "\"": result += "\\\""
      case "\n": result += "\\n"
      case "\t": result += "\\t"
      case "\r": result += "\\r"
      default:
        if scalar.value < 0x20 || scalar.value == 0x7F {
          result += String(format: "\\u%04X", scalar.value)
        } else {
          result.unicodeScalars.append(scalar)
        }
      }
    }
    return result + "\""
  }

  private static func lines(key: String, value: ExportValue, indent: String) -> [String] {
    switch value {
    case .list(let items) where items.isEmpty: return [indent + key + ": []"]
    case .map(let fields) where fields.isEmpty: return [indent + key + ": {}"]
    case .list(let items): return [indent + key + ":"] + items.flatMap { item(value: $0, indent: indent + "  ") }
    case .map(let fields):
      return [indent + key + ":"] + fields.keys.sorted().flatMap { lines(key: $0, value: fields[$0]!, indent: indent + "  ") }
    default: return [indent + key + ": " + scalar(value)]
    }
  }

  /// Un élément de liste : « - valeur », ou un objet dont la première clé suit le tiret.
  private static func item(value: ExportValue, indent: String) -> [String] {
    switch value {
    case .map(let fields) where !fields.isEmpty:
      let inner = fields.keys.sorted().flatMap { lines(key: $0, value: fields[$0]!, indent: indent + "  ") }
      return [indent + "- " + inner[0].dropFirst(indent.count + 2)] + inner.dropFirst()
    case .list(let items) where !items.isEmpty:
      return [indent + "-"] + items.flatMap { item(value: $0, indent: indent + "  ") }
    default:
      return [indent + "- " + scalar(value)]
    }
  }

  private static func scalar(_ value: ExportValue) -> String {
    switch value {
    case .text(let text): quoted(text)
    case .flag(let flag): flag ? "true" : "false"
    case .number(let number): String(number)
    case .list: "[]"
    case .map: "{}"
    }
  }
}
