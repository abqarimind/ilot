import IlotCore
import SwiftUI

/// La bulle du survol de la frise : l’heure, la séance, puis chaque projet qui travaillait ou t’attendait à cet
/// instant. Les projets au travail disent leur demande ; ceux qui attendent, ce que l’agent a répondu.
struct ThreadProbeCard: View {
  let state: AtelierState
  let timeline: DayTimeline
  let scale: ThreadScale
  let date: Date

  static let width: CGFloat = 280
  /// Au-delà, « et N autres » : la bulle ne doit pas couvrir la liste.
  private static let shownLanes = 5

  var body: some View {
    let moment = ThreadMoment.at(date, timeline: timeline, feed: state.feed)
    VStack(alignment: .leading, spacing: Space.s) {
      header(moment)
      if let fold {
        Text(AtelierText.fold(fold, calendar: state.calendar))
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
      } else if moment.lanes.isEmpty {
        Text("Aucun agent au travail")
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
      }
      if fold == nil {
        ForEach(moment.lanes.prefix(Self.shownLanes), id: \.key) { lane in
          row(lane, detailed: moment.showsDetail(lane))
        }
        if moment.lanes.count > Self.shownLanes {
          Text("et \(moment.lanes.count - Self.shownLanes) autres")
            .font(Typo.legend)
            .foregroundStyle(Tone.secondary)
        }
      }
    }
    .padding(Space.m)
    .frame(width: Self.width, alignment: .leading)
    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.row + 2, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: Radius.row + 2, style: .continuous).strokeBorder(Tone.separator))
    .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
  }

  private var fold: ThreadScale.Fold? { scale.fold(containing: date) }

  private func header(_ moment: ThreadMoment) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
      Text(IslandText.clock(date, calendar: state.calendar))
        .font(Typo.section)
        .monospacedDigit()
      if moment.seance != nil {
        Text(moment.drift ? "en séance · dérive" : "en séance")
          .font(Typo.legend)
          .foregroundStyle(moment.drift ? Signal.waiting : Tone.secondary)
      }
    }
  }

  private func row(_ lane: ThreadMoment.Lane, detailed: Bool) -> some View {
    let waiting = if case .waiting = lane.state { true } else { false }
    let detail = detailed ? AtelierText.momentDetail(lane) : nil
    return VStack(alignment: .leading, spacing: 2) {
      HStack(alignment: .firstTextBaseline, spacing: Space.s) {
        StatusDot(color: waiting ? Signal.waiting : Tone.work)
        Text(state.projectName(lane.key))
          .font(Typo.label)
          .lineLimit(1)
        Text(AtelierText.momentState(lane.state, calendar: state.calendar))
          .font(Typo.legend)
          .monospacedDigit()
          .foregroundStyle(waiting ? Signal.waiting : Tone.secondary)
          .lineLimit(1)
          .layoutPriority(1)
      }
      if let detail {
        Text(detail)
          .font(Typo.legend)
          .foregroundStyle(Tone.secondary)
          .lineLimit(2)
          .padding(.leading, 16)
      }
    }
  }
}
