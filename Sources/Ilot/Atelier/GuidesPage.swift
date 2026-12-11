import IlotCore
import SwiftUI

extension AtelierState {
  /// Va aux guides : sur l’un d’eux, ou sur leur liste avec `nil`.
  func open(guide id: GuideID?) {
    place = .guides
    guidePath = id.map { [$0] } ?? []
  }

  /// Suit un lien de guide : un autre guide s’empile (‹ revient), une page de l’Atelier ou un volet des Réglages s’ouvre.
  func follow(_ link: GuideLink) {
    switch link {
    case .guide(let id):
      if place == .guides { guidePath.append(id) } else { open(guide: id) }
    case .projects:
      go(to: .projects)
    case .today:
      go(to: .today)
    case .settings(let pane):
      actions?.showSettings(pane)
    }
  }
}

/// La liste des guides et le guide ouvert : la pile donne le ‹ de la barre d’outils et ⌘[.
struct GuidesStack: View {
  @Bindable var state: AtelierState

  var body: some View {
    NavigationStack(path: $state.guidePath) {
      GuidesPage(state: state)
        .navigationDestination(for: GuideID.self) { id in
          GuidePage(state: state, guide: Guide.guide(id))
        }
    }
  }
}

/// « Guides » : comment se servir d’Îlot, et ce qu’est un playbook. Signature : le schéma d’ensemble, sans panneau, à
/// grande échelle ; puis les guides dans l’ordre de lecture.
struct GuidesPage: View {
  let state: AtelierState

  var body: some View {
    PageScaffold {
      VStack(alignment: .leading, spacing: Space.xl) {
      VStack(alignment: .leading, spacing: Space.l) {
        VStack(alignment: .leading, spacing: Space.s) {
          Text(GuideText.indexTitle)
            .font(Typo.signature)
            .accessibilityAddTraits(.isHeader)
          Text(GuideText.indexLead)
            .font(Typo.body)
            .foregroundStyle(Tone.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        OverviewFigure(scale: .large)
          .padding(.vertical, Space.s)
      }
      VStack(alignment: .leading, spacing: Space.m) {
        SectionHeader(title: GuideText.indexSection, detail: GuideText.indexDetail(Guide.all))
        VStack(spacing: 0) {
          ForEach(Guide.all) { guide in
            if guide.id != Guide.all.first?.id { Divider().padding(.leading, 56) }
            NavigationLink(value: guide.id) {
              GuideRow(guide: guide)
            }
            .buttonStyle(CardPressStyle())
          }
        }
        .panel(padding: Space.xs)
      }
      }
      .frame(maxWidth: GuideMetrics.indexWidth, alignment: .leading)
    }
    .navigationTitle(AtelierPlace.guides.title)
    .toolbar { SeanceToolbar(state: state) }
  }
}

/// Mesures des guides : une largeur de lecture, plus étroite que celle d’une fiche.
enum GuideMetrics {
  static let indexWidth: CGFloat = 820
  static let readingWidth: CGFloat = 680
}

/// Une ligne de la liste : le symbole du guide, son titre, ce qu’il apprend, sa durée.
private struct GuideRow: View {
  let guide: Guide
  @State private var hovering = false

  var body: some View {
    HStack(spacing: Space.m) {
      GuideSymbol(symbol: guide.symbol)
      VStack(alignment: .leading, spacing: 2) {
        Text(guide.title)
          .font(Typo.rowTitle)
          .foregroundStyle(Tone.primary)
        Text(guide.summary)
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: Space.m)
      Text(GuideText.readingTime(minutes: guide.readingMinutes))
        .font(Typo.legend)
        .monospacedDigit()
        .foregroundStyle(Tone.secondary)
        .fixedSize()
      Image(systemName: "chevron.right")
        .font(Typo.legend.weight(.semibold))
        .foregroundStyle(Tone.secondary)
        .accessibilityHidden(true)
    }
    .padding(.horizontal, Space.m)
    .padding(.vertical, Space.m)
    .background {
      if hovering { RoundedRectangle(cornerRadius: Radius.row, style: .continuous).fill(Tone.hover) }
    }
    .contentShape(Rectangle())
    .onHover { hovering = $0 }
    .accessibilityElement(children: .combine)
    .accessibilityHint(GuideText.readingTime(minutes: guide.readingMinutes))
  }
}

/// Le symbole d’un guide, dans une pastille neutre de 32 pt.
struct GuideSymbol: View {
  let symbol: String
  var size: CGFloat = 32

  var body: some View {
    Image(systemName: symbol)
      .font(.system(size: size * 0.45, weight: .medium))
      .foregroundStyle(Tone.primary)
      .frame(width: size, height: size)
      .background(RoundedRectangle(cornerRadius: Radius.row + 2, style: .continuous).fill(Tone.track))
      .accessibilityHidden(true)
  }
}

/// Un lien vers un guide ou vers l’endroit qu’il décrit, en bouton discret.
struct GuideLinkButton: View {
  let state: AtelierState
  let link: GuideLink
  var title: String?
  var prominent = false

  var body: some View {
    let button = Button {
      state.follow(link)
    } label: {
      Label(title ?? link.title, systemImage: symbol)
    }
    .help(link.title)
    if prominent {
      button.buttonStyle(.bordered)
    } else {
      button.buttonStyle(.borderless)
    }
  }

  private var symbol: String {
    if case .guide = link, title != nil { return "questionmark.circle" }
    return link.symbol
  }
}
