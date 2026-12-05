import IlotCore
import SwiftUI

/// Aucune animation implicite ici : le modèle anime chaque changement selon sa cause (voir `Motion`).
struct IslandView: View {
  let model: AppModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// Durée choisie sur la molette de « Reporter ».
  @State private var snoozeMinutes = SnoozeDuration.standard

  var body: some View {
    let metrics = model.metrics
    let shape = NotchShape(stemWidth: metrics.stemWidth, stemHeight: model.notchSize.height,
                           shoulder: metrics.shoulder, radius: metrics.radius)
    VStack(spacing: 0) {
      ZStack(alignment: .top) {
        shape.fill(.black)
        if case .card = model.look {
          // Liseré sur la carte seulement, sous la barre des menus : détache l’îlot d’une fenêtre sombre.
          shape.stroke(Ink.hairline, lineWidth: 1)
            .mask(alignment: .top) {
              VStack(spacing: 0) {
                Color.clear.frame(height: model.notchSize.height + metrics.shoulder)
                Color.black
              }
            }
        }
        content
      }
      .frame(width: metrics.width, height: metrics.height)
      .clipShape(shape)
      // Le survol est calculé par le panneau (moniteurs d’évènements), pas par SwiftUI.
      .contentShape(Rectangle())
      .contextMenu {
        Button("Quitter Îlot") { NSApp.terminate(nil) }
      }
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .environment(\.colorScheme, .dark)
  }

  /// « À toi » et « dérive » partagent une seule branche : même identité, seuls la bande, la couleur et le sous-titre changent.
  /// Une annonce a sa propre branche, une identité par type. Au calme, les oreilles n’apparaissent qu’au survol de
  /// l’encoche ou en plein écran.
  @ViewBuilder private var content: some View {
    if model.look == .strip {
      // Plein écran au repos : tout tient dans la bande de l’encoche.
      StripView(model: model)
        .transition(branchTransition)
    } else if let session = model.state.focusSession {
      focus(session)
        .padding(.horizontal, 16)
        // D’une session à l’autre, l’en-tête ne glisse pas : ses textes changent sur place (voir `title`).
        .transition(branchTransition)
    } else if let notice = model.state.notice {
      NoticeCard(notice: notice, model: model)
        .padding(.horizontal, 16)
        .id(noticeIdentity(notice))
        .transition(branchTransition)
    } else if case .calm(let working) = model.state, model.look == .ears {
      EarsView(count: working.count, notch: model.notchSize)
        .transition(branchTransition)
    }
  }

  private func noticeIdentity(_ notice: IslandNotice) -> Int {
    switch notice {
    case .seanceStarted: 0
    case .limitReached: 1
    case .limitsReset: 2
    case .seanceEnded: 3
    }
  }

  /// Le contenu apparaît quand la forme a fait de la place, et part avant que le bord ne le rattrape.
  private var branchTransition: AnyTransition {
    .asymmetric(
      insertion: .opacity.animation(.easeOut(duration: 0.16).delay(0.08)),
      removal: .opacity.animation(.easeOut(duration: 0.08)))
  }

  /// Une seule entrée par conteneur : la forme révèle depuis le haut, le résumé se contente d’apparaître.
  private var briefTransition: AnyTransition {
    let entry: AnyTransition = reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -6))
    return .asymmetric(
      insertion: entry.animation(.easeOut(duration: 0.18).delay(0.06)),
      removal: .opacity.animation(.easeOut(duration: 0.10)))
  }

  private var others: Int {
    switch model.state {
    case .yourTurn(_, let others), .drift(_, _, let others): others
    case .idle, .calm, .notice: 0
    }
  }

  private var driftSeconds: Int? {
    if case .drift(_, let seconds, _) = model.state { return seconds }
    return nil
  }

  private func focus(_ session: Session) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      // Tout le contenu est sous la barre des menus, dans la carte.
      Color.clear.frame(height: model.notchSize.height + model.metrics.shoulder)
      // Bande de hauteur fixe pour l’état : le titre y est centré, et ne bouge pas à l’ouverture.
      title(session)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: IslandMetrics.titleBand(for: model.state))
      if model.expanded, model.dialOpen {
        // « Reporter » : la molette remplace le résumé, l’en-tête reste.
        Spacer(minLength: 0)
        SnoozeDial(minutes: $snoozeMinutes, cancel: { model.setDial(false) }) {
          model.snooze(session, minutes: snoozeMinutes)
        }
        .transition(briefTransition)
        Spacer(minLength: 0)
      } else if model.expanded, let brief = model.brief(for: session) {
        BriefView(brief: brief)
          // Le point pend dans la marge : étiquettes et titre partagent le même bord.
          .padding(.leading, 16)
          .padding(.top, 10)
          // Autre session : seul le résumé se fond, l’en-tête ne bouge pas.
          .id(session.id)
          .transition(briefTransition)
        Spacer(minLength: 0)
        actions(session)
          .padding(.bottom, 16)
          .transition(briefTransition)
      }
    }
    .frame(maxHeight: .infinity, alignment: .top)
  }

  private func title(_ session: Session) -> some View {
    HStack(alignment: .top, spacing: 9) {
      Circle()
        .fill(accent(for: session))
        .frame(width: 7, height: 7)
        .padding(.top, 5)
      VStack(alignment: .leading, spacing: 1) {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
          // Un long nom se coupe au milieu ; le verbe reste toujours entier.
          Text(session.projectName)
            .lineLimit(1)
            .truncationMode(.middle)
            .contentTransition(.interpolate)
          Text(IslandText.waiting)
            .fixedSize()
          Spacer(minLength: 12)
          elapsed(session)
            .fixedSize()
            .layoutPriority(1)
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(Ink.primary)
        HStack(spacing: 8) {
          // Plusieurs sessions attendent : des points à la place de « 1 autre », balayage à deux doigts ou clic.
          Text(IslandText.subtitle(phase: session.phase, others: model.waitingIDs.count > 1 ? 0 : others,
                                   drifting: driftSeconds != nil))
            .font(.system(size: 12))
            .monospacedDigit()
            .foregroundStyle(IslandText.emphasizesSubtitle(driftSeconds: driftSeconds) ? Ink.emphasized : Ink.tertiary)
            .lineLimit(1)
            .contentTransition(.opacity)
          Spacer(minLength: 0)
          if model.waitingIDs.count > 1 {
            SessionDots(ids: model.waitingIDs, current: session.id) { model.cycleFocus($0) }
          }
        }
      }
    }
  }

  /// Durée d’attente de la session affichée, recalculée à chaque minute pleine depuis le début de l’attente.
  private func elapsed(_ session: Session) -> some View {
    TimelineView(.periodic(from: session.since, by: 60)) { context in
      let seconds = Int(context.date.timeIntervalSince(session.since))
      Text(IslandText.elapsed(seconds: seconds))
        .font(.system(size: 12, weight: .medium))
        .monospacedDigit()
        // Autre session : la durée défile comme un compteur.
        .contentTransition(.numericText(value: Double(seconds)))
        .foregroundStyle(driftSeconds != nil ? Ink.attention : Ink.quaternary)
    }
  }

  private func actions(_ session: Session) -> some View {
    // Ordre macOS : le bouton par défaut à droite.
    HStack(spacing: 8) {
      Spacer(minLength: 0)
      Button {
        snoozeMinutes = SnoozeDuration.standard
        model.setDial(true)
      } label: {
        Label("Reporter", systemImage: "timer")
      }
      .buttonStyle(PressableStyle())
      .help("Choisir dans combien de temps cette session revient")
      Button("Reprendre") { model.resume() }
        .buttonStyle(PressableStyle(prominent: true))
    }
  }

  private func accent(for session: Session) -> Color {
    if driftSeconds != nil { return Ink.attention }
    if case .waiting(.finished, _) = session.phase { return Ink.finished }
    return Ink.attention
  }
}

struct BriefView: View {
  let brief: ContextBrief

  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      row("Objectif", brief.objective, lead: false)
      row("Fait", brief.done, lead: false)
      // Le geste à faire mène, juste au-dessus de « Reprendre ».
      row("Ensuite", brief.nextMove, lead: true)
    }
    // La synthèse IA remplace le résumé heuristique en fondu, pas d’un coup.
    .animation(.easeOut(duration: 0.2), value: brief)
  }

  private func row(_ label: String, _ text: String, lead: Bool) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Text(label)
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Ink.quaternary)
        .frame(width: 52, alignment: .leading)
      Text(text)
        .font(.system(size: lead ? 13 : 12, weight: lead ? .medium : .regular))
        .foregroundStyle(lead ? Ink.primary : Ink.secondary)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        .contentTransition(.opacity)
    }
  }
}

/// Les sessions qui t’attendent, en points : la courante pleine. Un clic passe à la suivante.
struct SessionDots: View {
  let ids: [String]
  let current: String
  let step: (Int) -> Void

  var body: some View {
    Button {
      step(1)
    } label: {
      HStack(spacing: 5) {
        ForEach(ids.prefix(6), id: \.self) { id in
          Circle()
            .fill(id == current ? Ink.primary : Ink.primary.opacity(0.28))
            .frame(width: 5, height: 5)
        }
      }
      .padding(.vertical, 4)
      .padding(.horizontal, 2)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .animation(.spring(response: 0.3, dampingFraction: 0.86), value: current)
    .accessibilityLabel("\(ids.count) sessions t’attendent, session suivante")
  }
}

/// « Reporter » : la molette de durée, puis « Reporter » à gauche et la durée en grand à droite, comme le minuteur.
struct SnoozeDial: View {
  @Binding var minutes: Int
  /// Crans de la molette, et texte du bouton qui valide : « Reporter », « Prolonger ».
  var values = SnoozeDuration.values
  var action = "Reporter"
  let cancel: () -> Void
  let confirm: () -> Void

  var body: some View {
    VStack(spacing: 10) {
      DurationDial(values: values, minutes: $minutes, tint: Ink.mint)
      HStack(alignment: .center, spacing: 8) {
        Button(action: confirm) {
          Text(action)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Ink.mint)
            .padding(.horizontal, 14)
            .frame(height: 30)
            .background(Capsule().fill(Ink.mint.opacity(0.18)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        Button(action: cancel) {
          Image(systemName: "xmark")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Ink.tertiary)
            .frame(width: 30, height: 30)
            .background(Circle().fill(Color.white.opacity(0.08)))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Annuler")
        Spacer(minLength: 8)
        DurationReadout(minutes: minutes, size: 30, color: Ink.mint)
      }
    }
  }
}
