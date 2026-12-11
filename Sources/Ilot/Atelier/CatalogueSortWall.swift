import AppKit
import IlotCore
import SwiftUI

/// Le mur lui-même : les zones, puis toutes les tuiles posées aux cadres calculés par `CatalogBoardLayout`. Une tuile
/// qui change de cadre y glisse ; celle qu’on tient suit le pointeur.
struct CatalogueSortWall: View {
  let state: AtelierState
  let board: CatalogBoard
  let layout: CatalogBoardLayout
  let selected: String?
  let bubble: String?
  let drag: SortDrag?
  let nudge: SortNudge?
  let hover: (String?) -> Void
  let tap: (String) -> Void
  let toggle: (CatalogBoard.Zone) -> Void
  let dragChanged: (String, DragGesture.Value, CGRect) -> Void
  let dragEnded: (DragGesture.Value) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private typealias Metrics = CatalogBoardLayout.Metrics
  private static let space = "mur-de-classement"

  var body: some View {
    ZStack(alignment: .topLeading) {
      ForEach(layout.zones, id: \.zone) { zone in
        SortZone(zone: zone, total: board.all(in: zone.zone).count, lit: drag?.target == zone.zone, dragging: drag != nil)
          .frame(width: zone.frame.width, height: zone.frame.height)
          .offset(x: zone.frame.minX, y: zone.frame.minY)
      }
      ForEach(state.catalog.entries) { entry in
        // Celle qu’on tient reste dessinée, même si sa place serait derrière « +N ».
        if let frame = layout.frames[entry.id] ?? (drag?.id == entry.id ? CGRect(origin: drag!.location, size: Metrics.tile) : nil) {
          tile(entry, frame: frame)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
        }
      }
      ForEach(CatalogBoard.Zone.all, id: \.self) { zone in
        if let frame = layout.moreFrames[zone] {
          SortMore(count: board.hidden(in: zone)) { toggle(zone) }
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
            .transition(.opacity)
        }
      }
      if let frame = layout.lessFrame, let zone = board.expanded {
        SortMore(count: nil) { toggle(zone) }
          .frame(width: frame.width, height: frame.height)
          .offset(x: frame.minX, y: frame.minY)
          .transition(.opacity)
      }
      if let bubble, drag == nil, let entry = state.catalog.entry(bubble), let frame = layout.frames[bubble] {
        bubbleCard(entry, frame: frame)
      }
    }
    .frame(width: layout.width, height: layout.height, alignment: .topLeading)
    .coordinateSpace(.named(Self.space))
    .animation(AtelierMotion.appear, value: drag?.target)
  }

  private func tile(_ entry: CatalogEntry, frame: CGRect) -> some View {
    let held = drag?.id == entry.id
    let origin = held ? CGPoint(x: drag!.location.x - drag!.grab.width, y: drag!.location.y - drag!.grab.height) : frame.origin
    let bump = nudge?.id == entry.id ? nudge!.offset : .zero
    return SortTile(entry: entry, logos: state.catalogLogos, selected: selected == entry.id, held: held)
      .frame(width: Metrics.tile.width, height: Metrics.tile.height)
      .contentShape(Rectangle())
      .onHover { hover($0 ? entry.id : nil) }
      .onTapGesture { tap(entry.id) }
      .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.space))
        .onChanged { dragChanged(entry.id, $0, frame) }
        .onEnded(dragEnded))
      .offset(x: origin.x + bump.width, y: origin.y + bump.height)
      .zIndex(held ? 10 : selected == entry.id ? 2 : 1)
      // La tuile tenue EST le pointeur : pas de ressort tant qu’on la tient.
      .transaction { if held { $0.animation = nil } }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(entry.name)
      .accessibilityAddTraits(selected == entry.id ? .isSelected : [])
  }

  /// Le rappel : une bulle courte qui sort de la tuile. Ce que fait l’outil, rien de plus.
  private func bubbleCard(_ entry: CatalogEntry, frame: CGRect) -> some View {
    let width = 264.0
    let below = frame.minY < 150
    let x = min(max(frame.midX - width / 2, 0), max(layout.width - width, 0))
    return Color.clear
      .frame(width: width, height: 0)
      .overlay(alignment: below ? .top : .bottom) {
        SortBubble(entry: entry, tip: frame.midX - x, below: below)
          .frame(width: width)
          .fixedSize(horizontal: false, vertical: true)
          .transition(reduceMotion ? .opacity
            : .scale(scale: 0.86, anchor: UnitPoint(x: (frame.midX - x) / width, y: below ? 0 : 1)).combined(with: .opacity))
          .id(entry.id)
      }
      .offset(x: x, y: below ? frame.maxY + 8 : frame.minY - 6)
      .zIndex(20)
      .allowsHitTesting(false)
  }
}

/// Une zone du mur : « à classer » en pointillé, une bande avec son nom et son compte.
private struct SortZone: View {
  let zone: CatalogBoardLayout.ZoneFrame
  /// Tous les outils de la zone, montrés ou derrière « +N ».
  let total: Int
  let lit: Bool
  let dragging: Bool

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
    ZStack(alignment: .topLeading) {
      if let tier = zone.zone.tier {
        shape.fill(lit ? Signal.waiting.opacity(0.1) : Tone.panel)
        shape.strokeBorder(Signal.waiting, lineWidth: 1.5).opacity(lit ? 1 : 0)
        VStack(alignment: .leading, spacing: 4) {
          Text(CatalogSortText.tier(tier)).font(Typo.label)
          Text(CatalogSortText.count(total)).font(Typo.axis).foregroundStyle(Tone.secondary).monospacedDigit()
        }
        .padding(.leading, 14).padding(.top, 12)
      } else {
        shape.fill(lit ? Signal.waiting.opacity(0.1) : .clear)
        shape.strokeBorder(lit ? Signal.waiting : Tone.separator,
                           style: StrokeStyle(lineWidth: lit ? 1.5 : 1, dash: lit ? [] : [5, 4]))
        Text(CatalogSortText.tray.uppercased())
          .font(.system(size: 10, weight: .semibold)).tracking(0.7).foregroundStyle(Tone.secondary)
          .padding(.leading, 14).padding(.top, 10)
        if total == 0, !dragging {
          Text(CatalogSortText.allSorted).font(Typo.secondary).foregroundStyle(Tone.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, 14)
            .transition(.opacity)
        }
      }
    }
  }
}

/// Une tuile : le logo (ou le symbole du type) et le nom.
private struct SortTile: View {
  let entry: CatalogEntry
  let logos: [String: NSImage]
  let selected: Bool
  let held: Bool
  @State private var hovering = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(spacing: 5) {
      CatalogBadge(entry: entry, logos: logos, size: 54)
        .overlay {
          RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Tone.primary, lineWidth: 2).padding(-4).opacity(selected && !held ? 1 : 0)
        }
        .shadow(color: .black.opacity(held ? 0.3 : hovering ? 0.16 : 0.08), radius: held ? 14 : hovering ? 5 : 1.5,
                y: held ? 9 : hovering ? 3 : 1)
        .scaleEffect(held && !reduceMotion ? 1.1 : 1)
        .offset(y: hovering && !held && !reduceMotion ? -1 : 0)
      Text(entry.name).font(Typo.axis).lineLimit(1).truncationMode(.tail)
        .foregroundStyle(held ? Tone.secondary : Tone.primary)
    }
    .padding(.horizontal, 3)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected && !held ? Tone.hover : .clear))
    .onHover { hovering = $0 }
    .animation(AtelierMotion.spring, value: held)
    .animation(AtelierMotion.press, value: hovering)
    .animation(AtelierMotion.appear, value: selected)
  }
}

/// « +14 autres » : ceux qui attendent leur tour. Un clic ouvre la zone en grand ; ouverte, la même case la replie.
private struct SortMore: View {
  /// Combien attendent ; `nil` : la case « replier ».
  let count: Int?
  let action: () -> Void
  @State private var hovering = false

  var body: some View {
    Button(action: action) {
      VStack(spacing: 5) {
        Group {
          if let count {
            Text(CatalogSortText.more(count)).monospacedDigit().contentTransition(.numericText())
          } else {
            Image(systemName: "chevron.up")
          }
        }
        .font(.system(size: 17, weight: .semibold))
        .foregroundStyle(hovering ? Tone.primary : Tone.secondary)
        .frame(width: 54, height: 54)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(hovering ? Tone.track : Tone.panel))
        Text(count.map(CatalogSortText.moreLabel) ?? CatalogSortText.fold).font(Typo.axis).foregroundStyle(Tone.secondary)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .onHover { hovering = $0 }
    .help(count == nil ? CatalogSortText.foldHelp : CatalogSortText.moreHelp)
    .animation(AtelierMotion.count, value: count)
    .animation(AtelierMotion.press, value: hovering)
  }
}

/// La bulle du rappel.
private struct SortBubble: View {
  let entry: CatalogEntry
  /// Où pointe la bulle, depuis son bord gauche.
  let tip: CGFloat
  let below: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(entry.name).font(Typo.label)
      Text(SortFacts.line(entry)).font(Typo.axis).foregroundStyle(Tone.secondary)
      Text(entry.latestWhy?.why ?? entry.summary).font(Typo.secondary)
        .fixedSize(horizontal: false, vertical: true).padding(.top, 5)
    }
    .padding(.horizontal, 14).padding(.vertical, 11)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background {
      ZStack(alignment: below ? .topLeading : .bottomLeading) {
        Rectangle().fill(Color(nsColor: .windowBackgroundColor)).frame(width: 12, height: 12)
          .rotationEffect(.degrees(45)).offset(x: tip - 6, y: below ? -5 : 5)
        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(nsColor: .windowBackgroundColor))
      }
      .compositingGroup()
      .shadow(color: .black.opacity(0.24), radius: 14, y: 6)
    }
    .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Tone.separator, lineWidth: 0.5) }
  }
}

/// Le type, le prix et l’open source d’un outil, en une ligne.
enum SortFacts {
  static func line(_ entry: CatalogEntry) -> String {
    var parts = [CatalogText.kind(entry.kind)]
    if let price = entry.price { parts.append(CatalogText.price(price)) }
    if entry.openSource == true { parts.append(CatalogText.openSource) }
    return parts.joined(separator: " · ")
  }
}
