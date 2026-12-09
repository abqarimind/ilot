import IlotCore
import SwiftUI

/// « Tout le catalogue », sous les étagères : la liste complète, avec ses filtres, à la place des étagères.
struct CatalogueAllTools: View {
  let state: AtelierState

  var body: some View {
    VStack(alignment: .leading, spacing: Space.l) {
      Divider()
      Button {
        state.catalogShowsAll = true
      } label: {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
          Text(CatalogShelfText.allCatalog)
            .font(Typo.section)
            .foregroundStyle(Tone.primary)
          Text(String(state.catalog.entries.count))
            .font(Typo.secondary)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
          Image(systemName: "chevron.right")
            .font(Typo.legend.weight(.semibold))
            .foregroundStyle(Tone.secondary)
            .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(CardPressStyle())
    }
  }
}

/// La liste complète : filtres, bandeau du modèle choisi, puis une ligne par outil.
struct CatalogueList: View {
  @Bindable var state: AtelierState
  let rows: [CatalogRow]

  var body: some View {
    let lens = state.catalogLens
    VStack(alignment: .leading, spacing: Space.xl) {
      CatalogueFilters(state: state)
      if let lens { LensBanner(state: state, model: lens) }
      list(lens: lens)
    }
  }

  @ViewBuilder
  private func list(lens: CatalogModel?) -> some View {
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
            CatalogueRow(row: row, logos: state.catalogLogos, lens: lens)
          }
          .buttonStyle(CardPressStyle())
        }
      }
      .panel(padding: Space.xs)
      .motion(AtelierMotion.spring, value: rows.map(\.id))
    }
  }
}

/// Le modèle choisi : ce qu’il est, ce qu’il change, et combien d’outils il touche.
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
