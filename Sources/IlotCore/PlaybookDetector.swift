import Foundation

/// Devine le playbook et l’étape d’un projet d’après les fichiers de son dossier : l’étape en cours suit la dernière
/// étape dont l’artefact existe. Une proposition, affichée comme telle tant qu’elle n’est pas confirmée.
public enum PlaybookDetector {
  public struct Guess: Equatable, Sendable {
    public var playbook: String
    public var stage: String?

    public init(playbook: String, stage: String?) {
      self.playbook = playbook
      self.stage = stage
    }
  }

  /// Sous-dossiers où les artefacts sont souvent rangés.
  public static let folders = ["docs", "doc", "brand", "marque", "campaign", "campagne", "playbook"]
  /// Fichiers qui disent « c’est du code » quand aucun artefact n’existe encore.
  static let codeMarkers: Set<String> = [
    "package.swift", "package.json", "cargo.toml", "pyproject.toml", "go.mod", "gemfile", "pom.xml",
    "build.gradle", "requirements.txt", "src", "sources",
  ]

  public static func guess(files: Set<String>, playbooks: [Playbook]) -> Guess? {
    let present = Set(files.map { $0.lowercased() })
    var best: (playbook: Playbook, done: Int, last: Int)?
    for playbook in playbooks {
      let doneIndices = playbook.stages.indices.filter { index in
        playbook.stages[index].artifacts.contains { present.contains($0.lowercased()) }
      }
      guard let last = doneIndices.last else { continue }
      if best == nil || doneIndices.count > best!.done { best = (playbook, doneIndices.count, last) }
    }
    if let best {
      let next = min(best.last + 1, best.playbook.stages.count - 1)
      return Guess(playbook: best.playbook.id, stage: best.playbook.stages[next].id)
    }
    let isCode = !present.isDisjoint(with: codeMarkers) || present.contains { $0.hasSuffix(".xcodeproj") }
    if isCode, let development = playbooks.first(where: { $0.id == Playbook.development.id }) {
      return Guess(playbook: development.id, stage: nil)
    }
    return nil
  }

  /// Noms des fichiers et dossiers à la racine du projet et dans ses sous-dossiers usuels. Dossier illisible : vide.
  public static func files(in folder: URL) -> Set<String> {
    let manager = FileManager.default
    var names = Set((try? manager.contentsOfDirectory(atPath: folder.path)) ?? [])
    for sub in names.filter({ folders.contains($0.lowercased()) }) {
      names.formUnion((try? manager.contentsOfDirectory(atPath: folder.appendingPathComponent(sub).path)) ?? [])
    }
    return names
  }
}
