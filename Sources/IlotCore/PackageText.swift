import Foundation

/// Les textes de l’écran d’installation d’un paquet. Il répond à une question : « Qu’est-ce que ce paquet change chez
/// moi, et puis-je lui faire confiance ? »
public enum PackageText {
  // MARK: Les sections, dans l’ordre de l’écran

  public static let whoAndWhat = "Qui et quoi"
  public static let brings = "Ce qu’il apporte"
  public static let asks = "Ce qu’il te demandera"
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
  public static let factsNote =
    "Ces signaux sont des faits constatés, pas un jugement\u{202F}: Îlot ne peut pas certifier qu’une consigne est inoffensive."

  // MARK: Ce qu’il apporte

  /// « 6 étapes · 5 portes », « 3 étapes · aucune porte ».
  public static func stagesAndGates(stages: Int, gates: Int) -> String {
    let gateText = gates == 0 ? "aucune porte" : plural(gates, "porte", "portes")
    return plural(stages, "étape", "étapes") + " · " + gateText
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
      return "La skill \(quoted(name)) contient du code. Elle ne sera copiée qu’avec ton accord."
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

  // MARK: Outils

  private static func plural(_ count: Int, _ one: String, _ many: String) -> String {
    "\(count) " + (count == 1 ? one : many)
  }

  private static func quoted(_ text: String) -> String {
    "«\u{202F}\(text)\u{202F}»"
  }

  /// « a, b, c et 2 autres » : trois noms au plus.
  private static func list(_ items: [String]) -> String {
    let shown = Array(items.prefix(items.count > 3 ? 3 : items.count))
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
