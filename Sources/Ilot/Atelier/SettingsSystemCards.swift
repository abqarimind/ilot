import IlotCore
import SwiftUI

/// Raccourcis clavier.
struct ShortcutsCard: View {
  var body: some View {
    settingsCard("Raccourcis") {
      VStack(spacing: 10) {
        shortcut(["⌃", "⌥", "Espace"], "Reprendre la session qui t’attend")
        shortcut(["⌃", "⌥", "S"], "Démarrer ou terminer une séance")
        shortcut(["⌃", "⌥", "A"], "Ouvrir l’Atelier")
        shortcut(["⌘", "1 2 3"], "Aujourd’hui, Projets, Semaine")
        shortcut(["⌘", "F"], "Rechercher un projet")
        shortcut(["⌘", "↩"], "Démarrer la séance (dans l’Atelier)")
        shortcut(["⌘", "["], "Revenir à la liste")
      }
    }
  }

  private func shortcut(_ keys: [String], _ text: String) -> some View {
    HStack(spacing: 10) {
      Text(text)
        .font(Typo.body)
        .foregroundStyle(Tone.primary)
      Spacer(minLength: 8)
      HStack(spacing: 3) {
        ForEach(keys, id: \.self) { KeyCap(key: $0) }
      }
    }
  }
}

// MARK: Hooks et connexion

struct HooksCard: View {
  let state: AtelierState

  var body: some View {
    settingsCard("Hooks de Claude Code") {
      HStack(spacing: 8) {
        StatusDot(color: color, size: 7)
        Text(title)
          .font(Typo.body.weight(.medium))
      }
      Text(detail)
        .font(Typo.small)
        .foregroundStyle(Tone.tertiary)
        .lineSpacing(2)
        .fixedSize(horizontal: false, vertical: true)
      Text(state.settingsPath)
        .font(Typo.mono)
        .foregroundStyle(Tone.quaternary)
        .lineLimit(1)
        .truncationMode(.middle)
      HStack(spacing: 8) {
        if state.hooks != .installed {
          Button(state.hooks == .partial ? "Réinstaller" : "Installer") { state.actions?.installHooks() }
            .buttonStyle(AtelierButtonStyle(kind: .secondary))
            .disabled(state.hooks == .unreadable)
        }
        if state.hooks == .installed || state.hooks == .partial {
          Button("Retirer") { state.actions?.removeHooks() }
            .buttonStyle(AtelierButtonStyle(kind: .secondary))
        }
      }
    }
  }

  private var color: Color {
    switch state.hooks {
    case .installed: Tone.text.opacity(0.85)
    case .partial, .unreadable: Tone.amber
    case .absent: Tone.quaternary
    }
  }

  private var title: String {
    switch state.hooks {
    case .installed: "Installés"
    case .partial: "Installation incomplète"
    case .absent: "Non installés"
    case .unreadable: "settings.json illisible"
    }
  }

  private var detail: String {
    switch state.hooks {
    case .installed: "Îlot voit ce que font tes agents. Les retirer arrête l’îlot et le journal."
    case .partial: "Une partie des hooks manque : l’îlot peut rater des attentes."
    case .absent: "Sans hooks, Îlot ne voit pas tes agents. Une copie de settings.json est gardée avant toute modification."
    case .unreadable: "Le fichier n’est pas un JSON lisible : Îlot n’y touche pas. Corrige-le, puis reviens ici."
    }
  }
}

struct LoginCard: View {
  let state: AtelierState

  var body: some View {
    settingsCard("Ouverture à la connexion") {
      Toggle(isOn: Binding(get: { state.login == .enabled || state.login == .requiresApproval },
                           set: { state.actions?.setLaunchAtLogin($0) })) {
        Text("Ouvrir Îlot quand tu te connectes")
          .font(Typo.body)
      }
      .toggleStyle(AtelierSwitchStyle())
      .disabled(isUnavailable)
      Text(detail)
        .font(Typo.small)
        .foregroundStyle(isUnavailable || state.login == .requiresApproval ? Tone.secondary : Tone.tertiary)
        .lineSpacing(2)
        .fixedSize(horizontal: false, vertical: true)
      if state.login == .requiresApproval {
        Button("Ouvrir Réglages Système") { state.actions?.openLoginItemsSettings() }
          .buttonStyle(AtelierButtonStyle(kind: .secondary, compact: true))
      }
    }
  }

  private var isUnavailable: Bool {
    if case .unavailable = state.login { return true }
    return false
  }

  private var detail: String {
    switch state.login {
    case .disabled: "Désactivée. Îlot se lance quand tu l’ouvres."
    case .enabled: "Activée."
    case .requiresApproval: "macOS attend ton accord : Réglages Système › Général › Ouverture."
    case .unavailable(let reason): "Indisponible pour cette copie d’Îlot : " + reason
    }
  }
}
