import IlotCore
import SwiftUI

/// L’écran d’installation d’un paquet, en feuille sur l’Atelier. Il répond à une question : « Qu’est-ce que ce paquet
/// change chez moi, et puis-je lui faire confiance ? » Tout est calculé par `PackageInstallScreen` ; la feuille montre
/// et transmet le geste. Pas d’ambre : rien ici ne t’attend.
struct PackageInstallSheet: View {
  let state: AtelierState
  let request: PackageRequest
  /// Les skills à code dont la case « Copier aussi le code » est cochée (noms de dossier).
  @State private var approved: Set<String> = []

  /// La demande à jour (une installation refusée y ajoute sa phrase), celle de l’ouverture à défaut.
  private var current: PackageRequest {
    state.packageInstall.flatMap { $0.id == request.id ? $0 : nil } ?? request
  }

  var body: some View {
    switch current.content {
    case .ready(let package, let origin):
      review(state.packageScreen(package, origin: origin, plan: current.plan))
    case .failed(let message):
      PackageOpenFailure(file: current.file, message: message) { state.actions?.cancelPackage() }
    }
  }

  private func review(_ screen: PackageInstallScreen) -> some View {
    VStack(spacing: 0) {
      FittedScroll(maxHeight: 520) {
        VStack(alignment: .leading, spacing: Space.xl) {
          PackageHeader(screen: screen)
          if let text = screen.upToDateText {
            PackageUpToDate(text: text)
          } else {
            if screen.mode == .update {
              PackageChanges(screen: screen, approved: approved) { state.actions?.showComparison($0) }
            }
            if !screen.signals.isEmpty { PackageSignals(sentences: screen.signals) }
            PackageBrings(screen: screen, approved: $approved)
            PackageConnectors(connectors: screen.connectors)
          }
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      Divider()
      footer(screen)
    }
    .frame(width: 560)
  }

  /// La phrase qui empêche d’aller plus loin : une installation impossible, ou une mise à jour refusée.
  private func problem(_ screen: PackageInstallScreen) -> String? {
    if let problem = current.problem { return problem }
    if case .refused(let text) = screen.mode { return text }
    return nil
  }

  private func refused(_ screen: PackageInstallScreen) -> Bool {
    if case .refused = screen.mode { true } else { false }
  }

  private func footer(_ screen: PackageInstallScreen) -> some View {
    VStack(alignment: .leading, spacing: Space.m) {
      if let problem = problem(screen) {
        Label(problem, systemImage: "exclamationmark.triangle.fill")
          .font(Typo.secondary)
          .foregroundStyle(Signal.error)
          .fixedSize(horizontal: false, vertical: true)
      }
      HStack(spacing: Space.s) {
        if screen.mode == .upToDate {
          Spacer(minLength: Space.m)
          Button(PackageText.close) { state.actions?.cancelPackage() }
            .keyboardShortcut(.defaultAction)
        } else {
          Text(screen.mode == .update ? PackageInstallScreen.updateNote(approvedCode: !approved.isEmpty)
            : PackageInstallScreen.note(approvedCode: !approved.isEmpty))
            .font(Typo.legend)
            .foregroundStyle(Tone.secondary)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: Space.m)
          Button(PackageText.cancel) { state.actions?.cancelPackage() }
            .keyboardShortcut(.cancelAction)
          Button(screen.action) { state.actions?.installPackage(approvedCodeSkills: approved) }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(current.taken || refused(screen))
        }
      }
    }
    .padding(.horizontal, Space.xl)
    .padding(.vertical, Space.l)
  }
}

/// Symbole, titre, description, puis la ligne discrète « auteurs · version · licence · provenance ».
private struct PackageHeader: View {
  let screen: PackageInstallScreen

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
      Image(systemName: "shippingbox")
        .font(Typo.signature)
        .foregroundStyle(Tone.secondary)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(screen.title)
          .font(Typo.signature)
          .foregroundStyle(Tone.primary)
          .accessibilityAddTraits(.isHeader)
        if let version = screen.versionLine {
          Text(version)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .monospacedDigit()
        }
        if let description = screen.description {
          Text(description)
            .font(Typo.body)
            .foregroundStyle(Tone.primary)
        }
        if let byline = screen.byline {
          Text(byline)
            .font(Typo.legend)
            .foregroundStyle(Tone.secondary)
            .padding(.top, Space.xs)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
  }
}

/// Le seul encadré de l’écran : les faits qui méritent ton attention, le plus grave d’abord. Neutre, sans ambre.
private struct PackageSignals: View {
  let sentences: [String]

  var body: some View {
    VStack(alignment: .leading, spacing: Space.s) {
      Label(PackageText.attention, systemImage: "eye")
        .font(Typo.section)
        .foregroundStyle(Tone.primary)
        .accessibilityAddTraits(.isHeader)
      ForEach(sentences, id: \.self) { sentence in
        Text(sentence)
          .font(Typo.body)
          .foregroundStyle(Tone.primary)
          .fixedSize(horizontal: false, vertical: true)
      }
      Text(PackageText.factsNote)
        .font(Typo.legend)
        .foregroundStyle(Tone.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, Space.xs)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
    .accessibilityElement(children: .contain)
  }
}

/// L’archive refusée : la raison, et un seul bouton « Fermer ».
struct PackageOpenFailure: View {
  let file: String
  let message: String
  let close: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: Space.xl) {
      HStack(alignment: .firstTextBaseline, spacing: Space.m) {
        Image(systemName: "exclamationmark.triangle.fill")
          .font(Typo.section)
          .foregroundStyle(Signal.error)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: Space.s) {
          Text(PackageText.openFailed)
            .font(Typo.section)
            .foregroundStyle(Tone.primary)
            .accessibilityAddTraits(.isHeader)
          Text(file)
            .font(Typo.mono)
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
          Text(message)
            .font(Typo.body)
            .foregroundStyle(Tone.primary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .accessibilityElement(children: .combine)
      HStack {
        Spacer()
        Button(PackageText.close, action: close)
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(Space.xl)
    .frame(width: 440)
  }
}

/// Un défilement qui prend la hauteur de son contenu, jusqu’à `maxHeight` : la feuille d’un petit paquet reste courte.
struct FittedScroll<Content: View>: View {
  let maxHeight: CGFloat
  @ViewBuilder var content: Content
  @State private var height: CGFloat = 0

  var body: some View {
    ScrollView(.vertical) {
      content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
    }
    .scrollBounceBehavior(.basedOnSize)
    // Un paquet chargé déborde : la barre de défilement le dit, même réglée « pendant le défilement ».
    .scrollIndicators(.visible)
    .frame(height: min(max(height, 1), maxHeight))
  }
}
