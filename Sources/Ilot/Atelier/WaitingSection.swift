import IlotCore
import SwiftUI

/// « À toi », en tête d’« Aujourd’hui » : la thèse de l’app (DESIGN_SPEC.md § 1). La première session en grand, avec
/// « Reprendre » en évidence ; les suivantes en lignes denses. Personne n’attend : une seule ligne discrète.
struct WaitingSection: View {
  let state: AtelierState

  var body: some View {
    Group {
      if state.waiting.isEmpty {
        Label {
          Text("Aucun agent ne t’attend.")
            .foregroundStyle(Tone.secondary)
        } icon: {
          Image(systemName: "checkmark.circle")
            .foregroundStyle(Tone.secondary)
        }
        .font(Typo.secondary)
        .help("Quand un agent finit ou te pose une question, il apparaît ici.")
        .padding(.horizontal, Space.xs)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(state.waiting.enumerated()), id: \.element.id) { index, item in
            if index > 0 {
              Divider()
                .padding(.vertical, Space.xs)
            }
            WaitingRow(item: item, now: state.now, lead: index == 0) {
              state.actions?.resume(sessionID: item.id)
            }
            .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .opacity))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
      }
    }
    .motion(AtelierMotion.spring, value: state.waiting.map(\.id))
  }
}

/// Une session qui attend. « Reprendre » est toujours visible (le survol ne cache plus l’action) ; un clic n’importe
/// où sur la ligne reprend aussi la session, comme avant, et le menu contextuel reste.
private struct WaitingRow: View {
  let item: WaitingItem
  let now: Date
  /// La première session : titre signature, action en évidence.
  let lead: Bool
  let resume: () -> Void
  @State private var hovering = false

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
      VStack(alignment: .leading, spacing: Space.xs) {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
          StatusDot(color: Signal.waiting)
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + (lead ? 5 : 3) }
          Text(lead ? item.project + " t’attend" : item.project)
            .font(lead ? Typo.signature : Typo.rowTitle)
            .lineLimit(1)
        }
        Text(reason + " · " + IslandText.elapsed(seconds: Int(now.timeIntervalSince(item.since))))
          .font(Typo.secondary)
          .monospacedDigit()
          .foregroundStyle(Signal.waiting)
          .padding(.leading, 16)
        if let summary = item.summary {
          Text(summary)
            .font(lead ? Typo.body : Typo.secondary)
            .foregroundStyle(lead ? Tone.primary : Tone.secondary)
            .lineLimit(lead ? 3 : 1)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 16)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Group {
        if lead {
          Button("Reprendre", action: resume)
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        } else {
          Button("Reprendre", action: resume)
            .buttonStyle(.bordered)
        }
      }
      .help("Reprendre cette session dans Claude")
    }
    .padding(Space.s)
    .background(RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
      .fill(hovering ? Tone.hover : .clear))
    .contentShape(RoundedRectangle(cornerRadius: Radius.row, style: .continuous))
    .padding(.horizontal, -Space.s)
    .onTapGesture(perform: resume)
    .onHover { hovering = $0 }
    .motion(AtelierMotion.press, value: hovering)
    .contextMenu { Button("Reprendre la session", action: resume) }
    .accessibilityElement(children: .combine)
    .accessibilityAction(named: "Reprendre", resume)
  }

  private var reason: String {
    switch item.reason {
    case .permission: "Une autorisation est demandée"
    case .question: "Une question t’est posée"
    case .finished: "Terminé, à relire"
    }
  }
}
