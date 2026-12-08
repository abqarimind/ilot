import Foundation

/// Lance un programme (`git`, `xcode-select`) sans shell, sans entrée, sans question, et attend sa fin, au plus
/// `timeout` secondes. Bloque : jamais sur l’acteur principal.
enum GitProcess {
  struct Result: Sendable {
    var status: Int32
    var output: String
    var error: String
  }

  /// Variables héritées qui détourneraient `git` vers un autre dépôt : retirées.
  static let strippedVariables = ["GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_OBJECT_DIRECTORY",
                                  "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_NAMESPACE", "GIT_COMMON_DIR"]

  /// Ni terminal, ni éditeur, ni demande de mot de passe.
  static let quietVariables = ["GIT_TERMINAL_PROMPT": "0", "GIT_EDITOR": "true", "GIT_SEQUENCE_EDITOR": "true",
                               "GIT_ASKPASS": "", "SSH_ASKPASS": "", "GIT_OPTIONAL_LOCKS": "0", "GIT_PAGER": "cat"]

  static func environment(adding extra: [String: String]) -> [String: String] {
    var environment = ProcessInfo.processInfo.environment
    for name in strippedVariables { environment[name] = nil }
    environment.merge(quietVariables) { $1 }
    environment.merge(extra) { $1 }
    return environment
  }

  /// `nil` si le programme n’a pas pu être lancé.
  static func run(_ executable: URL, _ arguments: [String], in folder: URL, environment extra: [String: String],
                  timeout: TimeInterval = 30) -> Result? {
    let process = Process()
    process.executableURL = executable
    process.arguments = arguments
    process.environment = environment(adding: extra)
    if FileManager.default.fileExists(atPath: folder.path) { process.currentDirectoryURL = folder }
    process.standardInput = FileHandle.nullDevice
    let output = Pipe()
    let error = Pipe()
    process.standardOutput = output
    process.standardError = error
    do {
      try process.run()
    } catch {
      return nil
    }
    // Les deux sorties se lisent en même temps (une sortie pleine bloquerait l’autre), sur de vrais fils : les files
    // de GCD partagent leurs fils avec les tâches Swift, qui peuvent toutes être en train d’attendre.
    let errors = ErrorBox()
    let errorRead = DispatchSemaphore(value: 0)
    Thread {
      errors.data = error.fileHandleForReading.readDataToEndOfFile()
      errorRead.signal()
    }.start()
    let finished = DispatchSemaphore(value: 0)
    Thread {
      if finished.wait(timeout: .now() + timeout) == .timedOut, process.isRunning { process.terminate() }
    }.start()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    finished.signal()
    errorRead.wait()
    return Result(status: process.terminationStatus, output: String(decoding: data, as: UTF8.self),
                  error: String(decoding: errors.data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
  }

  /// La sortie d’erreur, lue sur un autre fil puis relue après son signal.
  private final class ErrorBox: @unchecked Sendable {
    var data = Data()
  }
}
