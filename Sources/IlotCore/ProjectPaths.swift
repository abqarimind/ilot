import Foundation

/// Règles de chemin des projets (spec E1) : dossiers ignorés, racine d’un projet, client proposé. Pur : l’accès au
/// disque (ce que contient `.git`) est passé en paramètre.
public enum ProjectPaths {
  /// Dossiers qui rangent des projets ou des clients ; comparés sans tenir compte de la casse.
  public static let containers: Set<String> = ["projet", "projets", "client", "clients", "travail", "dev", "github"]

  /// Dossiers qui sont eux-mêmes un groupe : tout ce qu’ils contiennent est « school », quelle que soit la profondeur.
  /// Comparés sans tenir compte de la casse.
  public static let groupFolders: Set<String> = ["school", "ecole", "école"]

  /// Le dossier de groupe qui contient la racine, avec son orthographe, s’il y en a un (la racine elle-même n’en est pas).
  public static func groupFolder(ofRoot root: String, home: String) -> String? {
    let root = canonical(root)
    let home = canonical(home)
    let relative = root.hasPrefix(home + "/") ? String(root.dropFirst(home.count + 1)) : root
    let components = relative.split(separator: "/").map(String.init)
    return components.dropLast().first { groupFolders.contains($0.lowercased()) }
  }

  /// Composants qui désignent un dossier temporaire, où qu’ils soient.
  private static let temporaryNames: Set<String> = ["tmp", "temp", "temporaire"]

  /// Dossiers synchronisés de `~/Library` : iCloud Drive et les fournisseurs de fichiers (Dropbox, Google Drive…).
  private static let cloudFolders: Set<String> = ["Mobile Documents", "CloudStorage"]

  /// Ce qu’un dossier contient sous le nom `.git`.
  public enum GitMarker: Equatable, Sendable {
    /// Un dépôt (dossier `.git`).
    case repository
    /// Un fichier `.git` et sa ligne `gitdir:` : copie de travail liée (`git worktree`) ou sous-module.
    case link(gitdir: String)
  }

  /// `/`, le dossier personnel, `~/Library/…` (sauf les dossiers synchronisés), les dossiers temporaires et les
  /// dossiers cachés du dossier personnel.
  public static func isIgnored(_ path: String, home: String) -> Bool {
    let path = canonical(path)
    let home = canonical(home)
    guard path.hasPrefix("/"), path != "/", path != home else { return true }
    // Sous le dossier personnel, seuls comptent ses propres sous-dossiers (un dossier personnel d’essai peut vivre
    // dans un dossier temporaire).
    if path.hasPrefix(home + "/") {
      let components = path.dropFirst(home.count + 1).split(separator: "/").map(String.init)
      if components.first == "Library" {
        // `~/Library/Mobile Documents/<conteneur>/…` et `~/Library/CloudStorage/<fournisseur>/…` : leurs
        // sous-dossiers sont des dossiers de l’utilisateur ; ces deux niveaux eux-mêmes, non.
        guard components.count >= 4, cloudFolders.contains(components[1]) else { return true }
      } else if components.first?.hasPrefix(".") == true {
        return true
      }
      return components.contains { temporaryNames.contains($0.lowercased()) }
    }
    for prefix in ["/tmp", "/var"] {
      if path == prefix || path.hasPrefix(prefix + "/") { return true }
    }
    let components = path.split(separator: "/").map(String.init)
    return components.contains { temporaryNames.contains($0.lowercased()) }
  }

  /// Racine du projet d’un dossier, `nil` pour un dossier ignoré ou un conteneur :
  /// - le premier ancêtre (le dossier compris) qui est un dépôt, sans remonter jusqu’à un conteneur ni au dossier
  ///   personnel ;
  /// - une copie de travail liée (`.git` est un fichier `gitdir: …/repo/.git/worktrees/<nom>`) appartient au dépôt
  ///   principal, même rangée dans un dossier caché ;
  /// - un dossier caché n’est jamais une racine : on remonte au-dessus (`.claude/worktrees/x`) ;
  /// - sans dépôt, le dossier lui-même, coupé avant son premier dossier caché.
  public static func root(of path: String, home: String, git: (String) -> GitMarker?) -> String? {
    let start = trimmed(path)
    guard start.hasPrefix("/"), !isContainer(start) else { return nil }
    var fallback: String? = visiblePart(of: start, home: home)
    if let candidate = fallback, isIgnored(candidate, home: home) || isContainer(candidate) { fallback = nil }
    let top = canonical(home)
    var folder = start
    while folder != "/", canonical(folder) != top, !isContainer(folder) {
      switch git(folder) {
      case .link(let gitdir):
        if let main = mainRepository(gitdir: gitdir, folder: folder),
           !isIgnored(main, home: home), !isContainer(main) {
          return main
        }
        // Sous-module, ou lien sans dépôt principal lisible : un dépôt à part entière.
        if isAcceptableRoot(folder, home: home) { return folder }
      case .repository:
        if isAcceptableRoot(folder, home: home) { return folder }
      case nil:
        break
      }
      let parent = (folder as NSString).deletingLastPathComponent
      guard parent != folder else { break }
      folder = parent
    }
    return fallback
  }

  /// Variante où seule compte la présence d’un dépôt.
  public static func root(of path: String, home: String, hasGit: (String) -> Bool) -> String? {
    root(of: path, home: home, git: { hasGit($0) ? .repository : nil })
  }

  /// La ligne `gitdir:` d’un fichier `.git`.
  public static func gitdir(fromGitFile contents: String) -> String? {
    for line in contents.split(whereSeparator: \.isNewline) where line.hasPrefix("gitdir:") {
      let value = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
      return value.isEmpty ? nil : value
    }
    return nil
  }

  /// Dépôt principal d’une copie de travail liée : `…/repo/.git/worktrees/<nom>` → `…/repo`. Un chemin relatif part
  /// du dossier. `nil` pour un autre lien (sous-module, dépôt nu).
  static func mainRepository(gitdir: String, folder: String) -> String? {
    let absolute = gitdir.hasPrefix("/") ? gitdir : (folder as NSString).appendingPathComponent(gitdir)
    let path = (absolute as NSString).standardizingPath
    guard let range = path.range(of: "/.git/worktrees/", options: .backwards) else { return nil }
    let main = String(path[..<range.lowerBound])
    return main.isEmpty ? nil : main
  }

  /// Le dossier de groupe (`school`) qui contient la racine, sinon le premier dossier après un conteneur (après une suite de conteneurs : `Travail/CLIENT/PIVOINE/app` →
  /// PIVOINE), s’il n’est pas la racine elle-même.
  public static func client(ofRoot root: String, home: String) -> String? {
    if let group = groupFolder(ofRoot: root, home: home) { return group }
    let root = canonical(root)
    let home = canonical(home)
    let relative = root.hasPrefix(home + "/") ? String(root.dropFirst(home.count + 1)) : root
    let components = relative.split(separator: "/").map(String.init)
    guard var index = components.firstIndex(where: { containers.contains($0.lowercased()) }) else { return nil }
    while index < components.count, containers.contains(components[index].lowercased()) { index += 1 }
    // Le dossier qui suit les conteneurs est le projet lui-même : client à préciser.
    return index < components.count - 1 ? components[index] : nil
  }

  /// Nom proposé : le dernier dossier.
  public static func name(ofRoot root: String) -> String {
    (trimmed(root) as NSString).lastPathComponent
  }

  /// Clé de regroupement des clients : « Mon Agence », « mon-agence » et « MON_AGENCE » sont le même client.
  public static func clientKey(_ client: String) -> String {
    client.lowercased().filter { $0.isLetter || $0.isNumber }
  }

  private static func isContainer(_ folder: String) -> Bool {
    containers.contains(name(ofRoot: folder).lowercased())
  }

  /// Ni ignoré ni caché : un dépôt qui peut être une racine.
  private static func isAcceptableRoot(_ folder: String, home: String) -> Bool {
    !isIgnored(folder, home: home) && visiblePart(of: folder, home: home) == trimmed(folder)
  }

  /// Le chemin coupé avant son premier dossier caché. Sous le dossier personnel, seule compte la partie qui le suit
  /// (un dossier personnel d’essai peut lui-même être caché).
  private static func visiblePart(of path: String, home: String) -> String {
    let path = trimmed(path)
    let canonicalPath = canonical(path)
    let canonicalHome = canonical(home)
    var kept = ""
    var relative = Substring(path)
    if canonicalPath.hasPrefix(canonicalHome + "/") {
      // `/private/tmp/…` et `/tmp/…` ne diffèrent qu’au début : la fin a la même longueur.
      let tail = canonicalPath.count - canonicalHome.count
      kept = String(path.dropLast(tail))
      relative = path.suffix(tail)
    }
    for component in relative.split(separator: "/") {
      if component.hasPrefix(".") { break }
      kept += "/" + component
    }
    return kept.isEmpty ? "/" : kept
  }

  /// `/private/tmp` et `/tmp` sont le même dossier (lien symbolique) : on compare sans `/private`.
  private static func canonical(_ path: String) -> String {
    let path = trimmed(path)
    for prefix in ["/private/tmp", "/private/var"] where path == prefix || path.hasPrefix(prefix + "/") {
      return String(path.dropFirst("/private".count))
    }
    return path
  }

  private static func trimmed(_ path: String) -> String {
    var path = path
    while path.count > 1, path.hasSuffix("/") { path.removeLast() }
    return path
  }
}
