import IlotCore
import SwiftUI

extension AtelierState {
  /// Le modèle choisi comme regard, s’il est connu du catalogue.
  var catalogLens: CatalogModel? {
    catalogQuery.lens.flatMap(catalog.model)
  }

  /// Va au catalogue : sur une fiche ou un modèle, ou sur la liste avec `nil`.
  func open(catalog route: CatalogRoute?) {
    place = .catalogue
    catalogPath = route.map { [$0] } ?? []
  }

  /// Une balise d’une fiche : retour à la liste, filtrée sur elle seule.
  func showCatalog(tag: String) {
    catalogQuery.focus(tag: tag)
    catalogPath = []
  }

  /// « Voir le catalogue avec ce modèle » : retour à la liste, regardée à travers lui.
  func showCatalog(lens model: String) {
    catalogQuery.lens = model
    catalogPath = []
  }
}

/// Mesures du catalogue : la liste un peu plus large que la lecture d’une fiche.
enum CatalogueMetrics {
  static let listWidth: CGFloat = 880
  static let readingWidth: CGFloat = GuideMetrics.readingWidth
}

/// La liste du catalogue, puis les fiches et les modèles ouverts : la pile donne le ‹ de la barre d’outils et ⌘[.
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

/// « Catalogue » : cet outil vaut-il encore le coup, maintenant, avec mon modèle ? Peu de texte, le détail derrière
/// un clic. Signature : le bandeau du modèle choisi dans « Vu avec ».
struct CataloguePage: View {
  @Bindable var state: AtelierState
  @FocusState private var searchFocused: Bool

  var body: some View {
    let rows = CatalogSearch.rows(state.catalog, state.catalogQuery)
    let lens = state.catalogLens
    PageScaffold {
      VStack(alignment: .leading, spacing: Space.xl) {
        header
        if state.catalog.entries.isEmpty {
          EmptyNote(symbol: "books.vertical", title: CatalogText.emptyCatalog).panel()
        } else {
          CatalogueFilters(state: state)
          if let lens { LensBanner(state: state, model: lens) }
          list(rows, lens: lens)
        }
      }
      .frame(maxWidth: CatalogueMetrics.listWidth, alignment: .leading)
    }
    .navigationTitle(CatalogText.title)
    .navigationSubtitle(CatalogText.count(rows.count))
    .searchable(text: $state.catalogQuery.text, placement: .toolbar, prompt: CatalogText.searchPrompt)
    .searchFocused($searchFocused)
    .onChange(of: state.searchRequests) { searchFocused = true }
    .toolbar {
      // Le regard d’un modèle, la séance, puis la recherche au bord (même ordre que Projets).
      ToolbarItem(placement: .primaryAction) { LensMenu(state: state) }
      SeanceToolbar(state: state)
      if #available(macOS 26, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: Space.s) {
      Text(CatalogText.headline)
        .font(Typo.signature)
        .accessibilityAddTraits(.isHeader)
      Text(CatalogText.lead)
        .font(Typo.body)
        .foregroundStyle(Tone.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  @ViewBuilder
  private func list(_ rows: [CatalogRow], lens: CatalogModel?) -> some View {
    let text = state.catalogQuery.text.trimmingCharacters(in: .whitespacesAndNewlines)
    if rows.isEmpty, !text.isEmpty {
      ContentUnavailableView(CatalogText.noResult(query: text), systemImage: "magnifyingglass",
                             description: Text(CatalogText.noResultHint))
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xl)
    } else if rows.isEmpty {
      EmptyNote(symbol: "line.3.horizontal.decrease.circle", title: CatalogText.noResult(query: "")).panel()
    } else {
      VStack(spacing: 0) {
        ForEach(rows) { row in
          if row.id != rows.first?.id { Divider().padding(.leading, 56) }
          NavigationLink(value: CatalogRoute.entry(row.id)) {
            CatalogueRow(row: row, lens: lens)
          }
          .buttonStyle(CardPressStyle())
        }
      }
      .panel(padding: Space.xs)
      .motion(AtelierMotion.spring, value: rows.map(\.id))
    }
  }
}

/// « Vu avec » : aucun modèle, ou l’un des modèles marquants, du plus récent au plus ancien.
private struct LensMenu: View {
  @Bindable var state: AtelierState

  var body: some View {
    Menu {
      Picker(CatalogText.lensMenu, selection: $state.catalogQuery.lens) {
        Text(CatalogText.noLens).tag(String?.none)
        ForEach(state.catalog.models) { model in
          Text(model.name).tag(Optional(model.id))
        }
      }
      .pickerStyle(.inline)
      .labelsHidden()
    } label: {
      Label(CatalogText.lensLabel(state.catalogLens), systemImage: state.catalogLens == nil ? "eye" : "eye.fill")
        .labelStyle(.titleAndIcon)
    }
    .disabled(state.catalog.models.isEmpty)
    .help(CatalogText.lensMenu)
  }
}

/// Le modèle choisi dans « Vu avec » : ce qu’il est, ce qu’il change, et combien d’outils il touche.
private struct LensBanner: View {
  let state: AtelierState
  let model: CatalogModel

  var body: some View {
    let digest = state.catalog.digest(model)
    VStack(alignment: .leading, spacing: Space.m) {
      VStack(alignment: .leading, spacing: Space.xs) {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
          Text(model.name)
            .font(Typo.section)
            .foregroundStyle(Tone.primary)
          Text(CatalogText.day(model.arrival))
            .font(Typo.secondary)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
        }
        if !model.change.isEmpty {
          Text(model.change)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      HStack(alignment: .center, spacing: Space.l) {
        counts(digest)
        Spacer(minLength: Space.m)
        Button(CatalogText.showChanges) {
          state.catalogPath.append(.model(model.id))
        }
        .buttonStyle(.bordered)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
    .accessibilityElement(children: .contain)
  }

  @ViewBuilder
  private func counts(_ digest: ModelDigest) -> some View {
    if digest.isEmpty {
      Text(CatalogText.digestCounts(digest))
        .font(Typo.body)
        .foregroundStyle(Tone.secondary)
    } else {
      HStack(spacing: Space.m) {
        ForEach(digest.groups, id: \.group) { group in
          Label {
            Text(CatalogText.groupCount(group.group, group.entries.count))
          } icon: {
            Image(systemName: CatalogSymbol.group(group.group))
              .foregroundStyle(Tone.secondary)
          }
          .font(Typo.body)
          .monospacedDigit()
          .foregroundStyle(Tone.primary)
          .lineLimit(1)
          .fixedSize()
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(CatalogText.digestCounts(digest))
    }
  }
}
