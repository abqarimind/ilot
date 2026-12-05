import IlotCore
import SwiftUI

/// Activité de la semaine et conversations Claude Desktop d’un projet, dans le panneau de droite de la fiche.
struct ProjectActivityCard: View {
  let state: AtelierState
  let item: ProjectItem

  var body: some View {
    VStack(alignment: .leading, spacing: Space.s) {
      SectionHeader(title: "Cette semaine")
      row("Temps d’agents", IslandText.duration(seconds: item.weekAgentTime))
      row("Demandes", "\(item.weekPrompts)")
      row("Sessions", "\(item.sessions.count)")
    }
    .font(Typo.secondary)
    .monospacedDigit()
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// Libellé à gauche, chiffre à droite, comme une ligne d’inspecteur.
  private func row(_ label: String, _ value: String) -> some View {
    HStack(alignment: .firstTextBaseline) {
      Text(label).foregroundStyle(Tone.secondary)
      Spacer(minLength: Space.s)
      Text(value).foregroundStyle(Tone.primary)
    }
    .accessibilityElement(children: .combine)
  }
}

struct DesktopSessionsCard: View {
  let state: AtelierState
  let item: ProjectItem
  private static let shown = 5

  var body: some View {
    VStack(alignment: .leading, spacing: Space.s) {
      SectionHeader(title: "Sessions Claude Desktop", detail: item.sessions.isEmpty ? nil : "\(item.sessions.count)")
      if item.sessions.isEmpty {
        Text("Aucune session Desktop dans ce dossier.")
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
      }
      ForEach(item.sessions.prefix(Self.shown)) { session in
        DesktopSessionRow(session: session, now: state.now, calendar: state.calendar) {
          state.actions?.openDesktopSession(session)
        }
      }
      if item.sessions.count > Self.shown {
        Text("et \(item.sessions.count - Self.shown) plus anciennes")
          .font(Typo.legend)
          .foregroundStyle(Tone.secondary)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct DesktopSessionRow: View {
  let session: DesktopSession
  let now: Date
  let calendar: Calendar
  let open: () -> Void
  @State private var hovering = false

  var body: some View {
    Button(action: open) {
      HStack(alignment: .center, spacing: Space.m) {
        VStack(alignment: .leading, spacing: 2) {
          Text(session.title ?? "Sans titre")
            .font(Typo.secondary)
            .foregroundStyle(session.archived ? Tone.secondary : Tone.primary)
            .lineLimit(1)
          Text(meta)
            .font(Typo.legend)
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
        }
        Spacer(minLength: 6)
        Image(systemName: "arrow.up.forward")
          .font(Typo.legend.weight(.semibold))
          .foregroundStyle(hovering ? Tone.primary : Tone.secondary)
      }
      .padding(.horizontal, Space.s)
      .padding(.vertical, Space.xs + 2)
      .background(RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
        .fill(hovering ? Tone.hover : .clear))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .padding(.horizontal, -8)
    .onHover { hovering = $0 }
    .accessibilityLabel("Ouvrir « \(session.title ?? "Sans titre") » dans Claude")
  }

  private var meta: String {
    var parts: [String] = []
    if let last = session.lastActivityAt { parts.append(capitalized(AtelierText.relative(last, now: now, calendar: calendar))) }
    if session.archived { parts.append("archivée") }
    return parts.isEmpty ? "Date inconnue" : parts.joined(separator: " · ")
  }
}
