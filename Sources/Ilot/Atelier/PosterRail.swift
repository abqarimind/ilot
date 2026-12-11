import AppKit
import IlotCore
import SwiftUI

/// Le parcours de l’affiche : une colonne par étape, reliées par un trait qui se remplit pendant l’explication. Chaque
/// colonne a la même structure (le geste, le titre, deux lignes d’outils, une ligne de balises) pour que tout s’aligne.
struct PosterRail: View {
  let poster: PlaybookPoster
  /// La largeur d’une colonne, et si le parcours défile (`PosterLayout`).
  let layout: PosterLayout
  let images: [String: NSImage]
  let logos: [String: URL]
  @Binding var focus: PosterFocus
  /// Le dessin de chaque étape : en attente, au repos ou en train de jouer.
  let mode: (Int) -> AgentPatternView.Mode
  /// Les étapes déjà atteintes par l’explication (toutes, une fois finie).
  let revealed: Int
  /// Les étapes dont les balises sont posées : elles arrivent à la fin de l’étape, avec son effet.
  let landed: Int
  let interrupt: () -> Void

  /// Le centre des ronds, depuis le haut d’une colonne : marge, repère, espace, demi-rond.
  static let lineY: CGFloat = 4 + 12 + 7 + 29

  var body: some View {
    if layout.railScrolls {
      // Un parcours plus large que la feuille défile ; pendant l’explication, il suit l’étape qui joue.
      ScrollViewReader { proxy in
        ScrollView(.horizontal) { columns.padding(.bottom, Space.s) }
          .scrollClipDisabled()
          .scrollIndicators(.visible)
          .onChange(of: focus.introStage) { _, stage in
            guard let stage, poster.stages.indices.contains(stage) else { return }
            withAnimation(AtelierMotion.appear) { proxy.scrollTo(poster.stages[stage].id, anchor: .center) }
          }
      }
    } else {
      columns
    }
  }

  private var columns: some View {
    HStack(alignment: .top, spacing: 0) {
      ForEach(Array(poster.stages.enumerated()), id: \.element.id) { index, stage in
        PosterStageColumn(stage: stage, images: images, logos: logos, mode: mode(index),
                          pending: index >= revealed, landed: index < landed,
                          highlighted: focus.activeStage == index || (focus.activeStage == nil && focus.selectedStage == index),
                          dimmed: focus.isDimmed(stage: index, in: poster),
                          hovered: focus.hoveredStage == index, toolName: poster.toolName)
          .frame(width: layout.railScrolls ? CGFloat(layout.columnWidth) : nil)
          .frame(maxWidth: layout.railScrolls ? nil : .infinity)
          .contentShape(Rectangle())
          .onHover { hovering in
            if hovering { interrupt() }
            focus.hoveredStage = hovering ? index : (focus.hoveredStage == index ? nil : focus.hoveredStage)
          }
          .onTapGesture { focus.selectedStage = index }
          .zIndex(focus.hoveredStage == index ? 1 : 0)
          .id(stage.id)
      }
    }
    .background(alignment: .topLeading) { track }
  }

  /// Le trait qui relie les ronds, et la part déjà parcourue par l’explication.
  private var track: some View {
    GeometryReader { geometry in
      let count = CGFloat(max(poster.stages.count, 1))
      let column = geometry.size.width / count
      let full = max(0, geometry.size.width - column)
      let reached = poster.stages.count > 1 ? CGFloat(min(revealed, poster.stages.count) - 1) / (count - 1) : 1
      ZStack(alignment: .leading) {
        Rectangle().fill(Tone.separator).frame(width: full, height: 1)
        Rectangle().fill(Tone.secondary.opacity(0.7)).frame(width: full * max(0, reached), height: 1)
      }
      .offset(x: column / 2, y: Self.lineY)
    }
  }
}

private struct PosterStageColumn: View {
  let stage: PlaybookPoster.Stage
  let images: [String: NSImage]
  let logos: [String: URL]
  let mode: AgentPatternView.Mode
  let pending: Bool
  let landed: Bool
  let highlighted: Bool
  let dimmed: Bool
  let hovered: Bool
  let toolName: (String) -> String
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(spacing: 7) {
      Text(PosterText.mark(stage).uppercased())
        .font(.system(size: 9.5, weight: .medium)).tracking(0.6)
        .foregroundStyle(Tone.secondary.opacity(0.8))
        .frame(height: 12)
      gesture
      Text(stage.title)
        .font(Typo.legend.weight(.semibold))
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .frame(height: 30, alignment: .top)
      tools.frame(height: 38, alignment: .top)
      acts.frame(height: 21)
    }
    .padding(.top, 4)
    .padding(.bottom, Space.m)
    .padding(.horizontal, Space.xs)
    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(highlighted ? Tone.hover : .clear))
    .opacity(pending ? 0.38 : dimmed ? 0.3 : 1)
    .animation(AtelierMotion.resolved(.easeOut(duration: 0.3), reduceMotion: reduceMotion), value: pending)
    .animation(AtelierMotion.appear, value: dimmed)
    .animation(AtelierMotion.appear, value: highlighted)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(stage.number). \(stage.title), \(PosterText.pattern(stage.pattern))")
  }

  private var playing: Bool { if case .playing = mode { true } else { false } }

  private var gesture: some View {
    ZStack {
      Circle().fill(Color(nsColor: .windowBackgroundColor))
      Circle().strokeBorder(ring, lineWidth: stage.mark == .end ? 1.6 : 1)
      if stage.mark == .start || stage.mark == .end {
        Circle().strokeBorder(Tone.separator, lineWidth: 1).padding(-5)
      }
      AgentPatternView(pattern: stage.pattern, mode: mode).frame(width: 40, height: 40)
    }
    .frame(width: 58, height: 58)
    .scaleEffect(playing && !reduceMotion ? 1.07 : 1)
    .animation(AtelierMotion.spring, value: playing)
    .help("\(PosterText.pattern(stage.pattern)) : \(PosterText.patternMeaning(stage.pattern))")
  }

  private var ring: Color {
    if stage.mark == .end { return Tone.secondary }
    return stage.acts.isEmpty ? Tone.separator : Signal.waiting.opacity(0.5)
  }

  private var tools: some View {
    VStack(spacing: 4) {
      ForEach(stage.shownTools, id: \.self) { id in
        HStack(spacing: 5) {
          PosterLogo(name: toolName(id), image: images[id], size: 16)
          Text(toolName(id)).font(Typo.axis).foregroundStyle(Tone.secondary).lineLimit(1)
        }
      }
      if stage.hiddenToolCount > 0 {
        Text(PosterText.moreTools(stage.hiddenToolCount))
          .font(Typo.axis).foregroundStyle(Tone.secondary)
          .padding(.horizontal, 6).frame(height: 17)
          .background(Capsule().fill(Tone.panel))
      }
    }
  }

  /// Une balise à plat ; les autres derrière « +N », dévoilées au survol par-dessus la colonne, sans la pousser.
  private var acts: some View {
    HStack(spacing: 4) {
      if let first = stage.shownAct { PosterActTag(act: first) }
      if stage.hiddenActCount > 0 {
        Text(PosterText.moreActs(stage.hiddenActCount))
          .font(Typo.axis.weight(.semibold)).foregroundStyle(Signal.waiting)
          .padding(.horizontal, 7).frame(height: 21)
          .background(Capsule().fill(Signal.waiting.opacity(0.08)))
      }
    }
    .overlay(alignment: .top) {
      if hovered, stage.hiddenActCount > 0 {
        VStack(spacing: 4) { ForEach(Array(stage.acts.enumerated()), id: \.offset) { PosterActTag(act: $0.element) } }
          .padding(.horizontal, 6).padding(.bottom, 6)
          .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(nsColor: .windowBackgroundColor))
            .shadow(color: .black.opacity(0.22), radius: 10, y: 4))
          .fixedSize()
          .transition(.opacity.combined(with: .offset(y: -3)))
      }
    }
    .opacity(landed ? 1 : 0)
    .scaleEffect(landed || reduceMotion ? 1 : 0.88)
    .animation(AtelierMotion.resolved(.spring(response: 0.32, dampingFraction: 0.72), reduceMotion: reduceMotion), value: landed)
    .animation(AtelierMotion.appear, value: hovered)
  }
}

