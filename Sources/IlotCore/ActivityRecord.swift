import Foundation

/// Un enregistrement du journal durable (`history/AAAA-MM-JJ.jsonl`), une ligne JSON compacte :
/// `{"ts":…,"k":…,"s":…,"cwd":…,"t":…,"a":…,"x":…}`. `s` vaut `""` pour un évènement de l’app sans session ;
/// les autres clés sont absentes quand elles sont vides.
public struct ActivityRecord: Equatable, Sendable {
  public enum Kind: String, Sendable, CaseIterable {
    // Côté hooks.
    /// Nouvelle demande (`t` : la demande, tronquée).
    case prompt
    /// Le tour est fini, la session t’attend (`t` : début de la dernière réponse).
    case stop
    /// Autorisation demandée (`x` : l’outil).
    case permission
    /// Question posée.
    case question
    /// Claude Code signale une session inactive : elle t’attend.
    case idle
    /// Limite d’usage atteinte (`t` : le message d’erreur ; `x` : heure de reprise, en secondes depuis 1970, si lisible).
    case limit
    /// Fin de la session.
    case end
    /// La session repart sans nouvelle demande : autorisation accordée, question répondue, reprise automatique.
    case work
    /// Fin de la limite d’usage (heure de reprise passée, relance par Claude Code, demande réussie) : la session,
    /// arrêtée par la limite, t’attend de nouveau. Horodaté à la fin de la limite.
    case reset
    // Côté app.
    /// App au premier plan, pendant une séance seulement (`a` : identifiant de bundle ; absent quand Îlot quitte).
    case front
    /// Début de séance (`x` : fin prévue, en secondes depuis 1970).
    case seanceStart
    /// Fin de séance (`x` : la cause, `fermer`, `delai`, `raccourci`, `atelier`, `nouvelle`).
    case seanceEnd
    /// « Reprendre » sur une session (`s`).
    case resume
    /// « Dans 10 min » sur une session (`s` ; `x` : fin du sommeil, en secondes depuis 1970).
    case snooze
    /// Le résumé d’une session a été ouvert (`s`).
    case look
    /// Le Mac ou ses écrans se mettent en veille, ou la session de l’utilisateur passe en arrière-plan : jusqu’au
    /// `wake` suivant, ce n’est ni du temps de séance, ni de la dérive.
    case sleep
    /// Fin de la veille (ou lancement de l’app : le Mac est éveillé).
    case wake
    /// Une décision à la porte d’une étape (`cwd` : racine du projet ; `t` : motif ; `x` : voir `GateRecord`).
    case gate

    /// Vient des hooks de Claude Code (sinon, de l’app).
    public var isHook: Bool {
      switch self {
      case .prompt, .stop, .permission, .question, .idle, .limit, .end, .work, .reset: true
      case .front, .seanceStart, .seanceEnd, .resume, .snooze, .look, .sleep, .wake, .gate: false
      }
    }
  }

  /// `ts`.
  public var at: Date
  /// `k`.
  public var kind: Kind
  /// `s` : identifiant de session Claude Code.
  public var session: String?
  /// `cwd` : dossier de la session.
  public var cwd: String?
  /// `t` : texte court.
  public var text: String?
  /// `a` : app (identifiant de bundle).
  public var app: String?
  /// `x` : complément, selon le type.
  public var extra: String?

  public init(at: Date, kind: Kind, session: String? = nil, cwd: String? = nil, text: String? = nil,
              app: String? = nil, extra: String? = nil) {
    self.at = at
    self.kind = kind
    self.session = session
    self.cwd = cwd
    self.text = text
    self.app = app
    self.extra = extra
  }

  /// Longueur maximale de `t`.
  public static let textLimit = 280

  /// Horodatage en secondes depuis 1970, à la milliseconde, indépendant de la locale.
  public static func timestamp(_ date: Date) -> String {
    String(format: "%.3f", date.timeIntervalSince1970)
  }

  public var jsonLine: String {
    var parts = ["\"ts\":" + Self.timestamp(at), "\"k\":" + Self.quoted(kind.rawValue), "\"s\":" + Self.quoted(session ?? "")]
    for (key, value) in [("cwd", cwd), ("t", text), ("a", app), ("x", extra)] {
      if let value, !value.isEmpty { parts.append("\"\(key)\":" + Self.quoted(value)) }
    }
    return "{" + parts.joined(separator: ",") + "}"
  }

  /// `nil` pour une ligne illisible ou d’un type inconnu (journal écrit par une version plus récente).
  public init?(jsonLine: String) {
    guard let object = try? JSONSerialization.jsonObject(with: Data(jsonLine.utf8)) as? [String: Any],
          let ts = object["ts"] as? Double,
          let raw = object["k"] as? String, let kind = Kind(rawValue: raw)
    else { return nil }
    func field(_ key: String) -> String? {
      guard let value = object[key] as? String, !value.isEmpty else { return nil }
      return value
    }
    self.init(at: Date(timeIntervalSince1970: ts), kind: kind, session: field("s"), cwd: field("cwd"),
              text: field("t"), app: field("a"), extra: field("x"))
  }

  private static func quoted(_ text: String) -> String {
    let data = (try? JSONSerialization.data(withJSONObject: text, options: [.fragmentsAllowed, .withoutEscapingSlashes])) ?? Data("\"\"".utf8)
    return String(decoding: data, as: UTF8.self)
  }

  static func clip(_ text: String?, _ limit: Int = textLimit) -> String? {
    guard let text else { return nil }
    let flat = text.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
    guard !flat.isEmpty else { return nil }
    return flat.count <= limit ? flat : String(flat.prefix(limit - 1)) + "…"
  }

  /// L’enregistrement qu’un évènement de hook mérite, d’après le changement de phase qu’il a causé :
  /// seuls les changements comptent (un `PostToolUse` ordinaire, un `Stop` répété ne laissent rien).
  static func hook(_ event: HookEvent, before: Session.Phase?, after: Session.Phase?) -> ActivityRecord? {
    func record(_ kind: Kind, text: String? = nil, extra: String? = nil) -> ActivityRecord {
      ActivityRecord(at: event.at, kind: kind, session: event.sessionID, cwd: event.cwd.isEmpty ? nil : event.cwd,
                     text: clip(text), extra: extra)
    }
    if event.kind == .sessionEnd { return record(.end) }
    guard let after else { return nil }
    if event.kind == .userPromptSubmit { return record(.prompt, text: event.prompt) }
    if let before, sameCase(before, after) { return nil }
    switch after {
    case .working:
      return record(.work)
    case .waiting(.finished, _):
      return event.kind == .notification ? record(.idle) : record(.stop, text: event.lastAssistantMessage)
    case .waiting(.permission, _):
      return record(.permission, extra: event.toolName)
    case .waiting(.question, _):
      return record(.question)
    case .limited:
      return record(.limit, text: event.lastAssistantMessage ?? event.errorDetails ?? event.error, extra: nil)
    }
  }

  private static func sameCase(_ a: Session.Phase, _ b: Session.Phase) -> Bool {
    switch (a, b) {
    case (.working, .working), (.limited, .limited): true
    case (.waiting(let x, _), .waiting(let y, _)): x == y
    default: false
    }
  }
}

extension SessionBoard {
  /// Applique l’évènement et renvoie les enregistrements à journaliser : d’abord les fins de limite qu’il a causées
  /// (ou qui étaient dues avant lui), puis celui de l’évènement, s’il y en a un.
  @discardableResult
  public mutating func applyRecording(_ event: HookEvent) -> [ActivityRecord] {
    let before = sessions[event.sessionID]?.phase
    let previousReset = lastReset
    apply(event)
    var records: [ActivityRecord] = []
    if let reset = lastReset, reset != previousReset {
      // La session relancée par Claude Code repart au travail : son propre enregistrement (`work`) le dit.
      records += resetRecords(reset, excluding: reset.cause == .autoResume ? event.sessionID : nil)
    }
    if var record = ActivityRecord.hook(event, before: before, after: sessions[event.sessionID]?.phase) {
      if record.kind == .limit, let reset = limit?.resetAt { record.extra = ActivityRecord.timestamp(reset) }
      records.append(record)
    }
    return records
  }

  /// Fait passer le temps (voir `advance`) et renvoie un enregistrement `reset` par session libérée par l’heure de reprise.
  @discardableResult
  public mutating func advanceRecording(to now: Date) -> [ActivityRecord] {
    let previousReset = lastReset
    advance(to: now)
    guard let reset = lastReset, reset != previousReset else { return [] }
    return resetRecords(reset, excluding: nil)
  }

  private func resetRecords(_ reset: LimitReset, excluding skipped: String?) -> [ActivityRecord] {
    reset.sessions.filter { $0 != skipped }.map { id in
      let cwd = sessions[id]?.cwd ?? ""
      return ActivityRecord(at: reset.at, kind: .reset, session: id, cwd: cwd.isEmpty ? nil : cwd)
    }
  }
}
