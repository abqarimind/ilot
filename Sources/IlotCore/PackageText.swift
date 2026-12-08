import Foundation

/// Les textes de l’écran d’installation d’un paquet. Il répond à une question : « Qu’est-ce que ce paquet change chez
/// moi, et puis-je lui faire confiance ? »
public enum PackageText {
  // MARK: Les sections, dans l’ordre de l’écran

  public static let whoAndWhat = "Qui et quoi"
  public static let brings = "Ce qu’il apporte"
  public static let asks = "Ce qu’il te demandera de brancher"
  public static let attention = "Ce qui mérite ton attention"

  // MARK: Les titres de lignes

  public static let authors = "Auteurs"
  public static let version = "Version"
  public static let license = "Licence"
  public static let stages = "Étapes"
  public static let rolesTitle = "Postes"
  public static let skillsTitle = "Skills"
  public static let connectorsTitle = "Connecteurs"
  public static let containsCode = "contient du code"
  public static let noConnector = "Aucun connecteur demandé"

  // MARK: Les boutons et les notes

  public static let install = "Installer"
  public static let cancel = "Annuler"
  public static let installNote = "Installer copie du texte. Rien n’est branché ni lancé."
  public static let installNoteWithCode =
    "Installer copie du texte et le code que tu as accepté. Rien n’est branché ni lancé."
  public static let read = "Lire"
  public static let hide = "Masquer"
  /// Le bouton du choix d’une archive.
  public static let openPrompt = "Ouvrir"
  public static let close = "Fermer"
  /// Le titre de l’écran quand l’archive ou le paquet est refusé.
  public static let openFailed = "Ce paquet ne s’ouvre pas"
  /// Réglages › Playbooks : ouvre le choix d’une archive.
  public static let choosePackage = "Installer un paquet…"
  /// La ligne des Réglages › Playbooks qui mène au choix d’une archive.
  public static let receivedPackage = "Un paquet reçu"
  public static let receivedPackageDetail = "Une archive .plbk\u{202F}: un playbook, ses postes et ses skills"
  public static let choosePackageHelp = "Choisis une archive .plbk\u{202F}: Îlot montre ce qu’elle contient avant d’installer"
  /// Une étape sans décision, dans le détail des étapes.
  public static let noDecision = "Sans décision à la sortie."

  /// « Copier aussi le code de « Export » ».
  public static func copyCode(of skill: String) -> String {
    "Copier aussi le code de \(quoted(skill))"
  }

  /// La confirmation après l’installation.
  public static func installed(_ title: String) -> String {
    "\(quoted(title)) est installé. Choisis-le dans la fiche d’un projet."
  }

  public static let factsNote =
    "Ces signaux sont des faits constatés, pas un jugement\u{202F}: Îlot ne peut pas certifier qu’une consigne est inoffensive."

  // MARK: Ce qu’il apporte

  /// « 6 étapes · 5 portes », « 3 étapes · aucune porte ».
  public static func stagesAndGates(stages: Int, gates: Int) -> String {
    let gateText = gates == 0 ? "aucune porte" : plural(gates, "porte", "portes")
    return plural(stages, "étape", "étapes") + " · " + gateText
  }

  /// « 3 étapes · 2 se ferment par ta décision ».
  public static func stagesAndDecisions(stages: Int, decisions: Int) -> String {
    let tail = switch decisions {
    case 0: "aucune ne se ferme par ta décision"
    case 1: "1 se ferme par ta décision"
    default: "\(decisions) se ferment par ta décision"
    }
    return plural(stages, "étape", "étapes") + " · " + tail
  }

  /// « 2 postes · Directrice artistique et Rédactrice », « Aucun poste ».
  public static func rolesLine(_ names: [String]) -> String {
    names.isEmpty ? roles(0) : roles(names.count) + " · " + list(names)
  }

  /// « 2 skills · dont 1 avec du code », « 3 skills », « Aucune skill ».
  public static func skillsLine(count: Int, withCode: Int) -> String {
    withCode == 0 || count == 0 ? skills(count) : skills(count) + " · dont \(withCode) avec du code"
  }

  /// « 1 poste », « Aucun poste ».
  public static func roles(_ count: Int) -> String {
    count == 0 ? "Aucun poste" : plural(count, "poste", "postes")
  }

  /// « 2 skills », « Aucune skill ».
  public static func skills(_ count: Int) -> String {
    count == 0 ? "Aucune skill" : plural(count, "skill", "skills")
  }

  /// « 1 contient du code » ; `nil` quand aucune n’en contient.
  public static func skillsWithCode(_ count: Int) -> String? {
    guard count > 0 else { return nil }
    return count == 1 ? "1 contient du code" : "\(count) contiennent du code"
  }

  // MARK: Qui et quoi

  /// « reçu par Safari depuis exemple.fr », « reçu par Messages », « reçu depuis exemple.fr ».
  public static func origin(_ origin: PackageOrigin) -> String {
    var text = "reçu"
    if let agent = origin.agent { text += " par " + agent }
    if let host = origin.host { text += " depuis " + host }
    return text
  }

  /// « Atelier Démo et Studio Brume · version 1.2.0 · licence MIT · reçu par Safari depuis exemple.fr » ; `nil` quand
  /// le paquet ne dit rien de tout cela.
  public static func byline(authors: [String], version: String?, license: String?, origin: PackageOrigin?) -> String? {
    var parts: [String] = []
    if !authors.isEmpty { parts.append(list(authors, limit: authors.count)) }
    if let version { parts.append("version " + version) }
    if let license { parts.append("licence " + license) }
    if let origin { parts.append(Self.origin(origin)) }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  // MARK: Ce qu’il te demandera

  /// « Régie · engage de l’argent · facultatif » : le nom, l’accès s’il est dit, « facultatif » s’il l’est.
  public static func connector(_ connector: PackageConnector) -> String {
    PlaybookText.tool(name: connector.name, access: connector.access) + (connector.optional ? " · facultatif" : "")
  }

  public static func presence(_ presence: ConnectorPresence) -> String {
    switch presence {
    case .present: "Déjà chez toi"
    case .missing: "Il te manque"
    }
  }

  // MARK: Ce qui mérite ton attention

  public static func signal(_ signal: PackageSignal) -> String {
    switch signal {
    case .skillHasCode(let name):
      return "La skill \(quoted(name)) contient du code. Son code ne sera copié qu’avec ton accord."
    case .spendsMoney(let name):
      return "\(quoted(name)) peut engager de l’argent."
    case .invisibleCharacters(let file):
      return "\(quoted(file)) contient des caractères invisibles."
    case .rejectedFiles(let files):
      let head = files.count == 1 ? "1 fichier inattendu a été écarté" : "\(files.count) fichiers inattendus ont été écartés"
      return head + "\u{202F}: " + list(files)
    case .brokenReference(.stageRole(let stage, let role)):
      return "L’étape \(quoted(stage)) cite le poste \(quoted(role)), absent du paquet."
    case .brokenReference(.roleSkill(let role, let skill)):
      return "Le poste \(quoted(role)) cite la skill \(quoted(skill)), absente du paquet."
    }
  }

  // MARK: Un dossier refusé

  public static func readError(_ error: PackageReadError) -> String {
    switch error {
    case .notADirectory: "Ce n’est pas le dossier d’un paquet."
    case .missingPlaybook: "Le paquet n’a pas de PLAYBOOK.md."
    case .unreadablePlaybook: "PLAYBOOK.md est illisible\u{202F}: il lui faut un titre et au moins une étape."
    case .tooManyFiles(let limit): "Le paquet dépasse \(limit) fichiers."
    case .tooLarge(let limit): "Le paquet dépasse \(size(limit))."
    }
  }

  // MARK: Une archive refusée, une installation impossible

  public static func archiveError(_ error: PackageArchiveError) -> String {
    switch error {
    case .notAnArchive: "Ce fichier n’est pas une archive de paquet lisible."
    case .unsafePath(let path):
      "L’archive contient un chemin qui sort de son dossier\u{202F}: \(quoted(path)). Îlot ne l’ouvre pas."
    case .symbolicLink(let path): "L’archive contient un lien symbolique\u{202F}: \(quoted(path)). Îlot ne l’ouvre pas."
    case .tooManyEntries(let limit): "L’archive dépasse \(limit) fichiers."
    case .tooLarge(let limit): "L’archive dépasse \(size(limit)) une fois ouverte."
    case .noPackage: "L’archive ne contient pas de PLAYBOOK.md, ni à sa racine ni dans un dossier unique."
    case .extractionFailed: "L’archive n’a pas pu être ouverte."
    case .destinationExists: "Un fichier porte déjà ce nom."
    case .creationFailed: "L’archive n’a pas pu être fabriquée."
    case .package(let error): readError(error)
    }
  }

  public static func installError(_ error: PackageInstallError) -> String {
    switch error {
    case .alreadyExists(let title): "Un playbook “\(title)” existe déjà."
    case .invalidName: "Ce paquet n’a pas de nom utilisable."
    case .copyFailed: "La copie n’a pas abouti\u{202F}: rien n’a changé."
    case .upToDate(let title): upToDate(title: title, version: nil)
    case .updateRefused(let refusal): updateRefused(refusal)
    }
  }

  // MARK: Outils

  static func plural(_ count: Int, _ one: String, _ many: String) -> String {
    "\(count) " + (count == 1 ? one : many)
  }

  static func quoted(_ text: String) -> String {
    "«\u{202F}\(text)\u{202F}»"
  }

  /// « a, b, c et 2 autres » : trois noms au plus (`limit`).
  private static func list(_ items: [String], limit: Int = 3) -> String {
    let shown = Array(items.prefix(items.count > limit ? limit : items.count))
    let rest = items.count - shown.count
    if rest > 0 { return shown.joined(separator: ", ") + " et \(rest) " + (rest == 1 ? "autre" : "autres") }
    guard shown.count > 1 else { return shown.first ?? "" }
    return shown.dropLast().joined(separator: ", ") + " et " + (shown.last ?? "")
  }

  /// « 20 Mo », « 512 ko », avec une espace fine insécable.
  private static func size(_ bytes: Int) -> String {
    let megabyte = 1024 * 1024
    if bytes >= megabyte { return "\(bytes / megabyte)\u{202F}Mo" }
    return "\(max(1, bytes / 1024))\u{202F}ko"
  }
}
