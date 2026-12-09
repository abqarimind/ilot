import AppKit
import IlotCore
import os

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "base")

/// Les écritures dans la base et ses commits, une à la fois, hors de l’acteur principal : un commit ne gèle jamais
/// l’Atelier, et deux commits ne se croisent jamais.
actor BaseWorker {
  func setUp(_ root: URL) -> Result<BaseWriteOutcome, CompanyBase.PrepareError> {
    let base = CompanyBase(root: root)
    do throws(CompanyBase.PrepareError) {
      return .success(try base.setUp(git: BaseGit(root: root)))
    } catch {
      return .failure(error)
    }
  }

  func summary(path: String, oldPlaybooks: URL) -> BaseSummary {
    BaseSummary.read(path: path, oldPlaybooks: oldPlaybooks)
  }

  func record(_ entry: DecisionEntry, root: URL) -> BaseWriteOutcome {
    DecisionLog.record(entry, in: CompanyBase(root: root), git: BaseGit(root: root))
  }

  func record(_ entry: LessonEntry, root: URL) -> BaseWriteOutcome {
    LessonLog.record(entry, in: CompanyBase(root: root), git: BaseGit(root: root))
  }

  func write(_ report: MorningReport, root: URL) -> BaseWriteOutcome {
    MorningReport.write(report, to: CompanyBase(root: root), git: BaseGit(root: root))
  }

  func commit(_ paths: [String], message: String, root: URL) -> BaseWriteOutcome {
    CompanyBase(root: root).commit(paths, message: message, git: BaseGit(root: root))
  }

  func move(from old: URL, root: URL) -> Result<(PlaybookMoveReport, BaseWriteOutcome), PlaybookMoveError> {
    do throws(PlaybookMoveError) {
      return .success(try PlaybookMove.run(from: old, to: CompanyBase(root: root), git: BaseGit(root: root)))
    } catch {
      return .failure(error)
    }
  }
}

/// Réglages › Base et les écritures d’Îlot dans la base : choisir ou créer la base, la montrer, y déménager les
/// playbooks, y écrire les décisions et commiter les playbooks installés. Sans base, rien de tout cela ne se passe et
/// Îlot marche comme avant. Choisir ou changer de base ne supprime jamais rien.
final class BaseActions {
  private let state: AtelierState
  private let files: IlotFiles
  private let worker = BaseWorker()
  /// Le chemin enregistré dans les préférences (relu au démarrage, changé ici seulement).
  private var path: String?
  /// Enregistre le nouveau chemin dans les préférences.
  private let savePath: (String) -> Void
  /// Le dossier des playbooks a changé, ou s’est rempli : l’Atelier les relit.
  private let reload: () -> Void
  /// La base et le jour du dernier rapport demandé : un seul par jour.
  private var reportAsked: String?

  init(state: AtelierState, files: IlotFiles, savePath: @escaping (String) -> Void, reload: @escaping () -> Void) {
    self.state = state
    self.files = files
    self.savePath = savePath
    self.reload = reload
    path = Preferences.load(from: files.preferences).basePath
    // Lu tout de suite : le volet Base est prêt avant qu’on l’ouvre.
    refresh()
  }

  /// La base, si elle est choisie et que son dossier existe.
  var current: CompanyBase? { CompanyBase.existing(path: path) }

  /// Où se lisent et s’écrivent les playbooks.
  var playbooksFolder: URL { files.playbookFolder(base: current) }

  /// Relit le dossier, l’historique et ce qui reste à déménager, hors de l’acteur principal.
  func refresh() {
    state.base.playbooksFolder = playbooksFolder.path
    state.base.skillsFolder = files.skillFolder(base: current).path
    guard let path else {
      state.base.summary = nil
      return
    }
    let old = files.playbooks
    Task {
      let summary = await worker.summary(path: path, oldPlaybooks: old)
      if summary != state.base.summary { state.base.summary = summary }
    }
  }

  // MARK: Gestes du volet

  /// « Choisir un dossier… » : dossiers seulement, création permise, en feuille sur la fenêtre des Réglages.
  func choose() {
    let panel = NSOpenPanel()
    panel.title = BaseText.choosePanelTitle
    panel.prompt = BaseText.choosePrompt
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.canCreateDirectories = true
    panel.allowsMultipleSelection = false
    if let path, let base = CompanyBase.existing(path: path) { panel.directoryURL = base.root.deletingLastPathComponent() }
    let finish: (NSApplication.ModalResponse) -> Void = { [weak self] response in
      guard response == .OK, let url = panel.url else { return }
      self?.use(url)
    }
    if let window = NSApp.keyWindow {
      panel.beginSheetModal(for: window, completionHandler: finish)
    } else {
      panel.begin(completionHandler: finish)
    }
  }

  /// « Créer « Mon entreprise » dans Documents » : un dossier qui existe déjà devient la base tel quel, complété.
  func createInDocuments() {
    guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
    use(CompanyBase.proposed(in: documents).root)
  }

  func reveal() {
    guard let base = current else { return }
    NSWorkspace.shared.activateFileViewerSelecting([base.root])
  }

  /// « Déménager mes playbooks » : copiés, vérifiés, l’ancien dossier renommé, puis un commit.
  func movePlaybooks() {
    guard let base = current, !state.base.working else { return }
    state.base.working = true
    state.base.notice = nil
    let old = files.playbooks
    Task {
      let result = await worker.move(from: old, root: base.root)
      state.base.working = false
      switch result {
      case .success(let (report, outcome)):
        state.base.notice = BaseText.moved(report)
        note(outcome, "déménagement")
      case .failure(let error):
        state.base.notice = BaseText.moveError(error)
        log.error("Déménagement refusé : \(BaseText.moveError(error), privacy: .public)")
      }
      reload()
      refresh()
    }
  }

  /// La base devient ce dossier : l’arborescence qui manque, le dépôt, un premier commit ; puis le chemin est
  /// enregistré et les playbooks relus.
  private func use(_ root: URL) {
    state.base.working = true
    state.base.notice = nil
    Task {
      let result = await worker.setUp(root)
      state.base.working = false
      switch result {
      case .success(let outcome):
        note(outcome, "mise en place")
        path = root.path
        state.preferences.basePath = root.path
        savePath(root.path)
        reload()
        refresh()
      case .failure(let error):
        state.base.notice = BaseText.setUpError(error)
      }
    }
  }

  // MARK: Écritures d’Îlot

  /// La décision prise à une porte, écrite dans `decisions/` puis commitée. Sans base, rien ; une écriture ratée ne
  /// bloque jamais la décision, déjà gardée sur la fiche et dans le journal.
  func record(_ entry: DecisionEntry) {
    guard let base = current else { return }
    Task {
      note(await worker.record(entry, root: base.root), "décision")
      refresh()
    }
  }

  /// La leçon d’un cycle fermé, écrite dans `lecons/` puis commitée. Sans base, rien : elle reste sur la fiche. Une
  /// écriture ratée ne bloque jamais le nouveau cycle, déjà parti.
  func record(_ entry: LessonEntry) {
    guard let base = current else { return }
    Task {
      note(await worker.record(entry, root: base.root), "leçon")
      refresh()
    }
  }

  /// Le rapport du matin, écrit dans `rapports/` au premier calcul de la journée puis commité. Un rapport du jour déjà
  /// là n’est jamais réécrit ; demandé une seule fois par jour et par base.
  func write(_ report: MorningReport) {
    guard let base = current else { return }
    let key = base.root.path + "#" + MorningReport.dayKey(report.date)
    guard reportAsked != key else { return }
    reportAsked = key
    Task {
      note(await worker.write(report, root: base.root), "rapport du matin")
      refresh()
    }
  }

  /// Commite un fichier ou un dossier qu’Îlot vient d’écrire dans le dossier des playbooks de la base.
  func commitPlaybook(at url: URL, message: String) {
    guard let base = current, let relative = base.relativePath(of: url) else { return }
    Task {
      note(await worker.commit([relative], message: message, root: base.root), "playbook")
      refresh()
    }
  }

  private func note(_ outcome: BaseWriteOutcome, _ what: String) {
    switch outcome {
    case .committed, .unchanged: break
    case .writtenWithoutHistory(let error):
      log.info("Base, \(what, privacy: .public) écrit sans commit : \(String(describing: error), privacy: .public)")
    case .notWritten:
      log.error("Base, \(what, privacy: .public) : écriture impossible")
    }
  }
}
