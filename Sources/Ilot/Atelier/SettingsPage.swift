import IlotCore
import SwiftUI

/// Fenêtre « Réglages » (⌘,), à la manière de Réglages Système : une barre latérale fixe de volets, le volet à droite
/// en formulaire groupé, et le titre de la fenêtre qui suit le volet. Le dernier volet regardé revient à l’ouverture.
/// Chaque changement est enregistré tout de suite : pas de bouton « Enregistrer ».
struct SettingsPage: View {
  @Bindable var state: AtelierState
  /// Où se garde le dernier volet regardé ; un guide peut aussi y poser celui à ouvrir.
  static let paneKey = "settingsPane"
  @AppStorage(SettingsPage.paneKey) private var storedPane = SettingsPane.general.rawValue
  @State private var columns = NavigationSplitViewVisibility.all
  /// Le focus part de la barre latérale : les flèches changent de volet, et aucun champ ne se sélectionne à l’ouverture.
  @FocusState private var sidebarFocused: Bool

  private var pane: SettingsPane { SettingsPane.restored(storedPane) }

  var body: some View {
    // Toujours visible : sans elle, plus aucun moyen de changer de volet. Repliée en glissant le séparateur, elle revient.
    NavigationSplitView(columnVisibility: $columns) {
      SettingsSidebar(state: state, selection: Binding(get: { pane }, set: { storedPane = $0.rawValue }))
        .focused($sidebarFocused)
        // La largeur de colonne seule est ignorée ici (fenêtre créée vide) : le contenu impose la sienne.
        .frame(minWidth: 210)
        .navigationSplitViewColumnWidth(min: 210, ideal: 220, max: 260)
        // Une barre latérale de réglages ne se masque pas : elle dit où l’on est.
        .toolbar(removing: .sidebarToggle)
    } detail: {
      detail
        .navigationTitle(pane.title)
    }
    .onChange(of: columns) {
      if columns != .all { columns = .all }
    }
    // L’état des hooks et de l’ouverture à la connexion n’est relu que lorsqu’on le regarde.
    .onAppear {
      sidebarFocused = true
      state.actions?.settingsAppeared()
    }
  }

  @ViewBuilder
  private var detail: some View {
    switch pane {
    case .general: GeneralPane(state: state)
    case .hours: HoursPane(state: state)
    case .drift: DriftPane(state: state)
    case .playbooks: PlaybooksPane(state: state)
    case .base: BasePane(state: state)
    case .claudeCode: ClaudeCodePane(state: state)
    case .shortcuts: ShortcutsPane()
    }
  }
}

struct SettingsSidebar: View {
  let state: AtelierState
  @Binding var selection: SettingsPane

  var body: some View {
    List(selection: Binding<SettingsPane?>(get: { selection }, set: { pane in
      if let pane { selection = pane }
    })) {
      ForEach(SettingsPane.groups.indices, id: \.self) { index in
        Section {
          ForEach(SettingsPane.groups[index]) { pane in
            row(pane).tag(pane)
          }
        }
      }
    }
    .listStyle(.sidebar)
  }

  @ViewBuilder
  private func row(_ pane: SettingsPane) -> some View {
    // Sans hooks, Îlot ne voit rien : le volet le signale d’où que l’on soit, comme une mise à jour en attente.
    if pane == .claudeCode, state.hooks.needsAttention {
      Label {
        HStack(spacing: Space.xs) {
          Text(pane.title)
          Spacer(minLength: 0)
          // Neutre : l’ambre ne dit que « quelque chose t’attend » (DESIGN_SPEC.md § 2) ; la forme suffit.
          Image(systemName: "exclamationmark.circle.fill")
            .foregroundStyle(Tone.secondary)
            .help("Les hooks de Claude Code sont à vérifier")
        }
      } icon: {
        Image(systemName: pane.symbol)
      }
      .accessibilityLabel(pane.title + ", à vérifier")
    } else {
      Label(pane.title, systemImage: pane.symbol)
    }
  }
}

/// Le texte d’aide sous un réglage, comme dans Réglages Système : discret, sur plusieurs lignes.
struct SettingsFootnote: View {
  let text: String

  init(_ text: String) {
    self.text = text
  }

  var body: some View {
    Text(text)
      .font(Typo.legend)
      .foregroundStyle(Tone.secondary)
      .multilineTextAlignment(.leading)
      .fixedSize(horizontal: false, vertical: true)
      // Un pied de section se range à droite par défaut : on l’aligne sur le texte des lignes.
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}
