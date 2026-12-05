import IlotCore
import SwiftUI

/// L’îlot dessiné pour les guides, à l’échelle : la même forme (`NotchShape`), le même noir et les mêmes encres que le
/// vrai, en clair comme en sombre (l’îlot prolonge l’encoche, il ne suit pas l’apparence). Rien n’y est cliquable.
struct IslandMiniature: View {
  enum Look {
    /// L’encoche seule : rien ne t’attend.
    case resting
    /// Le titre seul, pour le schéma d’ensemble.
    case title
    /// Le titre, le résumé et les gestes.
    case expanded
  }

  let look: Look
  /// Hauteur de la barre des menus dessinée.
  private let bar: CGFloat = 16
  private let stem: CGFloat = 80
  private let shoulder: CGFloat = 8

  var body: some View {
    ZStack(alignment: .top) {
      // La barre des menus : une bande neutre, sur toute la largeur.
      Rectangle()
        .fill(Tone.track)
        .frame(height: bar)
      island
    }
    .frame(width: width)
  }

  private var width: CGFloat {
    switch look {
    case .resting: 160
    case .title: 212
    case .expanded: 360
    }
  }

  @ViewBuilder
  private var island: some View {
    switch look {
    case .resting:
      NotchShape(stemWidth: stem, stemHeight: bar, shoulder: shoulder, radius: 8)
        .fill(.black)
        .frame(width: stem, height: bar + 4)
    case .title:
      card(width: 200, inset: Space.m) {
        title(size: 12)
          .padding(.bottom, Space.m)
      }
    case .expanded:
      card(width: 320) {
        VStack(alignment: .leading, spacing: Space.m) {
          title(size: 14)
          VStack(alignment: .leading, spacing: Space.s) {
            ForEach(GuideSamples.brief.indices, id: \.self) { index in
              brief(GuideSamples.brief[index], lead: index == GuideSamples.brief.count - 1)
            }
          }
          .padding(.leading, Space.l)
          HStack(spacing: Space.s) {
            Spacer(minLength: 0)
            pill(Label("Reporter", systemImage: "timer"), prominent: false)
            pill(Text("Reprendre"), prominent: true)
          }
        }
        .padding(.bottom, Space.l)
      }
    }
  }

  private func card<Content: View>(width: CGFloat, inset: CGFloat = Space.l,
                                   @ViewBuilder content: () -> Content) -> some View {
    content()
      .padding(.top, bar + shoulder + Space.s)
      .padding(.horizontal, inset)
      .frame(width: width, alignment: .topLeading)
      .background(NotchShape(stemWidth: stem, stemHeight: bar, shoulder: shoulder, radius: 18).fill(.black))
  }

  /// La pastille orange (une question t’est posée), le nom, « t’attend », la durée, puis la raison.
  private func title(size: CGFloat) -> some View {
    HStack(alignment: .top, spacing: Space.s) {
      Circle()
        .fill(Ink.attention)
        .frame(width: 7, height: 7)
        .padding(.top, size * 0.36)
      VStack(alignment: .leading, spacing: 1) {
        // Comme dans le vrai îlot, le nom et le verbe restent entiers.
        HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
          Text(GuideSamples.waitingProject).fixedSize()
          Text(IslandText.waiting).fixedSize()
          Spacer(minLength: Space.s)
          Text(GuideSamples.waitingElapsed)
            .font(.system(size: max(10, size - 2), weight: .medium))
            .monospacedDigit()
            .foregroundStyle(Ink.quaternary)
        }
        .font(.system(size: size, weight: .semibold))
        .foregroundStyle(Ink.primary)
        .lineLimit(1)
        Text(GuideSamples.waitingSubtitle)
          .font(.system(size: max(10, size - 2)))
          .foregroundStyle(Ink.tertiary)
          .lineLimit(1)
      }
    }
  }

  private func brief(_ row: (label: String, text: String), lead: Bool) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
      Text(row.label)
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Ink.quaternary)
        .frame(width: 52, alignment: .leading)
      Text(row.text)
        .font(.system(size: lead ? 13 : 12, weight: lead ? .medium : .regular))
        .foregroundStyle(lead ? Ink.primary : Ink.secondary)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  /// Les boutons de l’îlot (`PressableStyle`), dessinés sans geste.
  private func pill<Content: View>(_ label: Content, prominent: Bool) -> some View {
    label
      .font(.system(size: 12, weight: .medium))
      .foregroundStyle(prominent ? Color.black : Ink.secondary)
      .padding(.horizontal, Space.m)
      .frame(height: 26)
      .background(prominent ? Color.white : Color.white.opacity(0.12), in: Capsule())
  }
}
