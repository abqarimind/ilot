#if DEBUG
import Foundation
import IlotCore

/// Des paquets inventés pour l’écran d’installation : l’un déclenche chaque signal, l’autre aucun.
extension ReviewFixtures {
  /// « Atelier Fanal » : une skill à code, un connecteur qui engage de l’argent, un caractère invisible, des fichiers
  /// écartés, un poste cité mais absent ; Figma est déjà là, Exa manque, la régie est facultative.
  static var packageBusy: PlaybookPackage {
    var playbook = Playbook(id: "atelier-fanal", title: "Atelier Fanal", stages: [
      PlaybookStage(id: "ecoute", title: "Écoute", artifacts: ["fanal-ecoute.md"],
                    exit: "Le client a validé le compte rendu de l’écoute.", prompt: "Écoute."),
      PlaybookStage(id: "pistes", title: "Pistes", artifacts: ["fanal-pistes.md"],
                    exit: "Le client a choisi une piste parmi trois.", prompt: "Propose.", role: "directrice-artistique"),
      PlaybookStage(id: "charte", title: "Charte", artifacts: ["fanal-charte.md"],
                    exit: "La directrice artistique signe la charte.", prompt: "Écris la charte.", role: "typographe"),
      PlaybookStage(id: "declinaisons", title: "Déclinaisons", artifacts: ["fanal-declinaisons.md"], exit: "",
                    prompt: "Décline.", gate: .none, role: "redactrice"),
    ])
    playbook.description = "Une identité de marque en quatre étapes, de l’écoute du client à ses déclinaisons."
    playbook.version = "1.2.0"
    playbook.authors = ["Studio Brume"]
    playbook.license = "CC BY 4.0"
    playbook.connectors = [StageTool(name: "Figma MCP server", access: .write),
                           StageTool(name: "Exa MCP", access: .read),
                           StageTool(name: "Régie publicitaire", access: .spendsMoney, optional: true)]
    return PlaybookPackage(
      playbook: playbook,
      roles: [
        PackageRole(slug: "directrice-artistique", name: "Directrice artistique",
                    description: "Tient la direction visuelle de la marque.",
                    instructions: "Lis le compte rendu de l’écoute avant tout. Propose trois pistes, jamais une seule."),
        PackageRole(slug: "redactrice", name: "Rédactrice", description: "Écrit les textes de la marque.",
                    skills: ["revue-de-marque"], instructions: "Garde le ton de la charte."),
      ],
      skills: [
        PackageSkill(slug: "export-pdf", name: "Export PDF", description: "Assemble la charte en un PDF.", hasCode: true,
                     files: ["skills/export-pdf/gabarit.md", "skills/export-pdf/scripts/assembler.py"]),
        PackageSkill(slug: "revue-de-marque", name: "Revue de marque",
                     description: "Relit une pièce et dit son écart à la marque."),
      ],
      rejected: [".mcp.json", "hooks/"],
      brokenReferences: [.stageRole(stage: "Charte", role: "typographe")],
      documents: ["PLAYBOOK.md": "# Atelier Fanal", "postes/redactrice/AGENTS.md": "Garde le ton\u{200B} de la charte."])
  }

  /// « Lettre du jeudi » : rien à signaler, un seul connecteur, déjà là.
  static var packageCalm: PlaybookPackage {
    var playbook = Playbook(id: "lettre-du-jeudi", title: "Lettre du jeudi", stages: [
      PlaybookStage(id: "sujets", title: "Sujets", artifacts: ["lettre-sujets.md"],
                    exit: "La rédactrice en chef retient trois sujets.", prompt: "Propose."),
      PlaybookStage(id: "redaction", title: "Rédaction", artifacts: ["lettre-brouillon.md"],
                    exit: "La rédactrice en chef relit et valide.", prompt: "Écris.", role: "redacteur"),
      PlaybookStage(id: "envoi", title: "Envoi", artifacts: ["lettre-envoi.md"], exit: "", prompt: "Prépare.", gate: .none),
    ])
    playbook.description = "Une lettre d’information chaque semaine, du choix des sujets à l’envoi."
    playbook.version = "0.3.0"
    playbook.authors = ["La Ruche"]
    playbook.license = "MIT"
    playbook.connectors = [StageTool(name: "Notion", access: .read)]
    return PlaybookPackage(
      playbook: playbook,
      roles: [PackageRole(slug: "redacteur", name: "Rédacteur", description: "Écrit la lettre dans le ton de la maison.")],
      skills: [PackageSkill(slug: "relecture", name: "Relecture", description: "Relit une lettre avant l’envoi.")])
  }

  static let packageOrigin = PackageOrigin(agent: "Safari", host: "exemple.fr")
  /// Les clés de l’installation inventée : Figma et Notion sont déjà là.
  static let packageInstalled: Set<String> = ["figma", "notion"]
  static let packageRefusal = PackageText.archiveError(.unsafePath("../../.zshrc"))
}
#endif
