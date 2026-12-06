import IlotCore
import SwiftUI

/// Ce qu’un modèle a changé dans le catalogue : ce qu’il est, puis les outils renforcés, transformés, en recul et à
/// revoir. Un groupe vide n’est pas montré.
struct CatalogueModelPage: View {
  let state: AtelierState
  let model: CatalogModel

  var body: some View {
    let digest = state.catalog.digest(model)
    PageScaffold {
      VStack(alignment: .leading, spacing: Space.xl) {
        header
        if digest.isEmpty {
          EmptyNote(symbol: CatalogSymbol.effect(.unchanged), title: CatalogText.modelUnchanged).panel()
        } else {
          ForEach(digest.groups, id: \.group) { group in
            section(group.group, entries: group.entries)
          }
        }
      }
      .frame(maxWidth: CatalogueMetrics.readingWidth, alignment: .leading)
    }
    .navigationTitle(model.name)
    .navigationSubtitle(CatalogText.digestCounts(digest))
    .toolbar { SeanceToolbar(state: state) }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: Space.s) {
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(model.name)
          .font(Typo.signature)
          .accessibilityAddTraits(.isHeader)
        Text(CatalogText.modelFacts(model))
          .font(Typo.secondary)
          .monospacedDigit()
          .foregroundStyle(Tone.secondary)
      }
      if !model.change.isEmpty {
        Text(model.change)
          .font(Typo.body)
          .foregroundStyle(Tone.primary)
          .fixedSize(horizontal: false, vertical: true)
      }
      Button {
        state.showCatalog(lens: model.id)
      } label: {
        Label(CatalogText.showCatalogWithModel, systemImage: "eye")
      }
      .buttonStyle(.bordered)
      .padding(.top, Space.xs)
    }
  }

  private func section(_ group: DigestGroup, entries: [CatalogEntry]) -> some View {
    VStack(alignment: .leading, spacing: Space.m) {
      SectionHeader(title: CatalogText.group(group), detail: String(entries.count))
      VStack(spacing: 0) {
        ForEach(entries) { entry in
          if entry.id != entries.first?.id { Divider().padding(.leading, Space.xxl + Space.s) }
          NavigationLink(value: CatalogRoute.entry(entry.id)) {
            DigestRow(entry: entry, symbol: CatalogSymbol.group(group),
                      note: CatalogText.digestNote(state.catalog.standing(of: entry, with: model), entry: entry))
          }
          .buttonStyle(CardPressStyle())
        }
      }
      .panel(padding: Space.xs)
    }
  }
}

/// Une ligne compacte d’un groupe : le sens de l’effet, le nom de l’outil et l’avis lié, sur une ligne.
private struct DigestRow: View {
  let entry: CatalogEntry
  let symbol: String
  let note: String
  @State private var hovering = false

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
      Image(systemName: symbol)
        .font(Typo.secondary)
        .foregroundStyle(Tone.secondary)
        .frame(width: 20)
        .accessibilityHidden(true)
      Text(entry.name)
        .font(Typo.rowTitle)
        .foregroundStyle(Tone.primary)
        .lineLimit(1)
        .layoutPriority(1)
      Text(note)
        .font(Typo.secondary)
        .foregroundStyle(Tone.secondary)
        .lineLimit(1)
        .truncationMode(.tail)
      Spacer(minLength: Space.s)
      Image(systemName: "chevron.right")
        .font(Typo.legend.weight(.semibold))
        .foregroundStyle(Tone.secondary)
        .accessibilityHidden(true)
    }
    .padding(.horizontal, Space.m)
    .padding(.vertical, Space.s + Space.xs)
    .background {
      if hovering { RoundedRectangle(cornerRadius: Radius.row, style: .continuous).fill(Tone.hover) }
    }
    .contentShape(Rectangle())
    .onHover { hovering = $0 }
    .accessibilityElement(children: .combine)
  }
}
