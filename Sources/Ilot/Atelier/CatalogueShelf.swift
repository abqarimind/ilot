import IlotCore
import SwiftUI

/// Une étagère : son titre et sa raison d’être, sept cartes au plus, ce que tu as déjà en une ligne, puis les outils
/// moins utiles ici, repliés. « Ta trousse » porte aussi l’invitation à lire l’installation, ou le lien qui la relance.
struct CatalogueShelf: View {
  let state: AtelierState
  let shelf: CatalogShelf
  let context: CatalogContext
  @State private var expanded = false

  private var isKit: Bool { shelf.kind == .kit }
  private var reads: Bool? { state.preferences.readsEnvironment }

  var body: some View {
    let cards = shelf.shown + (expanded ? shelf.hidden : [])
    VStack(alignment: .leading, spacing: Space.m) {
      header
      if isKit, reads == nil { CatalogueKitInvite(state: state) }
      if !cards.isEmpty {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: CatalogueMetrics.cardWidth), spacing: Space.m)],
                  alignment: .leading, spacing: Space.m) {
          ForEach(cards) { pick in
            CatalogueCard(pick: pick, shelf: shelf.kind, model: context.model, logos: state.catalogLogos)
          }
        }
      } else if isKit, reads == false, shelf.alreadyHave.isEmpty {
        EmptyNote(symbol: "tray", title: CatalogShelfText.kitEmpty).panel()
      } else if shelf.kind == .forProject, shelf.alreadyHave.isEmpty {
        EmptyNote(symbol: "checkmark.circle", title: CatalogShelfText.forProjectEmpty).panel()
      }
      alreadyHave
      hiddenToggle
      if isKit, reads == true, state.inventoryUnreadable {
        Text(CatalogShelfText.unreadable)
          .font(Typo.legend)
          .foregroundStyle(Tone.secondary)
      }
    }
    .motion(AtelierMotion.spring, value: expanded)
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: Space.xs) {
      SectionHeader(title: CatalogShelfText.title(shelf.kind, playbooks: state.playbooks)) {
        // Lecture remise à plus tard : on la relance d’ici.
        if isKit, reads == false {
          Button {
            state.actions?.allowEnvironment(true)
          } label: {
            Label(CatalogShelfText.readInstallation, systemImage: "arrow.clockwise")
          }
          .buttonStyle(.borderless)
          .font(Typo.secondary)
        }
      }
      Text(CatalogShelfText.subtitle(shelf.kind, context: context, playbooks: state.playbooks))
        .font(Typo.secondary)
        .foregroundStyle(Tone.secondary)
    }
  }

  /// « Déjà chez toi : A et B », chaque nom menant à sa fiche.
  @ViewBuilder
  private var alreadyHave: some View {
    let pieces = CatalogShelfText.alreadyHavePieces(shelf.alreadyHave.map { (id: $0.id, name: $0.entry.name) })
    if !pieces.isEmpty {
      Text(Self.attributed(pieces))
        .font(Typo.secondary)
        .foregroundStyle(Tone.secondary)
        .tint(Tone.primary)
        .environment(\.openURL, OpenURLAction { url in
          guard let id = Self.entryID(url) else { return .discarded }
          state.catalogPath.append(.entry(id))
          return .handled
        })
    }
  }

  @ViewBuilder
  private var hiddenToggle: some View {
    if let count = CatalogShelfText.hidden(shelf.hidden.count) {
      Button {
        expanded.toggle()
      } label: {
        Label(expanded ? CatalogShelfText.collapse : count, systemImage: expanded ? "chevron.up" : "chevron.down")
      }
      .buttonStyle(.borderless)
      .font(Typo.secondary)
    }
  }

  // MARK: Liens vers les fiches

  private static let scheme = "ilot-fiche"

  private static func attributed(_ pieces: [CatalogTextPiece]) -> AttributedString {
    var text = AttributedString()
    for piece in pieces {
      switch piece {
      case .text(let part):
        text += AttributedString(part)
      case .entry(let id, let name):
        var link = AttributedString(name)
        link.link = URL(string: scheme + ":" + id)
        link.foregroundColor = Tone.primary
        link.underlineStyle = .single
        text += link
      }
    }
    return text
  }

  private static func entryID(_ url: URL) -> String? {
    guard url.scheme == scheme else { return nil }
    let id = String(url.absoluteString.dropFirst(scheme.count + 1))
    return id.isEmpty ? nil : id
  }
}
