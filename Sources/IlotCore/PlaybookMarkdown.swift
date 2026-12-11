import Foundation

/// Lecture et écriture du Markdown d’un playbook (format dans `docs/playbooks.md`). Les clés se lisent en français ou
/// en anglais (voir `PlaybookKeys`), mélangées s’il le faut.
public extension Playbook {
  /// Lit un playbook ; `nil` sans titre ou sans étape.
  static func parse(markdown: String, id: String) -> Playbook? {
    var title: String?
    var header: [String: String] = [:]
    var method: [String] = []
    var stages: [PlaybookStage] = []
    var current: [String: String] = [:]
    var currentTitle: String?
    var lastKey: String?

    func closeStage() {
      guard let stageTitle = currentTitle else { return }
      stages.append(PlaybookStage(id: slug(stageTitle), title: stageTitle, artifacts: names(current["fichiers"] ?? ""),
                                  exit: current["sortie"] ?? "", prompt: current["prompt"] ?? "",
                                  gate: PlaybookKeys.gate(current["porte"] ?? ""),
                                  decider: current["décideur"]?.trimmingCharacters(in: .whitespacesAndNewlines),
                                  verdicts: verdicts(current["verdicts"] ?? ""),
                                  inShortLane: PlaybookKeys.isShortLane(current["voie"] ?? ""),
                                  tools: tools(current["outils"] ?? ""),
                                  role: current["poste"]?.trimmingCharacters(in: .whitespacesAndNewlines),
                                  pattern: current["geste"].flatMap(AgentPattern.init(written:)),
                                  interventions: HumanAct.list(current["interventions"] ?? "")))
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
                let key = PlaybookKeys.canonical(line[..<colon].lowercased().trimmingCharacters(in: .whitespaces),
                                                 inHeader: currentTitle == nil) {
        let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        if currentTitle == nil {
          if PlaybookKeys.header[key] != nil { header[key] = value }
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
    func text(_ key: String) -> String? { header[key].flatMap { $0.isEmpty ? nil : $0 } }
    return Playbook(id: id, title: title, source: header["source"],
                    method: method.isEmpty ? nil : method.joined(separator: "\n"), stages: stages,
                    formatVersion: text("format"), description: text("description"), version: text("version"),
                    authors: names(header["auteurs"] ?? ""), license: text("licence"),
                    connectors: tools(header["connecteurs"] ?? ""),
                    rhythm: header["rythme"].flatMap(LoopRhythm.parse))
  }

  /// Le Markdown avec les clés françaises : celui de la galerie et des playbooks créés dans les Réglages.
  var markdown: String {
    markdown(language: .french)
  }

  /// Le Markdown dans la langue demandée. En anglais, toutes les clés et les valeurs fermées sont écrites en anglais,
  /// et le fichier dit sa version du format.
  func markdown(language: PlaybookKeyLanguage) -> String {
    func key(_ name: String) -> String { PlaybookKeys.written(name, in: language) + ": " }
    var lines = ["# " + title]
    if let format = formatVersion ?? (language == .english ? PlaybookKeys.currentFormat : nil) {
      lines.append(key("format") + format)
    }
    if let source { lines.append(key("source") + source) }
    if let rhythm { lines.append(key("rythme") + rhythm.written(in: language)) }
    if let description { lines.append(key("description") + description) }
    if let version { lines.append(key("version") + version) }
    if !authors.isEmpty { lines.append(key("auteurs") + authors.joined(separator: ", ")) }
    if let license { lines.append(key("licence") + license) }
    if !connectors.isEmpty {
      lines.append(key("connecteurs") + connectors.map { $0.written(in: language) }.joined(separator: ", "))
    }
    if let method {
      lines.append("")
      lines.append(method)
    }
    for stage in stages {
      lines.append("")
      lines.append("## " + stage.title)
      // Les clés facultatives d’abord, et seulement si elles servent : une version d’Îlot qui ne les connaît pas
      // ignore une clé inconnue placée avant toute clé connue (après, elle la collerait à la valeur précédente).
      if let role = stage.role { lines.append(key("poste") + role) }
      if stage.gate == .none { lines.append(key("porte") + PlaybookKeys.noGate(in: language)) }
      if let pattern = stage.pattern { lines.append(key("geste") + pattern.written(in: language)) }
      if !stage.interventions.isEmpty {
        lines.append(key("interventions") + stage.interventions.map { $0.written(in: language) }.joined(separator: ", "))
      }
      if let decider = stage.decider { lines.append(key("décideur") + decider.replacingOccurrences(of: "\n", with: "\n  ")) }
      if !stage.verdicts.isEmpty {
        let written = stage.verdicts.enumerated().map { index, verdict in
          verdict.label + (index > 0 && verdict.advances ? " " + PlaybookKeys.advancesMarker(in: language) : "")
        }
        lines.append(key("verdicts") + written.joined(separator: ", "))
      }
      if stage.inShortLane { lines.append(key("voie") + PlaybookKeys.shortLane(in: language)) }
      if !stage.tools.isEmpty {
        lines.append(key("outils") + stage.tools.map { $0.written(in: language) }.joined(separator: ", "))
      }
      lines.append(key("fichiers") + stage.artifacts.joined(separator: ", "))
      // Une étape sans porte n’a pas de décision : pas de « sortie: » vide.
      if !(stage.gate == .none && stage.exit.isEmpty) { lines.append(key("sortie") + stage.exit) }
      lines.append(key("prompt") + stage.prompt.replacingOccurrences(of: "\n", with: "\n  "))
    }
    return lines.joined(separator: "\n") + "\n"
  }
}
