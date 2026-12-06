import IlotCore
import SwiftUI

/// En tête d’une fiche : « Pour toi, ici », les raisons de l’outil dans le contexte courant (projet, étape, modèle, ce
/// qui est déjà là), puis ce que la personne en dit : « Je l’ai », « Pas pour moi ».
struct CatalogueForYou: View {
  let state: AtelierState
  let entry: CatalogEntry

  var body: some View {
    let context = state.catalogContext
    let pick = state.catalogPick(entry, context: context)
    let mark = state.catalogMarks.mark(for: entry.id)
    VStack(alignment: .leading, spacing: Space.m) {
      HStack(alignment: .firstTextBaseline, spacing: Space.s) {
        Text(CatalogShelfText.forYouHere)
          .font(Typo.section)
          .foregroundStyle(Tone.primary)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: Space.s)
        StaticChip(title: CatalogReasonText.verdict(pick.verdict, model: context.model))
      }
      if !pick.reasons.isEmpty {
        VStack(alignment: .leading, spacing: Space.xs) {
          ForEach(pick.reasons.indices, id: \.self) { index in
            Text(CatalogReasonText.reason(pick.reasons[index]))
              .font(Typo.body)
              .foregroundStyle(Tone.primary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      HStack(spacing: Space.s) {
        toggle(CatalogShelfText.haveIt, symbol: "checkmark.circle", help: CatalogShelfText.haveItHelp,
               isOn: mark == .have) { state.actions?.mark(entry: entry.id, as: $0 ? .have : nil) }
        toggle(CatalogShelfText.notForMe, symbol: "hand.raised", help: CatalogShelfText.notForMeHelp,
               isOn: mark == .notForMe) { state.actions?.mark(entry: entry.id, as: $0 ? .notForMe : nil) }
      }
      .padding(.top, Space.xs)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
  }

  /// Une bascule en bouton : enfoncée quand la marque est posée, un second clic l’efface.
  private func toggle(_ title: String, symbol: String, help: String, isOn: Bool,
                      set: @escaping (Bool) -> Void) -> some View {
    Toggle(isOn: Binding(get: { isOn }, set: { set($0) })) {
      Label(title, systemImage: symbol)
    }
    .toggleStyle(.button)
    .help(help)
  }
}
