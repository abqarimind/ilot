import Foundation
import Testing
@testable import IlotCore

private let home = "/Users/moi"

private let ignoredPaths: [String] = [
  "/", "", "relative/path", home, home + "/",
  home + "/Library/Application Support/Claude/scratch-workspaces/x/y",
  home + "/Library/Caches/x", home + "/Library/Containers/x/Data", home + "/Library/Group Containers/x/y",
  home + "/Library/Mobile Documents", home + "/Library/Mobile Documents/com~apple~CloudDocs",
  home + "/Library/CloudStorage", home + "/Library/CloudStorage/Dropbox",
  "/tmp/essai", "/private/tmp/claude-501/x", "/private/var/folders/ab/T/x", "/var/folders/ab/x",
  home + "/.claude-worktrees/site/exciting-poincare", home + "/dev/tmp/bac-a-sable",
]

@Test(arguments: ignoredPaths)
func `ignored folders`(path: String) {
  #expect(ProjectPaths.isIgnored(path, home: home))
}

@Test(arguments: [
  home + "/dev/la-ruche/ruche-crm", home + "/Documents/Projet/DELTA/TERMINAL", "/Volumes/Travail/site",
  // iCloud Drive et dossiers synchronisés (Dropbox, Google Drive…) : leurs sous-dossiers comptent.
  home + "/Library/Mobile Documents/com~apple~CloudDocs/Projet/site",
  home + "/Library/CloudStorage/Dropbox/dev/site",
])
func `project folders are kept`(path: String) {
  #expect(!ProjectPaths.isIgnored(path, home: home))
}

@Test func `the root is the nearest ancestor with git, never above a container or home`() {
  let gits: Set<String> = [
    home + "/Documents/Projet/IM/presentation",
    home + "/dev",
    home,
  ]
  let hasGit: (String) -> Bool = { gits.contains($0) }
  #expect(ProjectPaths.root(of: home + "/Documents/Projet/IM/presentation/inventaire-os", home: home, hasGit: hasGit)
          == home + "/Documents/Projet/IM/presentation")
  #expect(ProjectPaths.root(of: home + "/Documents/Projet/IM/presentation", home: home, hasGit: hasGit)
          == home + "/Documents/Projet/IM/presentation")
  // Pas de dépôt avant le conteneur `dev` (même s’il en est un) : le dossier lui-même.
  #expect(ProjectPaths.root(of: home + "/dev/la-ruche/ruche-crm/app", home: home, hasGit: hasGit)
          == home + "/dev/la-ruche/ruche-crm/app")
  // Le dossier personnel, même versionné, n’est jamais une racine.
  #expect(ProjectPaths.root(of: home + "/notes/2026", home: home, hasGit: hasGit) == home + "/notes/2026")
  #expect(ProjectPaths.root(of: home + "/", home: home, hasGit: hasGit) == nil)
  #expect(ProjectPaths.root(of: "/", home: home, hasGit: hasGit) == nil)
  #expect(ProjectPaths.root(of: home + "/dev/site/", home: home, hasGit: { _ in false }) == home + "/dev/site")
}

@Test(arguments: [
  ("/Documents/Projet/DELTA/NORMA/pdf-final-app", "DELTA"),
  ("/Documents/Travail/CLIENT/PIVOINE/Pivoine_Agent_Video", "PIVOINE"),
  ("/dev/la-ruche/ruche-crm", "la-ruche"),
  ("/Documents/projets/Clients/Acme/site", "Acme"),
])
func `the client is the first folder after a container`(path: String, client: String) {
  #expect(ProjectPaths.client(ofRoot: home + path, home: home) == client)
}

@Test func `no container, no client`() {
  #expect(ProjectPaths.client(ofRoot: home + "/notes/site", home: home) == nil)
  // Le dossier qui suit les conteneurs est le projet lui-même : client à préciser.
  #expect(ProjectPaths.client(ofRoot: home + "/Documents/GitHub/domaine-etoile", home: home) == nil)
  #expect(ProjectPaths.client(ofRoot: home + "/dev/outil", home: home) == nil)
  #expect(ProjectPaths.client(ofRoot: home + "/Documents/Projet", home: home) == nil)
  #expect(ProjectPaths.client(ofRoot: "/Volumes/Disque/site", home: home) == nil)
}

@Test func `client keys ignore case, spaces and dashes`() {
  #expect(ProjectPaths.clientKey("La Ruche") == ProjectPaths.clientKey("la-ruche"))
  #expect(ProjectPaths.clientKey("La_Ruche") == ProjectPaths.clientKey("LA-RUCHE"))
  #expect(ProjectPaths.clientKey("DELTA") != ProjectPaths.clientKey("DWB"))
}

@Test func `the name is the last folder`() {
  #expect(ProjectPaths.name(ofRoot: home + "/dev/la-ruche/ruche-crm") == "ruche-crm")
}

@Test func `a home inside a temporary folder still has projects`() {
  let tmpHome = "/private/tmp/essai/maison"
  #expect(!ProjectPaths.isIgnored(tmpHome + "/dev/site", home: tmpHome))
  #expect(ProjectPaths.isIgnored(tmpHome + "/Library/Caches/x", home: tmpHome))
  #expect(ProjectPaths.isIgnored("/private/tmp/essai/autre", home: tmpHome))
  #expect(ProjectPaths.root(of: tmpHome + "/dev/site/web", home: tmpHome, hasGit: { $0 == tmpHome + "/dev/site" })
          == tmpHome + "/dev/site")
}

@Test func `private and public temporary paths are the same folder`() {
  #expect(!ProjectPaths.isIgnored("/private/tmp/essai/maison/dev/site", home: "/tmp/essai/maison"))
  #expect(ProjectPaths.client(ofRoot: "/Users/moi/dev/la-ruche/crm", home: "/Users/moi") == "la-ruche")
}

@Test func `a container folder is never a root`() {
  for folder in [home + "/dev", home + "/Projets", home + "/Documents/Projet", home + "/Documents/Travail/CLIENT"] {
    #expect(ProjectPaths.root(of: folder, home: home, hasGit: { _ in true }) == nil, "\(folder)")
  }
  // Un dossier caché juste sous un conteneur ne remonte pas jusqu’au conteneur.
  #expect(ProjectPaths.root(of: home + "/dev/.brouillons/x", home: home, hasGit: { _ in false }) == nil)
}

@Test func `cloud folders resolve like any other`() {
  let site = home + "/Library/Mobile Documents/com~apple~CloudDocs/Projet/DELTA/site"
  #expect(ProjectPaths.root(of: site + "/web", home: home, hasGit: { $0 == site }) == site)
  #expect(ProjectPaths.client(ofRoot: site, home: home) == "DELTA")
  let drop = home + "/Library/CloudStorage/Dropbox/dev/outil"
  #expect(ProjectPaths.root(of: drop, home: home, hasGit: { _ in false }) == drop)
}

@Test func `a linked worktree belongs to its main repository`() {
  let site = home + "/Documents/GitHub/site"
  // Copie de travail ailleurs (Claude Desktop les range dans `~/.claude-worktrees`).
  let elsewhere: (String) -> ProjectPaths.GitMarker? = { folder in
    switch folder {
    case site: .repository
    case home + "/.claude-worktrees/site/exciting-poincare": .link(gitdir: site + "/.git/worktrees/exciting-poincare")
    case home + "/dev/site-refonte": .link(gitdir: site + "/.git/worktrees/site-refonte")
    default: nil
    }
  }
  #expect(ProjectPaths.root(of: home + "/.claude-worktrees/site/exciting-poincare/src", home: home, git: elsewhere) == site)
  #expect(ProjectPaths.root(of: home + "/dev/site-refonte", home: home, git: elsewhere) == site)
  // Copie de travail dans le dépôt (`.claude/worktrees/x`), lien relatif.
  let crm = home + "/dev/la-ruche/crm"
  let inside: (String) -> ProjectPaths.GitMarker? = { folder in
    switch folder {
    case crm: .repository
    case crm + "/.claude/worktrees/lot-2": .link(gitdir: "../../../.git/worktrees/lot-2")
    default: nil
    }
  }
  #expect(ProjectPaths.root(of: crm + "/.claude/worktrees/lot-2/web", home: home, git: inside) == crm)
  // Lien illisible ou dossier caché sans dépôt : on remonte jusqu’au dépôt, jamais une racine cachée.
  #expect(ProjectPaths.root(of: crm + "/.claude/worktrees/lot-3", home: home, git: inside) == crm)
  #expect(ProjectPaths.root(of: crm + "/.claude/worktrees/lot-3", home: home, git: { _ in nil }) == crm)
  // Un sous-module (lien vers `.git/modules`) est un dépôt à part entière.
  let sub = crm + "/vendor/pdf"
  #expect(ProjectPaths.root(of: sub, home: home, git: { $0 == sub ? .link(gitdir: "../../.git/modules/pdf") : nil }) == sub)
}

@Test func `the gitdir line of a git file is read`() {
  #expect(ProjectPaths.gitdir(fromGitFile: "gitdir: /a/b/.git/worktrees/x\n") == "/a/b/.git/worktrees/x")
  #expect(ProjectPaths.gitdir(fromGitFile: "gitdir:../.git/modules/y") == "../.git/modules/y")
  #expect(ProjectPaths.gitdir(fromGitFile: "autre chose") == nil)
}

@Test(arguments: [
  ("/Desktop/school/2026-2027/algo-tp3", "school"),
  ("/Desktop/School/CV/site", "School"),
  ("/Documents/École/L3/projet-web", "École"),
  ("/Documents/ecole/projet-c", "ecole"),
  ("/Desktop/school", nil),
])
func `a school folder is a group of its own`(path: String, client: String?) {
  #expect(ProjectPaths.client(ofRoot: home + path, home: home) == client)
}
