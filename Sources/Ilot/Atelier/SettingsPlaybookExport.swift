import IlotCore
import SwiftUI

/// « Exporter », à côté de « Modifier » : les trois formats. Le choix de l’emplacement et l’écriture passent par
/// `AtelierActions.exportPlaybook`.
struct ExportMenu: View {
  let state: AtelierState
  let playbook: Playbook

  var body: some View {
    Menu {
      ForEach(PlaybookExportFormat.allCases) { format in
        Button(ExportText.choice(format)) { state.actions?.exportPlaybook(playbook.id, as: format) }
      }
    } label: {
      Label(ExportText.menu, systemImage: "square.and.arrow.up")
    }
    .menuStyle(.button)
    .menuIndicator(.hidden)
    .buttonStyle(.bordered)
    .fixedSize()
    .help(ExportText.menuHelp)
    .accessibilityLabel(ExportText.menu + " " + playbook.title)
  }
}

/// La ligne de retour d’un export, sous son playbook : « Exporté : ~/Downloads/marque.plbk » et « Montrer dans le
/// Finder » ; pour un plugin, comment l’essayer ; ou l’erreur en clair.
struct ExportOutcomeRow: View {
  let state: AtelierState
  let outcome: ExportOutcome

  var body: some View {
    LabeledContent {
      if let written = outcome.written {
        Button(ExportText.reveal) { state.actions?.revealExport(written) }
      }
    } label: {
      Label {
        Text(outcome.line)
          .foregroundStyle(outcome.failed ? Signal.error : Tone.primary)
      } icon: {
        Image(systemName: outcome.failed ? "exclamationmark.triangle.fill" : "checkmark.circle")
          .foregroundStyle(outcome.failed ? Signal.error : Tone.secondary)
      }
      .padding(.leading, Space.l)
    }
    .transition(.opacity)
    // La commande a toute la largeur de la ligne : elle se lit et se copie d’un bloc.
    if let command = outcome.command {
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(ExportText.tryIt)
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
        Text(command)
          .font(Typo.secondary.monospaced())
          .textSelection(.enabled)
      }
      .padding(.leading, Space.l)
      .transition(.opacity)
    }
  }
}
