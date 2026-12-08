import IlotCore
import SwiftUI

/// Base : le dossier à toi où Îlot écrit la mémoire de l’entreprise. Sans base, deux façons d’en avoir une ; avec, son
/// chemin, l’état de son historique et, s’il en reste, les playbooks à déménager. Tout est calculé par `BaseScreen`.
struct BasePane: View {
  let state: AtelierState

  var body: some View {
    let screen = state.baseScreen
    Form {
      Section {
        Text(BaseText.intro)
          .font(Typo.body)
          .fixedSize(horizontal: false, vertical: true)
      }
      if let path = screen.path {
        folder(path, missing: screen.missing)
        if let history = screen.history { historySection(history) }
        if let move = screen.move { moveSection(move) }
      } else {
        Section {
          LabeledContent {
            HStack(spacing: Space.s) {
              Button(BaseText.chooseFolder) { state.actions?.chooseBase() }
              Button(BaseText.createInDocuments) { state.actions?.createBase() }
                .buttonStyle(.borderedProminent)
            }
          } label: {
            Text(BaseText.noBase)
          }
          .disabled(state.base.working)
        } footer: {
          SettingsFootnote(BaseText.emptyNote)
        }
      }
      delaySection
      if let notice = state.base.notice {
        Section {
          Text(notice)
            .font(Typo.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .transition(.opacity)
        }
      }
    }
    .formStyle(.grouped)
    .motion(AtelierMotion.appear, value: state.base.notice)
    .motion(AtelierMotion.spring, value: screen.move)
  }

  private func folder(_ path: String, missing: Bool) -> some View {
    Section {
      LabeledContent {
        Button(BaseText.reveal) { state.actions?.revealBase() }
          .disabled(missing)
      } label: {
        Text(BaseText.folderLabel)
        Text(path)
          .font(Typo.mono)
          .lineLimit(1)
          .truncationMode(.middle)
          .textSelection(.enabled)
      }
      if missing {
        Label(BaseText.missing, systemImage: "exclamationmark.triangle.fill")
          .foregroundStyle(Signal.waiting)
          .fixedSize(horizontal: false, vertical: true)
      }
      HStack {
        Spacer(minLength: 0)
        Button(BaseText.change) { state.actions?.chooseBase() }
          .disabled(state.base.working)
      }
    } footer: {
      SettingsFootnote(BaseText.changeNote)
    }
  }

  private func historySection(_ history: BaseScreen.History) -> some View {
    Section {
      HStack(spacing: Space.s) {
        StatusDot(color: color(history.tone))
        Text(history.text)
      }
      .accessibilityElement(children: .combine)
    } header: {
      Text(BaseText.historyLabel)
    } footer: {
      SettingsFootnote(BaseText.historyNote(history.tone))
    }
  }

  private func moveSection(_ move: String) -> some View {
    Section {
      LabeledContent {
        Button(BaseText.moveAction) { state.actions?.movePlaybooks() }
          .buttonStyle(.borderedProminent)
          .disabled(state.base.working)
      } label: {
        Text(move)
      }
    } header: {
      Text(BaseText.moveLabel)
    } footer: {
      SettingsFootnote(BaseText.moveNote)
    }
  }

  /// Le délai « bloquée » des boucles : il vaut avec ou sans base.
  private var delaySection: some View {
    Section {
      Picker(LoopText.delayLabel, selection: Binding(get: { LoopText.delayDays(state.preferences.blockedDelay) },
                                                     set: { days in saveDelay(days) })) {
        ForEach(LoopText.delayChoices, id: \.self) { days in
          Text(LoopText.delayChoice(days)).tag(days)
        }
      }
    } header: {
      Text(LoopText.delaySection)
    } footer: {
      SettingsFootnote(LoopText.delayNote)
    }
  }

  private func saveDelay(_ days: Int) {
    var preferences = state.preferences
    preferences.blockedDelay = TimeInterval(days) * 86_400
    state.actions?.savePreferences(preferences)
  }

  private func color(_ tone: BaseScreen.Tone) -> Color {
    switch tone {
    case .calm: Signal.ready
    case .paused: Signal.waiting
    case .off: Tone.quaternary
    }
  }
}
