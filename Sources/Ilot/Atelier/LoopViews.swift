import IlotCore
import SwiftUI

extension LoopHealth.State {
  /// L’ambre seulement quand la boucle attend ton geste ; le vert de « prêt » quand elle va bien ; sinon un gris.
  var color: Color {
    if needsYou { return Signal.waiting }
    return self == .fine ? Signal.ready : Tone.tertiary
  }
}

/// La santé d’une boucle en une ligne, sous l’anneau de la prochaine porte : pastille, état, phrase.
struct LoopHealthLine: View {
  let health: LoopHealth

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
      StatusDot(color: health.state.color)
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
      Text(health.state.label)
        .font(Typo.label)
        .foregroundStyle(health.state.needsYou ? Signal.waiting : Tone.primary)
      Text(health.text)
        .font(Typo.secondary)
        .foregroundStyle(Tone.secondary)
        .lineLimit(1)
        .truncationMode(.middle)
      Spacer(minLength: 0)
      Text(health.rhythm.label)
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
        .lineLimit(1)
        .fixedSize()
    }
    .accessibilityElement(children: .combine)
  }
}

/// Le petit indicateur d’une boucle dans Projets : la pastille et le nom de l’état.
struct LoopBadge: View {
  let health: LoopHealth

  var body: some View {
    HStack(spacing: Space.xs + 1) {
      StatusDot(color: health.state.color)
      Text(health.state.label)
        .font(Typo.legend)
        .foregroundStyle(health.state.needsYou ? Signal.waiting : Tone.secondary)
        .lineLimit(1)
    }
    .fixedSize()
    .help(health.text)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Boucle \(health.state.label.lowercased()) : \(health.text)")
  }
}

/// Le choix du rythme sur la fiche : un menu (Aucun, Chaque jour, puis un sous-menu par fréquence avec le jour), et
/// « proposé par le playbook » tant que le rythme vient du playbook.
struct RhythmChoice: View {
  let state: AtelierState
  let card: ProjectCard

  var body: some View {
    let current = state.loopRhythm(card)
    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
      Menu {
        Button(LoopText.noRhythm) { choose(nil) }
        Button(LoopRhythm.daily.label) { choose(.daily) }
        Divider()
        Menu(LoopText.menus[0]) {
          ForEach(LoopRhythm.weekdays, id: \.self) { day in
            Button(LoopText.weekdayChoice(day)) { choose(.weekly(weekday: day)) }
          }
        }
        Menu(LoopText.menus[1]) {
          ForEach(LoopRhythm.weekdays, id: \.self) { day in
            Button(LoopText.weekdayChoice(day)) { choose(.biweekly(weekday: day, anchor: nil)) }
          }
        }
        Menu(LoopText.menus[2]) {
          ForEach(1...28, id: \.self) { day in
            Button(LoopText.monthDayChoice(.day(day))) { choose(.monthly(.day(day))) }
          }
          Divider()
          Button(LoopText.monthDayChoice(.last)) { choose(.monthly(.last)) }
        }
      } label: {
        Text(current?.label ?? LoopText.noRhythm)
      }
      .fixedSize()
      .help(LoopText.rhythmHelp(current))
      if card.rhythmIsProposed, current != nil { ProposedTag(text: LoopText.proposed) }
    }
  }

  private func choose(_ rhythm: LoopRhythm?) {
    let now = state.now
    state.actions?.edit(card.root) { card in
      card.setRhythm(rhythm, at: now)
      return true
    }
  }
}

/// « Ce que tu retiens de ce cycle ? » : la feuille posée par « Nouveau cycle ». Une ligne (qui s’agrandit si tu
/// passes à la ligne), puis « Noter et recommencer » ou « Rien à retenir » ; les deux ferment le cycle. « Annuler »
/// (Échap) ne décide rien.
struct LessonSheet: View {
  let state: AtelierState
  let request: LessonRequest
  @State private var text = ""
  @FocusState private var focused: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: Space.l) {
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(LessonText.question)
          .font(Typo.section)
          .foregroundStyle(Tone.primary)
          .accessibilityAddTraits(.isHeader)
        Text(LessonText.detail(project: request.project, cycle: request.cycle))
          .font(Typo.secondary)
          .foregroundStyle(Tone.secondary)
      }
      TextField(LessonText.placeholder, text: $text, axis: .vertical)
        .textFieldStyle(.roundedBorder)
        .lineLimit(1...5)
        .focused($focused)
      Text(LessonText.note(hasBase: state.memoryBase != nil))
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
        .fixedSize(horizontal: false, vertical: true)
      // Comme « Ne pas enregistrer » : l’autre réponse au bord, Annuler contre le bouton principal.
      HStack(spacing: Space.s) {
        Button(LessonText.nothing) { finish(.nothing) }
        Spacer(minLength: Space.m)
        Button(LessonText.cancel) { state.lessonRequest = nil }
          .keyboardShortcut(.cancelAction)
        Button(LessonText.record) { finish(.lesson(text)) }
          .buttonStyle(.borderedProminent)
          .keyboardShortcut(.defaultAction)
          .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
    .padding(Space.xl)
    .frame(width: 460)
    .onAppear { focused = true }
  }

  private func finish(_ answer: LessonAnswer) {
    state.actions?.decide(root: request.root, verdict: request.verdict, reason: request.reason, lesson: answer)
    state.lessonRequest = nil
  }
}
