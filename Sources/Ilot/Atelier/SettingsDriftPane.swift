import IlotCore
import SwiftUI

/// Dérive : le délai avant d’en parler, et les apps de travail qui n’en sont pas.
struct DriftPane: View {
  let state: AtelierState

  var body: some View {
    Form {
      Section {
        LabeledContent {
          ValueStepper(label: SettingsText.grace(seconds: state.preferences.driftGrace),
                       accessibilityLabel: "Délai avant de parler de dérive",
                       decrement: { setGrace(by: -1) },
                       increment: { setGrace(by: 1) },
                       canDecrement: state.preferences.driftGrace > SettingsBounds.graceRange.lowerBound,
                       canIncrement: state.preferences.driftGrace < SettingsBounds.graceRange.upperBound)
        } label: {
          Text("Délai avant de parler de dérive")
          Text("Quand un agent t’attend et que tu es dans une autre app.")
        }
      }

      Section {
        if state.preferences.workApps.isEmpty {
          Text("Aucune app de travail : la dérive compte dès que tu quittes Claude.")
            .foregroundStyle(Tone.secondary)
        }
        ForEach(state.preferences.workApps, id: \.self) { bundle in
          appRow(bundle)
        }
        HStack {
          Spacer()
          Button("Ajouter une app…") { state.actions?.addWorkApp() }
        }
      } header: {
        Text("Apps de travail")
      } footer: {
        SettingsFootnote("Pas de dérive tant que l’une d’elles est au premier plan : ton éditeur, ton terminal, ta doc.")
      }
    }
    .formStyle(.grouped)
  }

  private func appRow(_ bundle: String) -> some View {
    let name = state.appNames[bundle] ?? bundle
    return LabeledContent {
      Button("Retirer") { remove(bundle) }
        .accessibilityLabel("Retirer \(name)")
    } label: {
      Label {
        Text(name)
          .lineLimit(1)
      } icon: {
        if let icon = state.appIcons[bundle] {
          Image(nsImage: icon)
            .resizable()
            .frame(width: 20, height: 20)
        } else {
          Image(systemName: "app.dashed")
        }
      }
    }
  }

  private func remove(_ bundle: String) {
    var preferences = state.preferences
    preferences.workApps.removeAll { $0 == bundle }
    state.actions?.savePreferences(preferences)
  }

  private func setGrace(by steps: Int) {
    var preferences = state.preferences
    preferences.driftGrace = SettingsBounds.movingGrace(preferences.driftGrace, by: steps)
    state.actions?.savePreferences(preferences)
  }
}
