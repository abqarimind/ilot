import Foundation

/// L’export au format Agent Companies (`schema: agentcompanies/v1`), calculé sans toucher au disque.
///
/// ```text
/// marque/
/// ├── COMPANY.md                          la racine : qui, quoi, metadata.ilot (portes et ordre), la méthode
/// ├── agents/directrice-artistique/AGENTS.md   les postes, tels quels
/// ├── skills/revue-de-marque/SKILL.md     les skills, telles quelles
/// ├── projects/marque/PROJECT.md          la méthode
/// └── tasks/01-diagnostic/TASK.md         une tâche par étape, assignée à son poste
/// ```
///
/// Ni chemin propre à la machine, ni secret, ni configuration d’exécution.
enum AgentCompaniesExport {
  static let schema = "agentcompanies/v1"

  /// Les fichiers du paquet Agent Companies d’un paquet propre (voir `PlaybookLibrary.export`).
  static func files(_ package: PlaybookPackage) -> [String: ExportFile] {
    let playbook = package.playbook
    let slug = ExportMetadata.name(of: playbook)
    var company: [(String, ExportValue)] = [
      ("schema", .text(schema)), ("kind", .text("company")), ("slug", .text(slug)), ("name", .text(playbook.title)),
      ("description", .text(ExportText.pluginDescription(playbook))),
    ]
    if let version = playbook.version { company.append(("version", .text(version))) }
    if let license = playbook.license { company.append(("license", .text(license))) }
    if !playbook.authors.isEmpty { company.append(("authors", .list(playbook.authors.map(ExportValue.text)))) }
    company.append(("metadata", .map(["ilot": ExportMetadata.ilot(playbook)])))

    var files: [String: ExportFile] = [
      "COMPANY.md": .text(ExportYAML.header(company) + "\n" + ExportText.companyBody(playbook, project: slug)),
      "projects/\(slug)/PROJECT.md": .text(
        ExportYAML.header([("kind", .text("project")), ("slug", .text(slug)), ("name", .text(playbook.title)),
                           ("description", .text(ExportText.methodDescription(playbook)))])
          + "\n" + ExportText.methodBody(playbook, plugin: slug, stageSkills: [])),
    ]
    for (index, stage) in playbook.stages.enumerated() {
      let short = ExportMetadata.shortSlug(Playbook.slug(stage.title))
      let task = String(format: "%02d", index + 1) + (short.isEmpty ? "" : "-" + short)
      var fields: [(String, ExportValue)] = [
        ("kind", .text("task")), ("slug", .text(task)), ("name", .text(stage.title)),
        ("description", .text(ExportText.stageDescription(playbook, index: index))),
      ]
      if let role = stage.role { fields.append(("assignee", .text(PluginExport.agentName(role)))) }
      fields.append(("project", .text(slug)))
      fields.append(("metadata", .map(["ilot": ExportMetadata.stage(stage, order: index + 1)])))
      files["tasks/\(task)/TASK.md"] = .text(ExportYAML.header(fields) + "\n" + ExportText.taskBody(stage))
    }
    for role in package.roles {
      let source = ["postes", "roles"].map { "\($0)/\(role.slug)/AGENTS.md" }.first { package.documents[$0] != nil }
      if let source { files["agents/\(role.slug)/AGENTS.md"] = .copy(source) }
    }
    for skill in package.skills {
      files["skills/\(skill.slug)/SKILL.md"] = .copy("skills/\(skill.slug)/SKILL.md")
      for path in skill.files { files[path] = .copy(path) }
    }
    if let license = package.licenseFile { files[license] = .copy(license) }
    return files
  }
}
