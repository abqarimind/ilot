import AppKit
import IlotCore
import SwiftUI

/// Une carte d’étagère : l’outil et ce qu’en faire, pourquoi lui, quand s’en passer, puis sa place et qui le dit. Toute
/// la carte mène à la fiche. Le verdict reste neutre : l’ambre ne dit que « à toi ».
struct CatalogueCard: View {
  let pick: CatalogPick
  /// L’étagère de la carte : la puce ne dit que le verdict inattendu sur elle.
  let shelf: CatalogShelf.Kind
  /// Le modèle regardé, pour dire « Plus besoin avec… ».
  let model: CatalogModel?
  /// Les logos des fiches, trouvés dans la base ; sans logo, le symbole du type.
  var logos: [String: NSImage] = [:]
  @State private var hovering = false

  var body: some View {
    let entry = pick.entry
    NavigationLink(value: CatalogRoute.entry(entry.id)) {
      VStack(alignment: .leading, spacing: Space.s) {
        title
        if let why = entry.latestWhy?.why {
          Text(why)
            .font(Typo.body)
            .foregroundStyle(Tone.primary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        if let line = entry.latestNotIf {
          Text(CatalogReasonText.reason(.notIf(line)))
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
        footer
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .contentShape(Rectangle())
      .panel()
      .background {
        if hovering { RoundedRectangle(cornerRadius: Radius.panel, style: .continuous).fill(Tone.hover) }
      }
    }
    .buttonStyle(CardPressStyle())
    .onHover { hovering = $0 }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(CatalogReasonText.cardLabel(pick, model: model))
    .accessibilityAddTraits(.isButton)
  }

  /// Le type en pastille et le nom ; le verdict inattendu à droite, ou dessous si la place manque.
  @ViewBuilder
  private var title: some View {
    let entry = pick.entry
    let name = HStack(alignment: .center, spacing: Space.s) {
      CatalogBadge(entry: entry, logos: logos, size: 24)
      Text(entry.name)
        .font(Typo.rowTitle)
        .foregroundStyle(Tone.primary)
        .lineLimit(1)
    }
    if let verdict = CatalogShelfText.cardVerdict(pick, on: shelf, model: model) {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .center, spacing: Space.s) {
          name.fixedSize()
          Spacer(minLength: Space.s)
          StaticChip(title: verdict).fixedSize()
        }
        VStack(alignment: .leading, spacing: Space.s) {
          name
          StaticChip(title: verdict)
        }
      }
    } else {
      name
    }
  }

  /// Sa place (ou ce qui est déjà là), puis la signature de l’avis.
  private var footer: some View {
    let entry = pick.entry
    return VStack(alignment: .leading, spacing: 2) {
      if let note = pick.footnote(on: shelf) {
        Text(CatalogReasonText.reason(note))
      }
      if let line = entry.latestWhy ?? entry.currentRelevance {
        Text(CatalogReasonText.signature(line))
      }
    }
    .font(Typo.legend)
    .foregroundStyle(Tone.secondary)
    .lineLimit(1)
  }
}
