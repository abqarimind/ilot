import AppKit
import IlotCore
import SwiftUI

/// La rangée d’outils de l’affiche : des tuiles égales. Un fournisseur cache ses modèles derrière lui ; ils dépassent
/// un peu, et s’étalent à côté de lui quand on le survole ou qu’une étape s’en sert. Sur une étape, les autres tuiles
/// s’effacent sans bouger la rangée. Un grand playbook range ses tuiles sur plusieurs rangées (`PosterLayout`).
struct PosterDeck: View {
  let poster: PlaybookPoster
  /// Les tuiles, rangée par rangée : chaque rangée tient même avec ses fournisseurs ouverts.
  let rows: [[Int]]
  let images: [String: NSImage]
  let logos: [String: URL]
  @Binding var focus: PosterFocus
  /// L’entrée de l’affiche : les tuiles arrivent en vague.
  let appeared: Bool
  /// Un survol prend la main sur l’explication.
  let interrupt: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: Space.l) {
      ForEach(rows, id: \.self) { row in
        HStack(alignment: .top, spacing: PosterLayout.tileGap) {
          ForEach(row, id: \.self) { index in tile(poster.groups[index], index: index) }
        }
      }
    }
  }

  private func tile(_ group: PlaybookPoster.Group, index: Int) -> some View {
    PosterTile(group: group, images: images, logos: logos,
               open: focus.isOpen(group: group, in: poster),
               visible: focus.isVisible(group: group.id, in: poster),
               lit: { focus.isLit(tool: $0, in: poster) },
               hoverGroup: { hovering in
                 if hovering { interrupt() }
                 focus.hoveredGroup = hovering ? group.id : (focus.hoveredGroup == group.id ? nil : focus.hoveredGroup)
               },
               hoverTool: { tool in
                 if tool != nil { interrupt() }
                 focus.hoveredTool = tool
               })
      .opacity(appeared ? 1 : 0)
      .offset(y: appeared ? 0 : 6)
      // Une vague dont les écarts raccourcissent : la première tuile mène, les suivantes la rattrapent.
      .animation(.easeOut(duration: 0.48).delay([0.22, 0.29, 0.345, 0.39, 0.425][min(index, 4)]), value: appeared)
  }
}

/// Une tuile : l’outil seul, ou le fournisseur et ses modèles.
private struct PosterTile: View {
  let group: PlaybookPoster.Group
  let images: [String: NSImage]
  let logos: [String: URL]
  let open: Bool
  let visible: Bool
  let lit: (String) -> Bool
  let hoverGroup: (Bool) -> Void
  let hoverTool: (String?) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// La largeur d’une carte, libellé compris ; le pas entre deux cartes étalées.
  private static let card = CGFloat(PosterLayout.tile)
  private static let step = CGFloat(PosterLayout.tileStep)

  private var models: [PlaybookPoster.Tool] { group.kind == .provider ? group.members : [] }

  var body: some View {
    ZStack(alignment: .topLeading) {
      ForEach(Array(models.enumerated().reversed()), id: \.element.id) { index, model in
        card(id: model.id, name: model.name, detail: model.purpose ?? PosterText.tool, showsLabel: open)
          .offset(x: open ? Self.step * CGFloat(index + 1) : CGFloat(index + 1) * 5,
                  y: open ? 0 : -CGFloat(index + 1) * 5)
          .rotationEffect(.degrees(open ? 0 : Double(index + 1) * 6), anchor: .top)
          .opacity(open ? 1 : (index == 0 ? 0.9 : 0.7))
          .onHover { hoverTool($0 ? model.id : nil) }
      }
      card(id: group.id, name: group.name,
           detail: group.kind == .provider ? PosterText.provider : (group.members.first?.purpose ?? PosterText.tool),
           showsLabel: true, litID: group.kind == .tool ? group.members.first?.id : nil)
    }
    .frame(width: Self.card + (open ? Self.step * CGFloat(models.count) : 0), alignment: .topLeading)
    .opacity(visible ? 1 : 0)
    .scaleEffect(visible ? 1 : 0.92)
    .onHover(perform: hoverGroup)
    .animation(reduceMotion ? AtelierMotion.appear : .spring(response: 0.42, dampingFraction: 0.84), value: open)
    .animation(AtelierMotion.resolved(.easeOut(duration: 0.24), reduceMotion: reduceMotion), value: visible)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(([group.name] + models.map(\.name)).joined(separator: ", "))
  }

  private func card(id: String, name: String, detail: String, showsLabel: Bool, litID: String? = nil) -> some View {
    VStack(spacing: 6) {
      PosterLogo(name: name, image: images[id])
        // Le cerne d’un outil en jeu, autour de la tuile : il se voit sur un logo sombre comme sur un clair.
        .overlay {
          RoundedRectangle(cornerRadius: 17, style: .continuous)
            .strokeBorder(Tone.primary, lineWidth: 1.6)
            .padding(-4)
            .opacity(lit(litID ?? id) ? 0.85 : 0)
        }
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
      VStack(spacing: 1) {
        Text(name).font(Typo.legend.weight(.medium)).lineLimit(2).multilineTextAlignment(.center)
        Text(detail).font(Typo.axis).foregroundStyle(Tone.secondary).lineLimit(1)
      }
      .opacity(showsLabel ? 1 : 0)
    }
    .frame(width: Self.card)
  }
}
