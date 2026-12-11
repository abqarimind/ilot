import AppKit
import IlotCore
import SwiftUI

/// L’affiche d’un playbook, en feuille sur l’Atelier : une antisèche vivante. À l’ouverture, elle se raconte une fois,
/// étape par étape, comme une courte vidéo ; ensuite, le survol d’une étape fait travailler ses agents en boucle, et le
/// survol d’un outil montre où il sert. Tout ce qui se voit est calculé par `PlaybookPoster` et `PosterFocus`.
struct PlaybookPosterSheet: View {
  let state: AtelierState
  let request: PosterRequest

  @State private var focus = PosterFocus()
  @State private var images: [String: NSImage] = [:]
  @State private var appeared = false
  @State private var revealed = 0
  @State private var landed = 0
  @State private var introStart: Date?
  @State private var hoverStart = Date()
  @State private var intro: Task<Void, Never>?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var poster: PlaybookPoster { request.poster }
  private var layout: PosterLayout { PosterLayout(poster: poster) }
  /// L’explication va deux fois plus vite que le survol : elle montre, elle ne s’attarde pas.
  private static let introSpeed = 2.1

  var body: some View {
    VStack(spacing: 0) {
      FittedScroll(maxHeight: 660) {
        VStack(alignment: .leading, spacing: Space.xl) {
          header
          PosterDeck(poster: poster, rows: layout.deckRows, images: images, logos: request.logos, focus: $focus,
                     appeared: appeared, interrupt: interrupt)
          PosterRail(poster: poster, layout: layout, images: images, logos: request.logos, focus: $focus,
                     mode: mode(of:), revealed: revealed, landed: landed, interrupt: interrupt)
            .opacity(appeared ? 1 : 0)
            .animation(.easeOut(duration: 0.42).delay(0.3), value: appeared)
          PosterDetail(poster: poster, index: focus.shownStage)
          PosterLegend()
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Une capture de revue ne dépend pas de l’endroit où traîne le pointeur.
        .allowsHitTesting(request.review == nil)
      }
      Divider()
      footer
    }
    .frame(width: layout.sheetWidth)
    .onChange(of: focus.hoveredStage) { hoverStart = Date() }
    .task {
      images = await PosterImages.load(request.logos)
    }
    .onAppear {
      if let review = request.review {
        finish(animated: false)
        focus = review
      } else {
        playIntro()
      }
    }
    .onDisappear { intro?.cancel() }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: Space.s) {
      Text(poster.kicker.uppercased())
        .font(.system(size: 10.5, weight: .medium)).tracking(0.8).foregroundStyle(Tone.secondary)
      Text(poster.title).font(.system(size: 28, weight: .semibold)).tracking(-0.3)
      if let promise = poster.promise {
        Text(promise).font(.title3).foregroundStyle(Tone.secondary).fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: 620, alignment: .leading)
      }
    }
    .opacity(appeared ? 1 : 0)
    .offset(y: appeared || reduceMotion ? 0 : 10)
    .animation(.easeOut(duration: 0.6), value: appeared)
  }

  private var footer: some View {
    HStack(spacing: Space.s) {
      Button {
        playIntro()
      } label: {
        Label(PosterText.replay, systemImage: "arrow.counterclockwise")
      }
      .help(PosterText.replayHelp)
      .disabled(reduceMotion)
      Spacer(minLength: 0)
      Button(PosterText.openFile) { state.actions?.openPlaybook(request.id) }
        .help(PosterText.openFileHelp)
      Button(PosterText.close) { state.poster = nil }
        .keyboardShortcut(.defaultAction)
    }
    .padding(Space.l)
  }

  /// Le dessin d’une étape : celle que joue l’explication, celle qu’on survole (en boucle), en attente ou au repos.
  private func mode(of index: Int) -> AgentPatternView.Mode {
    if focus.introStage == index, let introStart { return .playing(start: introStart, speed: Self.introSpeed, loops: false) }
    if focus.hoveredStage == index { return .playing(start: hoverStart, speed: 1, loops: true) }
    return index >= revealed ? .waiting : .resting
  }

  // MARK: L’explication

  /// Joue l’affiche une fois : le titre, les outils en vague, puis chaque étape à son tour, ses agents au travail, ses
  /// outils mis en avant, ses balises posées à la fin.
  private func playIntro() {
    intro?.cancel()
    guard !reduceMotion else { return finish(animated: false) }
    appeared = false
    revealed = 0
    landed = 0
    focus = PosterFocus()
    intro = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(30))
      appeared = true
      try? await Task.sleep(for: .milliseconds(850))
      for (index, stage) in poster.stages.enumerated() {
        guard !Task.isCancelled else { return }
        introStart = Date()
        withAnimation(AtelierMotion.spring) {
          focus.introStage = index
          revealed = index + 1
        }
        let duration = AgentPatternFigure.figure(for: stage.pattern).duration / Self.introSpeed
        try? await Task.sleep(for: .milliseconds(Int(duration)))
        guard !Task.isCancelled else { return }
        landed = index + 1
        try? await Task.sleep(for: .milliseconds(stage.acts.isEmpty ? 120 : 280))
      }
      guard !Task.isCancelled else { return }
      finish(animated: true)
    }
  }

  /// Tout est là : l’explication finie, interrompue, ou sautée (« Réduire les animations »).
  private func finish(animated: Bool) {
    intro?.cancel()
    intro = nil
    let settle = {
      appeared = true
      revealed = poster.stages.count
      landed = poster.stages.count
      focus.introStage = nil
    }
    if animated { withAnimation(AtelierMotion.spring, settle) } else { settle() }
    introStart = nil
  }

  /// Un survol prend la main : l’explication s’arrête net, tout est déjà là.
  private func interrupt() {
    guard intro != nil else { return }
    finish(animated: true)
  }
}

/// Le détail de l’étape survolée, jouée ou cliquée, et le compte de tes interventions.
private struct PosterDetail: View {
  let poster: PlaybookPoster
  let index: Int

  var body: some View {
    let stage = poster.stages[min(index, poster.stages.count - 1)]
    let counts = PosterText.counts(poster.counts)
    HStack(alignment: .top, spacing: Space.l) {
      VStack(alignment: .leading, spacing: 3) {
        Text("\(stage.number). \(stage.title) · \(PosterText.pattern(stage.pattern))").font(Typo.section)
        if !stage.exit.isEmpty {
          Text("Sortie : " + stage.exit).font(Typo.secondary).foregroundStyle(Tone.secondary)
        } else if let artifact = stage.artifact {
          Text("Produit : " + artifact).font(Typo.secondary).foregroundStyle(Tone.secondary)
        }
        Text(detailLine(stage)).font(Typo.legend).foregroundStyle(Tone.secondary.opacity(0.85))
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .id(index)
      .transition(.opacity)
      VStack(alignment: .trailing, spacing: 2) {
        Text(counts.stages).font(Typo.legend.weight(.semibold))
        Text(counts.total).font(Typo.legend).foregroundStyle(Signal.waiting)
        ForEach(counts.detail, id: \.self) { Text($0).font(Typo.legend).foregroundStyle(Tone.secondary) }
      }
      .monospacedDigit()
    }
    .frame(minHeight: 78, alignment: .top)
    .padding(.top, Space.m)
    .overlay(alignment: .top) { Divider() }
    .animation(AtelierMotion.appear, value: index)
  }

  private func detailLine(_ stage: PlaybookPoster.Stage) -> String {
    var parts = ["Les agents : \(PosterText.patternMeaning(stage.pattern))."]
    if let using = PosterText.using(poster.tools(of: stage.number - 1)) { parts.append(using) }
    if let decider = stage.decider { parts.append("Décide : \(decider).") }
    return parts.joined(separator: " ")
  }
}

/// La légende : les gestes des agents (chacun joue au survol) et tes interventions.
private struct PosterLegend: View {
  @State private var playing: AgentPattern?
  @State private var start = Date()

  var body: some View {
    HStack(alignment: .top, spacing: Space.xl) {
      VStack(alignment: .leading, spacing: Space.s) {
        heading(PosterText.agentsHeading)
        ChipFlow(spacing: 14) {
          ForEach(AgentPattern.allCases, id: \.self) { pattern in
            HStack(spacing: 5) {
              AgentPatternView(pattern: pattern,
                               mode: playing == pattern ? .playing(start: start, speed: 1, loops: true) : .resting)
                .frame(width: 20, height: 20)
              Text(PosterText.pattern(pattern)).font(Typo.legend).foregroundStyle(Tone.secondary)
            }
            .help(PosterText.patternMeaning(pattern))
            .onHover { hovering in
              if hovering { start = Date() }
              playing = hovering ? pattern : (playing == pattern ? nil : playing)
            }
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .leading, spacing: Space.s) {
        heading(PosterText.humanHeading)
        ChipFlow(spacing: 6) {
          ForEach(HumanAct.Kind.allCases, id: \.self) { PosterActTag(act: HumanAct(kind: $0)) }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.top, Space.m)
    .overlay(alignment: .top) { Divider() }
  }

  private func heading(_ text: String) -> some View {
    Text(text.uppercased()).font(.system(size: 9.5, weight: .semibold)).tracking(0.7).foregroundStyle(Tone.secondary)
  }
}
