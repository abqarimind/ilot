import IlotCore
import SwiftUI

/// Un schéma de guide, dans un panneau. Dessiné avec les composants de l’Atelier et des données inventées : il suit
/// l’apparence (clair, sombre, Contraste accru) et ne montre jamais une étape qui n’existe plus. Rien n’y est cliquable ;
/// un lecteur d’écran en lit la description.
struct GuideFigureView: View {
  let figure: GuideFigure

  var body: some View {
    content
      .frame(maxWidth: .infinity)
      .padding(.vertical, Space.s)
      .panel()
      .allowsHitTesting(false)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(figure.accessibilityLabel)
  }

  @ViewBuilder
  private var content: some View {
    switch figure {
    case .overview: OverviewFigure(scale: .regular)
    case .island: IslandFigure()
    case .stageAnatomy: StageAnatomyFigure()
    case .stageList: StageListFigure()
    case .ring: RingFigure()
    case .gate: GateFigure()
    case .detection: DetectionFigure()
    }
  }
}

/// Tes sessions → l’îlot → l’Atelier. En signature sur la liste des guides (sans panneau, plus grand), en schéma dans
/// « Bien démarrer ».
struct OverviewFigure: View {
  enum Scale {
    case regular
    case large
  }

  let scale: Scale

  private var sketchHeight: CGFloat { scale == .large ? 120 : 96 }

  var body: some View {
    HStack(alignment: .top, spacing: Space.s) {
      column(0) { sessions }
      arrow
      column(1) { IslandMiniature(look: .title) }
      arrow
      column(2) { atelier }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(GuideFigure.overview.accessibilityLabel)
  }

  private func column<Sketch: View>(_ index: Int, @ViewBuilder sketch: () -> Sketch) -> some View {
    VStack(spacing: Space.m) {
      sketch()
        .frame(height: sketchHeight)
      VStack(spacing: 2) {
        Text(GuideText.overview[index].title)
          .font(scale == .large ? Typo.section : Typo.label)
        Text(GuideText.overview[index].detail)
          .font(Typo.legend)
          .foregroundStyle(Tone.secondary)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity)
  }

  private var arrow: some View {
    Image(systemName: "arrow.right")
      .font(Typo.body.weight(.medium))
      .foregroundStyle(Tone.secondary)
      .frame(height: sketchHeight)
  }

  private var sessions: some View {
    VStack(spacing: Space.xs) {
      ForEach(GuideSamples.sessions.indices, id: \.self) { index in
        let session = GuideSamples.sessions[index]
        HStack(spacing: Space.s) {
          Image(systemName: "terminal")
            .foregroundStyle(Tone.secondary)
          Text(session.project)
            .lineLimit(1)
          Spacer(minLength: Space.xs)
          if session.waiting {
            StatusDot(color: Signal.waiting)
            Text(IslandText.waiting).foregroundStyle(Signal.waiting)
          } else {
            Text(GuideText.working).foregroundStyle(Tone.secondary)
          }
        }
        .font(Typo.legend)
        .padding(.horizontal, Space.s)
        .frame(height: 24)
        .background(RoundedRectangle(cornerRadius: Radius.row, style: .continuous).fill(Tone.panel))
      }
    }
    .frame(maxWidth: 200)
  }

  private var atelier: some View {
    VStack(spacing: Space.s) {
      CycleRing(playbook: GuideSamples.playbook, step: GuideSamples.gateStage.id, cycle: GuideSamples.cycle,
                size: scale == .large ? 64 : 52, lineWidth: 6)
      VStack(spacing: 0) {
        Text(GuideSamples.gateStage.title)
          .font(Typo.label)
        Text(GuideSamples.gateStage.artifacts.first ?? "")
          .font(Typo.mono)
          .foregroundStyle(Tone.secondary)
      }
    }
  }
}

/// L’îlot au repos, puis ouvert sur une session qui t’attend.
private struct IslandFigure: View {
  var body: some View {
    HStack(alignment: .top, spacing: Space.xl) {
      VStack(spacing: Space.m) {
        IslandMiniature(look: .resting)
        caption(GuideText.islandRest)
      }
      VStack(spacing: Space.m) {
        IslandMiniature(look: .expanded)
        caption(GuideText.islandWaiting)
      }
    }
  }

  private func caption(_ text: String) -> some View {
    Text(text).font(Typo.legend).foregroundStyle(Tone.secondary)
  }
}

/// Les quatre temps d’une étape, de gauche à droite ; la décision, celle d’une personne, est la seule pleine.
private struct StageAnatomyFigure: View {
  var body: some View {
    let steps = GuideText.anatomy
    VStack(spacing: Space.l) {
      HStack(alignment: .top, spacing: 0) {
        ForEach(steps.indices, id: \.self) { index in
          if index > 0 {
            Image(systemName: "arrow.right")
              .foregroundStyle(Tone.secondary)
              .frame(height: 40)
          }
          node(steps[index], decision: index == steps.count - 1, file: index == 2)
        }
      }
      Label(GuideText.anatomyLoop, systemImage: "arrow.uturn.backward")
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
    }
  }

  private func node(_ step: (symbol: String, title: String, detail: String), decision: Bool, file: Bool) -> some View {
    VStack(spacing: Space.s) {
      Image(systemName: step.symbol)
        .font(.system(size: 16, weight: .medium))
        .foregroundStyle(decision ? Color(nsColor: .windowBackgroundColor) : Tone.primary)
        .frame(width: 40, height: 40)
        .background(Circle().fill(decision ? Tone.primary : Tone.track))
      Text(step.title)
        .font(Typo.label)
        .multilineTextAlignment(.center)
      Text(step.detail)
        .font(file ? Typo.mono : Typo.legend)
        .foregroundStyle(Tone.secondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity)
  }
}

/// Les étapes du playbook fourni, reliées comme un fil : le titre, puis le fichier que chacune produit.
private struct StageListFigure: View {
  var body: some View {
    let stages = GuideSamples.playbook.stages
    VStack(alignment: .leading, spacing: 0) {
      ForEach(stages.indices, id: \.self) { index in
        if index > 0 {
          Capsule()
            .fill(Tone.track)
            .frame(width: 2, height: Space.s)
            .padding(.leading, 11)
        }
        HStack(spacing: Space.m) {
          Text("\(index + 1)")
            .font(Typo.legend.weight(.semibold))
            .monospacedDigit()
            .frame(width: 24, height: 24)
            .background(Circle().fill(Tone.track))
          Text(stages[index].title)
            .font(Typo.rowTitle)
          Spacer(minLength: Space.m)
          Label(stages[index].artifacts.first ?? "", systemImage: "doc.text")
            .font(Typo.mono)
            .foregroundStyle(Tone.secondary)
            .frame(width: 148, alignment: .leading)
        }
      }
    }
    .frame(maxWidth: 420)
  }
}
