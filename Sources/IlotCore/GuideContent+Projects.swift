import Foundation

/// Les deux derniers guides : suivre un projet avec son playbook, puis écrire le sien.
extension Guide {
  static let projects = Guide(
    id: .projects, title: "Suivre un projet", symbol: "door.left.hand.open",
    summary: "L’anneau, la prochaine porte, et comment Îlot devine l’étape.",
    blocks: [
      .text("Chaque projet suit un playbook. Dans Projets, la vue Cycles montre un anneau par projet. Dans la fiche d’un projet, la prochaine porte te dit quoi faire maintenant."),
      .heading("L’anneau"),
      .figure(.ring),
      .text("Un arc par étape, dans le sens des aiguilles d’une montre. Les étapes faites sont grises, l’étape en cours est la plus sombre. Au centre, le cycle : un projet peut faire plusieurs fois le tour."),
      .heading("La prochaine porte"),
      .figure(.gate),
      .steps([
        "Copie le prompt, puis colle-le dans une session Claude Code ouverte dans le dossier du projet.",
        "L’agent travaille et écrit le fichier de l’étape.",
        "Relis, et prends la décision de sortie : c’est la porte.",
        "Clique sur « Porte franchie » : le projet passe à l’étape suivante. Après la dernière, « Nouveau cycle » le ramène au début.",
      ]),
      .heading("Comment Îlot devine l’étape"),
      .figure(.detection),
      .text("Îlot lit les noms de fichiers à la racine du projet, et dans ces sous-dossiers : "
        + PlaybookDetector.folders.joined(separator: ", ")
        + ". L’étape proposée est celle qui suit la dernière étape dont le fichier existe."),
      .tip("Tant que tu n’as rien choisi, l’étape porte la mention « proposé ». Dès que tu la choisis à la main dans la fiche, Îlot ne la change plus."),
      .link(.projects),
    ])

  static let writing = Guide(
    id: .writing, title: "Écrire ton playbook", symbol: "square.and.pencil",
    summary: "Trois façons de créer le tien, le format du fichier, et les conseils qui comptent.",
    blocks: [
      .text("Le meilleur playbook est celui de ton métier, avec tes mots : cybersécurité, comptabilité, juridique, recrutement… C’est un simple fichier texte, que tu fais évoluer quand tu veux."),
      .heading("Trois façons de le créer"),
      .terms([
        GuideTerm("L’écrire avec Claude", "Îlot copie un prompt. Colle-le dans Claude Code : il te pose ses questions une à la fois, propose les étapes, puis écrit le fichier au bon endroit."),
        GuideTerm("Partir du modèle", "Donne un nom et clique sur Créer. Îlot écrit le modèle en sept cases (cadrer, réunir les preuves, produire, décider, contrôler, approuver, tirer les leçons) et l’ouvre : il reste à le réécrire avec tes mots."),
        GuideTerm("À la main", "Tout fichier .md ajouté au dossier des playbooks devient un playbook."),
      ]),
      .link(.settings(.playbooks)),
      .heading("Le format"),
      .example(title: "cybersecurite.md", markdown: example),
      .terms([
        GuideTerm(code: "# Titre", "Le nom du playbook."),
        GuideTerm("Le texte sous le titre", "Ta façon de travailler, rappelée à l’agent à chaque étape."),
        GuideTerm(code: "## Étape", "Une étape. L’ordre du fichier est l’ordre des étapes."),
        GuideTerm(code: "fichiers:", "Les fichiers qui prouvent que l’étape est faite. Le premier est celui à produire."),
        GuideTerm(code: "sortie:", "La décision qui ferme l’étape, et qui la prend."),
        GuideTerm(code: "prompt:", "Ce que l’agent doit lire, faire et écrire."),
      ]),
      .heading("Les conseils qui comptent"),
      .terms([
        GuideTerm("4 à 7 étapes", "Moins, ce n’est plus un parcours. Plus, personne ne le suit."),
        GuideTerm("Une décision par étape", "Et quelqu’un pour la prendre : « Le client a validé… »."),
        GuideTerm("Un prompt qui dit quoi lire", "« Lis actifs.md, puis… » : c’est ce qui relie les étapes entre elles."),
        GuideTerm("Des noms de fichiers à toi", "Si deux playbooks produisent plan.md, Îlot ne sait plus lequel le projet suit."),
        GuideTerm("Ce que l’agent ne fait pas seul", "Publier, payer, envoyer : dis-le dans le prompt."),
      ]),
      .tip("Ton playbook est un fichier : tu peux le copier, l’envoyer à un collègue, ou le proposer à la galerie d’Îlot."),
      .link(.guide(.sharing)),
    ])

  /// Un playbook de deux étapes, tel qu’on l’écrit. Un test vérifie qu’Îlot sait le lire.
  static let example = """
    # Cybersécurité
    source: ton nom, ou un lien

    Deux ou trois phrases : ta façon de travailler, rappelée à l’agent à chaque étape.

    ## Cartographie
    fichiers: actifs.md
    sortie: Le responsable a validé la liste des actifs critiques.
    prompt: Liste les actifs du projet, puis classe-les par criticité dans actifs.md.

    ## Analyse des risques
    fichiers: risques.md
    sortie: Le responsable sécurité a accepté les risques qui restent.
    prompt: Lis actifs.md. Pour chaque actif critique, décris les menaces
      et leur gravité dans risques.md.
    """
}
