import Foundation

/// Les trois premiers guides : prendre en main Îlot, lire l’îlot, comprendre les playbooks. Les textes disent la même
/// chose que le README et `docs/playbooks.md`, en plus court.
extension Guide {
  static let start = Guide(
    id: .start, title: "Bien démarrer", symbol: "flag",
    summary: "Ce que fait Îlot, et les trois gestes pour commencer.",
    blocks: [
      .text("Îlot sert quand plusieurs agents Claude Code travaillent pour toi en même temps. Il répond à une seule question : à qui est-ce le tour ? Quand un agent a fini, ou qu’il te pose une question, tu le sais tout de suite, et tu sais quoi faire ensuite."),
      .figure(.overview),
      .heading("Deux endroits"),
      .terms([
        GuideTerm("L’îlot", "Dans l’encoche de ton écran. Il s’ouvre quand une session t’attend, et se fait oublier le reste du temps."),
        GuideTerm("L’Atelier", "Cette fenêtre. Ta journée, tes projets, ta semaine, et l’étape où en est chaque projet."),
      ]),
      .heading("Trois gestes pour commencer"),
      .steps([
        "Installe les hooks de Claude Code, dans Réglages › Claude Code. C’est par eux qu’Îlot sait ce que font tes sessions.",
        "Démarre une séance : ⌘↩ dans l’Atelier, ou ⌃⌥S depuis n’importe quelle app. Pendant une séance, l’îlot t’annonce chaque session qui t’attend.",
        "Ouvre Projets. Îlot y retrouve tes projets d’après tes sessions. Dans la fiche de chacun, choisis son playbook.",
      ]),
      .link(.settings(.claudeCode)),
      .tip("Îlot n’a ni serveur ni compte. Ses résumés passent par ta propre commande claude, avec ton compte, comme le reste de ton travail dans Claude Code."),
    ])

  static let island = Guide(
    id: .island, title: "Lire l’îlot", symbol: "menubar.rectangle",
    summary: "Ce que te dit l’encoche, et comment reprendre une session d’un geste.",
    blocks: [
      .text("Au repos, l’îlot se confond avec l’encoche. Quand une session t’attend, il s’ouvre : il te dit laquelle, depuis combien de temps, et où elle en est."),
      .figure(.island),
      .heading("Ce que dit la pastille"),
      .terms([
        GuideTerm("Orange", "Une question t’est posée, ou une autorisation est demandée. L’agent est arrêté tant que tu ne réponds pas."),
        GuideTerm("Vert", "Terminé, à relire. L’agent a fini ce que tu lui avais demandé."),
        GuideTerm("Dérive", "Une session t’attend pendant que tu es dans une app qui n’est pas une app de travail. L’îlot te le rappelle, et la durée passe en orange."),
      ]),
      .heading("Le résumé"),
      .text("Objectif, Fait, Ensuite : trois lignes pour reprendre sans relire toute la conversation. « Ensuite » est le geste à faire maintenant."),
      .heading("Les gestes"),
      .terms([
        GuideTerm("Reprendre", "Ouvre la bonne session. Depuis n’importe où : ⌃⌥Espace."),
        GuideTerm("Reporter", "Met la session de côté. Elle revient après la durée choisie à la molette."),
        GuideTerm("Balayer à deux doigts", "Passe d’une session à l’autre quand plusieurs t’attendent."),
      ]),
      .tip("L’îlot ne veille que pendant une séance. Démarre-la pour qu’il t’annonce qui t’attend ; termine-la pour qu’il se taise."),
    ])

  static let playbooks = Guide(
    id: .playbooks, title: "Les playbooks", symbol: "list.bullet.rectangle",
    summary: "Ta façon de mener un type de projet, en étapes. L’agent prépare, tu décides.",
    blocks: [
      .text("Un playbook, c’est ta façon de mener un type de projet : une suite d’étapes, toujours les mêmes. Îlot s’en sert pour te dire où en est chaque projet, et ce qu’il y a à faire maintenant."),
      .heading("Comment se passe une étape"),
      .figure(.stageAnatomy),
      .terms([
        GuideTerm("Le prompt", "Ce que tu demandes à l’agent pendant l’étape. Îlot te le prépare, prêt à coller dans Claude Code."),
        GuideTerm("Le fichier", "Ce que l’étape produit. L’étape suivante le lit : l’agent reprend le travail sans que tu réexpliques tout."),
        GuideTerm("La décision de sortie", "Ce qu’une personne valide avant de passer à la suite. C’est la porte de l’étape."),
      ]),
      .heading("Un exemple : \(GuideSamples.playbook.title)"),
      .text("Îlot fournit un playbook de base, « \(GuideSamples.playbook.title) ». Chaque étape écrit son fichier, que l’étape d’après lit."),
      .figure(.stageList),
      .text("Ton métier n’est pas le développement ? Garde la même logique (cadrer, concevoir, produire, vérifier, livrer, suivre) et change les mots, les fichiers et les décisions. « Marque » et « Campagne » sont fournis en exemple."),
      .link(.settings(.playbooks)),
      .tip("Un playbook est un repère, pas une contrainte. Tu peux changer l’étape d’un projet à la main, à tout moment."),
    ])
}
