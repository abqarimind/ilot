import IlotCore
import SwiftUI

/// Sans séance ni activité : une phrase pour dire ce qui remplira la page, et le cadre réel de la journée (les heures
/// souhaitées sur l’axe des heures, l’heure actuelle en trait). Aucune ligne factice, aucune donnée inventée.
struct EmptyDay: View {
  let state: AtelierState

  var body: some View {
    VStack(alignment: .leading, spacing: Space.l) {
      VStack(alignment: .leading, spacing: Space.xs) {
        Text("Rien encore aujourd’hui")
          .font(Typo.section)
        Text("Démarre une séance ou lance un agent : chaque projet aura sa ligne, heure par heure. Les chiffres viennent du journal de tes sessions, rien n’est estimé.")
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: 560, alignment: .leading)
      }
      WantedHours(state: state)
      HStack(spacing: Space.l) {
        LegendMark(kind: .working, text: "Agents")
        LegendMark(kind: .waiting, text: "À toi")
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel(padding: Space.l)
  }
}

/// La journée souhaitée sur l’axe des heures, aux mêmes mesures que les couloirs du fil.
private struct WantedHours: View {
  let state: AtelierState

  private static let labelWidth: CGFloat = 136
  private static let inset: CGFloat = 12

  var body: some View {
    let wanted = state.preferences.workHours.hours(on: state.now, calendar: state.calendar)
    let first = (wanted?.start ?? 9 * 60) / 60
    let last = max(first + 4, Int(ceil(Double(wanted?.end ?? 18 * 60) / 60)))
    HStack(alignment: .top, spacing: 12) {
      Text(wanted == nil ? "Jour sans heures souhaitées" : "Heures souhaitées")
        .font(Typo.label)
        .foregroundStyle(Tone.secondary)
        .lineLimit(1)
        .frame(width: Self.labelWidth, height: 16, alignment: .leading)
      GeometryReader { proxy in
        let width = proxy.size.width - 2 * Self.inset
        let span = Double((last - first) * 60)
        let x = { (minutes: Double) in Self.inset + width * CGFloat((minutes - Double(first * 60)) / span) }
        let stride = DayAxis.labelStride(ticks: last - first + 1, width: Double(width))
        ZStack(alignment: .topLeading) {
          // Une ligne fine pour l’axe, la journée souhaitée par-dessus, plus épaisse.
          Rectangle().fill(Tone.separator)
            .frame(width: width, height: 1)
            .position(x: Self.inset + width / 2, y: 8)
          if let wanted {
            // `quaternary`, comme les heures souhaitées de la semaine : `track` disparaissait en sombre sur un panneau.
            Capsule().fill(Tone.quaternary)
              .frame(width: max(10, x(Double(wanted.end)) - x(Double(wanted.start))), height: 10)
              .position(x: (x(Double(wanted.start)) + x(Double(wanted.end))) / 2, y: 8)
          }
          if let now = minutes(of: state.now), now >= Double(first * 60), now <= Double(last * 60) {
            Rectangle().fill(Tone.primary)
              .frame(width: 1.5, height: 18)
              .position(x: x(now), y: 8)
              .accessibilityHidden(true)
          }
          ForEach(Array((first...last).enumerated()), id: \.element) { index, hour in
            if index % stride == 0 {
              Text(AtelierText.hour(hour))
                .font(Typo.axis)
                .monospacedDigit()
                .foregroundStyle(Tone.secondary)
                .fixedSize()
                .position(x: x(Double(hour * 60)), y: 30)
            }
          }
        }
      }
      .frame(height: 38)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityText(wanted))
  }

  private func minutes(of date: Date) -> Double? {
    let parts = state.calendar.dateComponents([.hour, .minute], from: date)
    guard let hour = parts.hour, let minute = parts.minute else { return nil }
    return Double(hour * 60 + minute)
  }

  private func accessibilityText(_ wanted: DayHours?) -> String {
    guard let wanted else { return "Aucune heure souhaitée aujourd’hui" }
    return "Heures souhaitées de " + AtelierText.hour(wanted.start / 60) + " à " + AtelierText.hour(wanted.end / 60)
  }
}
