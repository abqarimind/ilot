import Foundation
import IlotCore

/// L’affiche d’un playbook : calculée par IlotCore ; les logos sont cherchés sur le disque hors de l’acteur principal,
/// dans `logos/` de la base, puis dans celui du paquet installé.
extension AtelierController {
  func showPoster(_ id: String) {
    guard let playbook = state.playbooks.first(where: { $0.id == id }) else { return }
    let poster = PlaybookPoster(playbook: playbook)
    let folder = playbooksFolder
    let base = base.current
    let names = poster.groups.flatMap { [$0.name] + $0.members.map(\.name) }
    Task {
      let logos = await Task.detached { Self.logos(for: names, playbook: id, folder: folder, base: base) }.value
      state.poster = PosterRequest(id: id, poster: poster, logos: logos)
      presentAtelier?()
    }
  }

  nonisolated private static func logos(for names: [String], playbook id: String, folder: URL,
                                        base: CompanyBase?) -> [String: URL] {
    // Un paquet installé est un dossier : son PLAYBOOK.md n’est pas directement dans le dossier des playbooks.
    let file = PlaybookLibrary(directory: folder).location(of: id)
    let packageFolder = file.map { $0.deletingLastPathComponent() }
      .flatMap { $0.standardizedFileURL == folder.standardizedFileURL ? nil : $0 }
    let shelf = LogoShelf(base: base, playbookFolder: packageFolder)
    var found: [String: URL] = [:]
    for name in names {
      if let url = shelf.file(for: name) { found[Playbook.slug(name)] = url }
    }
    return found
  }
}
