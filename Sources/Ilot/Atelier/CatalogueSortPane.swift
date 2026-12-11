import AppKit
import IlotCore
import SwiftUI

/// La fiche de l’outil survolé ou choisi, à droite du mur : ce qu’il fait, quand s’en passer, ce qu’on en sait, et la
/// raison du choix, d’un mot.
struct CatalogueSortPane: View {
  let state: AtelierState
  let entry: CatalogEntry?
  let setReason: (RankingReason?, String) -> Void

  var body: some View {
    Group {
      if let entry {
        VStack(alignment: .leading, spacing: 0) {
          sheet(entry)
          Divider().padding(.top, Space.m)
          reasons(entry)
        }
        .id(entry.id)
        .transition(.opacity)
      } else {
        Text(CatalogSortText.nothingSelected).font(Typo.secondary).foregroundStyle(Tone.secondary)
          .multilineTextAlignment(.center).frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .padding(Space.l)
    .frame(maxHeight: .infinity, alignment: .top)
    .animation(AtelierMotion.appear, value: entry?.id)
  }

  private func sheet(_ entry: CatalogEntry) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: Space.m) {
        CatalogBadge(entry: entry, logos: state.catalogLogos, size: 56)
        VStack(alignment: .leading, spacing: 2) {
          Text(entry.name).font(.title3.weight(.semibold)).lineLimit(2)
          Text(SortFacts.line(entry)).font(Typo.axis).foregroundStyle(Tone.secondary)
        }
      }
      Text(entry.latestWhy?.why ?? entry.summary).font(Typo.opinion)
        .fixedSize(horizontal: false, vertical: true).padding(.top, Space.l)
      if let notIf = entry.latestNotIf?.notIf {
        (Text(CatalogSortText.notIf + " ").fontWeight(.semibold) + Text(notIf.prefix(1).lowercased() + notIf.dropFirst())
          .foregroundStyle(Tone.secondary))
          .font(Typo.secondary).fixedSize(horizontal: false, vertical: true).padding(.top, Space.s)
      }
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: Space.s) {
          ForEach(Array(entry.relevance.enumerated()), id: \.offset) { _, line in
            if !line.text.isEmpty {
              Text(line.text).font(Typo.axis).foregroundStyle(Tone.secondary).fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        .padding(.leading, Space.m)
        .overlay(alignment: .leading) { Rectangle().fill(Tone.separator).frame(width: 1) }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(.top, Space.m)
      Button(CatalogSortText.openEntry) { state.open(catalog: .entry(entry.id)) }
        .buttonStyle(.borderless).font(Typo.axis).padding(.top, Space.s)
    }
  }

  private func reasons(_ entry: CatalogEntry) -> some View {
    let current = state.catalogRanking.reasons[entry.id]
    return VStack(alignment: .leading, spacing: Space.s) {
      Text(CatalogSortText.reasonHeading.uppercased())
        .font(.system(size: 10, weight: .semibold)).tracking(0.7).foregroundStyle(Tone.secondary)
      ChipFlow(spacing: 5) {
        ForEach(RankingReason.allCases, id: \.self) { reason in
          let on = current == reason
          Button {
            setReason(on ? nil : reason, entry.id)
          } label: {
            Text(CatalogSortText.reason(reason)).font(Typo.axis.weight(on ? .semibold : .regular))
              .foregroundStyle(on ? Signal.waiting : Tone.secondary)
              .padding(.horizontal, 10).padding(.vertical, 4)
              .background(Capsule().fill(on ? Signal.waiting.opacity(0.12) : .clear))
              .overlay { Capsule().strokeBorder(Tone.separator, lineWidth: on ? 0 : 1) }
          }
          .buttonStyle(.plain)
        }
      }
      .animation(AtelierMotion.press, value: current)
    }
    .padding(.top, Space.m)
  }
}
