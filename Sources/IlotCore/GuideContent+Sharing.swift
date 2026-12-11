import Foundation

/// Le sixième guide : partager un playbook en paquet `.plbk`, l’installer, le mettre à jour, l’exporter. Il dit la même chose que
/// `docs/playbooks.md`, avec des mots simples, et explique d’abord les idées sur lesquelles le paquet repose.
extension Guide {
  static let sharing = Guide(
    id: .sharing, title: "Partager un playbook", symbol: "shippingbox",
    summary: "Envoyer ta façon de travailler en un seul fichier, et installer celle d’un autre sans risque.",
    blocks: [
      .text("Un playbook peut voyager. Tu l’envoies en un seul fichier ; la personne qui le reçoit l’installe d’un double-clic, et elle obtient tes étapes, tes décisions, et les rôles et savoir-faire qui vont avec. Ce fichier s’appelle un paquet."),
      .heading("Les idées derrière"),
      .terms([
        GuideTerm("Le paquet", "Un dossier qui réunit un playbook et tout ce qu’il faut pour le suivre. Pour l’envoyer, Îlot le met dans un seul fichier qui finit par .plbk, comme une archive zip."),
        GuideTerm("Le poste", "La fiche d’un rôle confié à un agent : sa mission, ce qu’il ne fait jamais seul, les savoir-faire qu’il utilise. Une étape peut dire quel poste la prépare."),
        GuideTerm("La skill", "Un savoir-faire écrit, que l’agent sait appliquer : une consigne, parfois accompagnée de petits programmes. C’est le format des skills de Claude Code."),
        GuideTerm("Le connecteur", "Un accès à un outil extérieur, comme Figma ou une recherche web. Le paquet dit lesquels il demande, et pour quoi faire : lire, écrire ou dépenser."),
        GuideTerm("Les outils d’une étape", "Ce dont l’étape a besoin. Le Catalogue te dit si tu les as déjà."),
      ]),
      .tip("Le paquet ne réinvente rien : postes, skills et connecteurs gardent les formats ouverts que d’autres outils lisent déjà. Il ajoute ce qui manquait : l’ordre des étapes et la décision humaine qui ferme chacune."),
      .heading("Ce qu’il y a dedans"),
      .terms([
        GuideTerm(code: "PLAYBOOK.md", "Le playbook : son nom, sa version, ses auteurs, sa licence, les connecteurs qu’il demande, puis ses étapes."),
        GuideTerm(code: "postes/…/AGENTS.md", "Un fichier par poste."),
        GuideTerm(code: "skills/…/SKILL.md", "Un dossier par skill."),
        GuideTerm(code: "LICENCE", "Ce que tu as le droit d’en faire."),
      ]),
      .example(title: "PLAYBOOK.md", markdown: packageExample),
      .text("Dans un paquet, les mots-clés s’écrivent en anglais (files, exit, gate, role, tools…) pour qu’il voyage partout. Îlot lit aussi bien le français que l’anglais : tes playbooks écrits en français restent tels quels."),
      .heading("Installer un paquet"),
      .steps([
        "Double-clique sur le fichier .plbk. Ou bien ouvre Réglages › Playbooks, puis « Installer un paquet… ».",
        "Lis l’écran : d’où vient le fichier, ce qu’il apporte, et l’encadré de ce qui mérite ton attention.",
        "Une skill qui contient du code a sa propre case, décochée. Sans ta coche, elle arrive sans son code.",
        "Clique sur Installer. Le playbook rejoint ta liste et se choisit pour un projet comme les autres.",
      ]),
      .link(.settings(.playbooks)),
      .heading("Pourquoi tant de prudence"),
      .text("Un paquet est écrit par quelqu’un d’autre. Une consigne peut demander à un agent de dépenser, d’envoyer ou de lancer un programme. Alors Îlot te montre tout avant, et ne fait rien sans ton geste : il ne branche aucun connecteur, et ne copie rien dans Claude Code tout seul."),
      .terms([
        GuideTerm("Du code", "Une skill contient des programmes. Lis-les avant de cocher."),
        GuideTerm("Une dépense", "Un outil demandé peut coûter de l’argent."),
        GuideTerm("Des caractères invisibles", "Du texte caché dans une consigne : un piège classique."),
        GuideTerm("Un fichier manquant", "Le playbook cite un poste ou une skill absents du paquet."),
        GuideTerm("Des fichiers écartés", "Des fichiers qu’Îlot refuse de copier, par exemple un lien vers un autre dossier."),
      ]),
      .heading("Utiliser une skill dans Claude Code"),
      .text("Les skills d’un paquet installé restent rangées avec le playbook. Pour qu’un agent s’en serve, ouvre Réglages › Playbooks : sous le paquet, chaque skill a son bouton « \(PackageText.copyToClaude) ». Îlot n’écrase jamais une skill qui existe déjà."),
      .heading("Les mises à jour"),
      .text("Quand l’auteur publie une nouvelle version, rouvre le nouveau fichier : le bouton devient « \(PackageText.updateAction) ». Îlot a gardé une empreinte de chaque fichier à l’installation, une sorte de signature qui dit s’il a changé depuis. Il compare donc ta copie et la nouvelle version, fichier par fichier."),
      .terms([
        GuideTerm("Tu n’y avais pas touché", "La nouvelle version le remplace."),
        GuideTerm("Tu l’avais modifié, l’auteur non", "Ta version reste."),
        GuideTerm("Vous l’avez modifié tous les deux", "Ta version reste, et la nouvelle est posée à côté : « \(PackageText.showBoth) » te les fait comparer."),
      ]),
      .tip("Avant d’installer, tu peux tout lire sur l’écran : chaque étape, chaque poste, chaque skill. Si quelque chose t’inquiète, n’installe pas : rien n’a encore été copié."),
      .heading("Exporter"),
      .text("Ton playbook n’est pas enfermé dans Îlot. Dans Réglages › Playbooks, le menu « \(ExportText.menu) » l’écrit dans un format que d’autres outils savent lire."),
      .terms([
        GuideTerm("En paquet .plbk", "Le fichier à envoyer : une autre personne l’installe d’un double-clic."),
        GuideTerm("En plugin Claude Code", "Un dossier que Claude Code charge avec claude --plugin-dir : la méthode, une skill par étape, tes postes en agents."),
        GuideTerm("En paquet Agent Companies", "Le format ouvert des équipes d’agents : tes postes, tes skills, une tâche par étape."),
      ]),
      .text("Ces formats ne savent pas dire une porte : chaque étape exportée s’arrête et demande la décision. Rien n’est écrasé, et le code laissé de côté à l’installation ne repart pas."),
    ])

  /// Le début d’un `PLAYBOOK.md` de paquet, clés en anglais. Un test vérifie qu’Îlot sait le lire.
  static let packageExample = """
    # Podcast
    format: playbook/1
    description: Préparer, enregistrer et publier un épisode.
    version: 1.2.0
    authors: La Ruche
    license: MIT
    connectors: Notion MCP (write)

    ## Préparation
    role: producteur
    tools: Notion MCP
    files: conducteur.md
    exit: L’invité a validé les questions et la durée.
    prompt: Lis mes notes sur l’invité. Rédige conducteur.md :
      l’angle, dix questions, les relances.

    ## Montage
    files: montage.md
    exit: L’animateur a réécouté l’épisode en entier.
    prompt: Lis conducteur.md et la transcription. Liste dans montage.md
      les passages à couper, avec leur minutage.
    """
}
