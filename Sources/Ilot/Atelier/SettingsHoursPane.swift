import IlotCore
import SwiftUI

/// Horaires souhaités : la fin proposée d’une séance et la mesure de la semaine. Une case par jour, comme dans
/// Réglages Système › Énergie : cochée, les heures de début et de fin ; décochée, un jour sans travail prévu.
struct HoursPane: View {
  let state: AtelierState
  private static let names = ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"]

  var body: some View {
    Form {
      Section {
        ForEach(0..<7, id: \.self) { index in
          row(index)
        }
      } header: {
        HStack {
          Text("Ta semaine")
          Spacer()
          Text(total)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
        }
      } footer: {
        SettingsFootnote("Îlot propose de finir une séance à l’heure de fin du jour, et mesure ta semaine d’après ces horaires.")
      }
    }
    .formStyle(.grouped)
  }

  private var total: String {
    let minutes = SettingsText.weeklyMinutes(state.preferences.workHours)
    return IslandText.duration(seconds: TimeInterval(minutes * 60)) + " par semaine"
  }

  private func row(_ index: Int) -> some View {
    let hours = state.preferences.workHours.days[index]
    let name = Self.names[index]
    return LabeledContent {
      if let hours {
        HStack(spacing: Space.s) {
          ValueStepper(label: SettingsText.clock(minutes: hours.start), accessibilityLabel: name + ", début",
                       decrement: { update(index, SettingsBounds.movingStart(hours, by: -1)) },
                       increment: { update(index, SettingsBounds.movingStart(hours, by: 1)) },
                       canDecrement: SettingsBounds.canMoveStart(hours, by: -1),
                       canIncrement: SettingsBounds.canMoveStart(hours, by: 1))
          Text("à")
            .foregroundStyle(Tone.secondary)
          ValueStepper(label: SettingsText.clock(minutes: hours.end), accessibilityLabel: name + ", fin",
                       decrement: { update(index, SettingsBounds.movingEnd(hours, by: -1)) },
                       increment: { update(index, SettingsBounds.movingEnd(hours, by: 1)) },
                       canDecrement: SettingsBounds.canMoveEnd(hours, by: -1),
                       canIncrement: SettingsBounds.canMoveEnd(hours, by: 1))
        }
      } else {
        Text("Pas de travail prévu")
          .foregroundStyle(Tone.secondary)
      }
    } label: {
      // La case avant le jour, comme une case à cocher du Mac ; la forme la mettrait après.
      HStack(spacing: Space.s) {
        Toggle(name, isOn: Binding(get: { hours != nil }, set: { on in
          update(index, on ? SettingsBounds.defaultDay : nil)
        }))
        .toggleStyle(.checkbox)
        .labelsHidden()
        Text(name)
          .foregroundStyle(hours == nil ? Tone.secondary : Tone.primary)
      }
    }
  }

  private func update(_ index: Int, _ hours: DayHours?) {
    var preferences = state.preferences
    preferences.workHours.days[index] = hours
    state.actions?.savePreferences(preferences)
  }
}
