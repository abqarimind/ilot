import Foundation

/// Les textes de la base : dates des fichiers, volet Réglages › Base, messages des commits. Français soigné :
/// apostrophe typographique, espace fine insécable avant « h ».
public enum BaseText {
  /// « de décembre 2026 », « d’avril 2027 » : l’élision devant une voyelle.
  public static func ofMonth(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.year, .month], from: date)
    let month = AtelierText.months[((parts.month ?? 1) - 1) % 12]
    let article = "aeiouyéèê".contains(month.first ?? "x") ? "d’" : "de "
    return article + month + " " + String(parts.year ?? 0)
  }

  /// « 8 décembre 2026 », « 1er avril 2027 ».
  public static func day(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    let day = parts.day ?? 1
    return (day == 1 ? "1er" : String(day)) + " " + AtelierText.months[((parts.month ?? 1) - 1) % 12]
      + " " + String(parts.year ?? 0)
  }

  /// « 8 décembre 2026, 10 h 42 ».
  public static func dateAndTime(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return day(date, calendar: calendar) + ", " + SettingsText.clock(minutes: (parts.hour ?? 0) * 60 + (parts.minute ?? 0))
  }
}

// MARK: Réglages › Base

public extension BaseText {
  static let intro = "Ta base est un dossier à toi, où Îlot écrit en Markdown la mémoire de ton entreprise : tes playbooks, chaque décision prise à une porte avec son motif, la leçon de chaque fin de cycle et le rapport du matin. Chaque changement est noté dans un historique git, sur ce Mac seulement."
  static let noBase = "Pas encore de base"
  static let chooseFolder = "Choisir un dossier…"
  static let createInDocuments = "Créer « Mon entreprise » dans Documents"
  static let choosePrompt = "Choisir"
  static let choosePanelTitle = "Choisir le dossier de ta base"
  static let emptyNote = "Sans base, Îlot garde tout dans son coin, comme avant. Un dossier déjà rempli peut devenir ta base : Îlot n’y écrase rien, il ajoute seulement ce qui manque."
  static let folderLabel = "Dossier"
  static let reveal = "Montrer dans le Finder"
  static let change = "Changer de dossier…"
  static let changeNote = "Changer de base ne supprime rien : l’ancien dossier reste tel quel."
  static let missing = "Ce dossier est introuvable, peut-être sur un disque débranché. En attendant, Îlot reprend ses playbooks d’avant."
  static let historyLabel = "Historique"
  static let moveLabel = "Tes playbooks d’avant"
  static let moveAction = "Déménager mes playbooks"
  static let moveNote = "Îlot les copie dans la base, vérifie qu’ils se relisent à l’identique, puis renomme l’ancien dossier « playbooks.avant-base ». Rien n’est supprimé."

  /// Sous la ligne de l’historique.
  static func historyNote(_ tone: BaseScreen.Tone) -> String {
    switch tone {
    case .calm: "Îlot fait un commit de chaque fichier qu’il écrit, et de lui seul. Il ne pousse jamais : rien ne quitte ton Mac."
    case .paused: "Îlot écrit toujours ses fichiers ; il reprendra ses commits quand le dépôt sera revenu à la normale."
    case .off: "Tes fichiers s’écrivent quand même. Pour garder l’historique, installe les outils de développement d’Apple."
    }
  }

  /// « ~/Documents/La Ruche ».
  static func abbreviated(_ path: String, home: String) -> String {
    guard !home.isEmpty, path == home || path.hasPrefix(home + "/") else { return path }
    return "~" + path.dropFirst(home.count)
  }

  /// « 12 commits, le dernier il y a 3 min », « En pause : le dépôt est en plein conflit »…
  static func history(_ status: BaseGitStatus, _ history: BaseHistory?, now: Date,
                      calendar: Calendar = .autoupdatingCurrent) -> BaseScreen.History {
    switch status {
    case .unavailable: return .init(text: "Sans historique : git est introuvable", tone: .off)
    case .noRepository: return .init(text: "Sans historique : le dossier n’a pas encore de dépôt git", tone: .off)
    case .paused(let pause):
      let state = switch pause {
      case .conflict: "en plein conflit"
      case .rebase: "en plein rebase"
      case .merge: "en pleine fusion"
      }
      return .init(text: "En pause : le dépôt est \(state)", tone: .paused)
    case .ready:
      guard let history, history.commits > 0 else { return .init(text: "Aucun commit pour l’instant", tone: .calm) }
      var text = "\(history.commits) commit" + (history.commits > 1 ? "s" : "")
      if let last = history.last {
        let when = AtelierText.relative(last, now: now, calendar: calendar)
        text += ", le dernier " + (when.first?.isNumber == true ? "le " + when : when)
      }
      return .init(text: text, tone: .calm)
    }
  }

  /// « 2 playbooks attendent dans le dossier d’Îlot. »
  static func pending(_ count: Int) -> String {
    count == 1 ? "1 playbook attend dans le dossier d’Îlot." : "\(count) playbooks attendent dans le dossier d’Îlot."
  }

  /// Le compte rendu d’un déménagement.
  static func moved(_ report: PlaybookMoveReport) -> String {
    let count = report.moved.count
    var text = count == 1 ? "1 playbook déménagé dans la base." : "\(count) playbooks déménagés dans la base."
    let aside = "« \(report.aside.lastPathComponent) »"
    if report.kept.isEmpty {
      text += " L’ancien dossier s’appelle maintenant \(aside)."
    } else {
      let names = report.kept.map { "« \($0) »" }.joined(separator: ", ")
      text += report.kept.count == 1
        ? " \(names) y était déjà : la version de la base est gardée, l’autre reste dans \(aside)."
        : " \(names) y étaient déjà : les versions de la base sont gardées, les autres restent dans \(aside)."
    }
    return text
  }

  /// Pourquoi le déménagement n’a pas eu lieu (l’ancien dossier est alors resté en place).
  static func moveError(_ error: PlaybookMoveError) -> String {
    switch error {
    case .nothingToMove: "Il n’y a plus de playbooks à déménager."
    case .copyFailed(let name): "« \(name) » n’a pas pu être copié dans la base. Rien n’a été renommé."
    case .mismatch(let names):
      names.map { "« \($0) »" }.joined(separator: ", ")
        + " ne se relit pas à l’identique dans la base. L’ancien dossier reste en place, rien n’est supprimé."
    case .renameFailed: "Les playbooks sont copiés, mais l’ancien dossier n’a pas pu être renommé."
    }
  }

  /// La base n’a pas pu être mise en place.
  static func setUpError(_ error: CompanyBase.PrepareError) -> String {
    switch error {
    case .notAFolder(let name): "Un fichier « \(name) » occupe la place d’un dossier de la base : choisis un autre dossier."
    case .writeFailed: "Îlot n’a pas pu écrire dans ce dossier : choisis-en un autre."
    }
  }

  // MARK: Commits

  /// « Playbook installé : Marque 1.1.0 ».
  static func playbookInstalled(_ title: String, version: String?) -> String {
    "Playbook installé : " + titled(title, version)
  }

  /// « Playbook mis à jour : Marque 1.2.0 ».
  static func playbookUpdated(_ title: String, version: String?) -> String {
    "Playbook mis à jour : " + titled(title, version)
  }

  /// « Playbook ajouté : Cybersécurité » (un exemple ou un nouveau playbook écrit depuis l’Atelier).
  static func playbookAdded(_ title: String) -> String {
    "Playbook ajouté : " + title
  }

  private static func titled(_ title: String, _ version: String?) -> String {
    guard let version, !version.isEmpty else { return title }
    return title + " " + version
  }
}
