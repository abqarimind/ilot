import Foundation

/// Le tour d’un dossier de paquet : ce qui est prévu, ce qui est écarté. Le tour ne lit aucun contenu et ne suit
/// jamais un lien symbolique ; il s’arrête dès qu’un plafond est dépassé.
struct PackageScan {
  static let playbookFile = "PLAYBOOK.md"
  static let licenseNames: Set<String> = ["LICENCE", "LICENSE", "LICENCE.md", "LICENSE.md", "LICENCE.txt", "LICENSE.txt"]
  /// Des fichiers de réglage de Claude Code : jamais copiés, même dans une skill.
  static let configurationNames: Set<String> = ["settings.json", "settings.local.json", "hooks"]

  /// Un dossier de poste ou de skill retenu.
  struct Folder: Equatable {
    var slug: String
    /// Le chemin relatif du dossier, sans « / » final.
    var path: String
    var hasCode = false
    /// Les fichiers de la skill autres que `SKILL.md`.
    var files: [String] = []
  }

  private enum Kind {
    case file
    case directory
    case link
    case other
  }

  private struct Entry {
    var components: [String]
    var kind: Kind
    var executable: Bool

    var path: String { components.joined(separator: "/") }
    var name: String { components.last ?? "" }
  }

  private(set) var hasPlaybook = false
  private(set) var roles: [Folder] = []
  private(set) var skills: [Folder] = []
  /// Les chemins relatifs des modèles.
  private(set) var templates: [String] = []
  private(set) var licenseFile: String?
  /// Les chemins écartés ; un dossier finit par « / » et son contenu n’est pas détaillé.
  private(set) var rejected: [String] = []

  init(root: URL, limits: PlaybookPackage.Limits) throws(PackageReadError) {
    guard let values = try? root.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
          values.isDirectory == true, values.isSymbolicLink != true else { throw .notADirectory }
    var entries: [Entry] = []
    var bytes = 0
    try Self.walk(root, components: [], entries: &entries, bytes: &bytes, limits: limits)
    classify(entries)
  }

  /// Le parcours en profondeur, dans l’ordre alphabétique. Un lien est noté, jamais traversé.
  private static func walk(_ url: URL, components: [String], entries: inout [Entry], bytes: inout Int,
                           limits: PlaybookPackage.Limits) throws(PackageReadError) {
    let keys: [URLResourceKey] = [.isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey, .fileSizeKey]
    guard let children = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: keys)
    else { return }
    // Ce qu’Îlot range dans un paquet installé (`.ilot-install.json`, `.ilot-origine/`…) n’en fait pas partie : ni lu,
    // ni compté, ni signalé.
    for child in children.sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
    where !PackageLock.isReserved(child.lastPathComponent) {
      let values = try? child.resourceValues(forKeys: Set(keys))
      let kind: Kind = values?.isSymbolicLink == true ? .link
        : values?.isDirectory == true ? .directory
        : values?.isRegularFile == true ? .file : .other
      let path = components + [child.lastPathComponent]
      entries.append(Entry(components: path, kind: kind,
                           executable: kind == .file && FileManager.default.isExecutableFile(atPath: child.path)))
      guard entries.count <= limits.maxFiles else { throw .tooManyFiles(limit: limits.maxFiles) }
      if kind == .file {
        bytes += values?.fileSize ?? 0
        guard bytes <= limits.maxBytes else { throw .tooLarge(limit: limits.maxBytes) }
      }
      if kind == .directory {
        try walk(child, components: path, entries: &entries, bytes: &bytes, limits: limits)
      }
    }
  }

  private mutating func classify(_ entries: [Entry]) {
    let files = Set(entries.filter { $0.kind == .file }.map(\.path))
    var rejectedFolders: [String] = []
    for entry in entries {
      // Le contenu d’un dossier écarté n’est pas détaillé ; le fichier du Finder ne mérite pas d’être signalé.
      guard !rejectedFolders.contains(where: { entry.path.hasPrefix($0) }), entry.name != ".DS_Store" else { continue }
      guard !accept(entry, files: files) else { continue }
      if entry.kind == .directory {
        rejectedFolders.append(entry.path + "/")
        rejected.append(entry.path + "/")
      } else {
        rejected.append(entry.path)
      }
    }
    roles.sort { $0.slug < $1.slug }
    skills.sort { $0.slug < $1.slug }
  }

  /// Vrai si l’élément est prévu ; il est alors noté à sa place.
  private mutating func accept(_ entry: Entry, files: Set<String>) -> Bool {
    let parts = entry.components
    guard !entry.name.hasPrefix("."), entry.kind == .file || entry.kind == .directory else { return false }
    let isFile = entry.kind == .file
    switch (parts[0], parts.count) {
    case (Self.playbookFile, 1) where isFile:
      hasPlaybook = true
      return true
    case (let name, 1) where isFile && Self.licenseNames.contains(name) && licenseFile == nil:
      licenseFile = name
      return true
    case ("postes", 1), ("roles", 1), ("skills", 1), ("modeles", 1), ("templates", 1):
      return !isFile
    case ("postes", 2), ("roles", 2):
      guard !isFile, files.contains(entry.path + "/AGENTS.md"), !roles.contains(where: { $0.slug == entry.name })
      else { return false }
      roles.append(Folder(slug: entry.name, path: entry.path))
      return true
    case ("postes", 3), ("roles", 3):
      return isFile && entry.name == "AGENTS.md"
    case ("skills", 2):
      guard !isFile, files.contains(entry.path + "/SKILL.md") else { return false }
      skills.append(Folder(slug: entry.name, path: entry.path))
      return true
    case ("skills", _):
      return acceptInSkill(entry)
    case ("modeles", 2), ("templates", 2):
      guard isFile, entry.name.lowercased().hasSuffix(".md") else { return false }
      templates.append(entry.path)
      return true
    default:
      return false
    }
  }

  /// Un élément à l’intérieur d’une skill retenue : il voyage avec elle, sauf un fichier de réglage.
  private mutating func acceptInSkill(_ entry: Entry) -> Bool {
    let folder = entry.components.prefix(2).joined(separator: "/")
    guard let index = skills.firstIndex(where: { $0.path == folder }),
          !Self.configurationNames.contains(entry.name) else { return false }
    if entry.kind == .directory {
      if entry.name == "scripts" { skills[index].hasCode = true }
      return true
    }
    if entry.executable || PlaybookPackage.isScript(entry.name) { skills[index].hasCode = true }
    if !(entry.components.count == 3 && entry.name == "SKILL.md") { skills[index].files.append(entry.path) }
    return true
  }
}
