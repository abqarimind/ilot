import IlotCore
import SwiftUI

/// Oreilles du calme, dans la bande de la barre des menus : point à gauche de l’encoche, « N agents » à droite.
struct EarsView: View {
  let count: Int
  let notch: CGSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    HStack(spacing: 0) {
      Circle()
        .fill(Ink.tertiary)
        .frame(width: 6, height: 6)
        .frame(width: IslandMetrics.earWidth)
      // L’encoche elle-même : rien ne s’y affiche.
      Color.clear.frame(width: notch.width)
      Text(IslandText.agents(count))
        .font(.system(size: 11, weight: .medium))
        .monospacedDigit()
        .foregroundStyle(Ink.tertiary)
        .lineLimit(1)
        .contentTransition(.numericText(value: Double(count)))
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: count)
        .frame(width: IslandMetrics.earWidth)
    }
    .frame(height: notch.height)
    .accessibilityElement(children: .combine)
  }
}

/// Carte d’une annonce : une ligne (limite, séance démarrée), ou le bilan de fin de séance.
struct NoticeCard: View {
  let notice: IslandNotice
  let model: AppModel

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      // Tout le contenu est sous la barre des menus, dans la carte.
      Color.clear.frame(height: model.notchSize.height + model.metrics.shoulder)
      if case .seanceEnded(let summary) = notice {
        SeanceEndView(summary: summary, model: model)
      } else {
        line
          .frame(maxWidth: .infinity, alignment: .leading)
          .frame(height: IslandMetrics.titleBand(for: .notice(notice)))
      }
    }
    .frame(maxHeight: .infinity, alignment: .top)
  }

  private var line: some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Circle()
        .fill(accent)
        .frame(width: 7, height: 7)
        .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
        .padding(.trailing, 3)
      Text(title)
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(Ink.primary)
        .lineLimit(1)
        .fixedSize()
      if let detail {
        Text("· " + detail)
          .font(.system(size: 12))
          .monospacedDigit()
          .foregroundStyle(Ink.tertiary)
          .lineLimit(1)
      }
    }
  }

  private var title: String { notice.title }
  private var detail: String? { notice.detail }
  private var accent: Color { notice.accent }
}

extension IslandNotice {
  var title: String {
    switch self {
    case .limitReached: IslandText.limitTitle
    case .limitsReset: IslandText.limitsReset
    case .seanceStarted(let until): IslandText.seanceUntil(until)
    case .seanceEnded: IslandText.seanceEnded
    }
  }

  var detail: String? {
    if case .limitReached(let resetAt) = self { return IslandText.resumeDetail(resetAt: resetAt, now: Date()) }
    return nil
  }

  var accent: Color {
    switch self {
    case .limitReached: Ink.attention
    case .limitsReset: Ink.finished
    case .seanceStarted, .seanceEnded: Ink.tertiary
    }
  }
}

/// Plein écran au repos : l’îlot s’étale dans la bande noire de l’encoche, de part et d’autre, sans jamais descendre
/// sur l’app. À gauche, ce qui se passe (« ● projet t’attend ») ; à droite, depuis quand. Les deux côtés se lisent
/// depuis l’encoche. Le pointeur en haut de l’écran fait descendre la barre des menus : l’îlot redevient une carte dessous.
struct StripView: View {
  let model: AppModel

  var body: some View {
    HStack(spacing: 0) {
      leading
        .padding(.leading, 14)
        .padding(.trailing, 14)
        .frame(width: IslandMetrics.stripEarWidth, alignment: .trailing)
      // L’encoche elle-même : rien ne s’y affiche.
      Color.clear.frame(width: model.notchSize.width)
      trailing
        .padding(.leading, 14)
        .padding(.trailing, 14)
        .frame(width: IslandMetrics.stripEarWidth, alignment: .leading)
    }
    .frame(height: model.notchSize.height)
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder private var leading: some View {
    if let session = model.state.focusSession {
      HStack(spacing: 7) {
        dot(accent(for: session))
        HStack(alignment: .firstTextBaseline, spacing: 4) {
          // Un long nom se coupe au milieu ; le verbe reste toujours entier.
          Text(session.projectName)
            .lineLimit(1)
            .truncationMode(.middle)
          Text(IslandText.waiting)
            .fixedSize()
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Ink.primary)
      }
    } else if let notice = model.state.notice {
      HStack(spacing: 7) {
        dot(notice.accent)
        Text(notice.title)
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(Ink.primary)
          .lineLimit(1)
      }
    }
  }

  @ViewBuilder private var trailing: some View {
    if let session = model.state.focusSession {
      TimelineView(.periodic(from: session.since, by: 60)) { context in
        Text(elapsedLine(session, at: context.date))
          .font(.system(size: 12, weight: .medium))
          .monospacedDigit()
          .foregroundStyle(driftSeconds != nil ? Ink.attention : Ink.tertiary)
          .lineLimit(1)
      }
    } else if let detail = model.state.notice?.detail {
      Text(detail)
        .font(.system(size: 12))
        .monospacedDigit()
        .foregroundStyle(Ink.tertiary)
        .lineLimit(1)
    }
  }

  /// « 3 min », et « 3 min · +1 » quand d’autres sessions attendent aussi.
  private func elapsedLine(_ session: Session, at date: Date) -> String {
    let elapsed = IslandText.elapsed(seconds: Int(date.timeIntervalSince(session.since)))
    return others > 0 ? elapsed + " · +\(others)" : elapsed
  }

  private func dot(_ color: Color) -> some View {
    Circle()
      .fill(color)
      .frame(width: 7, height: 7)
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

  private func accent(for session: Session) -> Color {
    if driftSeconds != nil { return Ink.attention }
    if case .waiting(.finished, _) = session.phase { return Ink.finished }
    return Ink.attention
  }
}

/// « Séance terminée » : travail utile, reprises, dérive, puis « Prolonger » et « Fermer ». « Prolonger » ouvre la
/// molette à la place des chiffres : on choisit de combien de temps continuer (5 min à 3 h).
private struct SeanceEndView: View {
  let summary: SeanceSummary
  let model: AppModel
  @State private var extending = false
  @State private var minutes = 30
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 9) {
        Circle()
          .fill(Ink.tertiary)
          .frame(width: 7, height: 7)
        Text(IslandText.seanceEnded)
          .font(.system(size: 14, weight: .semibold))
          .foregroundStyle(Ink.primary)
      }
      .frame(height: IslandMetrics.titleBand(for: .notice(.seanceEnded(summary))))
      if extending {
        SnoozeDial(minutes: $minutes, values: DurationScale.values(upTo: 180), action: IslandText.extend,
                   cancel: { extending = false }) {
          model.extendSeance(minutes: minutes)
        }
        .padding(.top, 2)
        .padding(.bottom, 14)
        .transition(.opacity.combined(with: .offset(y: reduceMotion ? 0 : -4)))
      } else {
        Group {
          HStack(alignment: .top, spacing: 0) {
            figure(IslandText.duration(seconds: summary.usefulWork), IslandText.usefulWork)
            figure("\(summary.resumes)", IslandText.resumes)
            figure(IslandText.duration(seconds: summary.drift), IslandText.drift)
          }
          // Les chiffres s’alignent sur le titre, le point pend dans la marge.
          .padding(.leading, 16)
          Spacer(minLength: 0)
          // Ordre macOS : le bouton par défaut à droite.
          HStack(spacing: 8) {
            Spacer(minLength: 0)
            Button {
              minutes = 30
              extending = true
            } label: {
              Label(IslandText.extend, systemImage: "timer")
            }
            .buttonStyle(PressableStyle())
            Button(IslandText.close) { model.closeSeance() }
              .buttonStyle(PressableStyle(prominent: true))
          }
          .padding(.bottom, 16)
        }
        .transition(.opacity)
      }
    }
    .frame(maxHeight: .infinity, alignment: .top)
    .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.86), value: extending)
  }

  private func figure(_ value: String, _ label: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(value)
        .font(.system(size: 17, weight: .semibold))
        .monospacedDigit()
        .foregroundStyle(Ink.primary)
      Text(label)
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Ink.quaternary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}
