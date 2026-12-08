import IlotCore
import SwiftUI

/// « Le rapport du matin », en haut d’« Aujourd’hui » : la météo de ce qui doit tourner, trois lignes par boucle.
/// Déplié à la première ouverture de la journée, il se replie de lui-même une fois lu (la page quittée) ; un clic sur
/// l’en-tête le déplie ou le replie. Sans boucle, la carte n’existe pas.
struct MorningReportCard: View {
  let state: AtelierState
  let report: MorningReport

  private let columns = [GridItem(.adaptive(minimum: 300), spacing: Space.l, alignment: .top)]

  var body: some View {
    let expanded = state.reportExpanded
    VStack(alignment: .leading, spacing: Space.m) {
      Button {
        state.toggleReport()
      } label: {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
          Image(systemName: "chevron.right")
            .font(Typo.legend.weight(.semibold))
            .foregroundStyle(Tone.secondary)
            .rotationEffect(.degrees(expanded ? 90 : 0))
            .frame(width: 14)
          Text(ReportText.title)
            .font(Typo.section)
            .foregroundStyle(Tone.primary)
          Text(ReportText.summary(report))
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
          Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .help(expanded ? ReportText.collapse : ReportText.expand)
      .accessibilityAddTraits(.isHeader)
      .accessibilityValue(expanded ? "Déplié" : "Replié")
      if expanded {
        LazyVGrid(columns: columns, alignment: .leading, spacing: Space.m) {
          ForEach(report.loops) { loop in
            ReportLoop(loop: loop) { state.open(project: loop.root) }
          }
        }
        .padding(.leading, 22)
        .transition(.opacity)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel(padding: expanded ? Space.l : Space.m)
    .motion(AtelierMotion.spring, value: expanded)
    .onDisappear { state.markReportRead() }
  }
}

/// Une boucle du rapport : son nom et son état, puis ses trois lignes. Un clic ouvre sa fiche.
private struct ReportLoop: View {
  let loop: MorningReport.Loop
  let open: () -> Void
  @State private var hovering = false

  var body: some View {
    VStack(alignment: .leading, spacing: Space.xs) {
      HStack(alignment: .firstTextBaseline, spacing: Space.s) {
        StatusDot(color: loop.state.color)
          .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
        Text(loop.name)
          .font(Typo.rowTitle)
          .lineLimit(1)
        Text(loop.state.label.lowercased())
          .font(Typo.secondary)
          .foregroundStyle(loop.state.needsYou ? Signal.waiting : Tone.secondary)
          .lineLimit(1)
      }
      ForEach(Array(loop.lines.enumerated()), id: \.offset) { index, line in
        Text(line)
          .font(Typo.secondary)
          .foregroundStyle(index == 2 && loop.state.needsYou ? Signal.waiting
            : index == 2 ? Tone.primary : Tone.secondary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.leading, 16)
      }
    }
    .padding(Space.s)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
      .fill(hovering ? Tone.hover : .clear))
    .contentShape(RoundedRectangle(cornerRadius: Radius.row, style: .continuous))
    .padding(.horizontal, -Space.s)
    .onTapGesture(perform: open)
    .onHover { hovering = $0 }
    .motion(AtelierMotion.press, value: hovering)
    .contextMenu { Button(AttentionText.open, action: open) }
    .help(AttentionText.openHelp)
    .accessibilityElement(children: .combine)
    .accessibilityAction(named: AttentionText.open, open)
  }
}
