import IlotCore
import SwiftUI

/// La frise du fil : une ligne « Séance » s’il y en a eu une, puis un couloir par projet avec son temps d’agents à
/// droite, l’heure actuelle en trait. Les longs creux sont repliés (`ThreadScale`). Le survol suit le pointeur sur
/// toute la frise et dit ce qui se passait (`ThreadMoment`), sans rien montrer que la liste ne dise aussi.
struct DayLanes: View {
  @Bindable var state: AtelierState
  let timeline: DayTimeline
  let scale: ThreadScale
  @State private var plotWidth: CGFloat = 0

  private static let labelWidth: CGFloat = 136
  private static let totalWidth: CGFloat = 52
  private static let seanceRow: CGFloat = 22
  private static let laneRow: CGFloat = 30
  private static let axisRow: CGFloat = 20
  /// Marge de chaque côté : les heures des bords restent centrées sur leur trait.
  private static let inset: CGFloat = 12
  private static let foldWidth: CGFloat = 28

  private var hasSeance: Bool { !timeline.seances.isEmpty }
  private var top: CGFloat { hasSeance ? Self.seanceRow : 0 }

  var body: some View {
    let lanes = timeline.lanes
    let height = top + CGFloat(lanes.count) * Self.laneRow + Self.axisRow
    let probe = state.threadProbe
    HStack(alignment: .top, spacing: Space.m) {
      VStack(alignment: .leading, spacing: 0) {
        if hasSeance {
          Text("Séance")
            .font(Typo.axis)
            .foregroundStyle(Tone.secondary)
            .frame(height: Self.seanceRow, alignment: .center)
            .accessibilityHidden(true)
        }
        ForEach(lanes, id: \.key) { lane in
          laneLabel(lane)
        }
      }
      .frame(width: Self.labelWidth, alignment: .leading)
      Canvas { context, size in
        draw(in: &context, size: size, lanes: lanes, probe: probe)
      }
      .frame(height: height)
      .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { plotWidth = $0 }
      .contentShape(Rectangle())
      .onContinuousHover { phase in
        switch phase {
        case .active(let point): state.threadProbe = date(atX: point.x)
        case .ended: state.threadProbe = nil
        }
      }
      .overlay(alignment: .topLeading) {
        if let probe {
          ThreadProbeCard(state: state, timeline: timeline, scale: scale, date: probe)
            .offset(x: cardX(for: probe), y: top)
            .allowsHitTesting(false)
            .transition(.opacity)
        }
      }
      .accessibilityHidden(true)
      VStack(alignment: .trailing, spacing: 0) {
        if hasSeance { Color.clear.frame(height: Self.seanceRow) }
        ForEach(lanes, id: \.key) { lane in
          Text(AtelierText.laneWorked(lane.worked))
            .font(Typo.legend)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
            .frame(height: Self.laneRow, alignment: .center)
            .accessibilityHidden(true)
        }
      }
      .frame(width: Self.totalWidth, alignment: .trailing)
      .help("Temps d’agents aujourd’hui")
    }
    .frame(height: height)
    // La bulle passe au-dessus de la liste quand la frise est basse.
    .zIndex(1)
  }

  private func laneLabel(_ lane: ProjectLane) -> some View {
    HStack(spacing: Space.s) {
      StatusDot(color: lane.workingNow ? Tone.work : (lane.waitingNow ? Signal.waiting : Tone.quaternary))
      Text(state.projectName(lane.key))
        .font(Typo.label)
        .foregroundStyle(lane.workingNow || lane.waitingNow ? Tone.primary : Tone.secondary)
        .lineLimit(1)
        .truncationMode(.tail)
    }
    .frame(height: Self.laneRow, alignment: .center)
    // Un élément par couloir pour VoiceOver : la frise elle-même ne se lit pas (`charts.md`).
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(state.projectName(lane.key) + ", " + AtelierText.laneWorked(lane.worked) + " d’agents"
      + (lane.workingNow ? ", au travail" : lane.waitingNow ? ", t’attend" : ""))
  }

  // MARK: Positions

  private func x(_ date: Date, width: CGFloat) -> CGFloat {
    Self.inset + CGFloat(scale.x(date, width: Double(width - 2 * Self.inset), foldWidth: Double(Self.foldWidth)))
  }

  /// L’instant sous le pointeur, jamais après maintenant ; au milieu d’une coupure, le milieu du creux.
  private func date(atX position: CGFloat) -> Date {
    let reading = scale.reading(atX: Double(position - Self.inset), width: Double(plotWidth - 2 * Self.inset),
                                foldWidth: Double(Self.foldWidth))
    let date = switch reading {
    case .time(let date): date
    case .fold(let fold): fold.shown.start.addingTimeInterval(fold.shown.duration / 2)
    }
    return min(date, state.now)
  }

  /// La bulle à droite du trait, ou à gauche quand la place manque.
  private func cardX(for date: Date) -> CGFloat {
    let rule = x(date, width: plotWidth)
    let right = rule + Space.m
    return right + ThreadProbeCard.width <= plotWidth ? right : max(0, rule - Space.m - ThreadProbeCard.width)
  }

  // MARK: Dessin

  private func draw(in context: inout GraphicsContext, size: CGSize, lanes: [ProjectLane], probe: Date?) {
    func x(_ date: Date) -> CGFloat { self.x(date, width: size.width) }
    func band(_ interval: DateInterval) -> (CGFloat, CGFloat)? {
      let a = max(0, x(interval.start))
      let b = min(size.width, x(interval.end))
      return b > a ? (a, b) : nil
    }
    let lanesTop = top
    let lanesBottom = lanesTop + CGFloat(lanes.count) * Self.laneRow
    let folds = scale.folds.map { (x($0.shown.start), x($0.shown.end)) }

    // Le temps de séance : un lavis derrière les couloirs.
    for seance in timeline.seances {
      guard let (a, b) = band(seance) else { continue }
      context.fill(Path(CGRect(x: a, y: lanesTop, width: b - a, height: lanesBottom - lanesTop)),
                   with: .color(SeanceInk.wash))
    }
    // Graduations horaires, sans libellé quand la place manque ou juste avant une coupure.
    let ticks = scale.ticks(width: Double(size.width - 2 * Self.inset), foldWidth: Double(Self.foldWidth),
                            calendar: state.calendar)
    for tick in ticks {
      let hx = x(tick.date)
      context.fill(Path(CGRect(x: hx, y: 0, width: 1, height: lanesBottom)), with: .color(Tone.primary.opacity(0.07)))
      guard tick.labeled else { continue }
      let label = AtelierText.hour(state.calendar.component(.hour, from: tick.date))
      context.draw(Text(label).font(Typo.axis).monospacedDigit().foregroundStyle(Tone.secondary),
                   at: CGPoint(x: hx, y: lanesBottom + Self.axisRow / 2 + 2), anchor: .center)
    }
    // Les coupures : deux traits obliques sur l’axe, et les couloirs interrompus.
    for (a, b) in folds {
      let mid = (a + b) / 2
      var slashes = Path()
      for offset in [-3.0, 3.0] {
        slashes.move(to: CGPoint(x: mid + offset - 3, y: lanesBottom + 5))
        slashes.addLine(to: CGPoint(x: mid + offset + 3, y: lanesBottom - 5))
      }
      context.stroke(slashes, with: .color(Tone.secondary), lineWidth: 1)
    }
    if hasSeance { drawSeanceRow(in: &context, band: band) }
    for (index, lane) in lanes.enumerated() {
      let mid = lanesTop + CGFloat(index) * Self.laneRow + Self.laneRow / 2
      // Le filet du couloir s’interrompt dans les coupures.
      var start: CGFloat = 0
      for (a, b) in folds + [(size.width, size.width)] {
        context.fill(Path(CGRect(x: start, y: mid - 0.5, width: max(0, a - start), height: 1)),
                     with: .color(Tone.primary.opacity(0.08)))
        start = b
      }
      // Une attente compte pendant une séance : pleine dedans, estompée dehors.
      for wait in lane.waiting {
        guard let (a, b) = band(wait) else { continue }
        context.fill(Path(roundedRect: CGRect(x: a, y: mid - 1, width: max(2, b - a), height: 2), cornerRadius: 1),
                     with: .color(Signal.waiting.opacity(0.28)))
        for seance in timeline.seances {
          guard let inside = wait.intersection(with: seance), let (c, d) = band(inside) else { continue }
          context.fill(Path(roundedRect: CGRect(x: c, y: mid - 1.5, width: max(2, d - c), height: 3), cornerRadius: 1.5),
                       with: .color(Signal.waiting.opacity(0.95)))
        }
      }
      for work in lane.working {
        guard let (a, b) = band(work) else { continue }
        context.fill(Path(roundedRect: CGRect(x: a, y: mid - 5, width: max(3, b - a), height: 10), cornerRadius: 5),
                     with: .color(Tone.work))
      }
    }
    // Maintenant.
    let nowX = min(size.width - 1, max(0, x(state.now)))
    context.fill(Path(CGRect(x: nowX - 0.5, y: 2, width: 1, height: lanesBottom - 2)), with: .color(Tone.primary.opacity(0.7)))
    context.fill(Path(ellipseIn: CGRect(x: nowX - 2.5, y: 0, width: 5, height: 5)), with: .color(Tone.primary))
    // L’instant survolé.
    if let probe {
      let px = x(probe)
      context.fill(Path(CGRect(x: px - 0.5, y: 0, width: 1, height: lanesBottom)), with: .color(Tone.primary.opacity(0.45)))
    }
  }

  /// Ligne « Séance » : bande, dérive hachurée par-dessus.
  private func drawSeanceRow(in context: inout GraphicsContext, band: (DateInterval) -> (CGFloat, CGFloat)?) {
    let seanceY = (Self.seanceRow - 8) / 2
    for seance in timeline.seances {
      guard let (a, b) = band(seance) else { continue }
      let rect = CGRect(x: a, y: seanceY, width: max(2, b - a), height: 8)
      context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(SeanceInk.band))
    }
    for drift in timeline.drift {
      guard let (a, b) = band(drift) else { continue }
      let rect = CGRect(x: a, y: seanceY, width: max(2, b - a), height: 8)
      var hatch = context
      hatch.clip(to: Path(roundedRect: rect, cornerRadius: 2))
      var path = Path()
      var position = rect.minX - rect.height
      while position < rect.maxX {
        path.move(to: CGPoint(x: position, y: rect.maxY))
        path.addLine(to: CGPoint(x: position + rect.height, y: rect.minY))
        position += 3
      }
      hatch.stroke(path, with: .color(Signal.waiting.opacity(0.9)), lineWidth: 1)
    }
  }
}
