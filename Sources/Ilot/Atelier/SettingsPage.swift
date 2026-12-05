import IlotCore
import SwiftUI

/// Fenêtre « Réglages » (⌘,), comme dans toute app Apple : horaires souhaités, dérive et apps de travail, raccourcis,
/// hooks, ouverture à la connexion. Chaque changement est enregistré tout de suite.
struct SettingsPage: View {
  @Bindable var state: AtelierState

  var body: some View {
    PageScaffold {
      HStack(alignment: .top, spacing: Space.l) {
        VStack(spacing: Space.l) {
          HoursCard(state: state)
          AgencyBrandsCard(state: state)
          PlaybooksCard(state: state)
          ShortcutsCard()
        }
        .frame(maxWidth: .infinity)
        VStack(spacing: Space.l) {
          HooksCard(state: state)
          DriftCard(state: state)
          LoginCard(state: state)
        }
        .frame(maxWidth: .infinity)
      }
    }
    .navigationTitle("Réglages")
    // L’état des hooks et de l’ouverture à la connexion n’est relu que lorsqu’on le regarde.
    .onAppear { state.actions?.settingsAppeared() }
  }
}

func settingsCard<Content: View>(_ title: String, detail: String? = nil,
                                 @ViewBuilder content: () -> Content) -> some View {
  VStack(alignment: .leading, spacing: Space.m) {
    SectionHeader(title: title, detail: detail)
    content()
  }
  .frame(maxWidth: .infinity, alignment: .leading)
  .panel()
}
