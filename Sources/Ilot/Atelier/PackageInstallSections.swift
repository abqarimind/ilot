import IlotCore
import SwiftUI

/// « Ce qu’il apporte » : étapes, postes, skills. Chaque ligne se lit sur place (« Lire »), et chaque skill à code a sa
/// case, décochée par défaut.
struct PackageBrings: View {
  let screen: PackageInstallScreen
  @Binding var approved: Set<String>
  @State private var open: Set<PackageInstallScreen.Line.Kind> = []

  var body: some View {
    VStack(alignment: .leading, spacing: Space.m) {
      SectionHeader(title: PackageText.brings)
      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(screen.lines.enumerated()), id: \.element.id) { index, line in
          if index > 0 { Divider() }
          row(line)
            .padding(.vertical, Space.s)
        }
      }
    }
    .motion(AtelierMotion.spring, value: open)
  }

  private func row(_ line: PackageInstallScreen.Line) -> some View {
    VStack(alignment: .leading, spacing: Space.s) {
      HStack(alignment: .firstTextBaseline, spacing: Space.s) {
        Text(line.text)
          .font(Typo.body)
          .foregroundStyle(Tone.primary)
        Spacer(minLength: Space.s)
        if !line.details.isEmpty {
          let isOpen = open.contains(line.kind)
          Button(isOpen ? PackageText.hide : PackageText.read) {
            if isOpen { open.remove(line.kind) } else { open.insert(line.kind) }
          }
          .buttonStyle(.link)
          .accessibilityLabel((isOpen ? PackageText.hide : PackageText.read) + ", " + line.text)
        }
      }
      if open.contains(line.kind) {
        VStack(alignment: .leading, spacing: Space.m) {
          ForEach(line.details) { detail in PackageDetailText(detail: detail) }
        }
        .padding(.leading, Space.l)
        .transition(.opacity)
      }
      if line.kind == .skills {
        ForEach(screen.codeSkills) { skill in
          Toggle(PackageText.copyCode(of: skill.name), isOn: Binding(
            get: { approved.contains(skill.slug) },
            set: { on in if on { approved.insert(skill.slug) } else { approved.remove(skill.slug) } }))
            .toggleStyle(.checkbox)
            .font(Typo.secondary)
        }
      }
    }
  }
}

/// Le texte brut d’une étape, d’un poste ou d’une skill, tel que le paquet l’écrit.
private struct PackageDetailText: View {
  let detail: PackageInstallScreen.Detail

  var body: some View {
    VStack(alignment: .leading, spacing: Space.xs) {
      Text(detail.title)
        .font(Typo.rowTitle)
        .foregroundStyle(Tone.primary)
      if let text = detail.text {
        Text(text)
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
          .textSelection(.enabled)
          .fixedSize(horizontal: false, vertical: true)
      }
      if !detail.files.isEmpty {
        Text(detail.files.joined(separator: "\n"))
          .font(Typo.mono)
          .foregroundStyle(Tone.secondary)
          .textSelection(.enabled)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
  }
}

/// « Ce qu’il te demandera de brancher » : une ligne par connecteur, avec son accès, et à droite s’il est déjà là.
struct PackageConnectors: View {
  let connectors: [PackageConnector]

  var body: some View {
    VStack(alignment: .leading, spacing: Space.m) {
      SectionHeader(title: PackageText.asks)
      if connectors.isEmpty {
        Text(PackageText.noConnector)
          .font(Typo.body)
          .foregroundStyle(Tone.secondary)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(connectors.enumerated()), id: \.element.id) { index, connector in
            if index > 0 { Divider() }
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
              Text(PackageText.connector(connector))
                .font(Typo.body)
                .foregroundStyle(Tone.primary)
              Spacer(minLength: Space.m)
              Text(PackageText.presence(connector.presence))
                .font(Typo.secondary)
                .foregroundStyle(connector.presence == .missing ? Tone.primary : Tone.secondary)
            }
            .padding(.vertical, Space.s)
            .accessibilityElement(children: .combine)
          }
        }
      }
    }
  }
}

/// La confirmation après une installation : une ligne au bas de l’Atelier, qui s’efface d’elle-même.
struct PackageNotice: View {
  let text: String
  let dismiss: () -> Void

  var body: some View {
    VStack(spacing: 0) {
      Divider()
      HStack(spacing: Space.s) {
        Label(text, systemImage: "checkmark.circle")
          .font(Typo.secondary)
          .foregroundStyle(Tone.primary)
        Spacer(minLength: Space.m)
        Button(PackageText.close, action: dismiss)
          .buttonStyle(.borderless)
      }
      .padding(.horizontal, Space.xl)
      .padding(.vertical, Space.m)
    }
    .background(.bar)
    .task(id: text) {
      AccessibilityNotification.Announcement(text).post()
      try? await Task.sleep(for: .seconds(8))
      dismiss()
    }
  }
}
