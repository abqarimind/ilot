import Foundation

/// Pourquoi une archive de paquet est refusée, ou n’a pas pu être fabriquée.
public enum PackageArchiveError: Error, Equatable, Sendable {
  /// Pas une archive zip lisible (ou pas de fichier du tout).
  case notAnArchive
  /// Un chemin absolu, ou qui remonte (`..`) : il écrirait hors du dossier.
  case unsafePath(String)
  /// Un lien symbolique : il pourrait désigner un fichier hors du paquet.
  case symbolicLink(String)
  /// Plus d’entrées que le plafond.
  case tooManyEntries(limit: Int)
  /// Plus d’octets, une fois ouverte, que le plafond.
  case tooLarge(limit: Int)
  /// Ni `PLAYBOOK.md` à la racine, ni un dossier unique.
  case noPackage
  /// `ditto` n’a pas pu ouvrir l’archive.
  case extractionFailed
  /// Fabriquer : un fichier porte déjà ce nom.
  case destinationExists
  /// Fabriquer : `ditto` a échoué.
  case creationFailed
  /// L’archive est ouverte, mais son dossier n’est pas un paquet.
  case package(PackageReadError)
}

/// L’archive `.plbk` d’un paquet : un zip ordinaire. On l’ouvre dans un dossier temporaire après avoir contrôlé chaque
/// entrée (aucun chemin qui sort, aucun lien, nombre et taille plafonnés), avec les outils de macOS (`zipinfo`, `ditto`).
public enum PackageArchive {
  /// Ce que donne une archive ouverte : le dossier du paquet et le paquet lu.
  public struct Opened: Sendable {
    public var root: URL
    public var package: PlaybookPackage

    public init(root: URL, package: PlaybookPackage) {
      self.root = root
      self.package = package
    }
  }

  /// Les ressources du Finder dans un zip : jamais du contenu.
  static let finderResources = "__MACOSX"

  /// Contrôle l’archive, l’ouvre dans `temporary` (créé s’il manque, à jeter ensuite) et rend le dossier du paquet :
  /// la racine de l’archive si `PLAYBOOK.md` y est (nommée d’après l’archive), sinon son unique dossier.
  public static func open(_ archive: URL, into temporary: URL,
                          limits: PlaybookPackage.Limits = .standard) throws(PackageArchiveError) -> URL {
    try check(archive, limits: limits)
    let name = archive.deletingPathExtension().lastPathComponent
    let target = temporary.appendingPathComponent(name.isEmpty ? "paquet" : name, isDirectory: true)
    guard !FileManager.default.fileExists(atPath: target.path),
          (try? FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)) != nil
    else { throw .extractionFailed }
    let extracted = run("/usr/bin/ditto", ["-x", "-k", "--norsrc", "--noextattr", "--noacl", archive.path, target.path])
    guard extracted.status == 0 else { throw .extractionFailed }
    try? FileManager.default.removeItem(at: target.appendingPathComponent(finderResources))
    // Contrôle redoublé sur le disque : aucun lien, quoi que l’archive ait annoncé.
    if let link = firstLink(in: target) { throw .symbolicLink(link) }
    return try packageRoot(in: target)
  }

  /// Ouvre l’archive, puis lit le paquet avec ses contrôles habituels (plafonds, fichiers écartés).
  public static func load(_ archive: URL, into temporary: URL,
                          limits: PlaybookPackage.Limits = .standard) throws(PackageArchiveError) -> Opened {
    let root = try open(archive, into: temporary, limits: limits)
    do {
      return Opened(root: root, package: try PlaybookPackage.read(directory: root, limits: limits))
    } catch {
      throw .package(error)
    }
  }

  /// Fabrique l’archive d’un dossier de paquet, le dossier compris (`--keepParent`). Ni `.DS_Store`, ni ressources
  /// macOS, ni lien symbolique ; un fichier existant n’est jamais écrasé.
  public static func create(from directory: URL, at archive: URL) throws(PackageArchiveError) {
    guard !FileManager.default.fileExists(atPath: archive.path) else { throw .destinationExists }
    let staging = FileManager.default.temporaryDirectory
      .appendingPathComponent("ilot-export-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: staging) }
    let copy = staging.appendingPathComponent(directory.lastPathComponent, isDirectory: true)
    guard stage(directory, into: copy),
          (try? FileManager.default.createDirectory(at: archive.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)) != nil
    else { throw .creationFailed }
    let result = run("/usr/bin/ditto", ["-c", "-k", "--keepParent", "--norsrc", "--noextattr", "--noacl", "--noqtn",
                                        copy.path, archive.path])
    guard result.status == 0 else { throw .creationFailed }
  }

  /// Un chemin d’archive qui écrirait hors du dossier : absolu, avec un lecteur (`C:`), ou avec un segment `..`. Les
  /// deux séparateurs comptent.
  public static func isUnsafe(_ path: String) -> Bool {
    if path.hasPrefix("/") || path.hasPrefix("\\") { return true }
    let parts = path.split(whereSeparator: { $0 == "/" || $0 == "\\" })
    if let first = parts.first, first.count == 2, first.last == ":" { return true }
    return parts.contains("..")
  }

  // MARK: Contrôle avant d’ouvrir

  /// Les noms (`zipinfo -1`) et les attributs (`zipinfo -s`, une ligne par entrée, dans le même ordre).
  private static func check(_ archive: URL, limits: PlaybookPackage.Limits) throws(PackageArchiveError) {
    let names = run("/usr/bin/zipinfo", ["-1", archive.path])
    let long = run("/usr/bin/zipinfo", ["-s", archive.path])
    guard names.status == 0, long.status == 0 else { throw .notAnArchive }
    let entries = names.output.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
      .filter { !$0.isEmpty }
    guard entries.count <= limits.maxFiles else { throw .tooManyEntries(limit: limits.maxFiles) }
    let attributes = listing(long.output)
    // Un nom qui contient un saut de ligne décale les deux listes : refusé plutôt que deviné.
    guard attributes.count == entries.count else { throw .notAnArchive }
    var bytes = 0
    for (name, attribute) in zip(entries, attributes) {
      if isUnsafe(name) { throw .unsafePath(name) }
      if attribute.isLink { throw .symbolicLink(name) }
      bytes += attribute.size
      guard bytes <= limits.maxBytes else { throw .tooLarge(limit: limits.maxBytes) }
    }
  }

  struct Attribute: Equatable {
    var isLink: Bool
    var size: Int
  }

  /// Les lignes d’entrée de `zipinfo -s` : « lrwxr-xr-x  3.0 unx  17 bx stor 26-Dec-07 21:50 nom ». L’en-tête
  /// (« Archive: », « Zip file size: ») et le total final sont laissés de côté.
  static func listing(_ output: String) -> [Attribute] {
    let lines = output.split(separator: "\n").map(String.init)
    return lines.compactMap { line -> Attribute? in
      guard !line.hasPrefix("Archive:"), !line.hasPrefix("Zip file size:") else { return nil }
      let fields = line.split(separator: " ", maxSplits: 8, omittingEmptySubsequences: true)
      guard fields.count == 9, let mode = fields.first, mode.count >= 7, let size = Int(fields[3]) else { return nil }
      return Attribute(isLink: mode.first == "l", size: size)
    }
  }

  // MARK: Après l’ouverture

  /// Le premier lien symbolique sous `folder`, en chemin relatif. Le parcours par chemins ne suit aucun lien.
  private static func firstLink(in folder: URL) -> String? {
    let manager = FileManager.default
    guard let walker = manager.enumerator(atPath: folder.path) else { return nil }
    for case let relative as String in walker {
      let type = (try? manager.attributesOfItem(atPath: folder.appendingPathComponent(relative).path))?[.type]
      if type as? FileAttributeType == .typeSymbolicLink { return relative }
    }
    return nil
  }

  /// `PLAYBOOK.md` à la racine, sinon le seul dossier visible (le `.DS_Store` du Finder ne compte pas).
  private static func packageRoot(in folder: URL) throws(PackageArchiveError) -> URL {
    if FileManager.default.fileExists(atPath: folder.appendingPathComponent(PackageScan.playbookFile).path) {
      return folder
    }
    let visible = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey]))
      ?? []).filter { !$0.lastPathComponent.hasPrefix(".") }
    guard visible.count == 1, let only = visible.first,
          (try? only.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else { throw .noPackage }
    return only
  }

  /// Copie les dossiers et les fichiers ordinaires de `source`, sans `.DS_Store` ni lien. Vrai si tout est copié.
  private static func stage(_ source: URL, into copy: URL) -> Bool {
    let manager = FileManager.default
    guard (try? manager.createDirectory(at: copy, withIntermediateDirectories: true)) != nil,
          let walker = manager.enumerator(atPath: source.path) else { return false }
    for case let relative as String in walker {
      let from = source.appendingPathComponent(relative)
      let destination = copy.appendingPathComponent(relative)
      let type = (try? manager.attributesOfItem(atPath: from.path))?[.type] as? FileAttributeType
      if from.lastPathComponent == ".DS_Store" { continue }
      if type == .typeDirectory {
        guard (try? manager.createDirectory(at: destination, withIntermediateDirectories: true)) != nil else { return false }
      } else if type == .typeRegular {
        guard (try? manager.copyItem(at: from, to: destination)) != nil else { return false }
      }
    }
    return true
  }

  /// Lance un outil de macOS et rend son code de sortie et sa sortie standard (l’erreur est jetée).
  static func run(_ tool: String, _ arguments: [String]) -> (status: Int32, output: String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = arguments
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    do {
      try process.run()
    } catch {
      return (-1, "")
    }
    // Lue avant d’attendre : une sortie longue remplirait le tuyau et bloquerait l’outil.
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return (process.terminationStatus, String(decoding: data, as: UTF8.self))
  }
}
