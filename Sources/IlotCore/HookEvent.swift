import Foundation

public struct HookEvent: Equatable, Sendable {
  public enum Kind: String, Sendable {
    case userPromptSubmit = "UserPromptSubmit"
    case stop = "Stop"
    /// Remplace `Stop` quand le tour finit sur une erreur d’API : `rate_limit` ouvre une limite d’usage, toute autre
    /// erreur finit le tour comme un `Stop`.
    case stopFailure = "StopFailure"
    case notification = "Notification"
    case permissionRequest = "PermissionRequest"
    case postToolUse = "PostToolUse"
    case sessionEnd = "SessionEnd"
  }

  public var kind: Kind
  public var sessionID: String
  public var cwd: String
  public var transcriptPath: String?
  public var at: Date
  public var prompt: String?
  public var lastAssistantMessage: String?
  public var notificationType: String?
  public var sessionTitle: String?
  public var hasBackgroundWork: Bool
  /// Présent quand l'évènement vient d'un sous-agent.
  public var agentID: String?
  public var toolName: String?
  /// `StopFailure` : type d’erreur (`rate_limit`, …).
  public var error: String?
  /// `StopFailure` : détails de l’erreur, aplatis en texte s’ils arrivent structurés.
  public var errorDetails: String?

  /// Le tour s’est arrêté sur une limite d’usage.
  public var isRateLimit: Bool { kind == .stopFailure && error == "rate_limit" }

  public init(
    kind: Kind, sessionID: String, cwd: String = "", transcriptPath: String? = nil, at: Date,
    prompt: String? = nil, lastAssistantMessage: String? = nil, notificationType: String? = nil,
    sessionTitle: String? = nil, hasBackgroundWork: Bool = false,
    agentID: String? = nil, toolName: String? = nil, error: String? = nil, errorDetails: String? = nil
  ) {
    self.kind = kind
    self.sessionID = sessionID
    self.cwd = cwd
    self.transcriptPath = transcriptPath
    self.at = at
    self.prompt = prompt
    self.lastAssistantMessage = lastAssistantMessage
    self.notificationType = notificationType
    self.sessionTitle = sessionTitle
    self.hasBackgroundWork = hasBackgroundWork
    self.agentID = agentID
    self.toolName = toolName
    self.error = error
    self.errorDetails = errorDetails
  }

  public static func parse(line: String) -> HookEvent? {
    guard let data = line.data(using: .utf8),
          let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let ts = root["ts"] as? Double,
          let payload = root["payload"] as? [String: Any],
          let name = payload["hook_event_name"] as? String,
          let kind = Kind(rawValue: name),
          let sessionID = payload["session_id"] as? String
    else { return nil }
    let tasks = payload["background_tasks"] as? [Any] ?? []
    let crons = payload["session_crons"] as? [Any] ?? []
    return HookEvent(
      kind: kind,
      sessionID: sessionID,
      cwd: payload["cwd"] as? String ?? "",
      transcriptPath: payload["transcript_path"] as? String,
      at: Date(timeIntervalSince1970: ts),
      prompt: payload["prompt"] as? String,
      lastAssistantMessage: payload["last_assistant_message"] as? String,
      notificationType: payload["notification_type"] as? String,
      sessionTitle: payload["session_title"] as? String,
      hasBackgroundWork: !tasks.isEmpty || !crons.isEmpty,
      agentID: payload["agent_id"] as? String,
      toolName: payload["tool_name"] as? String,
      error: payload["error"] as? String,
      errorDetails: text(payload["error_details"])
    )
  }

  /// Texte d’un champ libre : tel quel s’il est une chaîne, sinon son JSON compact.
  private static func text(_ value: Any?) -> String? {
    guard let value, !(value is NSNull) else { return nil }
    if let string = value as? String { return string }
    guard JSONSerialization.isValidJSONObject(value),
          let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .withoutEscapingSlashes])
    else { return "\(value)" }
    return String(decoding: data, as: UTF8.self)
  }
}
