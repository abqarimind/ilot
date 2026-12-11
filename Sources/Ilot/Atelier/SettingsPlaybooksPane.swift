import AppKit
import IlotCore
import SwiftUI

/// Playbooks : ceux qui sont installés, les exemples à ajouter, et comment écrire le sien (à la main depuis le modèle,
/// ou avec Claude, qui pose les questions et écrit le fichier).
struct PlaybooksPane: View {
  let state: AtelierState
  @State private var newTitle = ""
  @State private var nameTaken = false
  @State private var copied: CopiedPrompt?

  /// Le prompt copié à l’instant : son bouton dit « Prompt copié » deux secondes.
  private enum CopiedPrompt { case authoring, dissecting }

  private var examples: [Playbook] {
    Playbook.examples.filter { example in !state.playbooks.contains { $0.id == example.id } }
  }

  var body: some View {
    Form {
      Section {
        ForEach(state.playbooks) { playbook in
          row(playbook, action: "Modifier", exports: true) { state.actions?.openPlaybook(playbook.id) }
          // Après un export : où il est, ou pourquoi il n’a pas eu lieu.
          if let outcome = state.exportOutcome, outcome.playbook == playbook.id {
            ExportOutcomeRow(state: state, outcome: outcome)
          }
          // Les skills d’un paquet installé, une à une vers Claude Code.
          PackageSkillRows(state: state, playbook: playbook)
        }
        // Le même chemin qu’un double-clic sur l’archive : l’écran d’installation, dans l’Atelier.
        LabeledContent {
          Button(PackageText.choosePackage) { state.actions?.choosePackage() }
            .help(PackageText.choosePackageHelp)
        } label: {
          Text(PackageText.receivedPackage)
          Text(PackageText.receivedPackageDetail)
        }
      } header: {
        Text("Installés")
      } footer: {
        VStack(alignment: .leading, spacing: Space.s) {
          SettingsFootnote("Un playbook, c’est ta façon de mener un type de projet : des étapes, le fichier que chacune produit, la décision qui la ferme. « Développement » est la base ; écris les tiens pour ton métier.")
          // Le guide s’ouvre dans l’Atelier, avec ses schémas et un exemple.
          Button {
            state.actions?.showGuide(.playbooks)
          } label: {
            Label(GuideText.whatIsAPlaybook, systemImage: "questionmark.circle")
          }
          .buttonStyle(.link)
          .font(Typo.legend)
          .help("Ouvre le guide « \(Guide.guide(.playbooks).title) » dans l’Atelier")
        }
      }

      if !examples.isEmpty {
        Section("Exemples") {
          ForEach(examples) { playbook in
            row(playbook, action: "Ajouter") { state.actions?.installPlaybook(playbook) }
          }
        }
      }

      Section {
        TextField("Nom", text: $newTitle, prompt: Text("Cybersécurité, Comptabilité…"))
          .onSubmit(create)
          .onChange(of: newTitle) { nameTaken = false }
        if nameTaken {
          Label("Un playbook porte déjà ce nom.", systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(Signal.error)
            .transition(.opacity)
        }
        HStack(spacing: Space.s) {
          Button {
            copy(.authoring)
          } label: {
            copyLabel(.authoring, title: "L’écrire avec Claude", symbol: "square.and.pencil")
          }
          .help("Copie un prompt à coller dans Claude Code : il te pose ses questions, puis écrit le playbook dans le dossier")
          Button("Ouvrir le dossier") { state.actions?.openPlaybook(nil) }
            .help("Chaque playbook est un fichier Markdown ; un fichier ajouté ici devient un playbook")
          Spacer(minLength: 0)
          Button("Créer", action: create)
            .buttonStyle(.borderedProminent)
            .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            .help("Crée le fichier à partir du modèle et l’ouvre : il reste à réécrire les étapes")
        }
        // Le savoir-faire d’une session déjà faite : rangé en skills et en étapes, plutôt qu’écrit de zéro.
        LabeledContent {
          Button {
            copy(.dissecting)
          } label: {
            copyLabel(.dissecting, title: "Copier le prompt", symbol: "scissors")
          }
          .help("Colle-le à la fin d’une session Claude Code : elle te montre son classement, puis n’écrit que ce que tu gardes")
        } label: {
          Text("Décortiquer une session")
          Text("Ce que l’agent refait seul devient une skill ; ce que tu décides devient une étape.")
        }
      } header: {
        Text("Nouveau playbook")
      }
    }
    .formStyle(.grouped)
    .motion(AtelierMotion.spring, value: state.playbooks.map(\.id))
    .motion(AtelierMotion.appear, value: state.exportOutcome)
    .motion(AtelierMotion.appear, value: nameTaken)
  }

  private func row(_ playbook: Playbook, action: String, exports: Bool = false,
                   perform: @escaping () -> Void) -> some View {
    LabeledContent {
      HStack(spacing: Space.s) {
        if exports {
          Button(PosterText.open) { state.actions?.showPoster(playbook.id) }
            .help(PosterText.openHelp)
            .accessibilityLabel(PosterText.open + " " + playbook.title)
        }
        Button(action, action: perform)
          .accessibilityLabel(action + " " + playbook.title)
        if exports { ExportMenu(state: state, playbook: playbook) }
      }
    } label: {
      Text(playbook.title)
      Text(playbook.stages.map(\.title).joined(separator: " → "))
        .lineLimit(1)
        .truncationMode(.tail)
    }
  }

  private func create() {
    let title = newTitle.trimmingCharacters(in: .whitespaces)
    guard !title.isEmpty else { return }
    if state.actions?.createPlaybook(title: title) == true {
      newTitle = ""
      nameTaken = false
    } else {
      nameTaken = true
    }
  }

  private func copyLabel(_ prompt: CopiedPrompt, title: String, symbol: String) -> some View {
    let done = copied == prompt
    return Label(done ? "Prompt copié" : title, systemImage: done ? "checkmark" : symbol)
      .contentTransition(.symbolEffect(.replace))
  }

  private func copy(_ prompt: CopiedPrompt) {
    let playbooks = state.base.playbooksFolder.isEmpty ? IlotFiles.standard.playbooks.path : state.base.playbooksFolder
    let text = switch prompt {
    case .authoring:
      PlaybookPrompt.authoring(directory: playbooks)
    case .dissecting:
      PlaybookPrompt.dissecting(
        playbooks: playbooks,
        skills: state.base.skillsFolder.isEmpty ? IlotFiles.standard.skillFolder(base: nil).path : state.base.skillsFolder,
        existing: state.playbooks)
    }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
    copied = prompt
    Task {
      try? await Task.sleep(for: .seconds(2))
      if copied == prompt { copied = nil }
    }
  }
}
