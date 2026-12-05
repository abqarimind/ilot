import Foundation

/// Un projet trouvé sur le disque, avec ce qui en témoigne : ses conversations Desktop et sa dernière activité.
public struct DiscoveredProject: Equatable, Sendable, Identifiable {
  public var root: String
  public var name: String
  public var client: String?
  /// De la plus récente à la plus ancienne.
  public var sessions: [DesktopSession]
  /// La plus récente des sessions Desktop et des enregistrements du journal.
  public var lastActivity: Date?

  public var id: String { root }

  public init(root: String, name: String, client: String?, sessions: [DesktopSession], lastActivity: Date?) {
    self.root = root
    self.name = name
    self.client = client
    self.sessions = sessions
    self.lastActivity = lastActivity
  }
}

/// Découverte des projets (spec E1) depuis les sessions de Claude Desktop et le journal. L’accès au disque est injecté.
public struct ProjectDiscovery: Sendable {
  public var home: String
  /// Ce que contient `.git` dans un dossier, s’il y en a un.
  public var git: @Sendable (String) -> ProjectPaths.GitMarker?
  public var exists: @Sendable (String) -> Bool
  /// Chemin réel d’un dossier (liens symboliques et `/private` résolus) ; inchangé dans les essais.
  public var canonical: @Sendable (String) -> String
  /// Les sous-dossiers visibles d’un dossier (vide dans les essais qui n’en ont pas besoin).
  public var list: @Sendable (String) -> [Folder]

  /// Un sous-dossier et sa date de modification.
  public struct Folder: Equatable, Sendable {
    public var name: String
    public var modified: Date?

    public init(name: String, modified: Date?) {
      self.name = name
      self.modified = modified
    }
  }

  public init(home: String, git: @escaping @Sendable (String) -> ProjectPaths.GitMarker?,
              exists: @escaping @Sendable (String) -> Bool, canonical: @escaping @Sendable (String) -> String = { $0 },
              list: @escaping @Sendable (String) -> [Folder] = { _ in [] }) {
    self.home = home
    self.git = git
    self.exists = exists
    self.canonical = canonical
    self.list = list
  }

  /// Variante où seule compte la présence d’un dépôt.
  public init(home: String, hasGit: @escaping @Sendable (String) -> Bool, exists: @escaping @Sendable (String) -> Bool) {
    self.init(home: home, git: { hasGit($0) ? .repository : nil }, exists: exists)
  }

  /// Le disque de l’utilisateur courant.
  public static var live: ProjectDiscovery {
    onDisk(home: FileManager.default.homeDirectoryForCurrentUser.path)
  }

  /// Le disque, avec `home` pour dossier personnel.
  public static func onDisk(home: String) -> ProjectDiscovery {
    ProjectDiscovery(
      home: realPath(home),
      git: { folder in
        let marker = folder + "/.git"
        var directory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: marker, isDirectory: &directory) else { return nil }
        if directory.boolValue { return .repository }
        let contents = (try? String(contentsOfFile: marker, encoding: .utf8)) ?? ""
        return ProjectPaths.gitdir(fromGitFile: contents).map { .link(gitdir: $0) } ?? .repository
      },
      exists: { path in
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &directory) && directory.boolValue
      },
      canonical: realPath,
      list: { folder in
        let url = URL(fileURLWithPath: folder, isDirectory: true)
        let children = (try? FileManager.default.contentsOfDirectory(
          at: url, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
          options: [.skipsHiddenFiles])) ?? []
        return children.compactMap { child in
          let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .contentModificationDateKey])
          guard values?.isDirectory == true else { return nil }
          return Folder(name: child.lastPathComponent, modified: values?.contentModificationDate)
        }
      })
  }

  /// `realpath(3)` : liens symboliques résolus, `/tmp` devient `/private/tmp`. Inchangé si le chemin n’existe pas.
  static func realPath(_ path: String) -> String {
    guard !path.isEmpty, let resolved = realpath(path, nil) else { return path }
    defer { free(resolved) }
    return String(cString: resolved)
  }

  /// Racine du projet d’un dossier ; `nil` s’il est ignoré ou n’existe plus. Le dossier et la racine sont pris par
  /// leur chemin réel : un raccourci et son dossier sont le même projet.
  public func root(for folder: String) -> String? {
    let path = canonical(folder)
    guard exists(path) else { return nil }
    return ProjectPaths.root(of: path, home: home, git: git).map(canonical)
  }

  /// Projets du plus récent au plus ancien.
  public func discover(sessions: [DesktopSession], activity: [ActivityRecord]) -> [DiscoveredProject] {
    var resolver = ProjectResolver(discovery: self)
    return discover(sessions: sessions, activity: activity, resolver: &resolver)
  }

  /// Projets du plus récent au plus ancien ; `resolver` garde les dossiers résolus pour la suite.
  public func discover(sessions: [DesktopSession], activity: [ActivityRecord],
                       resolver: inout ProjectResolver) -> [DiscoveredProject] {
    var found: [String: DiscoveredProject] = [:]
    func touch(_ root: String, at date: Date?) {
      var project = found[root] ?? DiscoveredProject(
        root: root, name: ProjectPaths.name(ofRoot: root), client: ProjectPaths.client(ofRoot: root, home: home),
        sessions: [], lastActivity: nil)
      if let date { project.lastActivity = max(project.lastActivity ?? date, date) }
      found[root] = project
    }
    for session in sessions {
      guard let root = resolver.root(for: session.folder) else { continue }
      touch(root, at: session.lastActivityAt ?? session.createdAt)
      found[root]?.sessions.append(session)
    }
    for record in activity where record.kind.isHook {
      guard let cwd = record.cwd, let root = resolver.root(for: cwd) else { continue }
      touch(root, at: record.at)
    }
    // Les dossiers d’école existent même sans session Claude : leur date de modification tient lieu d’activité.
    for folder in schoolProjects() { touch(folder.root, at: folder.modified) }
    return found.values
      .map { project in
        var project = project
        project.sessions.sort { ($0.lastActivityAt ?? .distantPast, $1.id) > ($1.lastActivityAt ?? .distantPast, $0.id) }
        return project
      }
      .sorted { ($0.lastActivity ?? .distantPast, $1.root) > ($1.lastActivity ?? .distantPast, $0.root) }
  }
}

/// Dossier → racine de projet, avec mémoire : le journal répète les mêmes dossiers.
public struct ProjectResolver: Sendable {
  public let discovery: ProjectDiscovery
  /// Dossiers déjà résolus (`nil` : dossier ignoré ou disparu). Repris d’un résolveur à l’autre, ils évitent de
  /// relire le disque.
  public private(set) var resolutions: [String: String?]

  public init(discovery: ProjectDiscovery, resolutions: [String: String?] = [:]) {
    self.discovery = discovery
    self.resolutions = resolutions
  }

  public mutating func root(for folder: String) -> String? {
    if let known = resolutions[folder] { return known }
    let root = discovery.root(for: folder)
    resolutions[folder] = root
    return root
  }

  /// La résolution déjà connue d’un dossier, sans toucher au disque ; `nil` si le dossier n’a pas encore été résolu.
  public func cached(_ folder: String) -> String?? {
    resolutions[folder]
  }
}
