import Foundation
import Testing
@testable import IlotCore

private let now = Date(timeIntervalSince1970: 1_796_725_000)
private let home = "/Users/exemple"

private func summary(_ git: BaseGitStatus = .ready, history: BaseHistory? = BaseHistory(commits: 12, last: now - 180),
                     pending: [String] = [], found: Bool = true) -> BaseSummary {
  BaseSummary(path: home + "/Documents/La Ruche", found: found, git: git, history: history, pendingPlaybooks: pending)
}

@Suite("Le volet Réglages › Base : ce qu’il dit, calculé hors de la vue")
struct BaseScreenTests {
  @Test func `sans base, le volet propose de choisir un dossier ou de créer Mon entreprise`() {
    let screen = BaseScreen(summary: nil, home: home, now: now)
    #expect(screen.path == nil)
    #expect(screen.history == nil)
    #expect(screen.move == nil)
    #expect(BaseText.chooseFolder == "Choisir un dossier…")
    #expect(BaseText.createInDocuments == "Créer « Mon entreprise » dans Documents")
  }

  @Test func `avec une base, le chemin s’abrège et l’historique se compte`() {
    let screen = BaseScreen(summary: summary(), home: home, now: now)
    #expect(screen.path == "~/Documents/La Ruche")
    #expect(screen.history == BaseScreen.History(text: "12 commits, le dernier il y a 3\u{202F}min", tone: .calm))
    #expect(!screen.missing)
  }

  @Test func `l’historique se dit au singulier, vide, ou daté d’un autre jour`() {
    let one = BaseScreen(summary: summary(history: BaseHistory(commits: 1, last: now - 20)), home: home, now: now)
    #expect(one.history?.text == "1 commit, le dernier à l’instant")
    let none = BaseScreen(summary: summary(history: BaseHistory(commits: 0, last: nil)), home: home, now: now)
    #expect(none.history?.text == "Aucun commit pour l’instant")
    let old = BaseScreen(summary: summary(history: BaseHistory(commits: 40, last: now - 30 * 86_400)), home: home, now: now)
    #expect(old.history?.text.hasPrefix("40 commits, le dernier le ") == true)
  }

  @Test func `en pause ou sans git, l’historique le dit`() {
    #expect(BaseScreen(summary: summary(.paused(.conflict)), home: home, now: now).history
      == BaseScreen.History(text: "En pause : le dépôt est en plein conflit", tone: .paused))
    #expect(BaseScreen(summary: summary(.paused(.rebase)), home: home, now: now).history?.text
      == "En pause : le dépôt est en plein rebase")
    #expect(BaseScreen(summary: summary(.paused(.merge)), home: home, now: now).history?.text
      == "En pause : le dépôt est en pleine fusion")
    #expect(BaseScreen(summary: summary(.unavailable, history: nil), home: home, now: now).history
      == BaseScreen.History(text: "Sans historique : git est introuvable", tone: .off))
  }

  @Test func `les playbooks restés dans le dossier d’Îlot font proposer le déménagement`() {
    let screen = BaseScreen(summary: summary(pending: ["marque.md", "atelier-fanal"]), home: home, now: now)
    #expect(screen.move == "2 playbooks attendent dans le dossier d’Îlot.")
    #expect(BaseScreen(summary: summary(pending: ["marque.md"]), home: home, now: now).move
      == "1 playbook attend dans le dossier d’Îlot.")
    #expect(BaseText.moveAction == "Déménager mes playbooks")
  }

  @Test func `un dossier de base disparu est signalé, sans historique ni déménagement`() {
    let screen = BaseScreen(summary: summary(pending: ["marque.md"], found: false), home: home, now: now)
    #expect(screen.missing)
    #expect(screen.history == nil)
    #expect(screen.move == nil)
  }

  @Test func `le compte rendu du déménagement dit ce qui est arrivé et ce qui est resté`() {
    let aside = URL(fileURLWithPath: home + "/Library/Ilot/playbooks.avant-base")
    #expect(BaseText.moved(PlaybookMoveReport(moved: ["marque.md", "atelier-fanal"], kept: [], aside: aside))
      == "2 playbooks déménagés dans la base. L’ancien dossier s’appelle maintenant « playbooks.avant-base ».")
    #expect(BaseText.moved(PlaybookMoveReport(moved: ["atelier-fanal"], kept: ["marque.md"], aside: aside))
      == "1 playbook déménagé dans la base. « marque.md » y était déjà : la version de la base est gardée, l’autre reste dans « playbooks.avant-base ».")
    #expect(BaseText.moveError(.mismatch(["marque.md"])).contains("marque.md"))
  }

  @Test func `les messages des commits de playbooks`() {
    #expect(BaseText.playbookInstalled("Marque", version: "1.1.0") == "Playbook installé : Marque 1.1.0")
    #expect(BaseText.playbookInstalled("Marque", version: nil) == "Playbook installé : Marque")
    #expect(BaseText.playbookUpdated("Marque", version: "1.2.0") == "Playbook mis à jour : Marque 1.2.0")
    #expect(BaseText.playbookAdded("Cybersécurité") == "Playbook ajouté : Cybersécurité")
  }

  @Test func `un fichier de la base se nomme par son chemin relatif`() {
    let base = CompanyBase(root: URL(fileURLWithPath: home + "/Documents/La Ruche", isDirectory: true))
    #expect(base.relativePath(of: base.playbooks.appendingPathComponent("marque")) == "playbooks/marque")
    #expect(base.relativePath(of: URL(fileURLWithPath: home + "/ailleurs/marque.md")) == nil)
  }

  @Test func `les textes du volet sont en français soigné`() {
    let texts = [BaseText.intro, BaseText.chooseFolder, BaseText.createInDocuments, BaseText.reveal, BaseText.change,
                 BaseText.changeNote, BaseText.emptyNote, BaseText.missing, BaseText.moveAction, BaseText.moveNote,
                 BaseText.historyNote(.calm), BaseText.historyNote(.paused), BaseText.historyNote(.off),
                 BaseText.folderLabel, BaseText.historyLabel, BaseText.moveLabel]
    for text in texts {
      #expect(!text.isEmpty)
      #expect(!text.contains("'"), "apostrophe droite : \(text)")
      #expect(!text.contains("  "), "double espace : \(text)")
    }
    for word in ["playbooks", "décision", "leçon", "rapport du matin"] {
      #expect(BaseText.intro.contains(word), "l’introduction ne parle pas de \(word)")
    }
    #expect(SettingsPane.base.title == "Base")
    #expect(SettingsPane.groups.flatMap { $0 }.firstIndex(of: .base) == SettingsPane.groups.flatMap { $0 }.firstIndex(of: .playbooks).map { $0 + 1 })
  }

  @Test func `le résumé se lit sur le disque : dossier, historique, playbooks en attente`() throws {
    let sandbox = try GitSandbox(repository: false)
    try CompanyBase(root: sandbox.root).setUp(git: sandbox.base)
    let old = try scratchFolder("support").appendingPathComponent("playbooks", isDirectory: true)
    try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
    try Data("# Marque\n".utf8).write(to: old.appendingPathComponent("marque.md"))
    let read = BaseSummary.read(path: sandbox.root.path, oldPlaybooks: old) { BaseGit(root: $0, environment: sandbox.environment) }
    #expect(read.found)
    #expect(read.git == .ready)
    #expect(read.history?.commits == 1)
    #expect(read.pendingPlaybooks == ["marque.md"])
    let gone = BaseSummary.read(path: sandbox.root.appendingPathComponent("disparu").path, oldPlaybooks: old)
    #expect(!gone.found)
    #expect(gone.history == nil)
  }
}
