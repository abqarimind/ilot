import IlotCore
import SwiftUI

/// Sous le titre du catalogue : le type en segments, la catégorie et le prix en menus compacts, puis les balises les
/// plus fréquentes. « Tout voir » n’apparaît que si un filtre ou un texte est actif.
struct CatalogueFilters: View {
  @Bindable var state: AtelierState

  var body: some View {
    VStack(alignment: .leading, spacing: Space.m) {
      // Côte à côte si la largeur le permet, sinon les menus passent sous les segments (fenêtre à 900 pt).
      ViewThatFits(in: .horizontal) {
        HStack(spacing: Space.m) {
          kinds
          Spacer(minLength: Space.m)
          menus
        }
        VStack(alignment: .leading, spacing: Space.s) {
          kinds
          menus
        }
      }
      tags
    }
  }

  private var kinds: some View {
    Picker("Type", selection: $state.catalogQuery.kind) {
      Text(CatalogText.allKinds).tag(CatalogKind?.none)
      ForEach(CatalogKind.allCases, id: \.self) { kind in
        Text(CatalogText.kinds(kind)).tag(Optional(kind))
      }
    }
    .pickerStyle(.segmented)
    .labelsHidden()
    .fixedSize()
  }

  private var menus: some View {
    HStack(spacing: Space.s) {
      Menu {
        Picker(CatalogText.categoryFilter, selection: $state.catalogQuery.category) {
          Text(CatalogText.allCategories).tag(CatalogCategory?.none)
          ForEach(CatalogCategory.allCases, id: \.self) { category in
            Text(CatalogText.category(category)).tag(Optional(category))
          }
        }
        .pickerStyle(.inline)
        .labelsHidden()
      } label: {
        Text(state.catalogQuery.category.map(CatalogText.category) ?? CatalogText.categoryFilter)
      }
      .fixedSize()
      .help(CatalogText.categoryFilter)
      Menu {
        Picker(CatalogText.priceFilter, selection: $state.catalogQuery.price) {
          Text(CatalogText.allPrices).tag(CatalogPrice?.none)
          ForEach(CatalogPrice.allCases, id: \.self) { price in
            Text(CatalogText.price(price)).tag(Optional(price))
          }
        }
        .pickerStyle(.inline)
        .labelsHidden()
      } label: {
        Text(state.catalogQuery.price.map(CatalogText.price) ?? CatalogText.priceFilter)
      }
      .fixedSize()
      .help(CatalogText.priceFilter)
    }
  }

  @ViewBuilder
  private var tags: some View {
    let shown = CatalogSearch.shownTags(state.catalog, state.catalogQuery)
    if !shown.isEmpty || !state.catalogQuery.isEmpty {
      ChipFlow(spacing: Space.s) {
        ForEach(shown, id: \.self) { tag in
          TagChip(title: CatalogText.tag(tag), selected: state.catalogQuery.tags.contains(tag)) {
            state.catalogQuery.toggle(tag: tag)
          }
        }
        if !state.catalogQuery.isEmpty {
          Button(CatalogText.allTools) { state.catalogQuery.clear() }
            .buttonStyle(.borderless)
            .font(Typo.legend)
        }
      }
      .motion(AtelierMotion.spring, value: state.catalogQuery.isEmpty)
    }
  }
}

/// Des puces à la suite, qui passent à la ligne quand la largeur manque.
/// `nonisolated` : le protocole `Layout` mesure hors de l’acteur principal ; d’où 8 en clair plutôt que `Space.s`.
nonisolated struct ChipFlow: Layout {
  var spacing: CGFloat = 8

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let lines = arrange(width: proposal.width ?? .infinity, subviews: subviews)
    let width = lines.map(\.width).max() ?? 0
    let height = lines.map(\.height).reduce(0, +) + spacing * CGFloat(max(lines.count - 1, 0))
    return CGSize(width: width, height: height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var y = bounds.minY
    for line in arrange(width: bounds.width, subviews: subviews) {
      var x = bounds.minX
      for index in line.indices {
        let size = subviews[index].sizeThatFits(.unspecified)
        subviews[index].place(at: CGPoint(x: x, y: y + (line.height - size.height) / 2), proposal: .unspecified)
        x += size.width + spacing
      }
      y += line.height + spacing
    }
  }

  private struct Line {
    var indices: [Int] = []
    var width: CGFloat = 0
    var height: CGFloat = 0
  }

  private func arrange(width: CGFloat, subviews: Subviews) -> [Line] {
    var lines: [Line] = []
    var current = Line()
    for index in subviews.indices {
      let size = subviews[index].sizeThatFits(.unspecified)
      let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
      if needed > width, !current.indices.isEmpty {
        lines.append(current)
        current = Line()
      }
      current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
      current.height = max(current.height, size.height)
      current.indices.append(index)
    }
    if !current.indices.isEmpty { lines.append(current) }
    return lines
  }
}
