import IlotCore
import SwiftUI

/// Horaires souhaités : la fin proposée d’une séance et la mesure de la semaine.
struct HoursCard: View {
  let state: AtelierState
  private static let names = ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"]
  private static let step = 30

  var body: some View {
    settingsCard("Horaires souhaités", detail: total) {
      Text("La fin proposée d’une séance, et la mesure de ta semaine.")
        .font(Typo.small)
        .foregroundStyle(Tone.tertiary)
      VStack(spacing: 6) {
        ForEach(0..<7, id: \.self) { index in
          row(index)
        }
      }
    }
  }

  private var total: String {
    let minutes = state.preferences.workHours.days.compactMap { $0 }.reduce(0) { $0 + max(0, $1.end - $1.start) }
    return IslandText.duration(seconds: TimeInterval(minutes * 60)) + " par semaine"
  }

  private func row(_ index: Int) -> some View {
    let hours = state.preferences.workHours.days[index]
    return HStack(spacing: 10) {
      Toggle(isOn: Binding(get: { hours != nil }, set: { on in
        update(index, on ? DayHours(start: 9 * 60, end: 18 * 60) : nil)
      })) {
        Text(Self.names[index])
          .font(Typo.body)
          .foregroundStyle(hours == nil ? Tone.tertiary : Tone.primary)
          .frame(width: 76, alignment: .leading)
      }
      .toggleStyle(AtelierSwitchStyle())
      .frame(width: 124)
      Spacer(minLength: 4)
      if let hours {
        TimeStepper(label: clock(hours.start),
                    decrement: { update(index, DayHours(start: max(0, hours.start - Self.step), end: hours.end)) },
                    increment: { update(index, DayHours(start: min(hours.end - Self.step, hours.start + Self.step), end: hours.end)) },
                    canDecrement: hours.start > 0)
        Text("à")
          .font(Typo.small)
          .foregroundStyle(Tone.tertiary)
          .fixedSize()
        TimeStepper(label: clock(hours.end),
                    decrement: { update(index, DayHours(start: hours.start, end: max(hours.start + Self.step, hours.end - Self.step))) },
                    increment: { update(index, DayHours(start: hours.start, end: min(24 * 60, hours.end + Self.step))) },
                    canDecrement: hours.end - Self.step > hours.start)
      } else {
        Text("Pas de travail prévu")
          .font(Typo.small)
          .foregroundStyle(Tone.quaternary)
          .frame(height: 32)
      }
    }
  }

  private func clock(_ minutes: Int) -> String {
    let hour = minutes / 60
    let minute = minutes % 60
    return minute == 0 ? "\(hour)\u{202F}h" : "\(hour)\u{202F}h\u{202F}" + String(format: "%02d", minute)
  }

  private func update(_ index: Int, _ hours: DayHours?) {
    var preferences = state.preferences
    preferences.workHours.days[index] = hours
    state.actions?.savePreferences(preferences)
  }
}

/// « Mes marques » : les projets de ces clients vont côté « Agence » (avec ceux de ~/dev sans client).
struct AgencyBrandsCard: View {
  let state: AtelierState
  @State private var text = ""

  var body: some View {
    settingsCard("Mes marques", detail: "côté Agence") {
      VStack(alignment: .leading, spacing: 8) {
        AtelierField(placeholder: "Le nom de ton agence, de tes marques…", text: $text, isStatic: state.isStatic,
                     onCommit: commit)
        Text("Séparées par des virgules. Un projet de l’une de ces marques, ou rangé dans ~/dev, va côté « Agence » ; tu peux toujours le changer dans sa fiche.")
          .font(Typo.caption)
          .foregroundStyle(Tone.tertiary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .onAppear { text = state.preferences.agencyBrands.joined(separator: ", ") }
    .onDisappear(perform: commit)
  }

  private func commit() {
    let brands = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    guard brands != state.preferences.agencyBrands else { return }
    var preferences = state.preferences
    preferences.agencyBrands = brands
    state.preferences = preferences
    state.actions?.savePreferences(preferences)
  }
}
