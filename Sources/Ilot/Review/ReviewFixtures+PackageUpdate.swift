#if DEBUG
import Foundation
import IlotCore

/// Des mises à jour inventées : « Atelier Fanal » passe de 1.2.0 à 1.3.0 ; « Lettre du jeudi » est déjà à jour.
extension ReviewFixtures {
  /// La version 1.3.0 d’« Atelier Fanal ».
  static var packageBusyNext: PlaybookPackage {
    var package = packageBusy
    package.playbook.version = "1.3.0"
    return package
  }

  /// Trois fichiers remplacés, un gardé, un à comparer, un ajouté, un retiré, et le script de « Export PDF » changé.
  static var packageUpdatePlan: PackageUpdatePlan {
    let folder = URL(fileURLWithPath: "/tmp/atelier-fanal", isDirectory: true)
    return PackageUpdatePlan(
      title: "Atelier Fanal", folder: folder, installedVersion: "1.2.0", offeredVersion: "1.3.0", outcome: .update,
      files: [
        .init(path: "PLAYBOOK.md", action: .replace),
        .init(path: "postes/directrice-artistique/AGENTS.md", action: .replace),
        .init(path: "postes/redactrice/AGENTS.md", action: .keepYours),
        .init(path: "skills/export-pdf/gabarit.md", action: .compare, skill: "export-pdf"),
        .init(path: "skills/export-pdf/scripts/assembler.py", action: .replace, skill: "export-pdf", isCode: true),
        .init(path: "skills/revue-de-marque/SKILL.md", action: .replace, skill: "revue-de-marque"),
        .init(path: "modeles/fanal-declinaisons.md", action: .add),
        .init(path: "modeles/fanal-affiche.md", action: .removedUpstream),
      ],
      codeSkills: ["export-pdf"])
  }

  static var packageUpToDatePlan: PackageUpdatePlan {
    PackageUpdatePlan(title: "Lettre du jeudi", folder: URL(fileURLWithPath: "/tmp/lettre-du-jeudi", isDirectory: true),
                      installedVersion: "0.3.0", offeredVersion: "0.3.0", outcome: .upToDate)
  }

  /// Les skills de « Lettre du jeudi », installé : « Relecture » déjà copiée dans Claude Code.
  static let packageSkills: [String: [InstalledSkill]] = [
    "lettre-du-jeudi": [
      InstalledSkill(slug: "relecture", name: "Relecture", description: "Relit une lettre avant l’envoi."),
      InstalledSkill(slug: "sommaire", name: "Sommaire", description: "Propose le sommaire de la semaine."),
    ],
  ]

  static let skillCopies: [SkillCopyKey: SkillCopyFeedback] = [
    SkillCopyKey(playbook: "lettre-du-jeudi", skill: "relecture"): SkillCopyFeedback(.success(())),
  ]

  /// « Édition », exporté en plugin Claude Code dans les Téléchargements d’une personne inventée.
  static var exportOutcome: ExportOutcome {
    let home = URL(fileURLWithPath: "/Users/delta", isDirectory: true)
    return ExportOutcome(playbook: "edition-demo", format: .claudePlugin,
                         result: .success(home.appendingPathComponent("Downloads/edition-demo")), home: home)
  }
}
#endif
