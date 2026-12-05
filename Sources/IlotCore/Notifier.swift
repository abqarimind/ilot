import Foundation

/// Notification système. Injectée dans l’app : les tests et l’essai de fumée utilisent une fausse.
public protocol UserNotifier: Sendable {
  func notify(title: String, body: String)
}

/// Notification par `osascript -e 'display notification …'` : aucune autorisation de notifications à demander.
public struct OsascriptNotifier: UserNotifier {
  public typealias Launcher = @Sendable (_ executable: URL, _ arguments: [String]) -> Void

  private let launch: Launcher

  public init(launch: @escaping Launcher = OsascriptNotifier.spawn) {
    self.launch = launch
  }

  public func notify(title: String, body: String) {
    launch(URL(fileURLWithPath: "/usr/bin/osascript"), Self.arguments(title: title, body: body))
  }

  public static func arguments(title: String, body: String) -> [String] {
    ["-e", "display notification \(quoted(body)) with title \(quoted(title))"]
  }

  /// Chaîne AppleScript : barres obliques inverses et guillemets échappés, retours à la ligne aplatis.
  static func quoted(_ text: String) -> String {
    let flat = text.split(whereSeparator: \.isNewline).joined(separator: " ")
    return "\"" + flat.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
  }

  /// Lance le processus sans l’attendre ; un échec est silencieux (la notification n’est qu’un appoint).
  public static let spawn: Launcher = { executable, arguments in
    let process = Process()
    process.executableURL = executable
    process.arguments = arguments
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try? process.run()
  }
}
