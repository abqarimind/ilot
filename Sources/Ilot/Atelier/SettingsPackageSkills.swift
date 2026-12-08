import IlotCore
import SwiftUI

/// Sous un paquet installé, dans Réglages › Playbooks : ses skills, chacune avec « Copier dans Claude Code ». Rien ne
/// se copie tout seul ; après le geste, la ligne dit ce qui s’est passé (« Copiée », « Elle existe déjà dans Claude
/// Code »).
struct PackageSkillRows: View {
  let state: AtelierState
  let playbook: Playbook

  var body: some View {
    ForEach(state.packageSkills[playbook.id] ?? []) { skill in
      LabeledContent {
        if let feedback = state.skillCopies[SkillCopyKey(playbook: playbook.id, skill: skill.slug)] {
          Label(feedback.text, systemImage: symbol(feedback.kind))
            .font(Typo.secondary)
            .foregroundStyle(feedback.kind == .failed ? Signal.error : Tone.secondary)
            .transition(.opacity)
        } else {
          Button(PackageText.copyToClaude) { state.actions?.copySkill(skill.slug, of: playbook.id) }
            .help(PackageText.copyToClaudeHelp)
            .accessibilityLabel(PackageText.copyToClaude + ", " + skill.name)
        }
      } label: {
        Label {
          Text(skill.name)
          if let description = skill.description {
            Text(description)
              .lineLimit(1)
              .truncationMode(.tail)
          }
        } icon: {
          Image(systemName: "puzzlepiece.extension")
            .foregroundStyle(Tone.secondary)
        }
        .padding(.leading, Space.l)
      }
    }
    .motion(AtelierMotion.appear, value: state.skillCopies)
  }

  private func symbol(_ kind: SkillCopyFeedback.Kind) -> String {
    switch kind {
    case .copied: "checkmark.circle"
    case .exists: "info.circle"
    case .failed: "exclamationmark.triangle.fill"
    }
  }
}
