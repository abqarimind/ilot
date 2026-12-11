import IlotCore
import SwiftUI

/// « Ce qui change » dans une mise à jour : des lignes courtes (« 3 fichiers remplacés », « 1 gardé : tu l’avais
/// modifié »…), puis chaque fichier à comparer avec « Montrer les deux ». Le code compte seulement si sa case est cochée.
struct PackageChanges: View {
  let screen: PackageInstallScreen
  let approved: Set<String>
  let showBoth: (String) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: Space.m) {
      SectionHeader(title: PackageText.changesTitle)
      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(screen.changeLines(approved: approved).enumerated()), id: \.element) { index, line in
          if index > 0 { Divider() }
          Text(line)
            .font(Typo.body)
            .foregroundStyle(Tone.primary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Space.s)
        }
      }
      if !screen.comparisons.isEmpty {
        VStack(alignment: .leading, spacing: Space.s) {
          ForEach(screen.comparisons) { file in
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
              Image(systemName: "doc.on.doc")
                .font(Typo.secondary)
                .foregroundStyle(Tone.secondary)
                .accessibilityHidden(true)
              Text(file.path)
                .font(Typo.mono)
                .foregroundStyle(Tone.primary)
                .lineLimit(1)
                .truncationMode(.middle)
              Spacer(minLength: Space.m)
              Button(PackageText.showBoth) { showBoth(file.path) }
                .help(PackageText.showBothHelp)
                .accessibilityLabel(PackageText.showBoth + ", " + file.path)
            }
          }
        }
        .padding(.leading, Space.s)
      }
    }
  }
}

/// Déjà à jour : la phrase qui le dit, rien d’autre à faire.
struct PackageUpToDate: View {
  let text: String

  var body: some View {
    Label {
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(PackageText.upToDateTitle)
          .font(Typo.section)
          .foregroundStyle(Tone.primary)
        Text(text)
          .font(Typo.body)
          .foregroundStyle(Tone.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    } icon: {
      Image(systemName: "checkmark.circle")
        .font(Typo.section)
        .foregroundStyle(Tone.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
    .accessibilityElement(children: .combine)
  }
}
