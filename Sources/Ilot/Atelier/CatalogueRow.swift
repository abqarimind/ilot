import AppKit
import IlotCore
import SwiftUI

/// Une ligne du catalogue : le type en pastille, le nom et ce que fait l’outil ; à droite le prix, l’open source et le
/// statut. Avec un modèle choisi, le statut cède la place à l’état de l’outil face à ce modèle.
struct CatalogueRow: View {
  let row: CatalogRow
  /// Les logos des fiches, trouvés dans la base ; sans logo, le symbole du type.
  var logos: [String: NSImage] = [:]
  /// Le modèle choisi dans « Vu avec ».
  let lens: CatalogModel?
  @State private var hovering = false

  var body: some View {
    let entry = row.entry
    HStack(spacing: Space.m) {
      CatalogBadge(entry: entry, logos: logos)
      VStack(alignment: .leading, spacing: 2) {
        Text(entry.name)
          .font(Typo.rowTitle)
          .foregroundStyle(Tone.primary)
          .lineLimit(1)
        if !entry.summary.isEmpty {
          Text(entry.summary)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
            .truncationMode(.tail)
        }
        // Sans regard, une fiche à revoir le dit discrètement ; avec un regard, la colonne de droite le dit déjà.
        if lens == nil, let model = row.pending {
          Label(CatalogText.pending(model), systemImage: CatalogSymbol.pending)
            .font(Typo.legend)
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
        }
      }
      Spacer(minLength: Space.m)
      VStack(alignment: .trailing, spacing: 2) {
        HStack(spacing: Space.s) {
          if let price = entry.price { Text(CatalogText.price(price)) }
          if entry.openSource == true { Text(CatalogText.openSource) }
        }
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
        .lineLimit(1)
        trailingState
      }
      .layoutPriority(1)
      Image(systemName: "chevron.right")
        .font(Typo.legend.weight(.semibold))
        .foregroundStyle(Tone.secondary)
        .accessibilityHidden(true)
    }
    .padding(.horizontal, Space.m)
    .padding(.vertical, Space.m)
    .background {
      if hovering { RoundedRectangle(cornerRadius: Radius.row, style: .continuous).fill(Tone.hover) }
    }
    .contentShape(Rectangle())
    .onHover { hovering = $0 }
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder
  private var trailingState: some View {
    if let lens, let standing = row.standing, standing != .unaffected {
      HStack(spacing: Space.xs) {
        if let symbol = CatalogSymbol.standing(standing) {
          Image(systemName: symbol).accessibilityHidden(true)
        }
        Text(CatalogText.standing(standing, model: lens))
      }
      .font(Typo.legend)
      .foregroundStyle(standing == .unaffected ? Tone.secondary : Tone.primary)
      .lineLimit(1)
    } else {
      Text(CatalogText.status(row.entry.status))
        .font(Typo.legend)
        .foregroundStyle(Tone.primary)
        .lineLimit(1)
    }
  }
}
