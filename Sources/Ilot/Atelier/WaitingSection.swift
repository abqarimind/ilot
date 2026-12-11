import IlotCore
import SwiftUI

/// « Ce qui t’attend », en tête d’« Aujourd’hui » : la thèse de l’app (DESIGN_SPEC.md § 1). En tête, la charge du jour
/// en une phrase ; puis une seule liste, de la plus ancienne à la plus récente : les sessions (« Reprendre »), les
/// portes à décider et les boucles à relancer (« Ouvrir la fiche »). Le premier geste est en évidence. Rien
/// n’attend : une seule ligne discrète.
struct WaitingSection: View {
  let state: AtelierState

  var body: some View {
    let ledger = state.attention
    Group {
      if ledger.isEmpty {
        Label {
          Text(AttentionText.nothing)
            .foregroundStyle(Tone.secondary)
        } icon: {
          Image(systemName: "checkmark.circle")
            .foregroundStyle(Tone.secondary)
        }
        .font(Typo.secondary)
        .help(AttentionText.nothingHelp)
        .padding(.horizontal, Space.xs)
      } else {
        VStack(alignment: .leading, spacing: Space.m) {
          Text(ledger.headline)
            .font(Typo.opinion.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(ledger.entries.enumerated()), id: \.element.id) { index, entry in
              if index > 0 {
                Divider()
                  .padding(.vertical, Space.xs)
              }
              AttentionRow(entry: entry, since: entry.sinceText(now: state.now, calendar: state.calendar),
                           lead: index == 0) {
                act(entry.action)
              }
              .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .opacity))
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
      }
    }
    .motion(AtelierMotion.spring, value: ledger.entries.map(\.id))
  }

  private func act(_ action: AttentionEntry.Action) {
    switch action {
    case .resume(let id): state.actions?.resume(sessionID: id)
    case .openProject(let root): state.open(project: root)
    }
  }
}

/// Une ligne qui t’attend. Le geste est toujours visible (le survol ne cache plus l’action) ; un clic n’importe où sur
/// la ligne le fait aussi, et le menu contextuel le reprend.
private struct AttentionRow: View {
  let entry: AttentionEntry
  /// « depuis lundi ».
  let since: String
  /// La plus ancienne : son geste en évidence.
  let lead: Bool
  let perform: () -> Void
  @State private var hovering = false

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
      VStack(alignment: .leading, spacing: Space.xs) {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
          Image(systemName: symbol)
            .font(Typo.secondary)
            .foregroundStyle(Signal.waiting)
            .frame(width: 18)
          Text(entry.title)
            .font(Typo.rowTitle)
            .lineLimit(1)
          Text(since)
            .font(Typo.secondary)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
        }
        Text(entry.text)
          .font(Typo.secondary)
          .foregroundStyle(Signal.waiting)
          .lineLimit(1)
          .truncationMode(.middle)
          .padding(.leading, 26)
        if let summary = entry.summary {
          Text(summary)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .lineLimit(lead ? 3 : 1)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 26)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Group {
        if lead {
          Button(title, action: perform)
            .buttonStyle(.borderedProminent)
        } else {
          Button(title, action: perform)
            .buttonStyle(.bordered)
        }
      }
      .help(help)
    }
    .padding(Space.s)
    .background(RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
      .fill(hovering ? Tone.hover : .clear))
    .contentShape(RoundedRectangle(cornerRadius: Radius.row, style: .continuous))
    .padding(.horizontal, -Space.s)
    .onTapGesture(perform: perform)
    .onHover { hovering = $0 }
    .motion(AtelierMotion.press, value: hovering)
    .contextMenu { Button(isSession ? "Reprendre la session" : AttentionText.open, action: perform) }
    .accessibilityElement(children: .combine)
    .accessibilityAction(named: title, perform)
  }

  private var isSession: Bool { entry.kind == .session }
  private var title: String { isSession ? AttentionText.resume : AttentionText.open }
  private var help: String { isSession ? AttentionText.resumeHelp : AttentionText.openHelp }

  /// Une session, une porte, une boucle : le genre se voit avant le texte.
  private var symbol: String {
    switch entry.kind {
    case .session: "bubble.left"
    case .gate: "checkmark.seal"
    case .loop: "arrow.triangle.2.circlepath"
    }
  }
}
