import Foundation
import IlotCore
import Observation

/// Résumés des sessions qui attendent : heuristique tout de suite, lecture du transcript hors de l’acteur principal,
/// synthèse IA seulement quand on regarde. Un seul appel au pont à la fois, pour toute l’app.
@Observable final class BriefCenter {
  private(set) var briefs: [String: ContextBrief] = [:]

  @ObservationIgnored private var briefStamp: [String: Date] = [:]
  @ObservationIgnored private var digestTasks: [String: (stamp: Date, task: Task<Void, Never>)] = [:]
  @ObservationIgnored private var digests: [String: (stamp: Date, digest: TranscriptDigest)] = [:]
  @ObservationIgnored private var bridge: (id: String, stamp: Date, token: UUID, task: Task<Void, Never>)?
  /// Attente (début) pour laquelle le pont a déjà échoué : on ne relance pas `claude` à chaque survol.
  @ObservationIgnored private var bridgeFailed: [String: Date] = [:]

  func brief(for session: Session) -> ContextBrief? {
    briefs[session.id]
  }

  /// Oublie tout ce qui concerne les sessions sorties du tableau.
  func forget(where gone: (String) -> Bool) {
    if briefs.keys.contains(where: gone) { briefs = briefs.filter { !gone($0.key) } }
    briefStamp = briefStamp.filter { !gone($0.key) }
    for (id, entry) in digestTasks where gone(id) { entry.task.cancel() }
    digestTasks = digestTasks.filter { !gone($0.key) }
    digests = digests.filter { !gone($0.key) }
    bridgeFailed = bridgeFailed.filter { !gone($0.key) }
    if let running = bridge, gone(running.id) {
      running.task.cancel()
      bridge = nil
    }
  }

  /// Un appel au pont ne vaut que pour l’attente qu’il résume : tout autre est arrêté.
  func keepBridge(for focus: Session?) {
    if let running = bridge, running.id != focus?.id || running.stamp != focus?.since {
      running.task.cancel()
      bridge = nil
    }
  }

  /// Résumé heuristique tout de suite, puis lecture du transcript (hors de l'acteur principal). La synthèse IA
  /// attend qu'on regarde : voir `requestAI`.
  func ensure(for session: Session) {
    let stamp = session.since
    guard briefStamp[session.id] != stamp else { return }
    briefStamp[session.id] = stamp
    briefs[session.id] = .heuristic(session: session, digest: nil)
    digestTasks[session.id]?.task.cancel()
    let id = session.id
    let task = Task { [weak self] in
      let digest = await BriefCenter.loadDigest(path: session.transcriptPath)
      guard let self, !Task.isCancelled, self.briefStamp[id] == stamp else { return }
      self.digests[id] = (stamp, digest)
      self.digestTasks[id] = nil
      if self.briefs[id]?.isAI != true { self.briefs[id] = .heuristic(session: session, digest: digest) }
    }
    digestTasks[id] = (stamp, task)
  }

  /// Lance la synthèse IA de la session, si elle n'est pas déjà faite ni en cours.
  func requestAI(for session: Session) {
    ensure(for: session)
    let id = session.id
    let stamp = session.since
    guard briefs[id]?.isAI != true, bridgeFailed[id] != stamp else { return }
    if let running = bridge {
      if running.id == id, running.stamp == stamp { return }
      running.task.cancel()
      bridge = nil
    }
    guard let executable = ClaudeBridge.locateExecutable() else { return }
    let cached = digests[id].flatMap { $0.stamp == stamp ? $0.digest : nil }
    let token = UUID()
    let task = Task { [weak self] in
      let digest: TranscriptDigest
      if let cached {
        digest = cached
      } else {
        digest = await BriefCenter.loadDigest(path: session.transcriptPath)
      }
      guard !Task.isCancelled else { return }
      let prompt = ClaudeBridge.prompt(project: session.projectName, digest: digest, lastAssistant: session.lastAssistantMessage)
      // L'annulation de cette tâche arrête le processus `claude` : le pont la transforme en arrêt.
      let brief = await ClaudeBridge.run(executable: executable, prompt: prompt)
      guard let self else { return }
      if self.bridge?.token == token { self.bridge = nil }
      guard !Task.isCancelled, self.briefStamp[id] == stamp else { return }
      guard let brief else {
        self.bridgeFailed[id] = stamp
        return
      }
      self.briefs[id] = brief
    }
    bridge = (id, stamp, token, task)
  }

  @concurrent
  private static func loadDigest(path: String?) async -> TranscriptDigest {
    guard let path else { return TranscriptDigest() }
    return Transcript.digest(fileAt: URL(fileURLWithPath: path))
  }
}
