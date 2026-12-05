import IlotCore
import SwiftUI

/// La séance, en tête d’« Aujourd’hui » : la molette pour en démarrer une, ou l’avancement et « Prolonger ».
struct SeanceStrip: View {
  @Bindable var state: AtelierState
  /// Une seule action en évidence par vue (`buttons.md`) : « Démarrer » cède la place à « Reprendre » quand une
  /// session attend.
  var prominent = true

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
        Group {
          if prominent {
            Button("Démarrer", action: start).buttonStyle(.borderedProminent)
          } else {
            Button("Démarrer", action: start).buttonStyle(.bordered)
          }
        }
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
        Group {
          // Même règle que « Démarrer » : quand une session attend, « Reprendre » reste le seul bouton en évidence.
          if prominent {
            Button("Prolonger", action: extendNow).buttonStyle(.borderedProminent)
          } else {
            Button("Prolonger", action: extendNow).buttonStyle(.bordered)
          }
        }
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
          .fixedSize()
          .monospacedDigit()
          .foregroundStyle(Tone.secondary)
          .contentTransition(.numericText())
      }
      Spacer(minLength: 16)
      MeterBar(fraction: total > 0 ? elapsed / total : 0, label: "Avancement de la séance")
        // La barre cède sa place au texte quand la fenêtre est étroite, jamais l’inverse.
        .frame(minWidth: 80, maxWidth: 240)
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

  private func start() {
    state.actions?.startSeance(until: Date().addingTimeInterval(TimeInterval(state.seanceMinutes * 60)))
  }

  private func extendNow() {
    state.actions?.extendSeance(minutes: state.extendMinutes)
  }

  private func clock(_ date: Date) -> String { IslandText.clock(date, calendar: state.calendar) }
}

