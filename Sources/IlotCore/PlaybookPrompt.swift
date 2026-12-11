import Foundation

/// Le prompt à copier pour lancer une étape dans Claude Code.
public enum PlaybookPrompt {
  /// `lane` : la voie suivie (voir `ProjectCard.following`) ; en voie courte, l’agent va à l’essentiel.
  /// `memory` et `rhythm` : la base de l’entreprise et le rythme du projet. Une boucle, quand la base existe, invite
  /// l’agent à relire ses décisions et ses leçons : le chemin des dossiers seulement, jamais leur contenu.
  public static func text(project: String, playbook: Playbook, stage: PlaybookStage,
                          lane: PlaybookLane = .full, memory: CompanyBase? = nil, rhythm: LoopRhythm? = nil) -> String {
    var lines = ["Projet : \(project). Playbook \(playbook.title), étape « \(stage.title) »."]
    if let memory, rhythm != nil {
      lines.append("Ce projet tourne en boucle. Avant de commencer, relis dans ma base les décisions et les leçons "
        + "qui portent le nom « \(project) », sans les modifier : \(memory.decisions.path) et \(memory.lecons.path).")
    }
    if let method = playbook.method { lines.append("Ma façon de travailler : " + method) }
    if lane == .short { lines.append("Voie courte : va à l’essentiel, sans livrable intermédiaire.") }
    if !stage.prompt.isEmpty { lines.append(stage.prompt) }
    if !stage.tools.isEmpty {
      lines.append("Outils prévus pour cette étape : " + stage.tools.map(\.written).joined(separator: ", ")
        + ". N’en utilise pas d’autre sans me demander.")
      if stage.tools.contains(where: { $0.access == .spendsMoney }) {
        lines.append("Ne déclenche aucune action qui engage de l’argent sans mon accord explicite.")
      }
    }
    if let artifact = stage.artifacts.first {
      lines.append("Termine en écrivant \(artifact) à la racine du projet.")
    }
    // Une étape sans porte n’a pas de décision à préparer.
    if stage.gate == .human {
      if !stage.exit.isEmpty {
        lines.append("Décision de sortie à préparer pour \(stage.decider ?? "moi") : \(stage.exit)")
      }
      if !stage.verdicts.isEmpty {
        lines.append("Verdicts possibles : " + stage.verdicts.map(\.label).joined(separator: ", ") + ".")
      }
    }
    return lines.joined(separator: "\n")
  }

  /// Le prompt à donner à Claude Code pour écrire un nouveau playbook : l’agent interroge la personne sur son métier,
  /// puis écrit le fichier au bon format dans le dossier des playbooks.
  public static func authoring(directory: String, base: Playbook = .development) -> String {
    let template = Playbook.template(title: "Modèle")
    return """
    Aide-moi à écrire mon playbook pour Îlot : ma façon de mener un type de projet avec des agents, étape par étape.

    1. Pose-moi tes questions une à la fois : mon métier, le type de projet, ce que je livre, qui décide quoi, \
    ce qui rate le plus souvent.
    2. Propose 4 à 7 étapes dans l’ordre. Tu peux te calquer sur la base « \(base.title) » \
    (\(base.stages.map(\.title).joined(separator: " → "))), ou sur le modèle en sept cases commun à l’audit, au droit, \
    à la cybersécurité et à l’administratif (\(template.stages.map(\.title).joined(separator: " → "))), \
    et l’adapter à mon métier.
    3. Pour chaque étape, trois choses : le fichier qu’elle produit (la suivante le lit), la décision de sortie \
    qu’une personne nommée prend, et le prompt qui lance l’étape.
    4. Quand je suis d’accord, écris le fichier dans « \(directory) », nommé d’après le titre \
    (minuscules, sans accents, tirets, extension .md), exactement à ce format :

    # Titre du playbook
    source: qui a écrit cette méthode, ou un lien

    Deux ou trois phrases : ma façon de travailler, rappelée à l’agent à chaque étape.

    ## Titre de l’étape
    fichiers: nom-du-fichier.md
    sortie: La décision qui ferme l’étape, et qui la prend.
    prompt: Ce que l’agent doit faire, lire et écrire pendant l’étape.

    Sept clés facultatives, seulement si elles servent : place-les juste sous le titre de l’étape, avant « fichiers: ».
    décideur: la personne ou le rôle qui prend la décision de sortie.
    verdicts: Validé, Validé avec réserves (suite), À corriger, Refusé. Le premier fait avancer l’étape, \
    un autre marqué « (suite) » aussi ; les autres la laissent en place.
    porte: aucune, pour une étape qui n’a pas de décision humaine (par défaut, une personne décide). \
    Une telle étape n’a pas de « sortie: ».
    voie: courte, sur les étapes gardées quand le projet est petit (la voie courte).
    outils: context7 (lecture), figma-mcp-server (écriture), Régie publicitaire (engage de l’argent). \
    Les outils prévus à l’étape, séparés par des virgules ; l’étiquette entre parenthèses est facultative. \
    Pour un modèle, dis son fournisseur et son rôle : Recraft V3 (via fal.ai, pour vectoriser).
    geste: enchaîner, en parallèle, aiguiller, orchestrer ou confronter : comment les agents travaillent pendant l’étape.
    interventions: décider, orienter, payer, compte ou connexion, avec un libellé court entre parenthèses si utile \
    (payer (Crédits fal)) : ce que seule la personne fait pendant l’étape.

    Les noms de fichier ne doivent pas être ceux d’un autre playbook du dossier : Îlot devine l’étape d’un projet \
    d’après les fichiers présents dans son dossier.
    """
  }
}
