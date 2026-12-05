import Foundation

public enum IslandState: Equatable, Sendable {
  /// Rien ne tourne : l'îlot se confond avec l'encoche.
  case idle
  /// Des agents travaillent, rien ne t'attend.
  case calm(working: [Session])
  /// Une session t'attend. `others` : nombre d'autres sessions en attente.
  case yourTurn(Session, others: Int)
  /// Une session t'attend depuis `seconds` et tu es dans une app qui n'est pas une app de travail.
  case drift(Session, seconds: Int, others: Int)
  /// Annonce passagère (limite, séance) : passe devant l’état des sessions le temps de sa durée.
  case notice(IslandNotice)

  public var focusSession: Session? {
    switch self {
    case .yourTurn(let session, _), .drift(let session, _, _): session
    case .idle, .calm, .notice: nil
    }
  }

  public var notice: IslandNotice? {
    if case .notice(let notice) = self { return notice }
    return nil
  }
}

public struct IslandPolicy: Equatable, Sendable {
  /// Délai avant de parler de dérive.
  public static let defaultDriftGrace: TimeInterval = 45
  public var driftGrace: TimeInterval
  public var workBundleIDs: Set<String>
  /// Sommeil par session : ne masque que l'attente qu'il a été posé sur.
  public struct Snooze: Equatable, Sendable {
    public var waitSince: Date
    public var until: Date

    public init(waitSince: Date, until: Date) {
      self.waitSince = waitSince
      self.until = until
    }
  }

  public var snoozes: [String: Snooze]

  public init(
    driftGrace: TimeInterval = IslandPolicy.defaultDriftGrace,
    workBundleIDs: Set<String> = [
      "com.anthropic.claudefordesktop", "dev.zed.Zed", "com.openai.codex",
      "com.apple.Terminal", "com.googlecode.iterm2",
    ],
    snoozes: [String: Snooze] = [:]
  ) {
    self.driftGrace = driftGrace
    self.workBundleIDs = workBundleIDs
    self.snoozes = snoozes
  }
}

/// Les sessions qui t’attendent et qui ne sont pas mises de côté, de la plus urgente à la moins urgente.
public func visibleWaiting(board: SessionBoard, now: Date, policy: IslandPolicy) -> [Session] {
  board.waiting.filter { session in
    guard let snooze = policy.snoozes[session.id] else { return true }
    return !(session.since == snooze.waitSince && now < snooze.until)
  }
}

/// `focus` : la session choisie (balayage, ou réouverture après une mise de côté) ; la plus urgente sinon.
public func islandState(board: SessionBoard, frontmostBundleID: String?, now: Date, policy: IslandPolicy,
                        focus: String? = nil) -> IslandState {
  let waiting = visibleWaiting(board: board, now: now, policy: policy)
  guard let top = waiting.first(where: { $0.id == focus }) ?? waiting.first else {
    let working = board.working
    return working.isEmpty ? .idle : .calm(working: working)
  }
  // La dérive se mesure sur l'attente la plus ancienne, le contenu reste la session la plus urgente.
  let longest = waiting.map { now.timeIntervalSince($0.since) }.max() ?? 0
  let elsewhere = frontmostBundleID.map { !policy.workBundleIDs.contains($0) } ?? false
  if elsewhere && longest >= policy.driftGrace {
    return .drift(top, seconds: Int(longest), others: waiting.count - 1)
  }
  return .yourTurn(top, others: waiting.count - 1)
}

/// Passer d’une session qui attend à l’autre (balayage à deux doigts, ou les points de l’îlot) : en boucle.
public enum IslandFocus {
  /// L’identifiant voisin de `current` dans `ids`, `step` vers la droite (+1) ou la gauche (−1). `current` absent :
  /// le premier.
  public static func neighbour(of current: String?, in ids: [String], step: Int) -> String? {
    guard !ids.isEmpty else { return nil }
    guard let current, let index = ids.firstIndex(of: current) else { return ids.first }
    let count = ids.count
    return ids[((index + step) % count + count) % count]
  }
}

/// Échelle des durées de la molette (report d’une session, durée d’une séance) : fine au début, large ensuite.
/// 1 à 10 min de 1 en 1, puis de 5 en 5 jusqu’à 30, de 10 en 10 jusqu’à 1 h, de 30 en 30 jusqu’à 3 h, d’heure en heure
/// jusqu’à 8 h. Chaque cran de la molette est une valeur : l’échelle est régulière sous le doigt, logarithmique en temps.
public enum DurationScale {
  public static let all: [Int] = Array(1...10) + [15, 20, 25, 30, 40, 50, 60, 90, 120, 150, 180, 240, 300, 360, 420, 480]

  /// Les crans jusqu’à `max` minutes.
  public static func values(upTo max: Int) -> [Int] {
    all.filter { $0 <= max }
  }

  /// Le cran le plus proche de `minutes`.
  public static func nearest(_ minutes: Int, in values: [Int]) -> Int {
    values.min { abs($0 - minutes) < abs($1 - minutes) } ?? minutes
  }

  /// Les crans qui portent une étiquette : assez espacés pour ne jamais se chevaucher.
  public static let labelled: Set<Int> = [1, 5, 10, 20, 30, 60, 120, 240, 480]

  /// « 15 », « 2 h ».
  public static func label(_ minutes: Int) -> String {
    minutes < 60 ? "\(minutes)" : "\(minutes / 60)\u{202F}h"
  }
}

/// Durées de report d’une session.
public enum SnoozeDuration {
  public static let values = DurationScale.values(upTo: 180)
  public static let standard = 10

  /// Durée suivante (`step` +1) ou précédente (−1), bornée aux extrêmes.
  public static func step(from minutes: Int, by step: Int) -> Int {
    let index = values.firstIndex(of: DurationScale.nearest(minutes, in: values)) ?? 0
    return values[min(max(index + step, 0), values.count - 1)]
  }
}
