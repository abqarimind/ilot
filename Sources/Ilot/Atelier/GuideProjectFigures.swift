import IlotCore
import SwiftUI

// Les schémas du guide « Suivre un projet » : l’anneau, la porte, la détection de l’étape.

/// L’anneau d’un projet, à la taille de la vue Cycles, et sa légende.
struct RingFigure: View {
  var body: some View {
    HStack(spacing: Space.xxl) {
      CycleRing(playbook: GuideSamples.playbook, step: GuideSamples.gateStage.id, cycle: GuideSamples.cycle)
      VStack(alignment: .leading, spacing: Space.s) {
        LegendSwatch(color: Tone.work, text: GuideText.ringDone)
        LegendSwatch(color: Tone.primary, text: GuideText.ringCurrent)
        LegendSwatch(color: Tone.track, text: GuideText.ringNext)
      }
    }
  }
}

/// La prochaine porte, telle que la fiche d’un projet la montre (`GateSummary`), boutons inertes.
struct GateFigure: View {
  var body: some View {
    GateSummary(playbook: GuideSamples.playbook, stage: GuideSamples.gateStage, cycle: GuideSamples.cycle) {
      EmptyView()
    } actions: {
      Button {} label: {
        Label("Copier le prompt", systemImage: "doc.on.doc")
      }
      .buttonStyle(.borderedProminent)
      .focusable(false)
      Button(PlaybookText.gatePassed) {}
        .buttonStyle(.bordered)
        .focusable(false)
    }
    .padding(.horizontal, Space.xs)
  }
}

/// Le dossier d’un projet, ses fichiers, et l’étape qu’Îlot en déduit.
struct DetectionFigure: View {
  var body: some View {
    let files = GuideSamples.detectionFiles
    let folders = Array(Set(files.compactMap(\.folder))).sorted()
    let proposed = GuideSamples.proposedStage
    HStack(spacing: Space.l) {
      VStack(alignment: .leading, spacing: Space.xs) {
        row(GuideSamples.projectFolder, symbol: "folder", indent: 0)
        ForEach(folders, id: \.self) { folder in
          row(folder, symbol: "folder", indent: 1)
          ForEach(files.filter { $0.folder == folder }, id: \.name) { file in
            fileRow(file, indent: 2)
          }
        }
        ForEach(files.filter { $0.folder == nil }, id: \.name) { file in
          fileRow(file, indent: 1)
        }
      }
      .padding(Space.m)
      .frame(maxWidth: 300, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: Radius.row + 2, style: .continuous).fill(Tone.panel))
      Image(systemName: "arrow.right")
        .foregroundStyle(Tone.secondary)
      VStack(spacing: Space.s) {
        CycleRing(playbook: GuideSamples.playbook, step: proposed.id, cycle: 1, size: 44, lineWidth: 5)
        // Comme dans la fiche : l’étape devinée porte « proposé » tant que tu ne l’as pas choisie.
        HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
          Text(proposed.title)
            .font(Typo.section)
          ProposedTag()
        }
      }
    }
  }

  private func row(_ name: String, symbol: String, indent: Int) -> some View {
    Label(name, systemImage: symbol)
      .font(Typo.label)
      .padding(.leading, CGFloat(indent) * Space.l)
  }

  private func fileRow(_ file: GuideSamples.File, indent: Int) -> some View {
    HStack(spacing: Space.s) {
      Label(file.name, systemImage: "doc.text")
        .font(Typo.mono)
      Spacer(minLength: Space.s)
      if let stage = GuideSamples.stage(proving: file) {
        Label(stage.title, systemImage: "checkmark")
          .font(Typo.legend)
          .foregroundStyle(Tone.secondary)
      }
    }
    .padding(.leading, CGFloat(indent) * Space.l)
  }
}
