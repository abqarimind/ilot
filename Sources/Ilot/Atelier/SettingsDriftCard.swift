import IlotCore
import SwiftUI

/// Dérive : délai avant d’en parler et apps de travail.
struct DriftCard: View {
  let state: AtelierState

  var body: some View {
    settingsCard("Dérive") {
      HStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 3) {
          Text("Délai avant de parler de dérive")
            .font(Typo.body)
          Text("Quand un agent t’attend et que tu es dans une autre app.")
            .font(Typo.caption)
            .foregroundStyle(Tone.tertiary)
        }
        Spacer(minLength: 8)
        TimeStepper(label: grace(state.preferences.driftGrace),
                    decrement: { setGrace(state.preferences.driftGrace - 15) },
                    increment: { setGrace(state.preferences.driftGrace + 15) },
                    canDecrement: state.preferences.driftGrace > 15)
      }
      Rectangle().fill(Tone.hairline).frame(height: 1)
      VStack(alignment: .leading, spacing: 10) {
        HStack {
          Text("Apps de travail")
            .font(Typo.body)
          Spacer()
          Button {
            state.actions?.addWorkApp()
          } label: {
            Label("Ajouter", systemImage: "plus")
          }
          .buttonStyle(AtelierButtonStyle(kind: .ghost, compact: true))
        }
        Text("Pas de dérive tant que l’une d’elles est au premier plan.")
          .font(Typo.caption)
          .foregroundStyle(Tone.tertiary)
        FlowLayout(spacing: 6) {
          ForEach(state.preferences.workApps, id: \.self) { bundle in
            AppChip(name: state.appNames[bundle] ?? bundle) {
              var preferences = state.preferences
              preferences.workApps.removeAll { $0 == bundle }
              state.actions?.savePreferences(preferences)
            }
          }
        }
      }
    }
  }

  private func grace(_ seconds: TimeInterval) -> String {
    let total = Int(seconds)
    if total < 60 { return "\(total)\u{202F}s" }
    let rest = total % 60
    return "\(total / 60)\u{202F}min" + (rest == 0 ? "" : " \(rest)\u{202F}s")
  }

  private func setGrace(_ seconds: TimeInterval) {
    var preferences = state.preferences
    preferences.driftGrace = min(15 * 60, max(15, seconds))
    state.actions?.savePreferences(preferences)
  }
}

struct AppChip: View {
  let name: String
  let remove: () -> Void
  @State private var hovering = false

  var body: some View {
    HStack(spacing: 6) {
      Text(name)
        .font(Typo.small)
        .foregroundStyle(Tone.primary)
        .lineLimit(1)
      Button(action: remove) {
        Image(systemName: "xmark")
          .font(.system(size: 8, weight: .bold))
          .foregroundStyle(hovering ? Tone.primary : Tone.tertiary)
          .frame(width: 14, height: 14)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Retirer \(name)")
    }
    .padding(.leading, 10)
    .padding(.trailing, 6)
    .frame(height: 26)
    .background(Capsule().fill(Tone.well))
    .overlay(Capsule().strokeBorder(Tone.glassBorder, lineWidth: 1))
    .onHover { hovering = $0 }
  }
}

/// Retour à la ligne des pastilles.
struct FlowLayout: Layout {
  var spacing: CGFloat = 6

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
    let height = rows.last.map { $0.y + $0.height } ?? 0
    return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let rows = arrange(width: bounds.width, subviews: subviews)
    for row in rows {
      var x = bounds.minX
      for index in row.indices {
        let size = subviews[index].sizeThatFits(.unspecified)
        subviews[index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(size))
        x += size.width + spacing
      }
    }
  }

  private struct Row {
    var indices: [Int] = []
    var y: CGFloat = 0
    var width: CGFloat = 0
    var height: CGFloat = 0
  }

  private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
    var rows: [Row] = [Row()]
    for index in subviews.indices {
      let size = subviews[index].sizeThatFits(.unspecified)
      if !rows[rows.count - 1].indices.isEmpty, rows[rows.count - 1].width + spacing + size.width > width {
        let last = rows[rows.count - 1]
        rows.append(Row(y: last.y + last.height + spacing))
      }
      var row = rows[rows.count - 1]
      row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
      row.height = max(row.height, size.height)
      row.indices.append(index)
      rows[rows.count - 1] = row
    }
    return rows.filter { !$0.indices.isEmpty }
  }
}
