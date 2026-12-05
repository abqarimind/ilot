import Foundation
import Testing
@testable import IlotCore

private let home = "/Users/moi"

private func desktop(_ id: String, _ folder: String, origin: String? = nil, title: String? = nil, last: Double,
                     archived: Bool = false) -> DesktopSession {
  DesktopSession(id: id, cliID: nil, folder: origin ?? folder, title: title, createdAt: nil,
                 lastActivityAt: Date(timeIntervalSince1970: last), archived: archived)
}

@Test func `a desktop session file is read with its folder, title and dates`() throws {
  let json = #"""
    {"sessionId":"local_ab-12","cliSessionId":"917d","cwd":"/Users/moi/.claude-worktrees/site/x",
     "originCwd":"/Users/moi/Documents/GitHub/site","title":"Refonte du site","createdAt":1700000000000,
     "lastActivityAt":1700003600000,"isArchived":true}
    """#
  let session = try #require(DesktopSessions.session(fromJSON: Data(json.utf8)))
  #expect(session == DesktopSession(id: "local_ab-12", cliID: "917d", folder: "/Users/moi/Documents/GitHub/site",
                                    title: "Refonte du site", createdAt: Date(timeIntervalSince1970: 1_700_000_000),
                                    lastActivityAt: Date(timeIntervalSince1970: 1_700_003_600), archived: true))
  // Sans `originCwd`, le dossier de la session ; sans identifiant Desktop valide, rien.
  let plain = try #require(DesktopSessions.session(fromJSON: Data(#"{"sessionId":"local_c","cwd":"/a/b"}"#.utf8)))
  #expect(plain.folder == "/a/b" && plain.title == nil && !plain.archived)
  #expect(DesktopSessions.session(fromJSON: Data(#"{"sessionId":"remote_c","cwd":"/a"}"#.utf8)) == nil)
  #expect(DesktopSessions.session(fromJSON: Data(#"{"sessionId":"local_c"}"#.utf8)) == nil)
  #expect(DesktopSessions.session(fromJSON: Data("nope".utf8)) == nil)
}

@Test func `all desktop sessions are listed two folders down`() throws {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-list-\(UUID().uuidString)")
  defer { try? FileManager.default.removeItem(at: root) }
  for (path, body) in [
    ("u/o/local_a.json", #"{"sessionId":"local_a","cwd":"/x/a","lastActivityAt":2000}"#),
    ("u/p/local_b.json", #"{"sessionId":"local_b","cwd":"/x/b","lastActivityAt":1000}"#),
    ("u/p/autre.json", #"{"sessionId":"local_z","cwd":"/x/z"}"#),
    ("u/p/local_bad.json", "pas du json"),
  ] {
    let url = root.appendingPathComponent(path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(body.utf8).write(to: url)
  }
  #expect(DesktopSessions.all(in: root).map(\.id) == ["local_a", "local_b"])
  #expect(DesktopSessions.all(in: root.appendingPathComponent("absent")).isEmpty)
}

@Test func `discovery groups sessions by root, skips ignored and missing folders`() {
  let gits: Set<String> = [home + "/Documents/Projet/IM/presentation", home + "/dev/la-ruche/ruche-crm"]
  let missing: Set<String> = [home + "/Documents/Projet/La-Ruche/video-studio"]
  let discovery = ProjectDiscovery(home: home, hasGit: { gits.contains($0) }, exists: { !missing.contains($0) })
  let sessions = [
    desktop("local_1", home + "/dev/la-ruche/ruche-crm", title: "Lot 1", last: 100),
    desktop("local_2", home + "/dev/la-ruche/ruche-crm", title: "Lot 2", last: 300),
    desktop("local_3", home + "/Documents/Projet/IM/presentation/inventaire-os", last: 200),
    desktop("local_4", "/", last: 900),
    desktop("local_5", home + "/Library/Application Support/Claude/scratch-workspaces/a", last: 900),
    desktop("local_6", home + "/Documents/Projet/La-Ruche/video-studio", last: 900),
    desktop("local_7", home + "/.claude-worktrees/site/x", origin: home + "/Documents/GitHub/site", last: 50),
  ]
  let records = [
    ActivityRecord(at: Date(timeIntervalSince1970: 400), kind: .prompt, session: "s", cwd: home + "/dev/la-ruche/ruche-crm/web"),
    ActivityRecord(at: Date(timeIntervalSince1970: 500), kind: .prompt, session: "t", cwd: home + "/dev/outil"),
    ActivityRecord(at: Date(timeIntervalSince1970: 600), kind: .front, app: "dev.zed.Zed"),
  ]
  let projects = discovery.discover(sessions: sessions, activity: records)
  #expect(projects.map(\.root) == [
    home + "/dev/outil",
    home + "/dev/la-ruche/ruche-crm",
    home + "/Documents/Projet/IM/presentation",
    home + "/Documents/GitHub/site",
  ])
  let crm = projects[1]
  #expect(crm.name == "ruche-crm" && crm.client == "la-ruche")
  #expect(crm.sessions.map(\.id) == ["local_2", "local_1"])
  #expect(crm.lastActivity == Date(timeIntervalSince1970: 400))
  // Le dossier qui suit le conteneur est le projet lui-même : pas de client proposé.
  #expect(projects[0].sessions.isEmpty && projects[0].client == nil)
  #expect(projects[2].client == "IM")
  #expect(projects[3].client == nil)
}

@Test func `a resolver maps any folder of a project to its root`() {
  let discovery = ProjectDiscovery(home: home, hasGit: { $0 == home + "/dev/crm" }, exists: { _ in true })
  var resolver = ProjectResolver(discovery: discovery)
  #expect(resolver.root(for: home + "/dev/crm/web/src") == home + "/dev/crm")
  #expect(resolver.root(for: "/") == nil)
  #expect(resolver.root(for: home + "/dev/crm/web/src") == home + "/dev/crm")
}

@Test func `discovery hands back the folders it resolved`() {
  let discovery = ProjectDiscovery(home: home, hasGit: { $0 == home + "/dev/crm" }, exists: { _ in true })
  var resolver = ProjectResolver(discovery: discovery)
  let projects = discovery.discover(
    sessions: [desktop("local_1", home + "/dev/crm/web", last: 100)],
    activity: [ActivityRecord(at: Date(timeIntervalSince1970: 50), kind: .prompt, session: "s", cwd: "/")],
    resolver: &resolver)
  #expect(projects.map(\.root) == [home + "/dev/crm"])
  #expect(resolver.cached(home + "/dev/crm/web") == .some(home + "/dev/crm"))
  #expect(resolver.cached("/") == .some(nil))
}

@Test func `a resolver can start from known resolutions and hands them back`() {
  let discovery = ProjectDiscovery(home: home, hasGit: { $0 == home + "/dev/crm" }, exists: { _ in true })
  var first = ProjectResolver(discovery: discovery)
  _ = first.root(for: home + "/dev/crm/web")
  _ = first.root(for: "/")
  let expected: [String: String?] = [home + "/dev/crm/web": home + "/dev/crm", "/": nil]
  #expect(first.resolutions == expected)
  // Repris tel quel : aucun accès au disque pour un dossier déjà résolu.
  let blind = ProjectDiscovery(home: home, hasGit: { _ in Issue.record("disque"); return false },
                               exists: { _ in Issue.record("disque"); return false })
  var second = ProjectResolver(discovery: blind, resolutions: first.resolutions)
  #expect(second.root(for: home + "/dev/crm/web") == home + "/dev/crm")
  #expect(second.root(for: "/") == nil)
  #expect(second.cached(home + "/dev/crm/web") == .some(home + "/dev/crm"))
  #expect(second.cached(home + "/dev/autre") == nil)
}

/// Dossier personnel d’essai sur le disque, avec un dépôt, une copie de travail liée et un raccourci.
private func diskHome() throws -> (home: URL, site: String) {
  let fm = FileManager.default
  let home = fm.temporaryDirectory.appendingPathComponent("ilot-home-\(UUID().uuidString)")
  let site = home.appendingPathComponent("dev/site")
  try fm.createDirectory(at: site.appendingPathComponent(".git/worktrees/refonte"), withIntermediateDirectories: true)
  try fm.createDirectory(at: site.appendingPathComponent("web"), withIntermediateDirectories: true)
  let worktree = home.appendingPathComponent("dev/site-refonte")
  try fm.createDirectory(at: worktree, withIntermediateDirectories: true)
  try Data("gitdir: \(site.path)/.git/worktrees/refonte\n".utf8).write(to: worktree.appendingPathComponent(".git"))
  try fm.createSymbolicLink(at: home.appendingPathComponent("raccourci"), withDestinationURL: site)
  // Le chemin réel (`/private/var/…`), comme le rend la découverte.
  let real = try #require(realpath(site.path, nil))
  defer { free(real) }
  return (home, String(cString: real))
}

@Test func `on disk, symlinks and worktrees lead to the same project`() throws {
  let (home, site) = try diskHome()
  defer { try? FileManager.default.removeItem(at: home) }
  let discovery = ProjectDiscovery.onDisk(home: home.path)
  #expect(discovery.root(for: home.path + "/dev/site/web") == site)
  #expect(discovery.root(for: home.path + "/raccourci/web") == site)
  #expect(discovery.root(for: home.path + "/dev/site-refonte") == site)
  // Une session Desktop par le raccourci et le journal par le vrai chemin : un seul projet.
  let projects = discovery.discover(
    sessions: [desktop("local_1", home.path + "/raccourci", last: 100)],
    activity: [ActivityRecord(at: Date(timeIntervalSince1970: 200), kind: .prompt, session: "s",
                              cwd: home.path + "/dev/site-refonte")])
  #expect(projects.map(\.root) == [site])
  #expect(projects.first?.sessions.map(\.id) == ["local_1"])
}

@Test func `folders of a school folder are projects even without any session`() {
  let tree: [String: [ProjectDiscovery.Folder]] = [
    home: [.init(name: "Desktop", modified: nil), .init(name: "dev", modified: nil)],
    home + "/Desktop": [.init(name: "School", modified: nil), .init(name: "notes", modified: nil)],
    home + "/Desktop/School": [
      .init(name: "2026-2027", modified: Date(timeIntervalSince1970: 500)),
      .init(name: "CV", modified: Date(timeIntervalSince1970: 400)),
      .init(name: ".cache", modified: nil),
    ],
    home + "/Desktop/School/2026-2027": [
      .init(name: "ALGO1_Algorithmique", modified: Date(timeIntervalSince1970: 300)),
      .init(name: "DATA2_Big_Data", modified: Date(timeIntervalSince1970: 200)),
    ],
  ]
  let discovery = ProjectDiscovery(
    home: home, git: { _ in nil }, exists: { _ in true },
    list: { tree[$0] ?? [] })
  let found = discovery.discover(sessions: [], activity: [])
  #expect(found.map(\.root) == [
    home + "/Desktop/School/2026-2027/ALGO1_Algorithmique",
    home + "/Desktop/School/CV",
    home + "/Desktop/School/2026-2027/DATA2_Big_Data",
  ].sorted { lhs, rhs in
    let dates = [home + "/Desktop/School/2026-2027/ALGO1_Algorithmique": 300, home + "/Desktop/School/CV": 400,
                 home + "/Desktop/School/2026-2027/DATA2_Big_Data": 200]
    return dates[lhs, default: 0] > dates[rhs, default: 0]
  })
  #expect(found.allSatisfy { $0.client == "School" })
  #expect(found.first?.name == "CV")
}
