import Foundation

/// Les textes écrits dans un paquet Agent Companies exporté.
extension ExportText {
  /// Le corps de `COMPANY.md` : la méthode, puis où trouver le projet et les tâches.
  static func companyBody(_ playbook: Playbook, project: String) -> String {
    var lines = ["# \(playbook.title)", ""]
    if let intro = playbook.method ?? playbook.description { lines += [intro, ""] }
    lines.append("Exporté par Îlot depuis le playbook « \(playbook.title) ». `projects/\(project)/PROJECT.md` en porte "
                   + "la méthode, et `tasks/` une tâche par étape, dans l’ordre. Les portes, que ce format ne sait pas "
                   + "dire, sont dans `metadata.ilot` : à chaque porte, une personne décide.")
    return lines.joined(separator: "\n") + "\n"
  }

  /// Le corps d’une tâche : le prompt de l’étape, puis ce que dit sa porte.
  static func taskBody(_ stage: PlaybookStage) -> String {
    var lines = [stage.prompt, ""]
    if stage.gate == .none {
      lines.append("Cette étape n’a pas de décision : une fois \(files(Array(stage.artifacts.prefix(1)))) écrit, "
                     + "l’étape suivante peut commencer.")
    } else {
      if !stage.exit.isEmpty { lines.append("Décision de sortie : \(stage.exit)") }
      lines.append("Quand le fichier est prêt, arrête-toi et demande la décision à \(person(stage.decider)) ; "
                     + "n’avance jamais seul.")
    }
    return lines.joined(separator: "\n") + "\n"
  }
}
