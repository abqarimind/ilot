import IlotCore

/// Où l’on est dans la barre latérale : une page, ou les projets d’un client (sa clé, voir `ProjectPaths.clientKey`).
enum AtelierPlace: Hashable {
  case today
  case projects
  case client(String)
  case week
  case catalogue
  case guides

  var title: String {
    switch self {
    case .today: "Aujourd’hui"
    case .projects: "Projets"
    case .client: "Client"
    case .week: "Semaine"
    case .catalogue: CatalogText.title
    case .guides: "Guides"
    }
  }

  var symbol: String {
    switch self {
    case .today: "sun.max"
    case .projects: "square.grid.2x2"
    case .client: "folder"
    case .week: "chart.bar.xaxis"
    case .catalogue: "books.vertical"
    case .guides: "text.book.closed"
    }
  }

  /// Pages de la barre latérale, dans l’ordre des raccourcis ⌘1 à ⌘3.
  static let pages: [AtelierPlace] = [.today, .projects, .week]

  /// Pages où l’on fait un détour (catalogue, guides) : on y vient pour chercher ou apprendre, pas dix fois par jour,
  /// donc sans raccourci. En revenir là d’où l’on venait retrouve la fiche qu’on lisait.
  var isDetour: Bool {
    switch self {
    case .catalogue, .guides: true
    case .today, .projects, .client, .week: false
    }
  }
}

/// Une page de la pile du catalogue : la fiche d’un outil, ou ce qu’un modèle a changé (par leur slug).
nonisolated enum CatalogRoute: Hashable {
  case entry(String)
  case model(String)
  /// Le mur de classement.
  case sort
}

extension AtelierState {
  /// La pile de la page affichée a une page à refermer (‹, ⌘[) ; dans le catalogue, la liste complète ramène aux
  /// étagères.
  var canGoBack: Bool {
    switch place {
    case .guides?: !guidePath.isEmpty
    case .catalogue?: !catalogPath.isEmpty || catalogListing
    default: !projectPath.isEmpty
    }
  }

  /// Revient d’un cran dans la pile de la page affichée.
  func goBack() {
    switch place {
    case .guides?: _ = guidePath.popLast()
    case .catalogue?: if catalogPath.isEmpty { showShelves() } else { _ = catalogPath.popLast() }
    default: _ = projectPath.popLast()
    }
  }
}
