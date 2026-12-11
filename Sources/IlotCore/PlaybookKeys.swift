import Foundation

/// La langue des clés écrites dans un playbook. Îlot lit les deux langues partout, valeurs comprises ; il écrit en
/// français les fichiers de toujours (la galerie, les playbooks créés dans les Réglages) et en anglais les paquets
/// (`PLAYBOOK.md`) et les exports.
public enum PlaybookKeyLanguage: Sendable, CaseIterable {
  case french
  case english
}

/// Les clés d’un playbook et leurs valeurs fermées, dans les deux langues. Le nom interne d’une clé est sa forme
/// française.
enum PlaybookKeys {
  /// Les clés d’une étape, et leur nom anglais. `source` y figure : écrite dans une étape, elle est avalée sans effet,
  /// comme elle l’a toujours été.
  static let stage: [String: String] = [
    "fichiers": "files", "sortie": "exit", "prompt": "prompt", "source": "source", "porte": "gate",
    "décideur": "decider", "verdicts": "verdicts", "voie": "lane", "outils": "tools", "poste": "role",
    "geste": "pattern", "interventions": "interventions",
  ]
  /// Les clés qui ne valent qu’en tête, avant la première étape.
  static let header: [String: String] = [
    "source": "source", "format": "format", "description": "description", "version": "version",
    "auteurs": "authors", "licence": "license", "connecteurs": "connectors", "rythme": "rhythm",
  ]
  /// Les autres façons d’écrire une clé : sans accent.
  static let spellings = ["decideur": "décideur"]

  /// Le nom interne d’une clé écrite (en minuscules), selon l’endroit ; `nil` si elle n’y est pas une clé. En tête, les
  /// clés d’étape sont reconnues (et ignorées) pour ne pas finir dans la façon de travailler.
  static func canonical(_ written: String, inHeader: Bool) -> String? {
    let known = inHeader ? stage.merging(header) { first, _ in first } : stage
    if known[written] != nil { return written }
    if let key = spellings[written], known[key] != nil { return key }
    return known.first { $0.value == written }?.key
  }

  /// Le nom d’une clé dans la langue demandée.
  static func written(_ key: String, in language: PlaybookKeyLanguage) -> String {
    language == .french ? key : stage[key] ?? header[key] ?? key
  }

  /// La version du format qu’écrit cette version d’Îlot.
  static let currentFormat = "playbook/1"

  // MARK: Les valeurs

  /// `porte: aucune`, `gate: none` : l’étape n’a pas de décision. Toute autre valeur garde la porte humaine.
  static func gate(_ value: String) -> GateKind {
    ["aucune", "none"].contains(Playbook.slug(value)) ? .none : .human
  }

  static func noGate(in language: PlaybookKeyLanguage) -> String {
    language == .french ? "aucune" : "none"
  }

  /// `voie: courte`, `lane: short`.
  static func isShortLane(_ value: String) -> Bool {
    ["courte", "short"].contains(Playbook.slug(value))
  }

  static func shortLane(in language: PlaybookKeyLanguage) -> String {
    language == .french ? "courte" : "short"
  }

  /// « lecture », « read », « engage de l’argent », « spends money »… ; `nil` pour une étiquette inconnue.
  static func access(label: String) -> ToolAccess? {
    if let access = ToolAccess(text: label) { return access }
    let english: [String: ToolAccess] = ["read": .read, "write": .write, "spends-money": .spendsMoney]
    return english[Playbook.slug(label)]
  }

  static func access(_ access: ToolAccess, in language: PlaybookKeyLanguage) -> String {
    guard language == .english else { return PlaybookText.toolAccess(access) }
    switch access {
    case .read: return "read"
    case .write: return "write"
    case .spendsMoney: return "spends money"
    }
  }

  /// « facultatif », « optional ».
  static func isOptional(label: String) -> Bool {
    ["facultatif", "optional"].contains(Playbook.slug(label))
  }

  static func optional(in language: PlaybookKeyLanguage) -> String {
    language == .french ? "facultatif" : "optional"
  }

  /// « via fal.ai » : le fournisseur d’un outil, même mot dans les deux langues.
  static let viaPrefix = "via "

  /// « pour vectoriser », « to execute », « for planning » : à quoi sert l’outil.
  static func purposePrefix(in language: PlaybookKeyLanguage) -> String {
    language == .french ? "pour " : "to "
  }

  static let purposePrefixes = ["pour ", "to ", "for "]

  /// Le texte d’une étiquette qui commence par l’un des préfixes, sans lui ; `nil` sinon, ou s’il ne reste rien.
  static func value(of label: String, after prefixes: [String]) -> String? {
    guard let prefix = prefixes.first(where: { label.lowercased().hasPrefix($0) }) else { return nil }
    let rest = label.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
    return rest.isEmpty ? nil : rest
  }

  /// Marque un verdict, autre que le premier, qui fait aussi avancer l’étape : « (suite) », « (advances) ».
  static func advancesMarker(in language: PlaybookKeyLanguage) -> String {
    language == .french ? "(suite)" : "(advances)"
  }

  static let advancesMarkers = ["(suite)", "(advances)"]
}

extension Playbook {
  /// « context7 (lecture), Régie publicitaire (engage de l’argent, facultatif), carnet » : un nom, puis des étiquettes
  /// facultatives entre parenthèses, dans l’une ou l’autre langue. Une étiquette inconnue n’en est pas une : la
  /// parenthèse entière reste dans le nom, tel qu’écrit.
  static func tools(_ value: String) -> [StageTool] {
    items(value).map { item in
      if item.hasSuffix(")"), let open = item.lastIndex(of: "(") {
        let name = item[..<open].trimmingCharacters(in: .whitespaces)
        let labels = item[item.index(after: open)..<item.index(before: item.endIndex)].split(separator: ",")
          .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let accesses = labels.compactMap { PlaybookKeys.access(label: $0) }
        let optional = labels.contains { PlaybookKeys.isOptional(label: $0) }
        let providers = labels.compactMap { PlaybookKeys.value(of: $0, after: [PlaybookKeys.viaPrefix]) }
        let purposes = labels.compactMap { PlaybookKeys.value(of: $0, after: PlaybookKeys.purposePrefixes) }
        let understood = labels.allSatisfy {
          PlaybookKeys.access(label: $0) != nil || PlaybookKeys.isOptional(label: $0)
            || PlaybookKeys.value(of: $0, after: [PlaybookKeys.viaPrefix] + PlaybookKeys.purposePrefixes) != nil
        }
        if !name.isEmpty, !labels.isEmpty, understood, accesses.count <= 1, providers.count <= 1, purposes.count <= 1 {
          return StageTool(name: name, access: accesses.first, optional: optional, provider: providers.first,
                           purpose: purposes.first)
        }
      }
      return StageTool(name: item)
    }
  }

  /// Les éléments d’une liste séparée par des virgules ou des retours à la ligne. Une virgule entre parenthèses ne
  /// sépare pas ; une parenthèse jamais fermée ne garde rien : la fin de la liste est alors coupée à chaque virgule.
  static func items(_ value: String) -> [String] {
    var items: [String] = []
    var current = ""
    var depth = 0
    for character in value {
      if character == "(" { depth += 1 }
      if character == ")" { depth = max(0, depth - 1) }
      if depth == 0, character == "," || character.isNewline {
        items.append(current)
        current = ""
      } else {
        current.append(character)
      }
    }
    if depth > 0 {
      items += current.split { $0 == "," || $0.isNewline }.map(String.init)
    } else {
      items.append(current)
    }
    return items.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
  }

  /// « Validé, Validé avec réserves (suite), À corriger » : le premier avance, ceux marqués « (suite) » ou
  /// « (advances) » aussi.
  static func verdicts(_ value: String) -> [Verdict] {
    let items = value.split { $0 == "," || $0.isNewline }
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
    let verdicts = items.compactMap { item -> Verdict? in
      let marker = PlaybookKeys.advancesMarkers.first { item.lowercased().hasSuffix($0) }
      let label = marker.map { String(item.dropLast($0.count)).trimmingCharacters(in: .whitespaces) } ?? item
      return label.isEmpty ? nil : Verdict(label: label, advances: marker != nil)
    }
    return Verdict.normalized(verdicts)
  }

  /// « Atelier Démo, La Ruche » : une liste simple, sans les éléments vides.
  static func names(_ value: String) -> [String] {
    value.split { $0 == "," || $0.isNewline }
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
  }
}
