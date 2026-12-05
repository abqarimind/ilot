import IlotCore
import SwiftUI

/// L’anneau d’un projet : les étapes de son playbook en arcs, dans le sens des aiguilles d’une montre depuis midi.
/// Les étapes passées sont pleines, l’étape en cours est en menthe, les suivantes à peine tracées ; au centre,
/// l’étape et le numéro du cycle (un projet peut faire plusieurs fois le tour).
struct CycleRing: View {
  let playbook: Playbook?
  let step: String?
  let cycle: Int
  var size: CGFloat = 132
  var lineWidth: CGFloat = 9
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let stages = playbook?.stages ?? []
    let current = playbook?.index(of: step)
    ZStack {
      if stages.isEmpty {
        Circle()
          .strokeBorder(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: lineWidth, dash: [3, 5]))
      } else {
        ForEach(stages.indices, id: \.self) { index in
          RingArc(index: index, count: stages.count)
            .stroke(color(index, current: current), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            .padding(lineWidth / 2)
        }
      }
      VStack(spacing: 2) {
        Text(current.map { stages[$0].title } ?? (playbook == nil ? "Playbook ?" : "À poser"))
          .font(.system(size: size > 100 ? 14 : 10, weight: .semibold))
          .foregroundStyle(current == nil ? Tone.tertiary : Tone.primary)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .contentTransition(.interpolate)
        if size > 100, playbook != nil {
          Text("cycle \(cycle)")
            .font(Typo.caption)
            .monospacedDigit()
            .foregroundStyle(Tone.tertiary)
            .contentTransition(.numericText(value: Double(cycle)))
        }
      }
      .padding(.horizontal, lineWidth * 2.2)
    }
    .frame(width: size, height: size)
    .animation(reduceMotion ? AtelierMotion.appear : AtelierMotion.spring, value: step)
    .animation(reduceMotion ? AtelierMotion.appear : AtelierMotion.spring, value: cycle)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibility(stages: stages, current: current))
  }

  private func color(_ index: Int, current: Int?) -> Color {
    guard let current else { return Color.white.opacity(0.10) }
    if index == current { return Tone.mint }
    return index < current ? Tone.text.opacity(0.42) : Color.white.opacity(0.10)
  }

  private func accessibility(stages: [PlaybookStage], current: Int?) -> String {
    guard let playbook else { return "Playbook à choisir" }
    guard let current else { return playbook.title + ", étape à poser" }
    return "\(playbook.title), étape \(current + 1) sur \(stages.count) : \(stages[current].title), cycle \(cycle)"
  }
}

/// Un arc de l’anneau, avec un petit écart entre deux étapes.
private struct RingArc: Shape {
  let index: Int
  let count: Int

  nonisolated func path(in rect: CGRect) -> Path {
    let gap = count > 1 ? 14.0 : 0
    let span = 360.0 / Double(count)
    let start = -90 + span * Double(index) + gap / 2
    let end = start + span - gap
    var path = Path()
    path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: min(rect.width, rect.height) / 2,
                startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
    return path
  }
}

/// Une carte de la vue « Cycles » : l’anneau, le projet, son client, le fichier attendu à la prochaine porte.
/// En verre Liquid Glass sous macOS 26, en verre de la marque avant.
struct CycleCard: View {
  let state: AtelierState
  let item: ProjectItem
  @State private var hovering = false

  var body: some View {
    let playbook = state.playbook(item.card.playbook)
    let stage = playbook?.stage(item.card.step)
    VStack(spacing: 12) {
      CycleRing(playbook: playbook, step: item.card.step, cycle: item.card.cycle)
        .padding(.top, 4)
      VStack(spacing: 3) {
        HStack(spacing: 6) {
          StatusDot(color: liveColor, size: 6)
          Text(item.card.name)
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .truncationMode(.middle)
        }
        Text([item.card.client?.nilIfEmpty, playbook?.title].compactMap { $0 }.joined(separator: " · "))
          .font(Typo.caption)
          .foregroundStyle(Tone.tertiary)
          .lineLimit(1)
        Text(stage?.artifacts.first.map { "→ " + $0 } ?? (playbook == nil ? "Choisis un playbook" : "Pose l’étape"))
          .font(Typo.mono)
          .foregroundStyle(stage == nil ? Tone.quaternary : Tone.secondary)
          .lineLimit(1)
          .padding(.top, 2)
      }
    }
    .padding(16)
    .frame(maxWidth: .infinity)
    .modifier(CycleGlass(hovering: hovering))
    .scaleEffect(hovering ? 1.015 : 1)
    .animation(AtelierMotion.press, value: hovering)
    .onHover { hovering = $0 }
    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
  }

  private var liveColor: Color {
    switch item.live {
    case .working: Tone.mint
    case .waiting: Tone.amber
    case .idle: Tone.quaternary
    }
  }
}

/// Le fond d’une carte de cycle : Liquid Glass sous macOS 26, verre de la marque sinon.
private struct CycleGlass: ViewModifier {
  let hovering: Bool

  func body(content: Content) -> some View {
    if #available(macOS 26, *) {
      content
        .glassEffect(.regular.tint(Color.white.opacity(hovering ? 0.05 : 0.02)).interactive(),
                     in: .rect(cornerRadius: 18, style: .continuous))
    } else {
      content
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Tone.glass))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
          .strokeBorder(hovering ? Tone.glassBorderHover : Tone.glassBorder, lineWidth: 1))
    }
  }
}

/// La vue « Cycles » : un anneau par projet, pour voir d’un coup d’œil où en est chacun.
struct CyclesGrid: View {
  @Bindable var state: AtelierState
  let groups: [(client: String, items: [ProjectItem])]
  let showsHeaders: Bool

  var body: some View {
    AtelierScroll(isStatic: state.isStatic) {
      VStack(alignment: .leading, spacing: 22) {
        ForEach(groups, id: \.client) { group in
          VStack(alignment: .leading, spacing: 10) {
            if showsHeaders {
              Text(group.client)
                .font(Typo.sectionTitle)
                .foregroundStyle(Tone.secondary)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 200, maximum: 260), spacing: 14)], spacing: 14) {
              ForEach(group.items) { item in
                NavigationLink(value: item.card.root) {
                  CycleCard(state: state, item: item)
                }
                .buttonStyle(.plain)
                .contextMenu { ProjectMenu(state: state, item: item) }
              }
            }
          }
        }
      }
      .padding(.horizontal, 28)
      .padding(.vertical, 20)
    }
  }
}
