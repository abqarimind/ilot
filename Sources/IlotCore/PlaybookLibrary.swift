import Foundation

/// Le dossier des playbooks : un fichier Markdown par playbook. Celui de départ est écrit s’il manque ; un fichier
/// ajouté (par exemple `cybersecurite.md`) devient un playbook de plus.
public struct PlaybookLibrary: Sendable {
  public let directory: URL

  public init(directory: URL) {
    self.directory = directory
  }

  /// Écrit les playbooks de départ absents ; ne touche jamais un fichier existant.
  public func installDefaults() {
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    for playbook in Playbook.defaults {
      let url = directory.appendingPathComponent(playbook.id + ".md")
      guard !FileManager.default.fileExists(atPath: url.path) else { continue }
      try? Data(playbook.markdown.utf8).write(to: url, options: .atomic)
    }
  }

  /// Ajoute un playbook fourni (un exemple) au dossier ; ne remplace jamais un fichier existant. Vrai s’il a été écrit.
  @discardableResult
  public func install(_ playbook: Playbook) -> Bool {
    let url = file(playbook.id)
    guard !FileManager.default.fileExists(atPath: url.path) else { return false }
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return (try? Data(playbook.markdown.utf8).write(to: url, options: .atomic)) != nil
  }

  /// Crée un playbook à partir du modèle et renvoie son fichier, à ouvrir pour l’écrire. `nil` si le titre est vide
  /// ou si un playbook porte déjà ce nom.
  public func create(title: String) -> URL? {
    let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
    let playbook = Playbook.template(title: title)
    guard !playbook.id.isEmpty, install(playbook) else { return nil }
    return file(playbook.id)
  }

  /// Le fichier d’un playbook dans le dossier.
  public func file(_ id: String) -> URL {
    directory.appendingPathComponent(id + ".md")
  }

  /// Les playbooks lisibles : celui de départ d’abord, puis les autres par titre. Un fichier de départ illisible est
  /// remplacé par sa version intégrée, pour que l’Atelier garde toujours sa base.
  public func load() -> [Playbook] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
    var loaded: [String: Playbook] = [:]
    for name in names where name.hasSuffix(".md") {
      let id = String(name.dropLast(3))
      guard let text = try? String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8),
            let playbook = Playbook.parse(markdown: text, id: id) else { continue }
      loaded[id] = playbook
    }
    let defaults = Playbook.defaults.map { loaded[$0.id] ?? $0 }
    let others = loaded.values.filter { item in !Playbook.defaults.contains { $0.id == item.id } }
      .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    return defaults + others
  }
}
