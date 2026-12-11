import Foundation

/// Le dossier des playbooks : un fichier Markdown par playbook, ou un dossier de paquet installé (`<id>/PLAYBOOK.md`,
/// voir `PackageInstaller`). Celui de départ est écrit s’il manque ; un fichier ajouté (par exemple `cybersecurite.md`)
/// devient un playbook de plus.
public struct PlaybookLibrary: Sendable {
  public let directory: URL

  public init(directory: URL) {
    self.directory = directory
  }

  /// Écrit les playbooks de départ absents ; ne touche jamais un fichier existant. Rend les identifiants écrits.
  @discardableResult
  public func installDefaults() -> [String] {
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var written: [String] = []
    for playbook in Playbook.defaults {
      let url = directory.appendingPathComponent(playbook.id + ".md")
      guard !FileManager.default.fileExists(atPath: url.path) else { continue }
      if (try? Data(playbook.markdown.utf8).write(to: url, options: .atomic)) != nil { written.append(playbook.id) }
    }
    return written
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

  /// Où se lit un playbook : son fichier `<id>.md`, sinon le `PLAYBOOK.md` de son dossier `<id>/` ; `nil` s’il n’existe
  /// ni l’un ni l’autre.
  public func location(of id: String) -> URL? {
    if FileManager.default.fileExists(atPath: file(id).path) { return file(id) }
    if let found = Self.playbookFile(in: directory.appendingPathComponent(id, isDirectory: true)) { return found }
    // Un dossier copié à la main garde son nom (« Mon paquet ») : son identifiant en est le slug.
    let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
    return names.lazy.filter { !$0.hasPrefix(".") && !$0.hasSuffix(".md") }
      .map { self.directory.appendingPathComponent($0, isDirectory: true) }
      .first { PlaybookPackage.id(of: $0) == id && Self.playbookFile(in: $0) != nil }
      .flatMap(Self.playbookFile(in:))
  }

  /// Les playbooks lisibles : celui de départ d’abord, puis les autres par titre. Un fichier `.md` est un playbook ; un
  /// dossier qui contient un `PLAYBOOK.md` aussi (un paquet installé), sous le nom du dossier. Un fichier l’emporte sur
  /// un dossier du même nom ; un dossier caché, un lien ou un texte illisible est ignoré. Un fichier de départ illisible
  /// est remplacé par sa version intégrée, pour que l’Atelier garde toujours sa base.
  public func load() -> [Playbook] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
    var loaded: [String: Playbook] = [:]
    for name in names where name.hasSuffix(".md") {
      let id = String(name.dropLast(3))
      guard let text = try? String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8),
            let playbook = Playbook.parse(markdown: text, id: id) else { continue }
      loaded[id] = playbook
    }
    for name in names where !name.hasPrefix(".") && !name.hasSuffix(".md") {
      let folder = directory.appendingPathComponent(name, isDirectory: true)
      let id = PlaybookPackage.id(of: folder)
      guard loaded[id] == nil, let url = Self.playbookFile(in: folder),
            let text = try? String(contentsOf: url, encoding: .utf8),
            let playbook = Playbook.parse(markdown: text, id: id) else { continue }
      loaded[id] = playbook
    }
    let defaults = Playbook.defaults.map { loaded[$0.id] ?? $0 }
    let others = loaded.values.filter { item in !Playbook.defaults.contains { $0.id == item.id } }
      .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    return defaults + others
  }

  /// Le `PLAYBOOK.md` d’un vrai dossier (pas un lien), s’il est un fichier ordinaire.
  private static func playbookFile(in folder: URL) -> URL? {
    let manager = FileManager.default
    guard (try? manager.attributesOfItem(atPath: folder.path))?[.type] as? FileAttributeType == .typeDirectory
    else { return nil }
    let url = folder.appendingPathComponent(PackageScan.playbookFile)
    guard (try? manager.attributesOfItem(atPath: url.path))?[.type] as? FileAttributeType == .typeRegular
    else { return nil }
    return url
  }
}
