import Foundation

/// Les projets d’un dossier d’école (`school`, `ecole`, `école`) : ils n’ont pas besoin d’une session Claude pour exister.
extension ProjectDiscovery {
  /// Où chercher un dossier d’école : le dossier personnel, le Bureau et Documents.
  private static let schoolHosts = ["", "/Desktop", "/Documents"]

  /// Un dossier d’année scolaire (« 2026-2027 », « 2026 ») range des cours sans en être un.
  static func isSchoolYear(_ name: String) -> Bool {
    name.wholeMatch(of: /\d{4}([-–_\/]\d{2,4})?/) != nil
  }

  /// Chaque sous-dossier d’un dossier d’école est un projet ; un dossier d’année est traversé. Les dossiers cachés
  /// sont ignorés. Du plus récent au plus ancien.
  func schoolProjects() -> [(root: String, modified: Date?)] {
    var projects: [(root: String, modified: Date?)] = []
    for host in Self.schoolHosts {
      let hostPath = home + host
      for school in list(hostPath) where ProjectPaths.groupFolders.contains(school.name.lowercased()) {
        let schoolPath = hostPath + "/" + school.name
        for child in list(schoolPath) where !child.name.hasPrefix(".") {
          let childPath = schoolPath + "/" + child.name
          if Self.isSchoolYear(child.name) {
            for course in list(childPath) where !course.name.hasPrefix(".") {
              projects.append((childPath + "/" + course.name, course.modified))
            }
          } else {
            projects.append((childPath, child.modified))
          }
        }
      }
    }
    return projects.filter { !ProjectPaths.isIgnored($0.root, home: home) }
  }
}
