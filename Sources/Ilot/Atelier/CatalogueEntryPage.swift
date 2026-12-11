import IlotCore
import SwiftUI

/// La fiche d’un outil : ce qu’il est en une ligne, ce qu’il vaut pour toi ici (raisons et marques), puis l’avis courant (sa signature), ce qui reste à revoir, les
/// avis passés et les détails. Le site ne s’ouvre que sur un clic.
struct CatalogueEntryPage: View {
  let state: AtelierState
  let entry: CatalogEntry

  var body: some View {
    PageScaffold {
      VStack(alignment: .leading, spacing: Space.xl) {
        header
        CatalogueForYou(state: state, entry: entry)
        if let line = entry.currentRelevance { opinion(line) }
        pending
        history
        details
        if let link = entry.link {
          Button {
            state.actions?.openLink(link)
          } label: {
            Label(CatalogText.openSite, systemImage: "safari")
          }
          .buttonStyle(.bordered)
          .help(link.host() ?? CatalogText.openSite)
        }
      }
      .frame(maxWidth: CatalogueMetrics.readingWidth, alignment: .leading)
    }
    .navigationTitle(entry.name)
    .navigationSubtitle(CatalogText.kind(entry.kind))
    .toolbar { SeanceToolbar(state: state) }
  }

  private var header: some View {
    HStack(alignment: .top, spacing: Space.m) {
      CatalogBadge(entry: entry, logos: state.catalogLogos, size: 40)
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(entry.name)
          .font(Typo.signature)
          .accessibilityAddTraits(.isHeader)
        if !entry.summary.isEmpty {
          Text(entry.summary)
            .font(Typo.body)
            .foregroundStyle(Tone.primary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Text(CatalogText.facts(entry))
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  /// L’avis le plus récent, signé et daté ; l’effet du modèle qu’il cite mène à la page de ce modèle.
  private func opinion(_ line: RelevanceLine) -> some View {
    VStack(alignment: .leading, spacing: Space.s) {
      Text(line.text)
        .font(Typo.opinion)
        .foregroundStyle(Tone.primary)
        .fixedSize(horizontal: false, vertical: true)
      HStack(alignment: .firstTextBaseline, spacing: Space.m) {
        Text(CatalogText.signature(line))
          .font(Typo.legend)
          .foregroundStyle(Tone.secondary)
        if let model = line.model.flatMap(state.catalog.model) {
          NavigationLink(value: CatalogRoute.model(model.id)) {
            Label(CatalogText.standing(.judged(line), model: model), systemImage: CatalogSymbol.effect(line.effect))
              .font(Typo.legend)
              .foregroundStyle(Tone.primary)
          }
          .buttonStyle(CardPressStyle())
        }
        Spacer(minLength: Space.s)
        if let source = line.source {
          Button(CatalogText.sourceLabel) { state.actions?.openLink(source) }
            .buttonStyle(.borderless)
            .font(Typo.legend)
            .help(source.host() ?? CatalogText.sourceLabel)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
  }

  /// Les modèles arrivés depuis la dernière vérification, que personne n’a encore jugés avec cet outil.
  @ViewBuilder
  private var pending: some View {
    let models = state.catalog.pendingReviews(for: entry)
    if !models.isEmpty {
      VStack(alignment: .leading, spacing: Space.xs) {
        ForEach(models) { model in
          NavigationLink(value: CatalogRoute.model(model.id)) {
            Label(CatalogText.pending(model), systemImage: CatalogSymbol.pending)
              .font(Typo.secondary)
              .foregroundStyle(Tone.secondary)
              .contentShape(Rectangle())
          }
          .buttonStyle(CardPressStyle())
        }
      }
    }
  }

  /// Les avis passés, en frise : la date à gauche, l’avis à droite d’un filet.
  @ViewBuilder
  private var history: some View {
    let lines = entry.earlierRelevance
    if !lines.isEmpty {
      VStack(alignment: .leading, spacing: Space.m) {
        SectionHeader(title: CatalogText.history)
        VStack(alignment: .leading, spacing: 0) {
          ForEach(lines.indices, id: \.self) { index in
            pastOpinion(lines[index])
          }
        }
      }
    }
  }

  private func pastOpinion(_ line: RelevanceLine) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
      Text(CatalogText.day(line.date))
        .font(Typo.legend)
        .monospacedDigit()
        .foregroundStyle(Tone.secondary)
        .frame(width: 120, alignment: .leading)
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(line.text)
          .font(Typo.body)
          .foregroundStyle(Tone.primary)
          .fixedSize(horizontal: false, vertical: true)
        HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
          Text(line.author)
          if let model = line.model.flatMap(state.catalog.model) {
            Text("·")
            Image(systemName: CatalogSymbol.effect(line.effect)).accessibilityHidden(true)
            Text(CatalogText.effectWith(line))
            NavigationLink(model.name, value: CatalogRoute.model(model.id))
              .buttonStyle(CardPressStyle())
              .foregroundStyle(Tone.primary)
              .underline()
          }
        }
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
      }
      .padding(.leading, Space.m)
      .padding(.bottom, Space.l)
      .overlay(alignment: .leading) {
        Rectangle().fill(Tone.separator).frame(width: 1).accessibilityHidden(true)
      }
    }
  }

  /// Les propriétés du type, le statut, la sensibilité, la vérification, puis les balises (un clic filtre la liste).
  private var details: some View {
    VStack(alignment: .leading, spacing: Space.m) {
      SectionHeader(title: CatalogText.detailsTitle)
      Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: Space.l, verticalSpacing: Space.m) {
        ForEach(CatalogText.detailRows(entry, catalog: state.catalog), id: \.label) { row in
          GridRow {
            Text(row.label)
              .font(Typo.secondary)
              .foregroundStyle(Tone.secondary)
              .gridColumnAlignment(.leading)
            Text(row.value)
              .font(Typo.body)
              .foregroundStyle(Tone.primary)
              .fixedSize(horizontal: false, vertical: true)
              .textSelection(.enabled)
          }
        }
        if !entry.tags.isEmpty {
          GridRow {
            Text(CatalogText.tagsLabel)
              .font(Typo.secondary)
              .foregroundStyle(Tone.secondary)
            ChipFlow(spacing: Space.s) {
              ForEach(entry.tags, id: \.self) { tag in
                TagChip(title: CatalogText.tag(tag)) { state.showCatalog(tag: tag) }
              }
            }
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .panel()
    }
  }
}
