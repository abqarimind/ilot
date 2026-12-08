import Foundation

/// L’export en plugin Claude Code, calculé sans toucher au disque : chemin relatif → fichier. Le dossier se charge avec
/// `claude --plugin-dir <dossier>`.
///
/// ```text
/// marque/
/// ├── .claude-plugin/plugin.json      le manifeste ; metadata.ilot garde l’ordre et les portes
/// ├── skills/marque/SKILL.md          la méthode, ses étapes et la règle des portes
/// ├── skills/marque-diagnostic/…      une skill par étape, à appeler à la main
/// ├── skills/revue-de-marque/…        les skills du paquet, telles quelles
/// ├── agents/directrice-artistique.md un sous-agent par poste
/// └── README.md
/// ```
///
/// Aucun `.mcp.json` : un connecteur est nommé dans le README, jamais configuré. Aucun hook, aucun réglage.
enum PluginExport {
  /// Les fichiers du plugin d’un paquet propre (voir `PlaybookLibrary.export`) ; `folder` est le nom de son dossier.
  static func files(_ package: PlaybookPackage, folder: String) -> [String: ExportFile] {
    let playbook = package.playbook
    let plugin = ExportMetadata.name(of: playbook)
    let packageSkills = Set(package.skills.map(\.slug))
    let method = packageSkills.contains(plugin) ? plugin + "-methode" : plugin
    let stageSkills = ExportMetadata.stageNames(playbook, taken: packageSkills.union([method]))

    var files: [String: ExportFile] = [
      ".claude-plugin/plugin.json": .text(manifest(playbook, name: plugin, stageSkills: stageSkills)),
      "README.md": .text(ExportText.pluginReadme(package, plugin: plugin, folder: folder, stageSkills: stageSkills)),
    ]
    files["skills/\(method)/SKILL.md"] = .text(
      ExportYAML.header([("name", .text(method)), ("description", .text(ExportText.methodDescription(playbook)))])
        + "\n" + ExportText.methodBody(playbook, plugin: plugin, stageSkills: stageSkills))
    for (index, name) in stageSkills.enumerated() {
      let next = index + 1 < stageSkills.count ? stageSkills[index + 1] : nil
      files["skills/\(name)/SKILL.md"] = .text(
        ExportYAML.header([("name", .text(name)),
                           ("description", .text(ExportText.stageDescription(playbook, index: index))),
                           ("disable-model-invocation", .flag(true))])
          + "\n" + ExportText.stageBody(playbook, index: index, plugin: plugin, next: next))
    }
    // Les skills du paquet, telles quelles : le paquet propre n’a déjà plus le code laissé de côté.
    for skill in package.skills {
      files["skills/\(skill.slug)/SKILL.md"] = .copy("skills/\(skill.slug)/SKILL.md")
      for path in skill.files { files[path] = .copy(path) }
    }
    for role in package.roles {
      let path = ["postes", "roles"].map { "\($0)/\(role.slug)/AGENTS.md" }.first { package.documents[$0] != nil }
      files["agents/\(agentName(role.slug)).md"] = .text(agent(role, document: path.flatMap { package.documents[$0] },
                                                                 plugin: plugin, pluginSkills: packageSkills))
    }
    return files
  }

  /// Le nom d’un sous-agent : le nom de dossier du poste en slug, donc jamais de « : ».
  static func agentName(_ slug: String) -> String {
    let name = Playbook.slug(slug)
    return name.isEmpty ? "poste" : name
  }

  /// `plugin.json`, clés triées, sans barre oblique échappée.
  static func manifest(_ playbook: Playbook, name: String, stageSkills: [String]) -> String {
    var fields: [String: ExportValue] = [
      "name": .text(name),
      "displayName": .text(playbook.title),
      "version": .text(playbook.version ?? "0.1.0"),
      "description": .text(ExportText.pluginDescription(playbook)),
      "keywords": .list(["playbook", "ilot"].map(ExportValue.text)),
      "metadata": .map(["ilot": ExportMetadata.ilot(playbook, skills: stageSkills)]),
    ]
    if let author = playbook.authors.first { fields["author"] = .map(["name": .text(author)]) }
    if let license = playbook.license { fields["license"] = .text(license) }
    if let source = playbook.source, source.hasPrefix("https://") || source.hasPrefix("http://") {
      fields["homepage"] = .text(source)
    }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    let data = (try? encoder.encode(ExportValue.map(fields))) ?? Data("{}".utf8)
    return String(decoding: data, as: UTF8.self) + "\n"
  }

  /// Un sous-agent : `name`, `description` (celle du poste, sinon son titre), `skills` ; un commentaire garde les
  /// champs Agent Companies sans équivalent ; puis les consignes du poste. Dans un plugin, Claude Code préfixe ses
  /// skills du nom du plugin : une skill du paquet s’écrit donc `<plugin>:<skill>`, les autres restent telles quelles.
  static func agent(_ role: PackageRole, document: String?, plugin: String = "", pluginSkills: Set<String> = []) -> String {
    let header = document.map(Frontmatter.parse)
    let description = role.description ?? role.title ?? role.name
    var fields: [(String, ExportValue)] = [("name", .text(agentName(role.slug))), ("description", .text(description))]
    if !role.skills.isEmpty {
      let names = role.skills.map { pluginSkills.contains($0) && !plugin.isEmpty ? "\(plugin):\($0)" : $0 }
      fields.append(("skills", .list(names.map(ExportValue.text))))
    }
    let comment = ExportText.agentComment(slug: role.slug, title: role.title, reportsTo: header?.text("reportsTo"))
    return ExportYAML.header(fields) + "\n" + comment + "\n\n" + role.instructions + "\n"
  }
}
