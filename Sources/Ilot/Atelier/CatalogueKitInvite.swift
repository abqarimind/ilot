import IlotCore
import SwiftUI

/// À la place de « Ta trousse », tant que la personne n’a rien décidé : ce qu’Îlot lirait, ce qu’il ne lira jamais, et
/// deux réponses. « Plus tard » se reprend depuis l’étagère.
struct CatalogueKitInvite: View {
  let state: AtelierState

  var body: some View {
    HStack(alignment: .top, spacing: Space.m) {
      Image(systemName: "lock.shield")
        .font(Typo.body)
        .foregroundStyle(Tone.secondary)
        .frame(width: 20)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Space.m) {
        Text(CatalogShelfText.kitInvite)
          .font(Typo.body)
          .foregroundStyle(Tone.primary)
          .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: Space.s) {
          Button(CatalogShelfText.readInstallation) {
            state.actions?.allowEnvironment(true)
          }
          .buttonStyle(.borderedProminent)
          Button(CatalogShelfText.later) {
            state.actions?.allowEnvironment(false)
          }
          .buttonStyle(.bordered)
        }
      }
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
    .accessibilityElement(children: .contain)
  }
}
