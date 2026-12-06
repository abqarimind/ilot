import IlotCore
import SwiftUI

/// « Le fil » : où sont allés tes agents aujourd’hui, et quand ils t’ont attendu (DESIGN_SPEC.md § 6). Une phrase en
/// tête, la frise en couloirs, puis la journée en séquences, de la plus récente à la plus ancienne.
struct DayThread: View {
  @Bindable var state: AtelierState

  var body: some View {
    VStack(alignment: .leading, spacing: Space.l) {
      VStack(alignment: .leading, spacing: Space.xs) {
        SectionHeader(title: "Le fil") {
          legend
        }
        if let summary {
          Text(summary)
            .font(Typo.secondary)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
        }
      }
      if let timeline = state.timeline, !timeline.isEmpty, let scale = state.threadScale {
        DayLanes(state: state, timeline: timeline, scale: scale)
      }
      Divider()
      if state.episodes.isEmpty {
        EmptyNote(symbol: "text.line.first.and.arrowtriangle.forward",
                  title: "Rien encore aujourd’hui.",
                  detail: "Le fil se remplit dès que tu lances un agent dans Claude Code.")
      } else {
        DayEpisodeList(state: state)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
  }

  private var summary: String? {
    AtelierText.threadSummary((state.timeline?.lanes ?? []).map { (state.projectName($0.key), $0.worked) })
  }

  /// Seulement ce que la frise montre aujourd’hui.
  private var legend: some View {
    let timeline = state.timeline
    let waits = timeline?.lanes.contains { !$0.waiting.isEmpty } ?? false
    let drift = !(timeline?.drift.isEmpty ?? true)
    let seance = !(timeline?.seances.isEmpty ?? true)
    return HStack(spacing: Space.m) {
      LegendMark(kind: .working, text: "Agents")
      if waits { LegendMark(kind: .waiting, text: "À toi") }
      if seance { LegendMark(kind: .seance, text: "Séance") }
      if drift { LegendMark(kind: .drift, text: "Dérive") }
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
