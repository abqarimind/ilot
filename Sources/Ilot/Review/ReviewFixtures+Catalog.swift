#if DEBUG
import Foundation
import IlotCore

/// Le catalogue inventé des captures de revue, à part des projets et du journal (`ReviewFixtures`).
extension ReviewFixtures {
  // MARK: Catalogue

  /// Un catalogue inventé, écrit comme les vraies fiches et lu par les vrais `parse` : une fiche à l’historique de
  /// trois avis, deux à revoir, des effets variés sur deux modèles, des rôles en commun (doublons), des étapes
  /// conseillées dans Développement et dans le playbook inventé « Édition ».
  static var catalog: Catalog {
    let entries = catalogEntries.compactMap { CatalogEntry.parse(markdown: $0.markdown, id: $0.id, origin: .bundled) }
    let models = catalogModels.compactMap { CatalogModel.parse(markdown: $0.markdown, id: $0.id) }
    return Catalog(entries: entries, models: models)
  }

  /// Le modèle choisi dans les scènes du catalogue.
  static let catalogModel = "modele-texte-x"

  /// « Je l’ai » posé sur Pinceau.
  static var catalogMarks: CatalogMarks {
    var marks = CatalogMarks()
    marks.mark("pinceau", as: .have, on: CatalogDay(iso: "2026-11-30")!)
    return marks
  }

  /// Ce qu’Îlot aurait vu installé : un serveur MCP, un plugin que le modèle remplace, un connecteur claude.ai.
  static let inventory = ["ardoise-mcp": "serveur MCP", "memo": "plugin", "loupe": "connecteur claude.ai"]

  private static func opinion(_ date: String, _ text: String, model: String? = nil, effect: String? = nil,
                              author: String = "Atelier Démo", why: String? = nil, notIf: String? = nil) -> String {
    var lines = ["## Pertinence", "date: " + date, "auteur: " + author]
    if let model, let effect { lines += ["modèle: " + model, "effet: " + effect] }
    if let why { lines.append("pourquoi: " + why) }
    if let notIf { lines.append("pas si: " + notIf) }
    return (lines + ["avis: " + text]).joined(separator: "\n")
  }

  private static let catalogModels: [(id: String, markdown: String)] = [
    ("modele-texte-x", """
    # Modèle Texte X
    éditeur: Éditeur inventé
    genre: texte et code
    arrivée: 2026-11-24
    changement: Tient un projet entier en mémoire de travail et suit seul ses tâches.
    domaines: pilotage, développement
    balises: suivi
    """),
    ("modele-texte-w", """
    # Modèle Texte W
    éditeur: Éditeur inventé
    genre: texte et code
    arrivée: 2026-08-02
    changement: Écrit du code plus sûr, mais oublie le contexte d’une session à l’autre.
    domaines: développement
    """),
    ("modele-image-z", """
    # Modèle Image Z
    éditeur: Studio inventé
    genre: image
    arrivée: 2026-11-10
    changement: Dessine une maquette lisible à partir d’une phrase.
    domaines: design et marque
    """),
  ]

  private static let claude = "Claude (à valider)"

  private static let catalogEntries: [(id: String, markdown: String)] = [
    ("ardoise-mcp", """
    # Ardoise MCP
    type: connecteur
    catégorie: pilotage
    résumé: Lit et met à jour les tableaux de suivi Ardoise depuis une session.
    lien: https://ardoise.example
    prix: gratuit avec limite
    montant: 12 € par mois au-delà de 3 tableaux
    relevé: 2026-11-20
    balises: macos, web, suivi
    éditeur: entreprise
    éditeur nom: Ardoise SAS
    open source: non
    statut: en perte de vitesse
    sensibilité: modèles modestes
    vérifié: 2026-11-26
    rôle: suivi-de-projet
    étapes conseillées: developpement/plan, edition-demo/impression
    détection: mcp:ardoise
    accès: écriture
    hébergement: distant
    compte: oui
    """ + "\n" + opinion("2026-06-12", "Indispensable dès qu’un projet dépasse trois personnes.") + "\n"
      + opinion("2026-09-03", "Toujours utile, mais la limite gratuite se fait sentir.") + "\n"
      + opinion("2026-11-26", "Le modèle tient le suivi dans un simple fichier ; Ardoise ne sert plus qu’à partager.",
                model: "modele-texte-x", effect: "moins utile",
                why: "Partage l’avancement avec un client qui ne lit pas le dépôt.",
                notIf: "Tu travailles seul : un fichier de suivi suffit.")),
    ("pinceau", """
    # Pinceau
    type: skill
    catégorie: design et marque
    résumé: Prépare des maquettes cohérentes avec la charte d’un projet.
    lien: https://pinceau.example
    prix: gratuit
    balises: maquette, figma
    éditeur: indépendant
    open source: oui
    licence: MIT
    statut: recommandé
    vérifié: 2026-11-15
    rôle: maquette
    étapes conseillées: developpement/design, developpement/build
    détection: skill:pinceau
    déclenchement: Quand tu demandes une maquette ou une déclinaison.
    """ + "\n" + opinion("2026-11-15", "Il confie le dessin au modèle et garde la charte : plus rapide qu’avant.",
                         model: "modele-image-z", effect: "transformé",
                         why: "Garde la charte du projet quand Claude dessine un écran.",
                         notIf: "Tu suis déjà un design system strict.")),
    ("calque", """
    # Calque
    type: skill
    catégorie: design et marque
    résumé: Décline une maquette en variantes pour le clair, le sombre et les petits écrans.
    lien: https://calque.example
    prix: gratuit
    balises: maquette, web
    éditeur: communauté
    open source: oui
    statut: à essayer
    vérifié: 2026-11-29
    rôle: maquette
    étapes conseillées: developpement/build
    détection: skill:calque
    """ + "\n" + opinion("2026-11-29", "Bonnes variantes, mais il refait ce que Pinceau fait déjà.", author: claude,
                         why: "Sort les variantes d’un écran en une seule demande.",
                         notIf: "Une seule apparence suffit au projet.")),
    ("boussole", """
    # Boussole
    type: plugin
    catégorie: pilotage
    résumé: Planifie les étapes d’un projet et rappelle la prochaine à chaque session.
    lien: https://boussole.example
    prix: payant
    montant: 9 € par mois
    relevé: 2026-10-01
    balises: suivi, planification
    éditeur: entreprise
    open source: non
    statut: recommandé
    vérifié: 2026-10-01
    rôle: suivi-de-projet
    étapes conseillées: *
    contenu: Deux skills et un hook de début de session.
    """ + "\n" + opinion("2026-10-01", "Le meilleur rappel d’étape que j’aie essayé.",
                         why: "Rappelle l’étape en cours au début de chaque session.",
                         notIf: "Îlot te suit déjà étape par étape.")),
    ("gabarit", """
    # Gabarit
    type: logiciel
    catégorie: design et marque
    résumé: Range les gabarits de pages et les exporte pour une session.
    lien: https://gabarit.example
    prix: gratuit avec limite
    montant: 5 € par mois
    relevé: 2026-10-20
    balises: maquette, web
    éditeur: entreprise
    open source: non
    statut: à essayer
    vérifié: 2026-10-20
    étapes conseillées: developpement/build, edition-demo/impression
    détection: app:com.exemple.Gabarit
    offre gratuite: Trois gabarits.
    """ + "\n" + opinion("2026-10-20", "Prometteur, l’export reste lent.", author: claude,
                         why: "Donne à Claude des gabarits de pages déjà validés.",
                         notIf: "Chaque page du projet est unique.")),
    ("trame", """
    # Trame
    type: skill
    catégorie: développement
    résumé: Relit une branche et propose les tests qui manquent.
    lien: https://trame.example
    prix: gratuit
    balises: revue, tests
    éditeur: communauté
    open source: oui
    licence: Apache-2.0
    statut: recommandé
    vérifié: 2026-11-28
    rôle: revue-de-code
    étapes conseillées: developpement/build, developpement/test
    détection: skill:trame
    """ + "\n" + opinion("2026-11-28", "Avec un modèle qui voit tout le projet, ses propositions tombent juste.",
                         model: "modele-texte-x", effect: "renforcé", author: claude,
                         why: "Propose les tests qui manquent avant la revue.",
                         notIf: "Ta branche a déjà une couverture solide.")),
    ("sonde", """
    # Sonde
    type: connecteur
    catégorie: développement
    résumé: Ouvre l’app dans un navigateur de test et rejoue un parcours.
    lien: https://sonde.example
    prix: gratuit
    balises: tests, web
    éditeur: communauté
    open source: oui
    statut: recommandé
    vérifié: 2026-11-18
    étapes conseillées: developpement/build, developpement/test
    détection: mcp:sonde
    accès: lecture
    hébergement: local
    compte: non
    """ + "\n" + opinion("2026-11-18", "Attrape les régressions d’affichage avant moi.",
                         why: "Vérifie un parcours dans un vrai navigateur, captures à l’appui.",
                         notIf: "Le projet n’a pas d’interface web.")),
    ("tamis", """
    # Tamis
    type: skill
    catégorie: développement
    résumé: Pose les questions qui fâchent avant d’écrire une ligne.
    lien: https://tamis.example
    prix: gratuit
    balises: planification
    éditeur: indépendant
    open source: oui
    statut: à essayer
    vérifié: 2026-11-21
    étapes conseillées: developpement/plan, developpement/build
    """ + "\n" + opinion("2026-11-21", "Utile quand la demande est floue.", author: claude,
                         why: "Fait préciser une demande floue avant que Claude ne code.",
                         notIf: "La demande tient déjà en une phrase claire.")),
    ("memo", """
    # Mémo
    type: plugin
    catégorie: pilotage
    résumé: Garde le contexte d’un projet d’une session à l’autre.
    lien: https://memo.example
    prix: gratuit
    balises: suivi, memoire
    éditeur: indépendant
    open source: oui
    statut: en perte de vitesse
    vérifié: 2026-11-27
    rôle: memoire
    étapes conseillées: developpement/build
    détection: plugin:memo
    contenu: Un hook de fin de session et une skill de reprise.
    """ + "\n" + opinion("2026-08-10", "Indispensable avec un modèle qui oublie tout.", model: "modele-texte-w",
                         effect: "renforcé") + "\n"
      + opinion("2026-11-27", "Le modèle garde lui-même le fil du projet.", model: "modele-texte-x",
                effect: "remplacé", why: "Reprend une session là où elle s’était arrêtée.")),
    ("loupe", """
    # Loupe
    type: connecteur
    catégorie: recherche et documentation
    résumé: Donne à Claude la documentation à jour d’une bibliothèque.
    lien: https://loupe.example
    prix: gratuit avec limite
    montant: 7 € par mois
    relevé: 2026-11-02
    balises: documentation
    éditeur: entreprise
    open source: non
    statut: recommandé
    vérifié: 2026-11-02
    étapes conseillées: *
    détection: claude-ai:loupe
    accès: lecture
    hébergement: distant
    compte: oui
    """ + "\n" + opinion("2026-11-02", "Évite les appels d’API d’une version périmée.",
                         why: "Évite le code écrit pour une version périmée.",
                         notIf: "Le projet n’utilise que la bibliothèque standard.")),
    ("fil-rouge", """
    # Fil rouge
    type: playbook
    catégorie: contenu
    résumé: Mène un article de l’idée à la publication en cinq étapes.
    lien: https://fil-rouge.example
    prix: gratuit
    balises: redaction, suivi
    éditeur: communauté
    open source: oui
    statut: à essayer
    vérifié: 2026-11-25
    étapes conseillées: edition-demo
    playbook: fil-rouge
    étapes: 5
    """ + "\n" + opinion("2026-11-25", "Le modèle tient seul le plan ; les étapes de relecture restent utiles.",
                         model: "modele-texte-x", effect: "remplacé en partie",
                         why: "Donne une relecture à chaque étape d’un texte long.")),
  ]
}
#endif
