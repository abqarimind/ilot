import IlotCore
import SwiftUI

/// La journée en séquences (`DayEpisodes`), la plus récente d’abord : l’heure, le projet, la première vraie demande,
/// la dernière réponse de l’agent, et à droite son temps de travail. Une séquence de plusieurs échanges se déplie.
struct DayEpisodeList: View {
  @Bindable var state: AtelierState
  @State private var showAll = false

  private static let shortList = 6

  var body: some View {
    let episodes = state.episodes
    let shown = showAll ? episodes : Array(episodes.prefix(Self.shortList))
    VStack(alignment: .leading, spacing: Space.xs) {
      ForEach(shown) { episode in
        EpisodeRow(state: state, episode: episode,
                   status: DayEpisodes.status(episode, in: episodes, lanes: state.timeline?.lanes ?? []))
      }
      if episodes.count > Self.shortList {
        Button {
          showAll.toggle()
        } label: {
          Label(AtelierText.olderEpisodes(episodes.count - Self.shortList, expanded: showAll),
                systemImage: showAll ? "chevron.up" : "chevron.down")
        }
        .buttonStyle(.borderless)
        .padding(.top, Space.xs)
      }
    }
    .motion(AtelierMotion.spring, value: showAll)
  }
}

private struct EpisodeRow: View {
  @Bindable var state: AtelierState
  let episode: DayEpisode
  let status: DayEpisodes.Status
  @State private var hovering = false

  private static let timeWidth: CGFloat = 50
  /// Le triangle de dépliage, sur le bord de tête comme dans le Finder (HIG, « Disclosure triangles »).
  private static let disclosureWidth: CGFloat = 10

  /// Plusieurs échanges, ou une attente au milieu : il y a quelque chose à déplier.
  private var unfolds: Bool { episode.events.count > 1 }
  private var open: Bool { state.openEpisodes.contains(episode.id) }

  var body: some View {
    VStack(alignment: .leading, spacing: Space.xs) {
      summary
      if open {
        exchanges
          .transition(.opacity.combined(with: .move(edge: .top)))
      }
    }
    .padding(.vertical, Space.s)
    .padding(.horizontal, Space.s)
    .background(RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
      .fill(hovering && unfolds ? Tone.hover : .clear))
    .contentShape(RoundedRectangle(cornerRadius: Radius.row, style: .continuous))
    .padding(.horizontal, -Space.s)
    .onTapGesture { if unfolds { toggle() } }
    .onHover { hovering = $0 }
    .motion(AtelierMotion.press, value: hovering)
    .motion(AtelierMotion.spring, value: open)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(unfolds ? .isButton : [])
    .accessibilityHint(unfolds ? (open ? "Replie les échanges" : "Déplie les échanges") : "")
  }

  private var summary: some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
      Image(systemName: "chevron.right")
        .font(Typo.legend.weight(.semibold))
        .foregroundStyle(Tone.secondary)
        .rotationEffect(.degrees(open ? 90 : 0))
        .frame(width: Self.disclosureWidth)
        .opacity(unfolds ? 1 : 0)
        .accessibilityHidden(true)
      Text(IslandText.clock(episode.start, calendar: state.calendar))
        .font(Typo.legend)
        .monospacedDigit()
        .foregroundStyle(Tone.secondary)
        .frame(width: Self.timeWidth, alignment: .trailing)
      VStack(alignment: .leading, spacing: 2) {
        heading
        Text(AtelierText.episodeTitle(episode))
          .font(Typo.secondary)
          .foregroundStyle(episode.kind == .exchanges ? Tone.primary : Tone.secondary)
          .lineLimit(1)
          .truncationMode(.tail)
        if let outcome = FeedOutcome.sentence(episode.outcome) {
          Label {
            Text(outcome)
          } icon: {
            Image(systemName: "arrow.turn.down.right")
              .accessibilityLabel("L’agent a répondu")
          }
          .font(Typo.legend)
          .foregroundStyle(Tone.secondary)
          .lineLimit(1)
          .truncationMode(.tail)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if episode.kind == .exchanges {
        Text(AtelierText.laneWorked(episode.worked))
          .font(Typo.legend)
          .monospacedDigit()
          .foregroundStyle(Tone.secondary)
          .accessibilityLabel(AtelierText.laneWorked(episode.worked) + " de travail de l’agent")
      }
    }
  }

  /// Le projet, son état en direct et ce que contient la séquence.
  private var heading: some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
      Text(episode.project.map { state.projectName($0) } ?? "Séance")
        .font(Typo.rowTitle)
        .lineLimit(1)
      switch status {
      case .working:
        mark("au travail", color: Tone.work, text: Tone.secondary)
      case .waiting:
        mark("t’attend", color: Signal.waiting, text: Signal.waiting)
      case .done:
        EmptyView()
      }
      if let counts = AtelierText.episodeCounts(episode) {
        Text(counts)
          .font(Typo.legend)
          .foregroundStyle(Tone.secondary)
          .lineLimit(1)
      }
    }
  }

  private func mark(_ label: String, color: Color, text: Color) -> some View {
    HStack(spacing: Space.xs) {
      StatusDot(color: color)
        .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
      Text(label)
        .font(Typo.legend)
        .foregroundStyle(text)
    }
  }

  /// Les échanges, sous le texte de la séquence.
  private var exchanges: some View {
    VStack(alignment: .leading, spacing: Space.xs) {
      ForEach(episode.events) { event in
        let line = AtelierText.exchangeLine(event)
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
          Text(IslandText.clock(event.at, calendar: state.calendar))
            .font(Typo.legend)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
            .frame(width: Self.timeWidth, alignment: .trailing)
          Text(line.text)
            .font(Typo.legend)
            .foregroundStyle(isPrompt(event) ? Tone.primary : Tone.secondary)
            .lineLimit(1)
            .truncationMode(.tail)
            .help(FeedOutcome.sentence(event.outcome) ?? "")
            .frame(maxWidth: .infinity, alignment: .leading)
          if let detail = line.detail {
            Text(detail)
              .font(Typo.legend)
              .monospacedDigit()
              .foregroundStyle(Tone.secondary)
          }
        }
      }
    }
    .padding(.leading, Self.disclosureWidth + Space.m + Self.timeWidth + Space.m)
  }

  private func isPrompt(_ event: FeedEvent) -> Bool {
    if case .prompt = event.kind { true } else { false }
  }

  private func toggle() {
    if open { state.openEpisodes.remove(episode.id) } else { state.openEpisodes.insert(episode.id) }
  }
}
