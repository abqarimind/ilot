import IlotCore
import SwiftUI

/// « Aujourd’hui » : la séance, quatre chiffres, le fil de la journée, ce qui t’attend, et le point à la demande.
struct TodayPage: View {
  @Bindable var state: AtelierState

  var body: some View {
    PageScaffold {
      SeanceStrip(state: state)
      if isEmptyDay {
        EmptyDay(state: state)
      } else {
        TodayTiles(state: state)
        HStack(alignment: .top, spacing: 16) {
          DayThread(state: state)
            .frame(maxWidth: .infinity, alignment: .top)
          VStack(spacing: 16) {
            WaitingCard(state: state)
            DayReviewCard(state: state)
          }
          .frame(width: 292)
        }
      }
    }
    .navigationTitle("Aujourd’hui")
    .navigationSubtitle(capitalized(AtelierText.dayTitle(state.now, calendar: state.calendar)))
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button {
          state.actions?.requestDayReview()
        } label: {
          Label("Faire le point", systemImage: "checklist")
        }
        .help("Ce qui avance, ce qui bloque et tes trois prochains gestes")
        .disabled(state.dayReview == .loading)
      }
    }
  }

  private var isEmptyDay: Bool {
    state.seance == nil && state.feed.isEmpty && (state.timeline?.lanes.isEmpty ?? true) && state.waiting.isEmpty
  }
}

func capitalized(_ text: String) -> String {
  text.prefix(1).uppercased() + text.dropFirst()
}

// MARK: Séance

struct SeanceStrip: View {
  @Bindable var state: AtelierState

  var body: some View {
    Group {
      if let seance = state.seance {
        running(seance)
          .transition(.opacity.combined(with: .move(edge: .top)))
      } else {
        idle
          .transition(.opacity)
      }
    }
    .panel(padding: Space.l)
    .motion(AtelierMotion.spring, value: state.seance)
  }

  /// Hors séance : la molette de durée, comme le minuteur. Une séance peut durer 5 minutes comme 8 heures.
  private var idle: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text("Nouvelle séance")
          .font(Typo.section)
        Text("fin à " + clock(state.now.addingTimeInterval(TimeInterval(state.seanceMinutes * 60))))
          .font(Typo.secondary)
          .monospacedDigit()
          .foregroundStyle(Tone.secondary)
          .contentTransition(.numericText())
          .motion(AtelierMotion.count, value: state.seanceMinutes)
        Spacer(minLength: 0)
        Text("Glisse la règle, ou deux doigts sur le trackpad")
          .font(Typo.legend)
          .foregroundStyle(Tone.secondary)
      }
      DurationDial(values: DurationScale.values(upTo: 480), minutes: $state.seanceMinutes, tint: Tone.primary,
                   rest: Tone.primary, spacing: 24)
      HStack(alignment: .center, spacing: 12) {
        Button("Démarrer") {
          state.actions?.startSeance(until: Date().addingTimeInterval(TimeInterval(state.seanceMinutes * 60)))
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .help("Démarrer la séance (⌘↩)")
        Spacer(minLength: 8)
        DurationReadout(minutes: state.seanceMinutes, size: 34, color: Tone.primary)
      }
    }
    .padding(.horizontal, 4)
  }

  @ViewBuilder
  private func running(_ seance: Seance) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      progress(seance)
      if state.extendingSeance {
        extend(seance)
          .transition(.opacity.combined(with: .move(edge: .top)))
      }
    }
    .motion(AtelierMotion.spring, value: state.extendingSeance)
  }

  /// « Prolonger » : la molette, puis « Prolonger » et la nouvelle heure de fin.
  private func extend(_ seance: Seance) -> some View {
    let base = max(seance.plannedEnd, state.now)
    return VStack(alignment: .leading, spacing: 10) {
      DurationDial(values: DurationScale.values(upTo: 240), minutes: $state.extendMinutes, tint: Tone.primary,
                   rest: Tone.primary, spacing: 24)
      HStack(alignment: .center, spacing: 10) {
        Button("Prolonger") {
          state.actions?.extendSeance(minutes: state.extendMinutes)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        Button("Annuler") { state.extendingSeance = false }
          .buttonStyle(.borderless)
        Text("nouvelle fin à " + clock(base.addingTimeInterval(TimeInterval(state.extendMinutes * 60))))
          .font(Typo.secondary)
          .monospacedDigit()
          .foregroundStyle(Tone.secondary)
          .contentTransition(.numericText())
          .motion(AtelierMotion.count, value: state.extendMinutes)
        Spacer(minLength: 8)
        DurationReadout(minutes: state.extendMinutes, size: 34, color: Tone.primary)
      }
    }
    .padding(.horizontal, 4)
  }

  private func progress(_ seance: Seance) -> some View {
    let total = max(1, seance.plannedEnd.timeIntervalSince(seance.start))
    let elapsed = min(max(0, state.now.timeIntervalSince(seance.start)), total)
    let left = max(0, seance.plannedEnd.timeIntervalSince(state.now))
    return HStack(spacing: 16) {
      StatusDot(color: Tone.work)
        .padding(.leading, Space.xs)
      VStack(alignment: .leading, spacing: 3) {
        Text("En séance depuis " + clock(seance.start))
          .font(Typo.section)
          .monospacedDigit()
        Text("Fin prévue à " + clock(seance.plannedEnd) + " · reste " + IslandText.duration(seconds: left))
          .font(Typo.secondary)
          .monospacedDigit()
          .foregroundStyle(Tone.secondary)
          .contentTransition(.numericText())
      }
      Spacer(minLength: 16)
      MeterBar(fraction: total > 0 ? elapsed / total : 0, label: "Avancement de la séance")
        .frame(width: 240)
      if !state.extendingSeance {
        Button {
          state.extendMinutes = 30
          state.extendingSeance = true
        } label: {
          Label("Prolonger", systemImage: "timer")
        }
        .buttonStyle(.bordered)
        .help("Choisir de combien de temps prolonger la séance")
        .transition(.opacity)
      }
    }
  }

  private func clock(_ date: Date) -> String { IslandText.clock(date, calendar: state.calendar) }
}

// MARK: Chiffres

struct TodayTiles: View {
  let state: AtelierState

  var body: some View {
    let stats = state.stats
    let inSeance = (stats?.seanceTime ?? 0) > 0
    HStack(spacing: 12) {
      StatTile(label: "Travail utile",
               value: inSeance ? duration(stats?.usefulWork) : "—",
               caption: inSeance ? "sur " + duration(stats?.seanceTime) + " de séance" : "pas de séance aujourd’hui")
      StatTile(label: "Agents au travail",
               value: duration(stats?.agentsWorking),
               caption: agentsCaption(stats),
               dot: state.workingCount > 0 ? Tone.work : nil)
      StatTile(label: "Latence de reprise",
               value: stats?.resumeLatency.map { IslandText.duration(seconds: $0) } ?? "—",
               caption: resumesCaption(stats?.resumes ?? 0))
      StatTile(label: "Dérive",
               value: inSeance ? duration(stats?.drift) : "—",
               caption: inSeance ? "ailleurs pendant une attente" : "mesurée pendant une séance",
               dot: (stats?.drift ?? 0) >= 60 && inSeance ? Signal.waiting : nil)
    }
  }

  private func duration(_ seconds: TimeInterval?) -> String {
    IslandText.duration(seconds: seconds ?? 0)
  }

  private func agentsCaption(_ stats: ActivityStats?) -> String {
    let prompts = stats?.projects.reduce(0) { $0 + $1.prompts } ?? 0
    let projects = stats?.projects.count ?? 0
    guard prompts > 0 || projects > 0 else { return "aucune demande" }
    return (prompts == 1 ? "1 demande" : "\(prompts) demandes") + " · " + (projects == 1 ? "1 projet" : "\(projects) projets")
  }

  private func resumesCaption(_ count: Int) -> String {
    switch count {
    case 0: "aucune reprise"
    case 1: "sur 1 reprise"
    default: "médiane sur \(count) reprises"
    }
  }
}

struct StatTile: View {
  let label: String
  let value: String
  let caption: String
  var dot: Color?

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        Text(label)
          .font(Typo.label)
          .foregroundStyle(Tone.secondary)
        if let dot { StatusDot(color: dot) }
      }
      Text(value)
        .font(Typo.signature)
        .monospacedDigit()
        .foregroundStyle(value == "—" ? Tone.secondary : Tone.primary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
      Text(caption)
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.9)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel(padding: Space.l)
  }
}

// MARK: À toi

struct WaitingCard: View {
  let state: AtelierState

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: "À toi", detail: state.waiting.isEmpty ? nil : "\(state.waiting.count)")
      if state.waiting.isEmpty {
        EmptyNote(symbol: "checkmark.circle", title: "Aucun agent ne t’attend.",
                  detail: "Quand un agent finit ou te pose une question, il apparaît ici.")
      } else {
        VStack(spacing: 2) {
          ForEach(state.waiting) { item in
            WaitingRow(item: item, now: state.now) { state.actions?.resume(sessionID: item.id) }
              .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .opacity))
          }
        }
        .padding(.horizontal, -8)
      }
    }
    .motion(AtelierMotion.spring, value: state.waiting.map(\.id))
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
  }
}

/// Une session qui attend : toute la ligne reprend la session (clic, ou « Reprendre » au clic droit).
private struct WaitingRow: View {
  let item: WaitingItem
  let now: Date
  let resume: () -> Void
  @State private var hovering = false

  var body: some View {
    Button(action: resume) {
      VStack(alignment: .leading, spacing: 4) {
        HStack(spacing: 8) {
          StatusDot(color: Signal.waiting)
          Text(item.project)
            .font(Typo.rowTitle)
            .lineLimit(1)
          Spacer(minLength: 6)
          if hovering {
            Label("Reprendre", systemImage: "arrow.up.forward")
              .font(Typo.legend)
              .foregroundStyle(Tone.primary)
              .transition(.opacity)
          } else {
            Text(IslandText.elapsed(seconds: Int(now.timeIntervalSince(item.since))))
              .font(Typo.legend)
              .monospacedDigit()
              .foregroundStyle(Tone.secondary)
              .transition(.opacity)
          }
        }
        Text(reason)
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
          .padding(.leading, 15)
        if let summary = item.summary {
          Text(summary)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 15)
        }
      }
      .padding(8)
      .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
        .fill(hovering ? Tone.hover : .clear))
      .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
    .buttonStyle(CardPressStyle())
    .onHover { hovering = $0 }
    .motion(AtelierMotion.press, value: hovering)
    .contextMenu { Button("Reprendre la session", action: resume) }
    .help("Reprendre cette session dans Claude")
  }

  private var reason: String {
    switch item.reason {
    case .permission: "Une autorisation est demandée"
    case .question: "Une question t’est posée"
    case .finished: "Terminé, à relire"
    }
  }
}

// MARK: Journée vide

/// Sans séance ni activité : ce qui remplira la page, et le cadre de la journée souhaitée, sans aucune donnée inventée.
private struct EmptyDay: View {
  let state: AtelierState

  var body: some View {
    VStack(alignment: .leading, spacing: Space.xl) {
      VStack(alignment: .leading, spacing: 8) {
        Text("Démarre une séance pour voir ta journée ici")
          .font(Typo.signature)
        Text("Chaque projet aura sa ligne, heure par heure : en gris quand tes agents travaillent, en ambre quand ils t’attendent. Les chiffres viennent du journal de tes sessions ; rien n’est estimé.")
          .font(Typo.body)
          .foregroundStyle(Tone.secondary)
          .lineSpacing(3)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: 560, alignment: .leading)
      }
      EmptyLanes(state: state)
      HStack(spacing: 24) {
        LegendSwatch(color: Tone.work, text: "Agents au travail")
        LegendSwatch(color: Signal.waiting, text: "À toi")
        LegendSwatch(color: Tone.seance, text: "Séance")
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel(padding: Space.xl)
  }
}

/// Le cadre vide de la journée : les heures souhaitées, trois couloirs sans contenu.
private struct EmptyLanes: View {
  let state: AtelierState

  var body: some View {
    let hours = state.preferences.workHours.hours(on: state.now, calendar: state.calendar)
    let first = (hours?.start ?? 9 * 60) / 60
    let last = max(first + 4, Int(ceil(Double(hours?.end ?? 18 * 60) / 60)))
    VStack(spacing: 0) {
      ForEach(0..<3, id: \.self) { _ in
        HStack(spacing: 12) {
          Capsule().fill(Tone.track).frame(width: 88, height: 8)
          Divider()
        }
        .frame(height: 30)
      }
      HStack(spacing: 12) {
        Color.clear.frame(width: 88, height: 1)
        // Chaque heure centrée sur sa position, comme dans les couloirs.
        GeometryReader { proxy in
          ForEach(first...last, id: \.self) { hour in
            Text(AtelierText.hour(hour))
              .font(Typo.axis)
              .monospacedDigit()
              .foregroundStyle(Tone.secondary)
              .fixedSize()
              .position(x: 12 + (proxy.size.width - 24) * CGFloat(hour - first) / CGFloat(last - first),
                        y: proxy.size.height / 2)
          }
        }
        .frame(height: 14)
      }
      .padding(.top, 6)
    }
  }
}
