import IlotCore
import SwiftUI

// MARK: Général

/// Général : l’ouverture à la connexion, et les marques qui rangent un projet côté « Agence ».
struct GeneralPane: View {
  @Bindable var state: AtelierState
  @State private var brands = ""

  var body: some View {
    Form {
      Section {
        Toggle(isOn: Binding(get: { state.login == .enabled || state.login == .requiresApproval },
                             set: { state.actions?.setLaunchAtLogin($0) })) {
          Text("Ouvrir Îlot à la connexion")
          Text(loginDetail)
        }
        .disabled(isUnavailable)
        if state.login == .requiresApproval {
          HStack {
            Spacer()
            Button("Ouvrir Réglages Système…") { state.actions?.openLoginItemsSettings() }
          }
        }
      }

      Section {
        TextField("Mes marques", text: $brands, prompt: Text("Ton agence, tes marques…"))
          .onSubmit(commitBrands)
      } header: {
        Text("Côté Agence")
      } footer: {
        SettingsFootnote("Séparées par des virgules. Un projet de l’une de ces marques, ou rangé dans ~/dev, va côté « Agence » ; tu peux toujours le changer dans sa fiche.")
      }
    }
    .formStyle(.grouped)
    .onAppear { brands = state.preferences.agencyBrands.joined(separator: ", ") }
    .onDisappear(perform: commitBrands)
  }

  private var isUnavailable: Bool {
    if case .unavailable = state.login { return true }
    return false
  }

  private var loginDetail: String {
    switch state.login {
    case .disabled, .enabled: "L’îlot veille dès que tu ouvres ta session."
    case .requiresApproval: "macOS attend ton accord : Réglages Système › Général › Ouverture."
    case .unavailable(let reason): "Indisponible pour cette copie d’Îlot : " + reason
    }
  }

  private func commitBrands() {
    let list = brands.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    guard list != state.preferences.agencyBrands else { return }
    var preferences = state.preferences
    preferences.agencyBrands = list
    state.preferences = preferences
    state.actions?.savePreferences(preferences)
  }
}

// MARK: Claude Code

/// Les hooks que Claude Code appelle pour qu’Îlot voie tes agents. Les retirer demande confirmation : l’îlot et le
/// journal s’arrêtent.
struct ClaudeCodePane: View {
  let state: AtelierState
  @State private var confirmsRemoval = false

  var body: some View {
    Form {
      Section {
        LabeledContent("Hooks de Claude Code") {
          HStack(spacing: Space.s) {
            StatusDot(color: color)
            Text(title)
          }
          .accessibilityElement(children: .combine)
        }
        LabeledContent("Fichier") {
          Text(state.settingsPath)
            .font(Typo.mono)
            .lineLimit(1)
            .truncationMode(.middle)
            .textSelection(.enabled)
        }
        HStack(spacing: Space.s) {
          Spacer()
          if state.hooks == .installed || state.hooks == .partial {
            Button("Retirer…") { confirmsRemoval = true }
          }
          if state.hooks != .installed {
            Button(state.hooks == .partial ? "Réinstaller" : "Installer") { state.actions?.installHooks() }
              .buttonStyle(.borderedProminent)
              .disabled(state.hooks == .unreadable)
          }
        }
      } footer: {
        SettingsFootnote(detail)
      }
    }
    .formStyle(.grouped)
    .confirmationDialog("Retirer les hooks de Claude Code ?", isPresented: $confirmsRemoval) {
      Button("Retirer", role: .destructive) { state.actions?.removeHooks() }
      Button("Annuler", role: .cancel) {}
    } message: {
      Text("Îlot ne verra plus tes agents : l’îlot et le journal s’arrêtent. Tu pourras les réinstaller ici.")
    }
  }

  private var color: Color {
    switch state.hooks {
    case .installed: Signal.ready
    case .partial: Signal.waiting
    case .unreadable: Signal.error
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
    case .installed: "Îlot voit ce que font tes agents."
    case .partial: "Une partie des hooks manque : l’îlot peut rater des attentes."
    case .absent: "Sans hooks, Îlot ne voit pas tes agents. Une copie de settings.json est gardée avant toute modification."
    case .unreadable: "Le fichier n’est pas un JSON lisible : Îlot n’y touche pas. Corrige-le, puis reviens ici."
    }
  }
}

// MARK: Raccourcis

/// Raccourcis clavier : un aide-mémoire, en lecture seule.
struct ShortcutsPane: View {
  var body: some View {
    Form {
      Section("Partout") {
        shortcut(["⌃", "⌥", "Espace"], "Reprendre la session qui t’attend")
        shortcut(["⌃", "⌥", "S"], "Démarrer ou terminer une séance")
        shortcut(["⌃", "⌥", "A"], "Ouvrir l’Atelier")
      }
      Section("Dans l’Atelier") {
        shortcut(["⌘", "1 2 3"], "Aujourd’hui, Projets, Semaine")
        shortcut(["⌘", "F"], "Rechercher un projet")
        shortcut(["⌘", "↩"], "Démarrer la séance")
        shortcut(["⇧", "⌘", "↩"], "Terminer la séance")
        shortcut(["⌘", "["], "Revenir à la liste")
        shortcut(["⌃", "⌘", "S"], "Afficher ou masquer la barre latérale")
        shortcut(["⌥", "⌘", "I"], "Afficher ou masquer le panneau")
        shortcut(["⌘", ","], "Réglages")
        shortcut(["⌘", "?"], "Guides d’Îlot")
      }
    }
    .formStyle(.grouped)
  }

  private func shortcut(_ keys: [String], _ text: String) -> some View {
    LabeledContent(text) {
      HStack(spacing: Space.xs) {
        ForEach(keys, id: \.self) { KeyCap(key: $0) }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(keys.joined(separator: " "))
    }
  }
}
