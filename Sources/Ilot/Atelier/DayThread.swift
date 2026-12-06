import IlotCore
import SwiftUI

/// « Le fil » : la journée en couloirs (un par projet), puis les évènements lisibles, du plus récent au plus ancien.
struct DayThread: View {
  let state: AtelierState
  @State private var showAll = false

  private static let shortList = 10

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      SectionHeader(title: "Le fil") {
        HStack(spacing: Space.m) {
          LegendMark(kind: .working, text: "Agents")
          LegendMark(kind: .waiting, text: "À toi")
          LegendMark(kind: .drift, text: "Dérive")
        }
      }
      if let timeline = state.timeline, !timeline.isEmpty {
        DayLanes(state: state, timeline: timeline)
      }
      Divider()
      if state.feed.isEmpty {
        EmptyNote(symbol: "text.line.first.and.arrowtriangle.forward",
                  title: "Rien encore aujourd’hui.",
                  detail: "Le fil se remplit dès que tu lances un agent dans Claude Code.")
      } else {
        feed
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
  }

  private var feed: some View {
    let events = Array(state.feed.reversed())
    let shown = showAll ? events : Array(events.prefix(Self.shortList))
    return VStack(alignment: .leading, spacing: 0) {
      ForEach(shown) { event in
        FeedRow(event: event, line: AtelierText.feedLine(event, calendar: state.calendar),
                project: event.project.map { state.projectName($0) })
      }
      if events.count > Self.shortList {
        Button(showAll ? "Montrer moins" : "Toute la journée (\(events.count) évènements)") { showAll.toggle() }
          .buttonStyle(.borderless)
          .padding(.top, Space.s)
      }
    }
  }
}

private struct FeedRow: View {
  let event: FeedEvent
  let line: AtelierText.FeedLine
  let project: String?

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text(line.time)
        .font(Typo.legend)
        .monospacedDigit()
        .foregroundStyle(Tone.secondary)
        .frame(width: 50, alignment: .trailing)
      StatusDot(color: mark)
        .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
      VStack(alignment: .leading, spacing: 2) {
        Text(line.text)
          .font(Typo.secondary)
          .foregroundStyle(isSeance ? Tone.secondary : Tone.primary)
          .lineLimit(1)
          .truncationMode(.tail)
        if !meta.isEmpty {
          Text(meta)
            .font(Typo.legend)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
        }
      }
      Spacer(minLength: 0)
    }
    .padding(.vertical, 6)
  }

  private var isSeance: Bool {
    switch event.kind {
    case .seanceStart, .seanceEnd: true
    default: false
    }
  }

  private var meta: String {
    [project, line.detail].compactMap { $0 }.joined(separator: " · ")
  }

  private var mark: Color {
    switch event.kind {
    case .prompt(_, _, _, let ongoing): ongoing ? Tone.primary : Tone.work
    case .permission, .question: Signal.waiting
    case .limit: Tone.secondary
    case .seanceStart, .seanceEnd: Tone.secondary
    case .gate: Tone.secondary
    }
  }
}

/// Repère de légende, dessiné comme dans les couloirs.
struct LegendMark: View {
  enum Kind {
    case working, waiting, drift, seance
  }

  let kind: Kind
  let text: String

  var body: some View {
    HStack(spacing: Space.xs + 2) {
      Group {
        switch kind {
        case .working: Capsule().fill(Tone.work).frame(width: 12, height: 6)
        case .waiting: Capsule().fill(Signal.waiting).frame(width: 12, height: 3)
        case .seance: Capsule().fill(SeanceInk.band).frame(width: 12, height: 6)
        case .drift:
          Hatch(color: Signal.waiting.opacity(0.9), spacing: 3)
            .frame(width: 12, height: 6)
            .background(SeanceInk.band)
            .clipShape(Capsule())
        }
      }
      Text(text)
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
    }
  }
}

enum SeanceInk {
  /// La bande de la ligne « Séance » : neutre, la séance ne demande rien.
  static let band = Tone.primary.opacity(0.22)
  /// Le fond des couloirs pendant une séance.
  static let wash = Tone.primary.opacity(0.05)
}

/// Hachures diagonales.
struct Hatch: View {
  let color: Color
  var spacing: CGFloat = 4

  var body: some View {
    Canvas { context, size in
      var path = Path()
      var x = -size.height
      while x < size.width + size.height {
        path.move(to: CGPoint(x: x, y: size.height))
        path.addLine(to: CGPoint(x: x + size.height, y: 0))
        x += spacing
      }
      context.stroke(path, with: .color(color), lineWidth: 1)
    }
  }
}

/// Les couloirs : une ligne « Séance » (bande et dérive hachurée), puis un couloir par projet, l’heure actuelle en trait.
struct DayLanes: View {
  let state: AtelierState
  let timeline: DayTimeline

  private static let labelWidth: CGFloat = 136
  private static let seanceRow: CGFloat = 22
  private static let laneRow: CGFloat = 30
  private static let axisRow: CGFloat = 20

  var body: some View {
    let range = hourRange
    let lanes = timeline.lanes
    let height = Self.seanceRow + CGFloat(lanes.count) * Self.laneRow + Self.axisRow
    HStack(alignment: .top, spacing: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Text("Séance")
          .font(Typo.axis)
          .foregroundStyle(Tone.secondary)
          .frame(height: Self.seanceRow, alignment: .center)
        ForEach(lanes, id: \.key) { lane in
          HStack(spacing: Space.s) {
            StatusDot(color: lane.workingNow ? Tone.work : (lane.waitingNow ? Signal.waiting : Tone.quaternary))
            Text(state.projectName(lane.key))
              .font(Typo.label)
              .foregroundStyle(lane.workingNow || lane.waitingNow ? Tone.primary : Tone.secondary)
              .lineLimit(1)
              .truncationMode(.tail)
          }
          .frame(height: Self.laneRow, alignment: .center)
        }
      }
      .frame(width: Self.labelWidth, alignment: .leading)
      Canvas { context, size in
        draw(in: &context, size: size, range: range, lanes: lanes)
      }
      .frame(height: height)
    }
    .frame(height: height)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilitySummary)
  }

  /// Des heures pleines : de la première activité du jour (ou du début de séance) à la fin de séance ou maintenant.
  private var hourRange: (start: Date, end: Date, hours: [Date]) {
    let calendar = state.calendar
    let now = state.now
    var starts = state.feed.map(\.at) + timeline.seances.map(\.start)
    if starts.isEmpty { starts = timeline.lanes.flatMap { $0.working + $0.waiting }.map(\.start) }
    let earliest = starts.min() ?? now.addingTimeInterval(-3600)
    var ends = [now] + timeline.seances.map(\.end)
    if let seance = state.seance { ends.append(seance.plannedEnd) }
    let latest = ends.max() ?? now
    let start = calendar.dateInterval(of: .hour, for: min(earliest, now.addingTimeInterval(-3600)))?.start ?? earliest
    // Une fin pile à l’heure (18 h) ne pousse pas l’axe d’une heure de plus.
    let onTheHour = calendar.dateComponents([.minute, .second], from: latest) == DateComponents(minute: 0, second: 0)
    var end = onTheHour ? latest : (calendar.dateInterval(of: .hour, for: latest)?.end ?? latest)
    if end.timeIntervalSince(start) < 4 * 3600 { end = start.addingTimeInterval(4 * 3600) }
    let count = Int(end.timeIntervalSince(start) / 3600)
    let step = count > 10 ? 2 : 1
    let hours = stride(from: 0, through: count, by: step).map { start.addingTimeInterval(Double($0) * 3600) }
    return (start, end, hours)
  }

  private func draw(in context: inout GraphicsContext, size: CGSize, range: (start: Date, end: Date, hours: [Date]),
                    lanes: [ProjectLane]) {
    let span = range.end.timeIntervalSince(range.start)
    // Une marge de chaque côté : les heures des bords restent centrées sur leur trait.
    let inset: CGFloat = 12
    func x(_ date: Date) -> CGFloat {
      inset + CGFloat(date.timeIntervalSince(range.start) / span) * (size.width - 2 * inset)
    }
    func band(_ interval: DateInterval) -> (CGFloat, CGFloat)? {
      let a = max(0, x(interval.start))
      let b = min(size.width, x(interval.end))
      return b > a ? (a, b) : nil
    }
    let lanesTop = Self.seanceRow
    let lanesBottom = lanesTop + CGFloat(lanes.count) * Self.laneRow

    // Le temps de séance : un lavis derrière les couloirs.
    for seance in timeline.seances {
      guard let (a, b) = band(seance) else { continue }
      context.fill(Path(CGRect(x: a, y: lanesTop, width: b - a, height: lanesBottom - lanesTop)),
                   with: .color(SeanceInk.wash))
    }
    // Graduations horaires ; les libellés s’espacent quand la frise est étroite, les traits restent.
    let labelStride = DayAxis.labelStride(ticks: range.hours.count, width: Double(size.width - 2 * inset))
    for (index, hour) in range.hours.enumerated() {
      let hx = x(hour)
      context.fill(Path(CGRect(x: hx, y: 0, width: 1, height: lanesBottom)), with: .color(Tone.primary.opacity(0.07)))
      guard index % labelStride == 0 else { continue }
      let label = AtelierText.hour(state.calendar.component(.hour, from: hour))
      context.draw(Text(label).font(Typo.axis).monospacedDigit().foregroundStyle(Tone.secondary),
                   at: CGPoint(x: hx, y: lanesBottom + Self.axisRow / 2 + 2),
                   anchor: .center)
    }
    // Ligne « Séance » : bande, dérive hachurée par-dessus.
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
    // Couloirs.
    for (index, lane) in lanes.enumerated() {
      let mid = lanesTop + CGFloat(index) * Self.laneRow + Self.laneRow / 2
      context.fill(Path(CGRect(x: 0, y: mid - 0.5, width: size.width, height: 1)), with: .color(Tone.primary.opacity(0.08)))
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
  }

  private var accessibilitySummary: String {
    let names = timeline.lanes.map { state.projectName($0.key) }
    return "Le fil de la journée, \(names.count) projet\(names.count > 1 ? "s" : "") : " + names.joined(separator: ", ")
  }
}
