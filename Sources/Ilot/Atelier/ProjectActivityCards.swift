import IlotCore
import SwiftUI

/// Activité de la semaine et conversations Claude Desktop d’un projet.
struct ProjectActivityCard: View {
  let state: AtelierState
  let item: ProjectItem

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: "Cette semaine")
      HStack(alignment: .top, spacing: 0) {
        figure(IslandText.duration(seconds: item.weekAgentTime), "d’agents")
        figure("\(item.weekPrompts)", item.weekPrompts == 1 ? "demande" : "demandes")
        figure("\(item.sessions.count)", item.sessions.count == 1 ? "session" : "sessions")
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .glassCard()
  }

  private func figure(_ value: String, _ label: String) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(value)
        .font(.system(size: 17, weight: .semibold))
        .monospacedDigit()
        .foregroundStyle(Tone.primary)
      Text(label)
        .font(Typo.caption)
        .foregroundStyle(Tone.tertiary)
        .lineLimit(1)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct DesktopSessionsCard: View {
  let state: AtelierState
  let item: ProjectItem
  private static let shown = 5

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      SectionHeader(title: "Sessions Claude Desktop", detail: item.sessions.isEmpty ? nil : "\(item.sessions.count)")
      if item.sessions.isEmpty {
        Text("Aucune session Desktop dans ce dossier.")
          .font(Typo.small)
          .foregroundStyle(Tone.tertiary)
      }
      ForEach(item.sessions.prefix(Self.shown)) { session in
        DesktopSessionRow(session: session, now: state.now, calendar: state.calendar) {
          state.actions?.openDesktopSession(session)
        }
      }
      if item.sessions.count > Self.shown {
        Text("et \(item.sessions.count - Self.shown) plus anciennes")
          .font(Typo.caption)
          .foregroundStyle(Tone.tertiary)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .glassCard()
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
      HStack(alignment: .center, spacing: 10) {
        VStack(alignment: .leading, spacing: 2) {
          Text(session.title ?? "Sans titre")
            .font(Typo.small)
            .foregroundStyle(session.archived ? Tone.tertiary : Tone.primary)
            .lineLimit(1)
          Text(meta)
            .font(Typo.caption)
            .foregroundStyle(Tone.tertiary)
            .lineLimit(1)
        }
        Spacer(minLength: 6)
        Image(systemName: "arrow.up.forward")
          .font(.system(size: 10, weight: .semibold))
          .foregroundStyle(hovering ? Tone.primary : Tone.tertiary)
      }
      .padding(.horizontal, 8)
      .padding(.vertical, 6)
      .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
        .fill(hovering ? Color.white.opacity(0.05) : .clear))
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
