import IlotCore
import SwiftUI

/// Mesures du catalogue : la liste un peu plus large que la lecture d’une fiche, des cartes d’au moins 260 pt.
enum CatalogueMetrics {
  static let listWidth: CGFloat = 880
  static let readingWidth: CGFloat = GuideMetrics.readingWidth
  static let cardWidth: CGFloat = 260
}

/// Les étagères, puis les fiches et les modèles ouverts : la pile donne le ‹ de la barre d’outils et ⌘[.
struct CatalogueStack: View {
  @Bindable var state: AtelierState

  var body: some View {
    NavigationStack(path: $state.catalogPath) {
      CataloguePage(state: state)
        .navigationDestination(for: CatalogRoute.self) { route in
          switch route {
          case .entry(let id):
            if let entry = state.catalog.entry(id) {
              CatalogueEntryPage(state: state, entry: entry)
            } else {
              missing(CatalogText.missingEntry)
            }
          case .model(let id):
            if let model = state.catalog.model(id) {
              CatalogueModelPage(state: state, model: model)
            } else {
              missing(CatalogText.missingModel)
            }
          case .sort:
            CatalogueSortPage(state: state)
          }
        }
    }
  }

  private func missing(_ title: String) -> some View {
    EmptyNote(symbol: "questionmark.square.dashed", title: title)
      .padding(Space.xxl)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .toolbar { SeanceToolbar(state: state) }
  }
}

/// « Catalogue » : avec ce projet, à cette étape, avec ce modèle et ce que j’ai déjà, qu’est-ce qui vaut le coup ?
/// La barre de contexte (signature), les étagères, puis tout le catalogue replié. Une recherche bascule sur la liste.
struct CataloguePage: View {
  @Bindable var state: AtelierState
  @FocusState private var searchFocused: Bool

  var body: some View {
    let listing = state.catalogListing
    let rows = state.catalogRows
    PageScaffold {
      VStack(alignment: .leading, spacing: Space.xl) {
        if state.catalog.entries.isEmpty {
          EmptyNote(symbol: "books.vertical", title: CatalogText.emptyCatalog).panel()
        } else if listing {
          backToShelves
          CatalogueList(state: state, rows: rows)
        } else {
          shelves
        }
      }
      .frame(maxWidth: CatalogueMetrics.listWidth, alignment: .leading)
    }
    .navigationTitle(CatalogText.title)
    .navigationSubtitle(CatalogText.count(listing ? rows.count : state.catalog.entries.count))
    .searchable(text: $state.catalogQuery.text, placement: .toolbar, prompt: CatalogText.searchPrompt)
    .searchFocused($searchFocused)
    .onChange(of: state.searchRequests) { searchFocused = true }
    .toolbar {
      // La séance, puis la recherche au bord (même ordre que Projets).
      ToolbarItem(placement: .primaryAction) {
        Button {
          state.catalogPath = [.sort]
        } label: {
          Label(CatalogSortText.open, systemImage: "square.stack.3d.down.right")
        }
        .help(CatalogSortText.openHelp)
        .disabled(state.catalog.entries.isEmpty)
      }
      SeanceToolbar(state: state)
      if #available(macOS 26, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
    }
  }

  /// Revenir aux étagères : la recherche et les filtres sont vidés, le modèle choisi reste.
  private var backToShelves: some View {
    Button {
      state.showShelves()
    } label: {
      Label(CatalogShelfText.backToShelves, systemImage: "chevron.left")
    }
    .buttonStyle(.borderless)
    .font(Typo.secondary)
  }

  @ViewBuilder
  private var shelves: some View {
    let context = state.catalogContext
    CatalogueContextBar(state: state, context: context)
    if context.playbook == nil {
      EmptyNote(symbol: "square.stack.3d.up", title: CatalogShelfText.noProject,
                detail: CatalogShelfText.noProjectDetail)
        .panel()
    }
    ForEach(state.catalogShelves(context)) { shelf in
      CatalogueShelf(state: state, shelf: shelf, context: context)
    }
    CatalogueAllTools(state: state)
  }
}

extension AtelierState {
  /// La page montre la liste complète : « Tout le catalogue », une recherche ou un filtre.
  var catalogListing: Bool {
    catalogShowsAll || !catalogQuery.isEmpty
  }

  /// Retour aux étagères depuis la liste.
  func showShelves() {
    catalogQuery.clear()
    catalogShowsAll = false
  }

  /// Les lignes de la liste complète : recherche et filtres, regardées à travers le modèle choisi.
  var catalogRows: [CatalogRow] {
    var query = catalogQuery
    query.lens = preferences.catalogModel
    return CatalogSearch.rows(catalog, query)
  }
}
