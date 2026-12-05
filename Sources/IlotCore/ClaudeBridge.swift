import Foundation

public enum ClaudeBridge {
  /// Sans prompt : `claude -p` le lit sur son entrée standard. Il n’apparaît ainsi ni dans la liste des processus
  /// ni dans la limite de taille des arguments.
  public static let arguments = ["-p", "--model", "haiku", "--output-format", "json", "--tools", "",
                                 "--no-session-persistence", "--setting-sources", "", "--strict-mcp-config"]

  public static func prompt(project: String, digest: TranscriptDigest, lastAssistant: String?) -> String {
    let prompts = digest.recentPrompts.map { "- " + ContextBrief.clip($0, 400) }.joined(separator: "\n")
    let answer = lastAssistant ?? digest.lastAssistantText ?? "aucune"
    return """
      Tu résumes l'état d'une session de travail avec un agent de code, pour la personne qui la reprend après une pause.
      Projet : \(project)
      Première demande : \(ContextBrief.clip(digest.firstPrompt ?? "inconnue", 600))
      Dernières demandes :
      \(prompts.isEmpty ? "- aucune" : prompts)
      Dernière réponse de l'agent : \(ContextBrief.clip(answer, 1500))

      Réponds uniquement avec un objet JSON, sans texte autour, avec exactement ces clés :
      {"objectif": "...", "fait": "...", "prochain_geste": "..."}
      Chaque valeur : une phrase en français, 120 caractères maximum, concrète, à la deuxième personne du singulier.
      """
  }

  public static func parse(stdout: Data) -> ContextBrief? {
    guard let root = try? JSONSerialization.jsonObject(with: stdout) as? [String: Any],
          root["is_error"] as? Bool != true,
          let result = root["result"] as? String,
          let open = result.firstIndex(of: "{"),
          let close = result.lastIndex(of: "}"),
          open < close,
          let inner = try? JSONSerialization.jsonObject(with: Data(result[open...close].utf8)) as? [String: Any],
          let objective = (inner["objectif"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          let done = (inner["fait"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          let next = (inner["prochain_geste"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          !objective.isEmpty, !done.isEmpty, !next.isEmpty
    else { return nil }
    return ContextBrief(
      objective: ContextBrief.clip(objective, 160), done: ContextBrief.clip(done, 160),
      nextMove: ContextBrief.clip(next, 160), isAI: true)
  }

  public static func locateExecutable(
    home: URL = FileManager.default.homeDirectoryForCurrentUser,
    systemCandidates: [String] = ["/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
  ) -> URL? {
    let candidates = [".local/bin/claude", ".claude/local/claude"].map { home.appendingPathComponent($0) }
      + systemCandidates.map { URL(fileURLWithPath: $0) }
    return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
  }

  /// PATH du processus enfant : les installations basées sur node (`#!/usr/bin/env node`) ont besoin de trouver `node`.
  static func childPath(executable: URL, existing: String?) -> String {
    var parts = [executable.deletingLastPathComponent().path, "/opt/homebrew/bin", "/usr/local/bin"]
    if let existing, !existing.isEmpty { parts.append(existing) }
    return parts.joined(separator: ":")
  }

  /// Référence partagée entre le travail bloquant, le délai et l'annulation.
  private final class ProcessBox: @unchecked Sendable {
    private let lock = NSLock()
    private let process: Process
    private var cancelled = false

    init(_ process: Process) { self.process = process }

    /// Vrai si le processus a été arrêté (délai dépassé ou annulation) : sa sortie, partielle, est ignorée.
    var wasStopped: Bool {
      lock.lock()
      defer { lock.unlock() }
      return cancelled
    }

    /// Dernier recours si SIGTERM est ignoré.
    func kill() {
      lock.lock()
      defer { lock.unlock() }
      if process.isRunning { Darwin.kill(process.processIdentifier, SIGKILL) }
    }

    /// Lance le processus, sauf si l'annulation est déjà arrivée.
    func start() -> Bool {
      lock.lock()
      defer { lock.unlock() }
      guard !cancelled else { return false }
      do { try process.run() } catch { return false }
      return true
    }

    func terminate() {
      lock.lock()
      defer { lock.unlock() }
      cancelled = true
      if process.isRunning { process.terminate() }
    }

    func waitUntilExit() { process.waitUntilExit() }
  }

  /// Lance `claude -p` hors du pool coopératif, le prompt sur l’entrée standard. Renvoie `nil` si le CLI échoue, dépasse `timeout`, est annulé
  /// ou répond autre chose que le JSON attendu.
  @concurrent
  public static func run(executable: URL, prompt: String, timeout: Duration = .seconds(30)) async -> ContextBrief? {
    guard case .output(let data) = await execute(executable: executable, prompt: prompt, timeout: timeout) else { return nil }
    return parse(stdout: data)
  }

  /// Appel texte générique, mêmes protections que `run` (sans outils, sans persistance, sans réglages ni serveurs
  /// MCP). Une seule tentative : en cas d’échec, la cause, jamais de relance.
  @concurrent
  public static func runText(executable: URL, prompt: String, timeout: Duration = .seconds(60)) async -> Result<String, BridgeFailure> {
    switch await execute(executable: executable, prompt: prompt, timeout: timeout) {
    case .output(let data): text(stdout: data)
    case .stopped: .failure(.timeout)
    case .notStarted: .failure(.failed)
    }
  }

  /// Le texte de la réponse, ou la cause de l’échec lue dans la sortie JSON de `claude -p`.
  public static func text(stdout: Data) -> Result<String, BridgeFailure> {
    guard let root = try? JSONSerialization.jsonObject(with: stdout) as? [String: Any] else { return .failure(.failed) }
    let result = root["result"] as? String
    if root["is_error"] as? Bool == true {
      let message = (result ?? "").lowercased()
      if message.contains("limit") { return .failure(.limit) }
      if ["auth", "login", "log in", "api key", "401"].contains(where: message.contains) { return .failure(.auth) }
      return .failure(.failed)
    }
    guard let result, !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .failure(.unusable) }
    return .success(result)
  }

  enum Execution {
    case output(Data)
    /// Arrêté : délai dépassé ou annulation.
    case stopped
    case notStarted
  }

  @concurrent
  static func execute(executable: URL, prompt: String, timeout: Duration) async -> Execution {
    let process = Process()
    process.executableURL = executable
    process.arguments = arguments
    var environment = ProcessInfo.processInfo.environment
    environment["ILOT_BRIDGE"] = "1"
    environment["PATH"] = childPath(executable: executable, existing: environment["PATH"])
    process.environment = environment
    process.currentDirectoryURL = FileManager.default.temporaryDirectory
    // Sortie dans un fichier : un petit-fils qui garderait un tube ouvert ne bloquerait pas la lecture après un arrêt forcé.
    let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-bridge-" + UUID().uuidString)
    guard FileManager.default.createFile(atPath: outputURL.path, contents: nil) else { return .notStarted }
    defer { try? FileManager.default.removeItem(at: outputURL) }
    guard let output = try? FileHandle(forWritingTo: outputURL) else { return .notStarted }
    // Le prompt, écrit en entier et fermé avant le lancement, est l’entrée standard : un fichier plutôt qu’un tube,
    // pour ne jamais bloquer sur un enfant qui ne lirait pas tout. Lisible par toi seul.
    let inputURL = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-prompt-" + UUID().uuidString)
    guard FileManager.default.createFile(atPath: inputURL.path, contents: Data(prompt.utf8),
                                         attributes: [.posixPermissions: 0o600]),
          let input = try? FileHandle(forReadingFrom: inputURL)
    else {
      try? output.close()
      try? FileManager.default.removeItem(at: inputURL)
      return .notStarted
    }
    defer {
      try? input.close()
      try? FileManager.default.removeItem(at: inputURL)
    }
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    process.standardInput = input

    let box = ProcessBox(process)
    let seconds = Double(timeout.components.seconds) + Double(timeout.components.attoseconds) / 1e18
    let exited: Bool = await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .utility).async {
          guard box.start() else {
            try? output.close()
            continuation.resume(returning: false)
            return
          }
          let watchdog = DispatchWorkItem {
            box.terminate()
            DispatchQueue.global().asyncAfter(deadline: .now() + 2) { box.kill() }
          }
          DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: watchdog)
          box.waitUntilExit()
          watchdog.cancel()
          try? output.close()
          continuation.resume(returning: true)
        }
      }
    } onCancel: {
      box.terminate()
      DispatchQueue.global().asyncAfter(deadline: .now() + 2) { box.kill() }
    }
    if box.wasStopped { return .stopped }
    guard exited, let data = try? Data(contentsOf: outputURL) else { return .notStarted }
    return .output(data)
  }
}

/// Pourquoi l’IA n’a pas répondu, dit simplement.
public enum BridgeFailure: Error, Equatable, Sendable {
  /// `claude` introuvable sur ce Mac.
  case missingCLI
  /// Pas de réponse dans le délai.
  case timeout
  /// Limite d’usage atteinte.
  case limit
  /// Claude Code n’est pas connecté.
  case auth
  /// Réponse reçue mais illisible.
  case unusable
  /// Toute autre erreur.
  case failed

  public var message: String {
    switch self {
    case .missingCLI: "Claude Code est introuvable sur ce Mac : installe-le pour utiliser l’IA."
    case .timeout: "Pas de réponse en 60\u{202F}s. Réessaie quand tu veux."
    case .limit: "Ta limite d’usage est atteinte : l’IA reviendra avec elle."
    case .auth: "Claude Code n’est pas connecté : lance « claude » une fois dans un terminal pour te reconnecter."
    case .unusable: "La réponse n’a pas pu être lue. Réessaie quand tu veux."
    case .failed: "Claude Code n’a pas pu répondre. Réessaie quand tu veux."
    }
  }
}
