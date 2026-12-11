import Foundation

/// Les guides de l’Atelier, dans l’ordre de lecture : comment se servir d’Îlot et ce qu’est un playbook, dit simplement.
public enum GuideID: String, CaseIterable, Identifiable, Sendable {
  case start
  case island
  case playbooks
  case projects
  case writing
  case sharing
  case base
  case loops

  public var id: String { rawValue }
}

/// Un morceau de guide. Les vues l’affichent tel quel ; le texte, les schémas et les liens sont décidés ici.
public enum GuideBlock: Equatable, Sendable {
  case text(String)
  /// Intertitre.
  case heading(String)
  /// Une suite de gestes numérotés.
  case steps([String])
  /// Des mots et ce qu’ils veulent dire.
  case terms([GuideTerm])
  /// L’idée à garder, mise à part.
  case tip(String)
  /// Un schéma dessiné avec les composants de l’app et des données inventées.
  case figure(GuideFigure)
  /// Un fichier d’exemple, en monospace.
  case example(title: String, markdown: String)
  /// Un bouton qui mène à l’endroit dont parle le guide.
  case link(GuideLink)
}

public struct GuideTerm: Equatable, Sendable {
  public var term: String
  public var meaning: String
  /// Le terme est un morceau de fichier (`fichiers:`) : il s’affiche en monospace.
  public var isCode: Bool

  public init(_ term: String, _ meaning: String) {
    self.term = term
    self.meaning = meaning
    isCode = false
  }

  public init(code term: String, _ meaning: String) {
    self.term = term
    self.meaning = meaning
    isCode = true
  }
}

/// Les schémas des guides. Chacun a son texte d’accessibilité : un lecteur d’écran lit ce que le dessin montre.
public enum GuideFigure: String, CaseIterable, Sendable {
  /// Tes sessions, l’îlot, l’Atelier : qui fait quoi.
  case overview
  /// L’îlot au repos, puis quand une session t’attend.
  case island
  /// Une étape : le prompt, le travail de l’agent, le fichier, ta décision.
  case stageAnatomy
  /// Les étapes du playbook fourni, avec le fichier de chacune.
  case stageList
  /// L’anneau d’un projet.
  case ring
  /// La prochaine porte d’un projet.
  case gate
  /// Les fichiers d’un dossier, et l’étape qu’Îlot en déduit.
  case detection

  public var accessibilityLabel: String {
    switch self {
    case .overview:
      "Schéma : tes sessions Claude Code travaillent ; l’îlot, dans l’encoche, dit laquelle t’attend ; l’Atelier suit chaque projet étape par étape."
    case .island:
      "Schéma : au repos, l’îlot se confond avec l’encoche. Quand une session t’attend, il s’ouvre : « \(GuideSamples.waitingProject) t’attend », le résumé Objectif, Fait, Ensuite, et les boutons Reporter et Reprendre."
    case .stageAnatomy:
      "Schéma d’une étape : tu donnes le prompt, l’agent travaille et écrit un fichier, puis une personne prend la décision de sortie avant l’étape suivante."
    case .stageList:
      "Les étapes du playbook \(GuideSamples.playbook.title) : "
        + GuideSamples.playbook.stages.map { "\($0.title), qui produit \($0.artifacts.first ?? "un fichier")" }.joined(separator: " ; ")
    case .ring:
      "Anneau d’un projet : \(GuideSamples.playbook.stages.count) arcs, un par étape. Les étapes faites sont grises, l’étape en cours, \(GuideSamples.gateStage.title), est la plus sombre ; au centre, le numéro du cycle."
    case .gate:
      "La prochaine porte d’un projet : l’étape \(GuideSamples.gateStage.title), le fichier \(GuideSamples.gateStage.artifacts.first ?? ""), la décision de sortie, et les boutons Copier le prompt et Porte franchie."
    case .detection:
      "Le dossier d’un projet : " + GuideSamples.detectionFiles.map(\.path).joined(separator: ", ")
        + ". Îlot en déduit l’étape proposée : \(GuideSamples.proposedStage.title)."
    }
  }
}

/// Où mène un lien de guide.
public enum GuideLink: Equatable, Sendable {
  case guide(GuideID)
  case settings(SettingsPane)
  case projects
  case today

  public var title: String {
    switch self {
    case .guide(let id): "Lire « \(Guide.guide(id).title) »"
    case .settings(let pane): "Ouvrir Réglages › \(pane.title)"
    case .projects: "Voir mes projets"
    case .today: "Voir Aujourd’hui"
    }
  }

  public var symbol: String {
    switch self {
    case .guide: "arrow.right"
    case .settings: "gearshape"
    case .projects: "square.grid.2x2"
    case .today: "sun.max"
    }
  }
}

public struct Guide: Equatable, Sendable, Identifiable {
  public var id: GuideID
  public var title: String
  /// Symbole SF de la ligne.
  public var symbol: String
  /// Une phrase : ce que le guide t’apprend.
  public var summary: String
  public var blocks: [GuideBlock]

  public init(id: GuideID, title: String, symbol: String, summary: String, blocks: [GuideBlock]) {
    self.id = id
    self.title = title
    self.symbol = symbol
    self.summary = summary
    self.blocks = blocks
  }

  /// Tous les guides, dans l’ordre de lecture.
  public static let all: [Guide] = GuideID.allCases.map(guide)

  public static func guide(_ id: GuideID) -> Guide {
    switch id {
    case .start: start
    case .island: island
    case .playbooks: playbooks
    case .projects: projects
    case .writing: writing
    case .sharing: sharing
    case .base: base
    case .loops: loops
    }
  }

  /// Rang du guide, à partir de 1.
  public var position: Int { (GuideID.allCases.firstIndex(of: id) ?? 0) + 1 }

  /// Le guide à lire ensuite ; `nil` après le dernier.
  public var next: GuideID? {
    let all = GuideID.allCases
    guard let index = all.firstIndex(of: id), index + 1 < all.count else { return nil }
    return all[index + 1]
  }

  /// Tout le texte du guide, schémas exceptés.
  public var texts: [String] {
    [title, summary] + blocks.flatMap { block -> [String] in
      switch block {
      case .text(let text), .heading(let text), .tip(let text): [text]
      case .steps(let steps): steps
      case .terms(let terms): terms.flatMap { [$0.term, $0.meaning] }
      case .figure: []
      case .example(let title, _): [title]
      case .link(let link): [link.title]
      }
    }
  }

  /// Minutes de lecture, à 180 mots par minute (un schéma compte pour une phrase).
  public var readingMinutes: Int {
    let words = texts.reduce(0) { $0 + $1.split(whereSeparator: \.isWhitespace).count }
    let figures = blocks.filter { if case .figure = $0 { true } else { false } }.count
    return max(1, Int((Double(words + figures * 20) / 180).rounded()))
  }
}

/// Textes des guides : espace fine insécable avant les unités.
public enum GuideText {
  /// « 2 min de lecture ».
  public static func readingTime(minutes: Int) -> String {
    "\(minutes)\u{202F}min de lecture"
  }

  /// « Guide 2 sur 5 ».
  public static func position(_ guide: Guide) -> String {
    "Guide \(guide.position) sur \(GuideID.allCases.count)"
  }
}

public extension GuideText {
  /// L’entrée du menu Aide.
  static let allGuides = "Guides d’Îlot"
  /// En tête de la liste des guides.
  static let indexTitle = "Îlot te dit quand c’est à toi"
  static let indexLead = "Tes agents travaillent. L’îlot te dit lequel t’attend, l’Atelier suit chaque projet étape par étape. Ces guides t’expliquent le tout en quelques minutes."
  static let indexSection = "Les guides"
  static let next = "Guide suivant"
  static let tip = "À retenir"
  static let copyExample = "Copier l’exemple"
  static let copied = "Copié"
  /// Lien vers le guide des playbooks, là où l’on en choisit un.
  static let whatIsAPlaybook = "Qu’est-ce qu’un playbook ?"

  /// « 5 guides · 9 min ».
  static func indexDetail(_ guides: [Guide]) -> String {
    "\(guides.count) guides · \(guides.reduce(0) { $0 + $1.readingMinutes })\u{202F}min"
  }

  /// Les trois colonnes du schéma d’ensemble : qui, et ce qu’il fait.
  static let overview: [(title: String, detail: String)] = [
    ("Tes sessions", "Claude Code travaille, dans plusieurs projets à la fois."),
    ("L’îlot", "Dans l’encoche, il te dit laquelle t’attend."),
    ("L’Atelier", "Il suit chaque projet, porte après porte."),
  ]

  /// Les quatre temps d’une étape : symbole, qui agit, ce qui en sort.
  static var anatomy: [(symbol: String, title: String, detail: String)] {
    let stage = GuideSamples.playbook.stages[1]
    return [
      ("doc.on.doc", "Le prompt", "Tu le colles dans Claude Code"),
      ("terminal", "L’agent travaille", "Il lit le fichier d’avant"),
      ("doc.text", "Le fichier", stage.artifacts.first ?? ""),
      ("person.crop.circle.badge.checkmark", "La décision", "Une personne valide"),
    ]
  }

  static let anatomyLoop = "Puis l’étape suivante lit le fichier, et tout recommence."
  static let islandRest = "Au repos"
  static let islandWaiting = "Une session t’attend"
  static let ringDone = "Faites"
  static let ringCurrent = "En cours"
  static let ringNext = "À venir"
  static let working = "au travail"
}
