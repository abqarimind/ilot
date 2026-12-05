import Foundation
import IlotCore
import os

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "spool")

/// Le spool des hooks : surveillance du fichier, lecture des nouvelles lignes, vidage au-delà de 5 Mo.
final class SpoolWatcher {
  /// Appelé sur l’acteur principal quand le fichier change.
  var onChange: (() -> Void)?

  private var reader: SpoolReader
  private var source: DispatchSourceFileSystemObject?
  private var failureLogged = false
  private var lastCompaction: Date?

  private static let compactionInterval: TimeInterval = 3600
  private static let compactionThreshold = 5_000_000

  init(url: URL) {
    // Au lancement, on ne relit que les 2 derniers Mo : inutile de rejouer des semaines d'historique.
    reader = SpoolReader(url: url, tailWindow: 2_000_000)
  }

  func readNew() -> [HookEvent] {
    reader.readNew()
  }

  /// Filet de sécurité : si la surveillance a sauté, on la relance.
  func ensureWatching() {
    if source == nil { watch() }
  }

  /// Le spool ne sert qu'à reconstruire l'état récent : au-delà de 5 Mo, on le vide après l'avoir lu (`drain`).
  /// Sous le verrou du script de hook (même fichier `.lock`, même `flock`) : aucune ligne ne peut arriver
  /// entre la lecture et la troncature. Troncature en place : même inode, la surveillance reste valide.
  func compactIfDue(drain: () -> Void) {
    guard lastCompaction.map({ Date().timeIntervalSince($0) >= Self.compactionInterval }) ?? true else { return }
    let url = reader.url
    let lockPath = url.deletingLastPathComponent().appendingPathComponent(".lock").path
    let lock = open(lockPath, O_RDWR | O_CREAT | O_EXLOCK | O_NONBLOCK, 0o644)
    guard lock >= 0 else {
      let code = errno
      // Un hook écrit en ce moment : on réessaiera à la prochaine seconde.
      if code != EWOULDBLOCK {
        log.error("Verrou du spool indisponible : \(String(cString: strerror(code)), privacy: .public)")
      }
      return
    }
    defer { close(lock) }
    lastCompaction = Date()
    drain()
    let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
    let size = (attributes?[.size] as? NSNumber)?.intValue ?? 0
    guard size > Self.compactionThreshold else { return }
    if truncate(url.path, 0) != 0 {
      let code = errno
      log.error("Troncature du spool impossible : \(String(cString: strerror(code)), privacy: .public)")
    }
  }

  private func watch() {
    source?.cancel()
    source = nil
    let url = reader.url
    let files = FileManager.default
    try? files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    if !files.fileExists(atPath: url.path) { files.createFile(atPath: url.path, contents: nil) }
    let descriptor = open(url.path, O_EVTONLY)
    guard descriptor >= 0 else {
      let code = errno
      if !failureLogged {
        failureLogged = true
        log.error("Surveillance du spool impossible, open(O_EVTONLY) : \(String(cString: strerror(code)), privacy: .public)")
      }
      return
    }
    failureLogged = false
    let source = DispatchSource.makeFileSystemObjectSource(
      fileDescriptor: descriptor, eventMask: [.write, .extend, .delete, .rename], queue: .main)
    source.setEventHandler { [weak self] in
      MainActor.assumeIsolated {
        guard let self, let source = self.source else { return }
        // Fichier supprimé ou déplacé : on surveille de nouveau le chemin (recréé au besoin).
        if !source.data.isDisjoint(with: [.delete, .rename]) { self.watch() }
        self.onChange?()
      }
    }
    source.setCancelHandler { close(descriptor) }
    source.resume()
    self.source = source
  }
}
