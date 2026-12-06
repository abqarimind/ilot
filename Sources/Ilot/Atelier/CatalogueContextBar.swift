import IlotCore
import SwiftUI

/// La signature du catalogue : « Pour La Ruche · Développement › Design · avec Modèle Texte X (supposé) ». Le projet
/// et le modèle se changent d’un clic ; tout ce qui suit sur la page en découle.
struct CatalogueContextBar: View {
  @Bindable var state: AtelierState
  let context: CatalogContext

  var body: some View {
    let bar = CatalogShelfText.contextBar(context, playbooks: state.playbooks)
    // Un mot après l’autre, à la ligne quand la largeur manque : l’écart d’une espace entre deux.
    ChipFlow(spacing: Space.xs) {
      // Sans projet à conseiller, la note qui suit le dit : la barre commence par le modèle.
      if let project = bar.projectName {
        lead(CatalogShelfText.projectLead)
        projectMenu(project)
        if let place = bar.place {
          dot
          Text(place)
            .foregroundStyle(Tone.primary)
        }
        dot
      }
      lead(bar.modelLead)
      modelMenu(bar.modelName)
      if let note = bar.assumptionNote {
        lead(note)
      }
    }
    .font(Typo.opinion)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(bar.parts.joined(separator: ", "))
  }

  private var dot: some View {
    Text("·").foregroundStyle(Tone.secondary).accessibilityHidden(true)
  }

  private func lead(_ text: String) -> some View {
    Text(text).foregroundStyle(Tone.secondary)
  }

  private func projectMenu(_ name: String) -> some View {
    let candidates = state.catalogCandidates
    let current = state.catalogProject?.root
    return Menu {
      ForEach(candidates) { card in
        Button {
          state.catalogProjectID = card.root
        } label: {
          if card.root == current { Label(card.name, systemImage: "checkmark") } else { Text(card.name) }
        }
      }
    } label: {
      choice(name)
    }
    .menuStyle(.button)
    .buttonStyle(.plain)
    .menuIndicator(.hidden)
    .fixedSize()
    .help(CatalogShelfText.projectMenu)
    .accessibilityLabel(CatalogShelfText.projectMenu)
    .accessibilityValue(name)
  }

  private func modelMenu(_ name: String?) -> some View {
    let chosen = state.preferences.catalogModel
    return Menu {
      ForEach(state.catalog.textModels) { model in
        Button {
          state.actions?.setCatalogModel(model.id)
        } label: {
          if model.id == chosen { Label(model.name, systemImage: "checkmark") } else { Text(model.name) }
        }
      }
      Divider()
      Button {
        state.actions?.setCatalogModel(nil)
      } label: {
        if chosen == nil {
          Label(CatalogShelfText.modelAutomatic, systemImage: "checkmark")
        } else {
          Text(CatalogShelfText.modelAutomatic)
        }
      }
    } label: {
      choice(name ?? CatalogText.noLens)
    }
    .menuStyle(.button)
    .buttonStyle(.plain)
    .menuIndicator(.hidden)
    .fixedSize()
    .disabled(state.catalog.textModels.isEmpty)
    .help(CatalogShelfText.modelMenu)
    .accessibilityLabel(CatalogShelfText.modelMenu)
    .accessibilityValue(name ?? CatalogText.noLens)
  }

  /// Un nom à choisir : en gras, suivi d’un chevron discret qui dit qu’il se change.
  private func choice(_ title: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
      Text(title)
        .fontWeight(.semibold)
        .foregroundStyle(Tone.primary)
      Image(systemName: "chevron.down")
        .font(Typo.legend.weight(.semibold))
        .foregroundStyle(Tone.secondary)
        .accessibilityHidden(true)
    }
    .contentShape(Rectangle())
  }
}
