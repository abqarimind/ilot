import Foundation

/// Les textes de l’affiche d’un playbook.
public enum PosterText {
  public static let sheetTitle = "Affiche du playbook"
  public static let open = "Affiche"
  public static let openHelp = "Le playbook d’un coup d’œil : ses outils, le geste des agents à chaque étape, et ce que toi seul fais"
  public static let replay = "Rejouer"
  public static let replayHelp = "Rejoue l’explication du playbook, étape par étape"
  public static let openFile = "Ouvrir le playbook"
  public static let openFileHelp = "Ouvre le fichier du playbook dans ton éditeur, pour le détail de chaque étape"
  public static let close = "Fermer"
  public static let start = "Départ"
  public static let end = "Livré"
  public static let agentsHeading = "Comment travaillent les agents"
  public static let humanHeading = "Où tu interviens"
  public static let provider = "fournisseur"
  public static let tool = "outil"

  /// « Playbook · v1.0.0 · Atelier Fanal » ; sans version ni auteur, « Playbook ».
  public static func kicker(version: String?, authors: [String], source: String?) -> String {
    var parts = ["Playbook"]
    if let version, !version.isEmpty { parts.append("v" + version) }
    if !authors.isEmpty { parts.append(authors.joined(separator: ", ")) } else if let source, !source.contains("://") {
      parts.append(source)
    }
    return parts.joined(separator: " · ")
  }

  /// « 02 », ou « Départ » et « Livré » aux deux bouts.
  public static func mark(_ stage: PlaybookPoster.Stage) -> String {
    switch stage.mark {
    case .start: return start
    case .end: return end
    case .middle: return String(format: "%02d", stage.number)
    }
  }

  public static func pattern(_ pattern: AgentPattern) -> String {
    switch pattern {
    case .chain: return "Enchaîner"
    case .parallel: return "En parallèle"
    case .route: return "Aiguiller"
    case .orchestrate: return "Orchestrer"
    case .confront: return "Confronter"
    }
  }

  /// Ce que font les agents, en une phrase : l’aide au survol du dessin.
  public static func patternMeaning(_ pattern: AgentPattern) -> String {
    switch pattern {
    case .chain: return "chaque agent passe son travail au suivant"
    case .parallel: return "plusieurs agents en même temps, puis on rassemble"
    case .route: return "le cas choisit la voie ; une seule est suivie"
    case .orchestrate: return "un agent répartit le travail, puis assemble"
    case .confront: return "un agent propose, un autre critique, on reprend"
    }
  }

  /// Le libellé d’une balise : le sien, sinon celui du geste.
  public static func act(_ act: HumanAct) -> String {
    act.label ?? actKind(act.kind)
  }

  public static func actKind(_ kind: HumanAct.Kind) -> String {
    switch kind {
    case .decide: return "Tu décides"
    case .steer: return "Tu orientes"
    case .pay: return "Tu paies"
    case .account: return "Tu crées un compte"
    case .signIn: return "Tu te connectes"
    }
  }

  /// « +2 autres » sous les outils, « +1 » derrière une balise.
  public static func moreTools(_ count: Int) -> String { "+\(count) \(count > 1 ? "autres" : "autre")" }
  public static func moreActs(_ count: Int) -> String { "+\(count)" }

  /// « 5 étapes », puis « tu interviens 6 fois » et le détail, sans les gestes absents.
  public static func counts(_ counts: PlaybookPoster.Counts) -> (stages: String, total: String, detail: [String]) {
    func plural(_ n: Int, _ one: String, _ many: String) -> String? { n == 0 ? nil : "\(n) \(n > 1 ? many : one)" }
    let detail = [plural(counts.decisions, "décision", "décisions"), plural(counts.steers, "orientation", "orientations"),
                  plural(counts.payments, "paiement", "paiements"), plural(counts.accesses, "accès", "accès")]
      .compactMap { $0 }
    let total = counts.total == 0 ? "les agents font tout" : "tu interviens \(counts.total) fois"
    return (plural(counts.stages, "étape", "étapes") ?? "aucune étape", total, detail)
  }

  /// « Avec Nano Banana Pro (pour générer), Opus 5.5 (pour exécuter). »
  public static func using(_ tools: [PlaybookPoster.Tool]) -> String? {
    guard !tools.isEmpty else { return nil }
    return "Avec " + tools.map { $0.name + ($0.purpose.map { " (pour \($0))" } ?? "") }.joined(separator: ", ") + "."
  }
}
