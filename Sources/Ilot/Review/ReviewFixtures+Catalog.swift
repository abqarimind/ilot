#if DEBUG
import Foundation
import IlotCore

/// Le catalogue inventé des captures de revue, à part des projets et du journal (`ReviewFixtures`).
extension ReviewFixtures {
  // MARK: Catalogue

  /// Un catalogue inventé, écrit comme les vraies fiches et lu par les vrais `parse` : une fiche à l’historique de
  /// trois avis, deux à revoir, des effets variés sur deux modèles.
  static var catalog: Catalog {
    let entries = catalogEntries.compactMap { CatalogEntry.parse(markdown: $0.markdown, id: $0.id, origin: .bundled) }
    let models = catalogModels.compactMap { CatalogModel.parse(markdown: $0.markdown, id: $0.id) }
    return Catalog(entries: entries, models: models)
  }

  private static func opinion(_ date: String, _ text: String, model: String? = nil, effect: String? = nil) -> String {
    var lines = ["## Pertinence", "date: " + date, "auteur: Atelier Démo"]
    if let model, let effect { lines += ["modèle: " + model, "effet: " + effect] }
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
    ("modele-image-z", """
    # Modèle Image Z
    éditeur: Studio inventé
    genre: image
    arrivée: 2026-11-10
    changement: Dessine une maquette lisible à partir d’une phrase.
    domaines: design et marque
    """),
  ]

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
    accès: écriture
    hébergement: distant
    compte: oui
    """ + "\n" + opinion("2026-06-12", "Indispensable dès qu’un projet dépasse trois personnes.") + "\n"
      + opinion("2026-09-03", "Toujours utile, mais la limite gratuite se fait sentir.") + "\n"
      + opinion("2026-11-26", "Le modèle tient le suivi dans un simple fichier ; Ardoise ne sert plus qu’à partager.",
                model: "modele-texte-x", effect: "moins utile")),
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
    déclenchement: Quand tu demandes une maquette ou une déclinaison.
    """ + "\n" + opinion("2026-11-15", "Il confie le dessin au modèle et garde la charte : plus rapide qu’avant.",
                         model: "modele-image-z", effect: "transformé")),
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
    contenu: Deux skills et un hook de début de session.
    """ + "\n" + opinion("2026-10-01", "Le meilleur rappel d’étape que j’aie essayé.")),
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
    offre gratuite: Trois gabarits.
    """ + "\n" + opinion("2026-10-20", "Prometteur, l’export reste lent.")),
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
    """ + "\n" + opinion("2026-11-28", "Avec un modèle qui voit tout le projet, ses propositions tombent juste.",
                         model: "modele-texte-x", effect: "renforcé")),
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
    playbook: fil-rouge
    étapes: 5
    """ + "\n" + opinion("2026-11-25", "Le modèle tient seul le plan ; les étapes de relecture restent utiles.",
                         model: "modele-texte-x", effect: "remplacé en partie")),
  ]
}
#endif
