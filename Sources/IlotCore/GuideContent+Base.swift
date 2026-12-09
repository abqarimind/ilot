import Foundation

/// Le septième guide : ta base, le dossier à toi où Îlot écrit la mémoire de l’entreprise, et son historique git dit
/// simplement. Les boucles ont leur propre guide, « Tes boucles », juste après.
extension Guide {
  static let base = Guide(
    id: .base, title: "Ta base", symbol: "building.2",
    summary: "Un dossier à toi où Îlot écrit la mémoire de ton entreprise, avec l’historique de chaque changement.",
    blocks: [
      .text("Ta base est un dossier ordinaire, sur ton Mac, que tu choisis. Îlot y écrit en Markdown ce qui fait la mémoire de ton entreprise : tes playbooks, et chaque décision prise à une porte, avec son motif. Tu peux l’ouvrir, le lire, le corriger, le sauvegarder ou le partager avec un associé."),
      .heading("Pourquoi des fichiers à toi"),
      .text("Ce qu’Îlot sait de ton entreprise ne reste plus enfermé dans l’app. Un fichier Markdown se lit partout : dans le Finder, dans ton éditeur, et par tes agents. Montre ta base à Claude Code : il relit tes décisions et leurs motifs avant de se mettre au travail. Îlot, lui, n’envoie rien à aucun modèle."),
      .heading("Ce qu’il y a dedans"),
      .terms([
        GuideTerm(code: "LISEZ-MOI.md", "Ce qu’est ce dossier, écrit par Îlot à la création."),
        GuideTerm(code: "playbooks/", "Tes playbooks et les paquets que tu as installés."),
        GuideTerm(code: "skills/", "Tes savoir-faire : ce qu’un agent sait refaire seul, une skill par dossier."),
        GuideTerm(code: "logos/", "Les logos de tes outils et de tes modèles, que l’affiche des playbooks montre."),
        GuideTerm(code: "postes/", "Les fiches de poste de l’entreprise."),
        GuideTerm(code: "decisions/", "Un fichier par mois : chaque décision prise à une porte, avec son motif."),
        GuideTerm(code: "lecons/", "Un fichier par mois : ce que tu retiens de chaque fin de cycle."),
        GuideTerm(code: "rapports/", "Un fichier par jour : le rapport du matin."),
      ]),
      .example(title: "decisions/2026-12.md", markdown: decisionExample),
      .text("Le reste ne bouge pas : le journal brut, les séances, les fiches projet et tes réglages restent dans le coin d’Îlot, parce qu’ils sont propres à ce Mac."),
      .heading("L’historique, dit simplement"),
      .text("Ta base est aussi un dépôt git : un registre où chaque changement est noté, avec sa date et une phrase qui dit ce qui a changé. Tu peux revenir en arrière, et voir qui a écrit quoi, et quand."),
      .terms([
        GuideTerm("Un commit", "Un changement noté dans le registre, par exemple « Décision : La Ruche › Plateforme, Validé »."),
        GuideTerm("Ton travail en cours", "Îlot ne note que les fichiers qu’il vient d’écrire : ce que tu étais en train de modifier reste à toi."),
        GuideTerm("En pause", "Si le dépôt est en plein conflit ou en pleine fusion, Îlot écrit toujours ses fichiers, mais attend pour les noter."),
        GuideTerm("Sans git", "La base marche quand même, sans historique. Le volet Base te le dit."),
      ]),
      .tip("Îlot ne pousse jamais rien, ne tire jamais rien et ne change jamais de branche : rien ne quitte ton Mac. Partager ta base, avec git ou ton outil de sauvegarde, reste ton geste."),
      .heading("Choisir ta base"),
      .steps([
        "Ouvre Réglages › Base.",
        "Clique sur « \(BaseText.createInDocuments) », ou choisis un dossier à toi. Un dossier déjà rempli convient : Îlot n’y écrase rien, il ajoute seulement ce qui manque.",
        "Si tes playbooks sont encore chez Îlot, clique sur « \(BaseText.moveAction) ». Îlot les copie, vérifie qu’ils se relisent à l’identique, puis renomme l’ancien dossier. Rien n’est supprimé.",
      ]),
      .link(.settings(.base)),
      .text("Sans base, Îlot marche exactement comme avant. Choisir ou changer de base ne supprime jamais rien."),
    ])

  /// Le début d’un fichier de décisions, écrit par `DecisionLog` lui-même, avec des noms inventés.
  static var decisionExample: String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
    let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 10, minute: 42)) ?? Date()
    let entry = DecisionEntry(
      decision: GateDecision(playbook: "marque", stage: "plateforme", cycle: 2, verdict: "Validé", advanced: true,
                             reason: "Le territoire « artisan exigeant » tient sur les trois écrans.", date: date),
      project: "La Ruche", stage: "Plateforme", playbook: "Marque")
    return DecisionLog.title(for: date, calendar: calendar) + "\n\n" + DecisionLog.section(entry, calendar: calendar)
  }
}
