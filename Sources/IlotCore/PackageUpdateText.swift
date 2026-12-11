import Foundation

/// Les textes d’une mise à jour : l’écran dit ce qui change, fichier par fichier, sans jargon (« ta version », « la
/// nouvelle version »), et la ligne qui confirme.
public extension PackageText {
  static let updateAction = "Mettre à jour"
  static let changesTitle = "Ce qui change"
  static let upToDateTitle = "Déjà à jour"
  static let showBoth = "Montrer les deux"
  static let showBothHelp = "Sélectionne ta version et la nouvelle dans le Finder"
  static let updateNote = "Mettre à jour ne touche jamais un fichier que tu as modifié ou ajouté. Rien n’est branché ni lancé."
  static let updateNoteWithCode =
    "Mettre à jour ne touche jamais un fichier que tu as modifié ou ajouté. Le code que tu as accepté est copié, rien n’est lancé."

  /// « Version 1.0 → 1.1 », « Version 1.1 » ; `nil` quand aucune version n’est dite.
  static func versionChange(from installed: String?, to offered: String?) -> String? {
    switch (installed, offered) {
    case (let old?, let new?) where old != new: "Version \(old) → \(new)"
    case (_, let new?): "Version \(new)"
    case (let old?, nil): "Version \(old)"
    case (nil, nil): nil
    }
  }

  /// Une ligne de « Ce qui change » : « 3 fichiers remplacés », « 1 gardé : tu l’avais modifié »… `nil` pour ce qui ne
  /// change pas.
  static func changes(_ action: PackageUpdatePlan.Action, count: Int) -> String? {
    let many = count > 1
    switch action {
    case .unchanged: return nil
    case .replace: return plural(count, "fichier remplacé", "fichiers remplacés")
    case .add: return plural(count, "fichier ajouté", "fichiers ajoutés")
    case .keepYours:
      return "\(count) " + (many ? "gardés\u{202F}: tu les avais modifiés" : "gardé\u{202F}: tu l’avais modifié")
    case .compare: return "\(count) à comparer\u{202F}: ta version reste, la nouvelle est posée à côté"
    case .removedUpstream:
      return "\(count) " + (many ? "retirés de la nouvelle version\u{202F}: gardés chez toi"
        : "retiré de la nouvelle version\u{202F}: gardé chez toi")
    }
  }

  /// « Tu as déjà « Atelier » en version 1.1 : rien à changer. »
  static func upToDate(title: String, version: String?) -> String {
    if let version { return "Tu as déjà \(quoted(title)) en version \(version)\u{202F}: rien à changer." }
    return "Tu as déjà cette version de \(quoted(title))\u{202F}: rien à changer."
  }

  static func updateRefused(_ refusal: PackageUpdatePlan.Refusal) -> String {
    switch refusal {
    case .exists(let title):
      installError(.alreadyExists(title: title))
    case .otherAuthors(let title):
      "Un playbook “\(title)” existe déjà, d’un autre auteur\u{202F}: ce paquet ne peut pas le mettre à jour."
    case .older(let title, let installed, let offered):
      "Tu as \(quoted(title)) en version \(installed). Ce paquet apporte la version \(offered), plus ancienne\u{202F}: Îlot ne revient pas en arrière."
    }
  }

  /// La confirmation après une mise à jour ; elle dit où attendent les fichiers à comparer.
  static func updated(_ title: String, toCompare: Int) -> String {
    let head = "\(quoted(title)) est à jour."
    guard toCompare > 0 else { return head }
    let files = toCompare == 1 ? "1 fichier que tu avais modifié" : "\(toCompare) fichiers que tu avais modifiés"
    return head + " La nouvelle version de \(files) t’attend dans le dossier du playbook, sous .ilot-proposee."
  }
}

/// Les textes du bouton qui copie une skill d’un paquet installé dans Claude Code.
public extension PackageText {
  static let copyToClaude = "Copier dans Claude Code"
  static let copyToClaudeHelp = "Copie la skill dans le dossier des skills de Claude Code, sans rien écraser"
  static let skillCopied = "Copiée"

  static func skillCopyError(_ error: SkillCopyError) -> String {
    switch error {
    case .exists: "Elle existe déjà dans Claude Code"
    case .missing: "Cette skill n’est plus dans le paquet installé"
    case .failed: "La copie n’a pas abouti"
    }
  }
}
