import Charts
import IlotCore
import SwiftUI

/// « Semaine » : les heures de séance face aux heures souhaitées, le temps d’agents et la dérive, par jour ;
/// le temps d’agents par client ; la latence de reprise jour par jour.
struct WeekPage: View {
  @Bindable var state: AtelierState

  var body: some View {
    PageScaffold(isStatic: state.isStatic) {
      if let week = state.week {
        WeekTiles(week: week)
        WeekChartCard(week: week, calendar: state.calendar, now: state.now)
        HStack(alignment: .top, spacing: 16) {
          ClientsCard(week: week)
            .frame(maxWidth: .infinity)
          LatencyCard(week: week, calendar: state.calendar, now: state.now)
            .frame(maxWidth: .infinity)
        }
      }
    }
    .navigationTitle("Semaine")
    .navigationSubtitle(state.week.map { AtelierText.weekRange(start: $0.start, calendar: state.calendar) } ?? "")
    .toolbar {
      ToolbarItemGroup(placement: .primaryAction) {
        if state.weekOffset != 0 {
          Button("Cette semaine") { state.actions?.showWeek(offset: 0) }
            .help("Revenir à cette semaine")
        }
        ControlGroup {
          Button { state.actions?.showWeek(offset: state.weekOffset - 1) } label: {
            Label("Semaine précédente", systemImage: "chevron.left")
          }
          .help("Semaine précédente")
          Button { state.actions?.showWeek(offset: state.weekOffset + 1) } label: {
            Label("Semaine suivante", systemImage: "chevron.right")
          }
          .help("Semaine suivante")
          .disabled(state.weekOffset >= 0)
        }
      }
    }
  }
}

private struct WeekTiles: View {
  let week: WeekData

  var body: some View {
    let seance = week.days.reduce(0) { $0 + $1.seanceTime }
    let planned = week.planned.reduce(0, +)
    let agents = week.days.reduce(0) { $0 + $1.agentsWorking }
    let drift = week.days.reduce(0) { $0 + $1.drift }
    let latencies = week.days.flatMap(\.resumeLatencies).sorted()
    HStack(spacing: 12) {
      StatTile(label: "Séances", value: seance > 0 ? IslandText.duration(seconds: seance) : "—",
               caption: planned > 0 ? "pour " + IslandText.duration(seconds: planned) + " souhaitées" : "aucune heure souhaitée")
      StatTile(label: "Agents au travail", value: IslandText.duration(seconds: agents),
               caption: "\(week.days.reduce(0) { $0 + $1.projects.reduce(0) { $0 + $1.prompts } }) demandes")
      StatTile(label: "Dérive", value: seance > 0 ? IslandText.duration(seconds: drift) : "—",
               caption: seance > 0 ? percent(drift, of: seance) + " du temps de séance" : "mesurée pendant une séance",
               dot: drift >= 60 ? Tone.amber : nil)
      StatTile(label: "Latence de reprise", value: median(latencies).map { IslandText.duration(seconds: $0) } ?? "—",
               caption: latencies.isEmpty ? "aucune reprise" : "médiane sur \(latencies.count) reprise\(latencies.count > 1 ? "s" : "")")
    }
  }

  private func percent(_ part: TimeInterval, of total: TimeInterval) -> String {
    "\(Int((part / total * 100).rounded()))\u{202F}%"
  }

  private func median(_ values: [TimeInterval]) -> TimeInterval? {
    guard !values.isEmpty else { return nil }
    let middle = values.count / 2
    return values.count % 2 == 1 ? values[middle] : (values[middle - 1] + values[middle]) / 2
  }
}

/// Un jour : la colonne fantôme des heures souhaitées, la séance (dérive en ambre au sommet) et le temps d’agents.
private struct WeekChartCard: View {
  let week: WeekData
  let calendar: Calendar
  let now: Date

  private struct Bar: Identifiable {
    let id: String
    let day: String
    let series: String
    let start: Double
    let end: Double
  }

  var body: some View {
    let bars = self.bars
    let top = max(8, ceil((bars.map(\.end).max() ?? 0) + 0.5))
    VStack(alignment: .leading, spacing: 16) {
      SectionHeader(title: "Heures par jour") {
        HStack(spacing: 14) {
          legend(Color.white.opacity(0.10), "Souhaitées")
          legend(Tone.text.opacity(0.55), "Séance")
          legend(Tone.amber, "Dérive")
          legend(Tone.mint, "Agents")
        }
      }
      Chart(bars) { bar in
        BarMark(x: .value("Jour", bar.day), yStart: .value("Début", bar.start), yEnd: .value("Fin", bar.end),
                width: .fixed(width(bar.series)))
          .foregroundStyle(color(bar.series))
          .clipShape(RoundedRectangle(cornerRadius: bar.series == "souhaité" ? 6 : 3, style: .continuous))
          .offset(x: offset(bar.series))
      }
      .chartYScale(domain: 0...top)
      .chartXScale(domain: dayLabels)
      .chartYAxis {
        AxisMarks(position: .leading, values: .stride(by: top > 10 ? 4 : 2)) { value in
          AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
          AxisValueLabel {
            if let hours = value.as(Double.self) {
              Text(AtelierText.hour(Int(hours))).font(Typo.micro).foregroundStyle(Tone.quaternary)
            }
          }
        }
      }
      .chartXAxis {
        AxisMarks { value in
          AxisValueLabel {
            if let day = value.as(String.self) {
              Text(day).font(Typo.caption).foregroundStyle(isToday(day) ? Tone.primary : Tone.tertiary)
            }
          }
        }
      }
      .frame(height: 210)
    }
    .glassCard()
  }

  private var dayLabels: [String] {
    week.days.map { AtelierText.weekdayShort($0.period.start, calendar: calendar) }
  }

  private func isToday(_ label: String) -> Bool {
    guard let today = week.days.first(where: { calendar.isDate($0.period.start, inSameDayAs: now) }) else { return false }
    return AtelierText.weekdayShort(today.period.start, calendar: calendar) == label
  }

  private var bars: [Bar] {
    var result: [Bar] = []
    for (index, day) in week.days.enumerated() {
      let label = AtelierText.weekdayShort(day.period.start, calendar: calendar)
      let planned = week.planned[index] / 3600
      if planned > 0 { result.append(Bar(id: "\(index)p", day: label, series: "souhaité", start: 0, end: planned)) }
      let useful = day.usefulWork / 3600
      let drift = day.drift / 3600
      if useful > 0 { result.append(Bar(id: "\(index)s", day: label, series: "séance", start: 0, end: useful)) }
      if drift > 0 { result.append(Bar(id: "\(index)d", day: label, series: "dérive", start: useful, end: useful + drift)) }
      let agents = day.agentsWorking / 3600
      if agents > 0 { result.append(Bar(id: "\(index)a", day: label, series: "agents", start: 0, end: agents)) }
    }
    return result
  }

  private func width(_ series: String) -> CGFloat {
    series == "souhaité" ? 44 : 14
  }

  private func offset(_ series: String) -> CGFloat {
    switch series {
    case "séance", "dérive": -8
    case "agents": 8
    default: 0
    }
  }

  private func color(_ series: String) -> Color {
    switch series {
    case "souhaité": Color.white.opacity(0.06)
    case "séance": Tone.text.opacity(0.55)
    case "dérive": Tone.amber
    default: Tone.mint
    }
  }

  private func legend(_ color: Color, _ text: String) -> some View {
    HStack(spacing: 6) {
      RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
      Text(text).font(Typo.caption).foregroundStyle(Tone.tertiary)
    }
  }
}

private struct ClientsCard: View {
  let week: WeekData

  var body: some View {
    let top = week.byClient.first?.agentTime ?? 0
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: "Agents par client")
      if week.byClient.isEmpty {
        Text("Aucun temps d’agent cette semaine.")
          .font(Typo.small)
          .foregroundStyle(Tone.tertiary)
      }
      ForEach(week.byClient.prefix(7), id: \.client) { entry in
        HStack(spacing: 10) {
          Text(entry.client)
            .font(Typo.small)
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
            .frame(width: 118, alignment: .leading)
          GeometryReader { proxy in
            Capsule()
              .fill(Tone.mint.opacity(0.85))
              .frame(width: max(3, proxy.size.width * (top > 0 ? entry.agentTime / top : 0)), height: 6)
              .frame(maxHeight: .infinity, alignment: .center)
          }
          .frame(height: 16)
          Text(IslandText.duration(seconds: entry.agentTime))
            .font(Typo.caption)
            .monospacedDigit()
            .foregroundStyle(Tone.tertiary)
            .frame(width: 52, alignment: .trailing)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .glassCard()
  }
}

private struct LatencyCard: View {
  let week: WeekData
  let calendar: Calendar
  let now: Date

  var body: some View {
    let values = week.days.map { $0.resumeLatency.map { $0 / 60 } }
    let top = max(5, (values.compactMap { $0 }.max() ?? 0) * 1.15)
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: "Latence de reprise", detail: "médiane du jour")
      HStack(alignment: .bottom, spacing: 0) {
        ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
          VStack(spacing: 6) {
            Text(values[index].map { IslandText.duration(seconds: $0 * 60) } ?? "—")
              .font(Typo.micro)
              .monospacedDigit()
              .foregroundStyle(values[index] == nil ? Tone.quaternary : Tone.secondary)
              .lineLimit(1)
              .fixedSize()
            RoundedRectangle(cornerRadius: 3, style: .continuous)
              .fill(values[index] == nil ? Color.white.opacity(0.06) : Tone.text.opacity(0.5))
              .frame(width: 14, height: max(3, 72 * (values[index] ?? 0) / top))
            Text(AtelierText.weekdayShort(day.period.start, calendar: calendar))
              .font(Typo.caption)
              .foregroundStyle(calendar.isDate(day.period.start, inSameDayAs: now) ? Tone.primary : Tone.tertiary)
          }
          .frame(maxWidth: .infinity)
        }
      }
      .frame(height: 112, alignment: .bottom)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .glassCard()
  }
}
