import Foundation

/// Les textes écrits dans un plugin Claude Code exporté : la skill de la méthode, une skill par étape, le commentaire
/// d’un poste, le README. En français, comme les playbooks qu’ils transportent.
extension ExportText {
  /// « la cheffe de projet » : un article en tête passe en minuscule ; un nom propre reste tel quel. Sans décideur,
  /// « la personne qui pilote le projet ».
  static func person(_ decider: String?) -> String {
    guard let decider = decider?.trimmingCharacters(in: .whitespacesAndNewlines), !decider.isEmpty else {
      return "la personne qui pilote le projet"
    }
    let articles = ["La ", "Le ", "Les ", "L’", "L'", "Un ", "Une "]
    guard articles.contains(where: decider.hasPrefix) else { return decider }
    return decider.prefix(1).lowercased() + decider.dropFirst()
  }

  /// La règle qui remplace les portes, que Claude Code ne sait pas dire.
  static func gateRule(_ decider: String?) -> String {
    "À chaque porte, arrête-toi et demande la décision à \(person(decider)) ; n’avance jamais seul."
  }

  /// « Suivre la méthode Marque : Diagnostic → Plateforme → Livraison, une décision humaine à chaque porte. »
  static func methodDescription(_ playbook: Playbook) -> String {
    let what = playbook.description.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      ?? playbook.stages.map(\.title).joined(separator: " → ") + ", une décision humaine à chaque porte."
    return "Suivre la méthode \(playbook.title) : \(what)"
  }

  /// La description de `plugin.json` quand le playbook n’en a pas.
  static func pluginDescription(_ playbook: Playbook) -> String {
    playbook.description ?? "La méthode « \(playbook.title) » en \(stageCount(playbook.stages.count)), exportée par Îlot."
  }

  static func stageCount(_ count: Int) -> String {
    count == 1 ? "1 étape" : "\(count) étapes"
  }

  /// Le corps de la skill de la méthode : le texte de méthode, la liste des étapes, la règle.
  static func methodBody(_ playbook: Playbook, plugin: String, stageSkills: [String]) -> String {
    var lines = ["# \(playbook.title)", ""]
    if let intro = playbook.method ?? playbook.description { lines += [intro, ""] }
    lines += ["## Les étapes", ""]
    for (index, stage) in playbook.stages.enumerated() {
      var line = "\(index + 1). **\(stage.title)**"
      if let role = stage.role { line += " (poste `\(role)`)" }
      line += " : produit " + files(stage.artifacts) + "."
      if stage.gate == .none {
        line += " Sans porte."
      } else if !stage.exit.isEmpty {
        line += " Décision : \(stage.exit)"
        if let decider = stage.decider { line += " (\(person(decider)))" }
      }
      if index < stageSkills.count { line += " Skill : `/\(plugin):\(stageSkills[index])`." }
      lines.append(line)
    }
    lines += ["", "## La règle des portes", "", gateRule(ExportMetadata.commonDecider(playbook))]
    return lines.joined(separator: "\n") + "\n"
  }

  /// La description d’une skill d’étape.
  static func stageDescription(_ playbook: Playbook, index: Int) -> String {
    let stage = playbook.stages[index]
    var text = "Étape \(index + 1) sur \(playbook.stages.count) de la méthode \(playbook.title) : \(stage.title)."
    if let file = stage.artifacts.first { text += " Produit \(file)" + (stage.gate == .none ? "." : ", puis s’arrête à la porte.") }
    return text
  }

  /// Le corps d’une skill d’étape : le prompt, le fichier à produire, la décision de sortie, l’arrêt à la porte.
  static func stageBody(_ playbook: Playbook, index: Int, plugin: String, next: String?) -> String {
    let stage = playbook.stages[index]
    var lines = ["# \(stage.title)", "",
                 "Étape \(index + 1) sur \(playbook.stages.count) de la méthode « \(playbook.title) »."]
    if let role = stage.role {
      lines.append("Ce travail revient au poste `\(role)` : confie-le à l’agent `\(PluginExport.agentName(role))` de ce plugin.")
    }
    lines += ["", "## Ce que tu fais", "", stage.prompt]
    if let method = playbook.method { lines += ["", "La façon de travailler : \(method)"] }
    if !stage.tools.isEmpty {
      lines += ["", "Outils prévus : " + stage.tools.map(\.written).joined(separator: ", ") + "."]
    }
    lines += ["", "## Ce que tu produis", ""]
    lines += stage.artifacts.enumerated().map { $0 == 0 ? "- `\($1)`, le fichier de l’étape" : "- `\($1)`" }
    if stage.gate == .none {
      lines += ["", "## Sans porte", "", "Cette étape n’a pas de décision : une fois le fichier écrit, l’étape suivante peut commencer."]
    } else {
      lines += ["", "## La décision de sortie", ""]
      if !stage.exit.isEmpty { lines.append(stage.exit) }
      if !stage.verdicts.isEmpty {
        lines.append("Verdicts possibles : " + stage.verdicts.map(\.label).joined(separator: ", ") + ".")
      }
      lines.append("Elle revient à \(person(stage.decider)).")
      lines += ["", "## À la porte", "",
                "Quand le fichier est prêt, arrête-toi. Montre-le et demande la décision à \(person(stage.decider)) ; "
                  + "n’avance jamais seul vers l’étape suivante."]
    }
    if let next { lines += ["", "Étape suivante : `/\(plugin):\(next)`."] }
    return lines.joined(separator: "\n") + "\n"
  }

  /// Le commentaire d’un sous-agent : d’où il vient, et les champs Agent Companies sans équivalent ici.
  static func agentComment(slug: String, title: String?, reportsTo: String?) -> String {
    var text = "Exporté par Îlot depuis postes/\(slug)/AGENTS.md."
    let extra = [title.map { "title « \($0) »" }, reportsTo.map { "reportsTo « \($0) »" }].compactMap { $0 }
    if !extra.isEmpty { text += " Sans équivalent dans un plugin : " + extra.joined(separator: ", ") + "." }
    // « -- » fermerait le commentaire trop tôt.
    return "<!-- " + text.replacingOccurrences(of: "--", with: "–") + " -->"
  }

  /// `a.md`, `b.md` et `c.md`.
  static func files(_ names: [String]) -> String {
    let quoted = names.map { "`\($0)`" }
    guard quoted.count > 1, let last = quoted.last else { return quoted.first ?? "son fichier" }
    return quoted.dropLast().joined(separator: ", ") + " et " + last
  }
}

extension ExportText {
  /// Le README d’un plugin exporté : ce qu’il est, d’où il vient, quoi brancher, comment l’essayer. Aucun chemin propre
  /// à la machine : les commandes partent du dossier qui contient le plugin.
  static func pluginReadme(_ package: PlaybookPackage, plugin: String, folder: String, stageSkills: [String]) -> String {
    let playbook = package.playbook
    var origin = "Ce plugin a été exporté par Îlot depuis le playbook « \(playbook.title) »"
    let facts = [playbook.version.map { "version \($0)" }, playbook.authors.isEmpty ? nil : "par " + playbook.authors.joined(separator: ", "),
                 playbook.license.map { "licence \($0)" }].compactMap { $0 }
    if !facts.isEmpty { origin += " (" + facts.joined(separator: ", ") + ")" }
    origin += ". Il porte la méthode, ses étapes et ses portes, pour la suivre dans Claude Code."
    var lines = ["# \(playbook.title) : plugin Claude Code", "", origin, "", "## Ce qu’il contient", "",
                 "- La skill `\(plugin)` : la méthode, ses \(stageCount(playbook.stages.count)) et la règle des portes. "
                   + "Claude Code la propose quand ta demande s’y rapporte.",
                 "- Une skill par étape, à appeler à la main : "
                   + stageSkills.map { "`/\(plugin):\($0)`" }.joined(separator: ", ") + "."]
    if !package.skills.isEmpty {
      lines.append("- Les skills du paquet, telles quelles : " + package.skills.map { "`\($0.slug)`" }.joined(separator: ", ") + ".")
    }
    if !package.roles.isEmpty {
      lines.append("- Les postes, en sous-agents : " + package.roles.map { "`\($0.slug)`" }.joined(separator: ", ") + ".")
    }
    lines += ["", "## Les portes", "",
              "Claude Code ne connaît pas les portes d’Îlot. Chaque skill d’étape s’arrête donc à la sienne et te demande "
                + "la décision. L’ordre des étapes, les décideurs et les verdicts restent écrits dans "
                + "`.claude-plugin/plugin.json`, sous `metadata.ilot`.", "",
              "## Les connecteurs à brancher toi-même", ""]
    if playbook.connectors.isEmpty {
      lines.append("Ce playbook ne demande aucun connecteur.")
    } else {
      lines += playbook.connectors.map { "- " + $0.written }
      lines += ["", "Aucun fichier `.mcp.json` n’est écrit : Îlot ne connaît pas leur configuration. Branche-les dans "
                  + "Claude Code comme d’habitude."]
    }
    lines += ["", "## L’essayer", "", "Depuis le dossier qui contient `\(folder)` :", "", "```bash",
              "claude plugin validate ./\(folder)", "claude --plugin-dir ./\(folder)", "```"]
    if let first = stageSkills.first { lines += ["", "Puis tape `/\(plugin):\(first)` pour commencer la première étape."] }
    return lines.joined(separator: "\n") + "\n"
  }
}
