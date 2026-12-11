import AppKit
import IlotCore
import SwiftUI

/// Une tuile qu’on fait glisser : où est le pointeur, par où on la tient, et le classement si on la lâchait là.
struct SortDrag: Equatable {
  var id: String
  var location: CGPoint
  var grab: CGSize
  var preview: CatalogRanking
  var target: CatalogBoard.Zone?
}

/// Le mur de classement : ce qui reste à classer en haut, une bande par niveau d’envie, la fiche à droite. On fait
/// glisser une tuile, ou on la déplace avec ⇧ + flèches. Les règles sont dans `CatalogBoard` et `CatalogBoardLayout`.
struct CatalogueSortPage: View {
  @Bindable var state: AtelierState
  @State private var selected: String?
  @State private var hovered: String?
  @State private var bubble: String?
  @State private var drag: SortDrag?
  @State private var nudge: SortNudge?
  @State private var lastPress: Date?
  @FocusState private var focused: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var ids: [String] { state.catalog.entries.map(\.id) }
  private var board: CatalogBoard { board(width: wallWidth) }
  @State private var wallWidth: CGFloat = 800

  /// La zone ouverte en grand par un clic sur son « +N ».
  @State private var expanded: CatalogBoard.Zone?

  /// Le mur à cette largeur : chaque zone tient sur une rangée, le reste attend derrière « +N ».
  private func board(width: CGFloat, without held: String? = nil, ranking: CatalogRanking? = nil) -> CatalogBoard {
    CatalogBoardLayout.board(ids: held.map { id in ids.filter { $0 != id } } ?? ids,
                             ranking: ranking ?? drag?.preview ?? state.catalogRanking, width: width, expanded: expanded)
  }

  private var shown: CatalogEntry? { (hovered ?? selected).flatMap(state.catalog.entry) }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        GeometryReader { geometry in
          let width = max(geometry.size.width - 2 * Space.l, 200)
          let board = board(width: width)
          ScrollView(.vertical) {
            CatalogueSortWall(state: state, board: board, layout: CatalogBoardLayout(board: board, width: width),
                              selected: selected, bubble: bubble, drag: drag, nudge: nudge,
                              hover: { hovered = $0 }, tap: tap, toggle: toggle, dragChanged: { dragChanged($0, $1, $2, width: width) },
                              dragEnded: dragEnded)
              .padding(Space.l)
          }
          .scrollBounceBehavior(.basedOnSize)
          .onChange(of: width, initial: true) { wallWidth = width }
        }
        Divider()
        CatalogueSortPane(state: state, entry: shown, setReason: setReason)
          .frame(width: 300)
      }
      Divider()
      legend
    }
    .focusable()
    .focused($focused)
    .focusEffectDisabled()
    .onKeyPress(phases: .down, action: key)
    .onAppear {
      focused = true
      if selected == nil { selected = board.ids(in: .tray).first ?? ids.first }
    }
    .navigationTitle(CatalogSortText.title)
    .navigationSubtitle(CatalogSortText.pending(board.pending))
    .toolbar { SeanceToolbar(state: state) }
  }

  private var legend: some View {
    HStack(spacing: Space.l) {
      ForEach(CatalogSortText.keys, id: \.keys) { item in
        HStack(spacing: 5) {
          Text(item.keys).font(Typo.axis.weight(.medium))
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Tone.panel))
          Text(item.meaning).font(Typo.axis)
        }
      }
    }
    .foregroundStyle(Tone.secondary)
    .lineLimit(1)
    .padding(.vertical, Space.s)
    .frame(maxWidth: .infinity)
  }

  private var spring: Animation { AtelierMotion.resolved(AtelierMotion.spring, reduceMotion: reduceMotion) }

  /// Le classement change : l’écran le montre tout de suite, puis il est écrit.
  private func apply(_ ranking: CatalogRanking) {
    guard ranking != state.catalogRanking else { return }
    state.catalogRanking = ranking
    state.actions?.saveRanking(ranking)
    keepSelectionVisible()
  }

  /// Une tuile repartie derrière « +N » ne reste pas sélectionnée : on reprend la première de sa zone.
  private func keepSelectionVisible() {
    let now = board(width: wallWidth, ranking: state.catalogRanking)
    guard let selected, let zone = now.zone(of: selected), !now.ids(in: zone).contains(selected) else { return }
    self.selected = now.ids(in: zone).first
    bubble = nil
  }

  /// Un clic sur « +N » ouvre la zone en grand ; sur « replier », elle revient à une rangée.
  private func toggle(_ zone: CatalogBoard.Zone) {
    focused = true
    withAnimation(spring) {
      expanded = expanded == zone ? nil : zone
      bubble = nil
      keepSelectionVisible()
    }
  }

  /// Entrée : la sélection saute au prochain outil à classer.
  private func nextPending() {
    guard let next = board.ids(in: .tray).first(where: { $0 != selected }) ?? board.ids(in: .tray).first else { return }
    select(next)
  }

  private func setReason(_ reason: RankingReason?, _ id: String) {
    var ranking = state.catalogRanking
    ranking.setReason(reason, for: id)
    apply(ranking)
  }

  // MARK: Le pointeur

  private func tap(_ id: String) {
    focused = true
    withAnimation(spring) {
      bubble = (bubble == id && selected == id) ? nil : id
      selected = id
    }
  }

  /// Pendant qu’on tient la tuile, elle suit le pointeur sans délai ; les autres lui font une place.
  private func dragChanged(_ id: String, _ value: DragGesture.Value, _ frame: CGRect, width: CGFloat) {
    let grab = drag?.grab ?? CGSize(width: value.startLocation.x - frame.minX, height: value.startLocation.y - frame.minY)
    let base = board(width: width, without: id, ranking: state.catalogRanking)
    let target = CatalogBoardLayout(board: base, width: width).target(at: value.location)
    let full = CatalogBoard(ids: ids, ranking: state.catalogRanking)
    let preview = target.map { full.placing(id, in: $0.zone, at: $0.index) } ?? state.catalogRanking
    if drag == nil {
      selected = id
      bubble = nil
    }
    let next = SortDrag(id: id, location: value.location, grab: grab, preview: preview, target: target?.zone)
    if drag?.preview != preview {
      withAnimation(spring) { drag = next }
    } else {
      drag = next
    }
  }

  /// Au lâcher, un ressort amène la tuile à sa place, avec l’élan du geste.
  private func dragEnded(_ value: DragGesture.Value) {
    guard let drag else { return }
    let release: Animation = reduceMotion
      ? AtelierMotion.appear
      : .interpolatingSpring(stiffness: 380, damping: 30, initialVelocity: min(hypot(value.velocity.width, value.velocity.height) / 400, 12))
    withAnimation(release) {
      self.drag = nil
      apply(drag.preview)
    }
  }

  // MARK: Le clavier

  private func key(_ press: KeyPress) -> KeyPress.Result {
    guard drag == nil, press.modifiers.isDisjoint(with: [.command, .control, .option]) else { return .ignored }
    let shift = press.modifiers.contains(.shift)
    switch press.key {
    case .leftArrow: shift ? rank(-1) : walk(-1)
    case .rightArrow: shift ? rank(1) : walk(1)
    case .upArrow: shift ? zone(-1) : climb(-1)
    case .downArrow: shift ? zone(1) : climb(1)
    case .space: pressTwice()
    case .return: nextPending()
    case .escape: withAnimation(spring) { bubble = nil }
    default: return .ignored
    }
    return .handled
  }

  private func select(_ id: String?) {
    guard let id else { return }
    withAnimation(spring) {
      selected = id
      if bubble != nil { bubble = id }
    }
  }

  private func walk(_ direction: Int) {
    guard let selected else { return select(ids.first) }
    select(board.sibling(of: selected, by: direction))
  }

  private func climb(_ direction: Int) {
    guard let selected else { return select(ids.first) }
    // La largeur ne change pas l’ordre des rangées : un mur large suffit à dire qui est au-dessus de qui.
    select(CatalogBoardLayout(board: board, width: 2000).neighbor(of: selected, vertical: direction))
  }

  private func zone(_ direction: Int) {
    guard let selected else { return }
    move(board.movingZone(selected, by: direction), else: CGSize(width: 0, height: CGFloat(direction) * 7))
  }

  private func rank(_ direction: Int) {
    guard let selected else { return }
    move(board.movingRank(selected, by: direction), else: CGSize(width: CGFloat(direction) * 7, height: 0))
  }

  /// Le déplacement, ou la tuile qui bute au bout du mur puis revient.
  private func move(_ ranking: CatalogRanking?, else bump: CGSize) {
    if let ranking {
      withAnimation(spring) {
        bubble = nil
        apply(ranking)
      }
    } else if let selected, !reduceMotion {
      withAnimation(AtelierMotion.press) { nudge = SortNudge(id: selected, offset: bump) }
      Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(110))
        withAnimation(spring) { nudge = nil }
      }
    }
  }

  /// Espace : le rappel. Deux fois de suite : la tuile retourne « à classer », et on passe à la suivante.
  private func pressTwice() {
    let now = Date()
    if let last = lastPress, now.timeIntervalSince(last) < 0.4, let selected {
      lastPress = nil
      move(board.zone(of: selected) == .tray ? nil : board.placing(selected, in: .tray), else: CGSize(width: 0, height: -7))
    } else {
      lastPress = now
      guard let selected else { return }
      withAnimation(spring) { bubble = bubble == selected ? nil : selected }
    }
  }
}

/// Une tuile qui bute au bout du mur.
struct SortNudge: Equatable {
  var id: String
  var offset: CGSize
}
