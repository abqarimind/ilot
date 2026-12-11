import IlotCore
import SwiftUI

/// L’anneau d’un projet : les étapes de son playbook en arcs, dans le sens des aiguilles d’une montre depuis midi.
/// Les étapes passées sont pleines, l’étape en cours est la plus sombre, les suivantes à peine tracées ; au centre,
/// l’étape et le numéro du cycle (un projet peut faire plusieurs fois le tour).
struct CycleRing: View {
  let playbook: Playbook?
  let step: String?
  let cycle: Int
  var size: CGFloat = 132
  var lineWidth: CGFloat = 9

  var body: some View {
    let stages = playbook?.stages ?? []
    let current = playbook?.index(of: step)
    ZStack {
      if stages.isEmpty {
        Circle()
          .strokeBorder(Tone.track, style: StrokeStyle(lineWidth: lineWidth, dash: [3, 5]))
      } else {
        ForEach(stages.indices, id: \.self) { index in
          RingArc(index: index, count: stages.count)
            .stroke(color(index, current: current), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            .padding(lineWidth / 2)
        }
      }
      // Au centre, l’étape et le cycle ; un petit anneau (fiche, ligne) n’a pas la place d’un texte lisible.
      if size > 100 {
        VStack(spacing: 2) {
          Text(current.map { stages[$0].title } ?? (playbook == nil ? "Playbook ?" : "À poser"))
            .font(Typo.section)
            .foregroundStyle(current == nil ? Tone.secondary : Tone.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .contentTransition(.interpolate)
          if playbook != nil {
            Text("cycle \(cycle)")
              .font(Typo.legend)
              .monospacedDigit()
              .foregroundStyle(Tone.secondary)
              .contentTransition(.numericText(value: Double(cycle)))
          }
        }
        .padding(.horizontal, lineWidth * 2.2)
      }
    }
    .frame(width: size, height: size)
    .motion(AtelierMotion.spring, value: step)
    .motion(AtelierMotion.spring, value: cycle)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibility(stages: stages, current: current))
  }

  private func color(_ index: Int, current: Int?) -> Color {
    guard let current else { return Tone.track }
    if index == current { return Tone.primary }
    return index < current ? Tone.work : Tone.track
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
/// Un panneau : pas de verre dans le contenu (`materials.md`).
struct CycleCard: View {
  let state: AtelierState
  let item: ProjectItem
  @State private var hovering = false

  var body: some View {
    let followed = state.followed(item.card)
    let playbook = followed?.playbook
    let stage = followed?.stage
    VStack(spacing: Space.m) {
      CycleRing(playbook: playbook, step: followed?.card.step, cycle: item.card.cycle)
        .padding(.top, Space.xs)
      VStack(spacing: Space.xs) {
        HStack(spacing: Space.s) {
          if item.live == .waiting { StatusDot(color: Signal.waiting) }
          Text(item.card.name)
            .font(Typo.rowTitle)
            .lineLimit(1)
            .truncationMode(.middle)
        }
        let context = [item.card.distinctClient, playbook?.title].compactMap { $0 }.joined(separator: " · ")
        if !context.isEmpty {
          Text(context)
            .font(Typo.legend)
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
        }
        Text(stage?.artifacts.first ?? (playbook == nil ? "Choisis un playbook" : "Pose l’étape"))
          .font(stage?.artifacts.first == nil ? Typo.secondary : Typo.mono)
          .foregroundStyle(Tone.secondary)
          .lineLimit(1)
          .padding(.top, 2)
        if context.isEmpty {
          // La ligne de contexte manque (client qui redit le nom, pas de playbook) : sa hauteur passe en bas, pour
          // que les cartes d’une rangée restent égales sans laisser de trou sous le nom.
          Text(" ").font(Typo.legend).accessibilityHidden(true)
        }
        // Toujours à sa place, visible ou non : les cartes d’une rangée gardent la même hauteur. Une session qui
        // t’attend passe avant la santé de la boucle.
        let health = state.loopHealth(item)
        ZStack {
          Text("T’attend")
            .font(Typo.legend.weight(.medium))
            .foregroundStyle(Signal.waiting)
            .opacity(item.live == .waiting ? 1 : 0)
            .accessibilityHidden(item.live != .waiting)
          if item.live != .waiting, let health { LoopBadge(health: health) }
        }
      }
    }
    .frame(maxWidth: .infinity)
    .panel()
    .overlay {
      if hovering {
        RoundedRectangle(cornerRadius: Radius.panel, style: .continuous).fill(Tone.hover).allowsHitTesting(false)
      }
    }
    .onHover { hovering = $0 }
    .contentShape(RoundedRectangle(cornerRadius: Radius.panel, style: .continuous))
    .accessibilityElement(children: .combine)
  }
}

/// La vue « Cycles » : un anneau par projet, pour voir d’un coup d’œil où en est chacun.
struct CyclesGrid: View {
  @Bindable var state: AtelierState
  let groups: [(client: String, items: [ProjectItem])]
  let showsHeaders: Bool

  var body: some View {
    ScrollView(.vertical) {
      VStack(alignment: .leading, spacing: Space.xl) {
        ForEach(groups, id: \.client) { group in
          VStack(alignment: .leading, spacing: Space.m) {
            if showsHeaders {
              Text(group.client)
                .font(Typo.section)
                .foregroundStyle(Tone.primary)
                .accessibilityAddTraits(.isHeader)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 200, maximum: 260), spacing: Space.l, alignment: .top)], spacing: Space.l) {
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
      .padding(.horizontal, Space.xl)
      .padding(.top, Space.xl)
      .padding(.bottom, Space.xxl)
    }
  }
}
