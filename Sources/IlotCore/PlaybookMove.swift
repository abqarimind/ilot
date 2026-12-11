import Foundation

public enum PlaybookMoveError: Error, Equatable {
  /// L’ancien dossier n’existe pas.
  case nothingToMove
  case copyFailed(String)
  /// Ces playbooks ne se relisent pas à l’identique dans la base : l’ancien dossier reste en place.
  case mismatch([String])
  case renameFailed
}

/// Ce qu’a fait le déménagement.
public struct PlaybookMoveReport: Equatable, Sendable {
  /// Ce qui est maintenant dans la base : copié, ou déjà là à l’identique.
  public var moved: [String]
  /// Les noms déjà pris dans la base par un autre fichier : celui de la base gagne, l’ancien reste dans `aside`.
  public var kept: [String]
  /// Où est l’ancien dossier, renommé.
  public var aside: URL
}

/// Le déménagement des playbooks du dossier d’Îlot vers `<base>/playbooks/` : copie, vérification que chaque playbook se
/// relit à l’identique, puis l’ancien dossier est renommé `playbooks.avant-base`. Rien n’est jamais supprimé ni écrasé.
public enum PlaybookMove {
  public static let asideName = "playbooks.avant-base"
  public static let commitMessage = "Playbooks déménagés dans la base"

  /// Les noms de l’ancien dossier qui attendent le déménagement : visibles, pas déjà à l’identique dans la base, et pas
  /// un playbook de départ jamais modifié (la base l’a déjà, intégré).
  public static func pending(from old: URL, to base: CompanyBase) -> [String] {
    entries(in: old).filter { name in
      let source = old.appendingPathComponent(name)
      return !identical(source, base.playbooks.appendingPathComponent(name)) && !isUntouchedDefault(source)
    }
  }

  private static func isUntouchedDefault(_ url: URL) -> Bool {
    guard let data = try? Data(contentsOf: url) else { return false }
    return Playbook.defaults.contains { url.lastPathComponent == $0.id + ".md" && Data($0.markdown.utf8) == data }
  }

  /// Déménage, sans commit. Lève une erreur avant tout renommage si une copie ou une relecture échoue.
  public static func move(from old: URL, to base: CompanyBase) throws(PlaybookMoveError) -> PlaybookMoveReport {
    let manager = FileManager.default
    var isFolder: ObjCBool = false
    guard manager.fileExists(atPath: old.path, isDirectory: &isFolder), isFolder.boolValue else { throw .nothingToMove }
    var moved: [String] = []
    var copied: [String] = []
    var kept: [String] = []
    do {
      try manager.createDirectory(at: base.playbooks, withIntermediateDirectories: true)
    } catch {
      throw .copyFailed("playbooks")
    }
    for name in entries(in: old) {
      let source = old.appendingPathComponent(name)
      let destination = base.playbooks.appendingPathComponent(name)
      if (try? manager.attributesOfItem(atPath: destination.path)) != nil {
        if identical(source, destination) { moved.append(name) } else { kept.append(name) }
        continue
      }
      do {
        try manager.copyItem(at: source, to: destination)
      } catch {
        throw .copyFailed(name)
      }
      moved.append(name)
      copied.append(name)
    }
    let wrong = mismatches(copied, old: old, new: base.playbooks)
    guard wrong.isEmpty else { throw .mismatch(wrong) }
    let aside = freeAside(next: old)
    do {
      try manager.moveItem(at: old, to: aside)
    } catch {
      throw .renameFailed
    }
    return PlaybookMoveReport(moved: moved, kept: kept, aside: aside)
  }

  /// Déménage puis commite ce qui est arrivé dans la base.
  public static func run(from old: URL, to base: CompanyBase,
                         git: BaseGit) throws(PlaybookMoveError) -> (PlaybookMoveReport, BaseWriteOutcome) {
    let report = try move(from: old, to: base)
    let outcome = base.commit(report.moved.map { "playbooks/" + $0 }, message: commitMessage, git: git)
    return (report, outcome)
  }

  /// Les noms dont le playbook ne se relit pas pareil dans `new` (lu par `PlaybookLibrary`, comme l’Atelier le lira).
  /// Un fichier qui n’est pas un playbook n’est pas comparé.
  static func mismatches(_ names: [String], old: URL, new: URL) -> [String] {
    guard !names.isEmpty else { return [] }
    let before = Dictionary(PlaybookLibrary(directory: old).load().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    let after = Dictionary(PlaybookLibrary(directory: new).load().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    return names.filter { name in
      let id = name.hasSuffix(".md") ? String(name.dropLast(3)) : PlaybookPackage.id(of: old.appendingPathComponent(name))
      guard let playbook = before[id], !Playbook.defaults.contains(playbook) else { return false }
      return after[id] != playbook
    }
  }

  /// Les entrées visibles du dossier, par nom.
  private static func entries(in folder: URL) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
  }

  /// Deux fichiers ordinaires au contenu identique (un dossier n’est jamais tenu pour identique).
  private static func identical(_ a: URL, _ b: URL) -> Bool {
    let manager = FileManager.default
    let regular = { (url: URL) in (try? manager.attributesOfItem(atPath: url.path))?[.type] as? FileAttributeType == .typeRegular }
    guard regular(a), regular(b) else { return false }
    return manager.contentsEqual(atPath: a.path, andPath: b.path)
  }

  /// `playbooks.avant-base`, ou `playbooks.avant-base 2`… si un ancien déménagement est déjà là.
  private static func freeAside(next old: URL) -> URL {
    let parent = old.deletingLastPathComponent()
    var candidate = parent.appendingPathComponent(asideName, isDirectory: true)
    var number = 2
    while (try? FileManager.default.attributesOfItem(atPath: candidate.path)) != nil {
      candidate = parent.appendingPathComponent("\(asideName) \(number)", isDirectory: true)
      number += 1
    }
    return candidate
  }
}
