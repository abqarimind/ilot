import Foundation
import IlotCore

/// L’affiche d’un playbook, telle que la feuille la montre : calculée par IlotCore, avec les logos trouvés sur le
/// disque (hors de l’acteur principal) par le slug de chaque outil.
struct PosterRequest: Identifiable, Equatable {
  /// L’identifiant du playbook.
  let id: String
  let poster: PlaybookPoster
  /// Le fichier du logo de chaque outil, fournisseur ou modèle, par slug ; un outil absent montre ses initiales.
  let logos: [String: URL]
  /// Captures de revue : l’affiche s’ouvre au repos, sur ce survol, sans jouer l’explication.
  var review: PosterFocus?
}
