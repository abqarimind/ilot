import Foundation

/// Lecture et écriture du Markdown d’un playbook (format dans `docs/playbooks.md`).
public extension Playbook {
  /// Lit un playbook ; `nil` sans titre ou sans étape.
  static func parse(markdown: String, id: String) -> Playbook? {
    var title: String?
    var source: String?
    var method: [String] = []
    var stages: [PlaybookStage] = []
    var current: [String: String] = [:]
    var currentTitle: String?
    var lastKey: String?

    func closeStage() {
      guard let stageTitle = currentTitle else { return }
      let files = (current["fichiers"] ?? "").split(separator: ",")
        .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
      let decider = current["décideur"]?.trimmingCharacters(in: .whitespacesAndNewlines)
      stages.append(PlaybookStage(id: slug(stageTitle), title: stageTitle, artifacts: files,
                                  exit: current["sortie"] ?? "", prompt: current["prompt"] ?? "",
                                  gate: slug(current["porte"] ?? "") == "aucune" ? .none : .human,
                                  decider: decider?.isEmpty == false ? decider : nil,
                                  verdicts: verdicts(current["verdicts"] ?? ""),
                                  inShortLane: slug(current["voie"] ?? "") == shortLane,
                                  tools: tools(current["outils"] ?? "")))
      current = [:]
      currentTitle = nil
      lastKey = nil
    }

    for raw in markdown.components(separatedBy: .newlines) {
      let line = raw.trimmingCharacters(in: .whitespaces)
      if line.hasPrefix("## ") {
        closeStage()
        currentTitle = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
      } else if line.hasPrefix("# ") {
        title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
      } else if line.isEmpty {
        continue
      } else if let colon = line.firstIndex(of: ":"),
                case let written = line[..<colon].lowercased().trimmingCharacters(in: .whitespaces),
                case let key = keyAliases[written] ?? written,
                keys.contains(key) {
        let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        if currentTitle == nil {
          if key == "source" { source = value }
        } else {
          current[key] = value
          lastKey = key
        }
      } else if currentTitle != nil, let lastKey {
        current[lastKey, default: ""] += "\n" + line
      } else if currentTitle == nil, title != nil {
        // Texte libre entre le titre et la première étape : la façon de travailler.
        method.append(line)
      }
    }
    closeStage()
    guard let title, !stages.isEmpty else { return nil }
    return Playbook(id: id, title: title, source: source,
                    method: method.isEmpty ? nil : method.joined(separator: "\n"), stages: stages)
  }

  var markdown: String {
    var lines = ["# " + title]
    if let source { lines.append("source: " + source) }
    if let method {
      lines.append("")
      lines.append(method)
    }
    for stage in stages {
      lines.append("")
      lines.append("## " + stage.title)
      // Les clés facultatives d’abord, et seulement si elles servent : une version d’Îlot qui ne les connaît pas
      // ignore une clé inconnue placée avant toute clé connue (après, elle la collerait à la valeur précédente).
      if stage.gate == .none { lines.append("porte: aucune") }
      if let decider = stage.decider { lines.append("décideur: " + decider.replacingOccurrences(of: "\n", with: "\n  ")) }
      if !stage.verdicts.isEmpty {
        let written = stage.verdicts.enumerated().map { index, verdict in
          verdict.label + (index > 0 && verdict.advances ? " " + Self.suiteMarker : "")
        }
        lines.append("verdicts: " + written.joined(separator: ", "))
      }
      if stage.inShortLane { lines.append("voie: " + Self.shortLane) }
      if !stage.tools.isEmpty { lines.append("outils: " + stage.tools.map(\.written).joined(separator: ", ")) }
      lines.append("fichiers: " + stage.artifacts.joined(separator: ", "))
      // Une étape sans porte n’a pas de décision : pas de « sortie: » vide.
      if !(stage.gate == .none && stage.exit.isEmpty) { lines.append("sortie: " + stage.exit) }
      lines.append("prompt: " + stage.prompt.replacingOccurrences(of: "\n", with: "\n  "))
    }
    return lines.joined(separator: "\n") + "\n"
  }
}

extension Playbook {
  /// Les clés reconnues ; `source` ne vaut qu’avant la première étape.
  static let keys: Set<String> = ["fichiers", "sortie", "prompt", "source", "porte", "décideur", "verdicts", "voie",
                                  "outils"]
  /// Une clé écrite sans accent vaut la clé accentuée.
  static let keyAliases = ["decideur": "décideur"]
  /// Marque un verdict, autre que le premier, qui fait aussi avancer l’étape.
  static let suiteMarker = "(suite)"
  /// La valeur de `voie:` qui garde une étape dans la voie courte.
  static let shortLane = "courte"

  /// « context7 (lecture), Régie publicitaire (engage de l’argent), carnet » : un nom, puis une étiquette facultative
  /// entre parenthèses. Une étiquette inconnue n’en est pas une : elle reste dans le nom, tel qu’écrit.
  static func tools(_ value: String) -> [StageTool] {
    value.split { $0 == "," || $0.isNewline }
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
      .map { item in
        if item.hasSuffix(")"), let open = item.lastIndex(of: "(") {
          let label = String(item[item.index(after: open)..<item.index(before: item.endIndex)])
          let name = item[..<open].trimmingCharacters(in: .whitespaces)
          if !name.isEmpty, let access = ToolAccess(text: label) { return StageTool(name: name, access: access) }
        }
        return StageTool(name: item)
      }
  }

  /// « Validé, Validé avec réserves (suite), À corriger » : le premier avance, ceux marqués « (suite) » aussi.
  static func verdicts(_ value: String) -> [Verdict] {
    let items = value.split { $0 == "," || $0.isNewline }
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
    let verdicts = items.compactMap { item -> Verdict? in
      let marked = item.lowercased().hasSuffix(suiteMarker)
      let label = marked ? String(item.dropLast(suiteMarker.count)).trimmingCharacters(in: .whitespaces) : item
      return label.isEmpty ? nil : Verdict(label: label, advances: marked)
    }
    return Verdict.normalized(verdicts)
  }
}
