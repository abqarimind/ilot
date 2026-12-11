#if DEBUG
import Foundation
import IlotCore

/// Les scènes de l’affiche d’un playbook. Les logos sont des marques : le dépôt n’en contient aucun. Pour les voir sur
/// les captures, `ILOT_SNAPSHOT_LOGOS=<dossier>` désigne un dossier de logos nommés d’après leur slug ; sans lui,
/// l’affiche montre les initiales.
extension ReviewSnapshots {
  static func preparePoster(_ scene: Scene, state: AtelierState) {
    let markdown = scene == .posterWide ? ReviewFixtures.widePosterPlaybook : ReviewFixtures.posterPlaybook
    guard let playbook = Playbook.parse(markdown: markdown, id: "identite-visuelle") else { return }
    let poster = PlaybookPoster(playbook: playbook)
    var logos: [String: URL] = [:]
    if let folder = ProcessInfo.processInfo.environment["ILOT_SNAPSHOT_LOGOS"] {
      let shelf = LogoShelf(folders: [URL(fileURLWithPath: folder, isDirectory: true)])
      for name in poster.groups.flatMap({ [$0.name] + $0.members.map(\.name) }) {
        if let url = shelf.file(for: name) { logos[Playbook.slug(name)] = url }
      }
    }
    var focus = PosterFocus()
    if scene == .posterStage { focus.hoveredStage = 2 }
    state.poster = PosterRequest(id: playbook.id, poster: poster, logos: logos, review: focus)
  }
}

extension ReviewFixtures {
  /// Un playbook inventé, à l’image de la maquette : sept étapes, deux fournisseurs, des interventions de chaque sorte.
  static let posterPlaybook = """
    # Identité visuelle
    description: Un logo, ses icônes et sa palette, vectorisés et prêts à livrer. Tu donnes l’intention et la patte ; les agents font le reste.
    version: 1.0
    auteurs: Atelier Fanal

    ## Inspirations
    porte: aucune
    geste: en parallèle
    interventions: orienter (Ton intention)
    outils: Rebrand (lecture), Fable 5.2 (via Claude, pour planifier)
    fichiers: inspirations.md
    prompt: Cherche des références.

    ## Pistes de logo
    geste: confronter
    interventions: décider (Tu choisis)
    outils: Nano Banana Pro (via fal.ai, pour générer), Opus 5.5 (via Claude, pour exécuter)
    fichiers: pistes.md
    sortie: Une piste est choisie parmi douze propositions critiquées.
    prompt: Propose et critique.

    ## Vectorisation
    porte: aucune
    geste: enchaîner
    interventions: connexion (Clé fal), payer (Crédits fal)
    outils: Recraft V3 (via fal.ai, pour vectoriser, engage de l’argent)
    fichiers: logo.svg
    prompt: Vectorise.

    ## Icônes
    porte: aucune
    geste: enchaîner
    outils: Nano Banana Pro (via fal.ai, pour générer), Recraft V3 (via fal.ai, pour vectoriser)
    fichiers: icones.svg
    prompt: Dessine les icônes.

    ## Palette et typo
    porte: aucune
    geste: aiguiller
    interventions: orienter (Ta patte)
    outils: Fable 5.2 (via Claude, pour planifier)
    fichiers: palette.md
    prompt: Choisis la voie.

    ## Compositions
    porte: aucune
    geste: orchestrer
    interventions: compte (Compte Canva)
    outils: Opus 5.5 (via Claude, pour exécuter), Canva (écriture), Nano Banana Pro (via fal.ai, pour générer)
    fichiers: planche.md
    prompt: Compose la planche.

    ## Revue de marque
    geste: confronter
    interventions: décider (Tu valides)
    outils: Rebrand (lecture), Opus 5.5 (via Claude, pour exécuter)
    fichiers: revue.md
    sortie: La marque est validée, comparée à des identités voisines.
    prompt: Confronte la planche.
    """
}
#endif
