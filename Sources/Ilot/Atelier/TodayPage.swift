import IlotCore
import SwiftUI

/// « Aujourd’hui », par ordre d’importance (DESIGN_SPEC.md § 4) : le rapport du matin, ce qui t’attend, la séance, les chiffres du jour,
/// puis le fil et le point à la demande. Fenêtre étroite : le point passe sous le fil au lieu de l’écraser.
struct TodayPage: View {
  @Bindable var state: AtelierState
  @State private var wide = true

  /// En dessous, le fil et le point s’empilent : le fil garde la largeur de ses couloirs.
  nonisolated private static let sideBySide: CGFloat = 880

  var body: some View {
    PageScaffold {
      if isEmptyDay {
        SeanceStrip(state: state)
        EmptyDay(state: state)
      } else {
        if let report = state.morningReport {
          MorningReportCard(state: state, report: report)
        }
        WaitingSection(state: state)
        SeanceStrip(state: state, prominent: state.attention.isEmpty)
        StatBand(figures: StatFigures.today(state.stats, working: state.workingCount))
        threadAndReview
      }
    }
    .onGeometryChange(for: Bool.self) { $0.size.width >= Self.sideBySide } action: { wide = $0 }
    .navigationTitle("Aujourd’hui")
    .navigationSubtitle(capitalized(AtelierText.dayTitle(state.now, calendar: state.calendar)))
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button {
          state.actions?.requestDayReview()
        } label: {
          // En mots : une liste cochée ne dit pas « faire le point » (`toolbars.md` › « Make sure the meaning of
          // each control is clear »).
          Label("Faire le point", systemImage: "checklist")
            .labelStyle(.titleAndIcon)
        }
        .help("Ce qui avance, ce qui bloque et tes trois prochains gestes")
        .disabled(state.dayReview == .loading)
      }
      SeanceToolbar(state: state)
    }
  }

  /// Une seule disposition qui change de forme : le fil n’est pas recréé quand la fenêtre passe le seuil, et garde
  /// « Toute la journée » ouvert.
  private var threadAndReview: some View {
    let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: Space.l))
                      : AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xl))
    return layout {
      DayThread(state: state)
        .frame(maxWidth: .infinity, alignment: .top)
      DayReviewCard(state: state)
        .frame(width: wide ? 292 : nil)
    }
  }

  private var isEmptyDay: Bool {
    state.seance == nil && state.feed.isEmpty && (state.timeline?.lanes.isEmpty ?? true) && state.attention.isEmpty
      && state.morningReport == nil
  }
}

func capitalized(_ text: String) -> String {
  text.prefix(1).uppercased() + text.dropFirst()
}
