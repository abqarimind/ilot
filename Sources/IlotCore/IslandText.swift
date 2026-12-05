import Foundation

/// Textes de l’îlot, en français soigné : apostrophe typographique, espace fine insécable avant les unités.
public enum IslandText {
  /// Le verbe du titre, affiché à part pour qu’un long nom de projet ne le fasse jamais disparaître.
  public static let waiting = "t’attend"

  public static func subtitle(phase: Session.Phase, others: Int, drifting: Bool) -> String {
    var text: String
    if drifting {
      // La durée est affichée au bout de la ligne du titre : le sous-titre ne la répète pas.
      text = "Tu es ailleurs"
    } else {
      switch phase {
      case .waiting(.permission, _): text = "Une autorisation est demandée"
      case .waiting(.question, _): text = "Une question t’est posée"
      case .waiting(.finished, _), .working: text = "Terminé, à relire"
      case .limited: text = "Limite atteinte"
      }
    }
    if others > 0 { text += " · \(others) autre\(others > 1 ? "s" : "")" }
    return text
  }

  /// Durée d’attente : « 3 min », « 1 h », « 1 h 05 ».
  public static func elapsed(seconds: Int) -> String {
    let minutes = max(1, seconds / 60)
    guard minutes >= 60 else { return "\(minutes)\u{202F}min" }
    let rest = minutes % 60
    return rest == 0 ? "\(minutes / 60)\u{202F}h" : "\(minutes / 60)\u{202F}h\u{202F}" + String(format: "%02d", rest)
  }

  /// Au-delà de 5 min de dérive, le sous-titre passe au premier plan.
  public static func emphasizesSubtitle(driftSeconds: Int?) -> Bool {
    (driftSeconds ?? 0) >= 300
  }

  public static func agents(_ count: Int) -> String {
    count == 1 ? "1 agent" : "\(count) agents"
  }

  // MARK: Séance et limites

  public static let limitsReset = "Limites réinitialisées"
  public static let seanceEnded = "Séance terminée"
  public static let extend = "Prolonger"
  public static let close = "Fermer"
  public static let usefulWork = "Travail utile"
  public static let resumes = "Reprises"
  public static let drift = "Dérive"

  /// Heure du jour : « 2 h 20 », « 14 h ».
  public static func clock(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    let hour = parts.hour ?? 0
    let minute = parts.minute ?? 0
    return minute == 0 ? "\(hour)\u{202F}h" : "\(hour)\u{202F}h\u{202F}" + String(format: "%02d", minute)
  }

  /// Durée d’un bilan : « 0 min », « 42 min », « 1 h 05 », « 2 h ».
  public static func duration(seconds: TimeInterval) -> String {
    let minutes = max(0, Int(seconds / 60))
    guard minutes >= 60 else { return "\(minutes)\u{202F}min" }
    let rest = minutes % 60
    return rest == 0 ? "\(minutes / 60)\u{202F}h" : "\(minutes / 60)\u{202F}h\u{202F}" + String(format: "%02d", rest)
  }

  /// « Limite atteinte · reprise à 2 h 20 » ; le jour est précisé si la reprise est à plus de 24 h.
  public static func limitReached(resetAt: Date?, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    limitTitle + " · " + resumeDetail(resetAt: resetAt, now: now, calendar: calendar)
  }

  public static let limitTitle = "Limite atteinte"

  /// « reprise à 2 h 20 », « reprise lundi à 9 h », « reprise inconnue ».
  public static func resumeDetail(resetAt: Date?, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    guard let resetAt else { return "reprise inconnue" }
    var when = "à " + clock(resetAt, calendar: calendar)
    if resetAt.timeIntervalSince(now) > 86_400 {
      when = weekday(resetAt, calendar: calendar) + " " + when
    }
    return "reprise " + when
  }

  /// « Séance jusqu’à 18 h ».
  public static func seanceUntil(_ end: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    "Séance jusqu’à " + clock(end, calendar: calendar)
  }

  /// Notification système de fin de limite.
  public static func resetNotification(sessions: Int) -> (title: String, body: String) {
    let body = switch sessions {
    case 0: "Tes agents peuvent reprendre."
    case 1: "1 session à relancer."
    default: "\(sessions) sessions à relancer."
    }
    return (limitsReset, body)
  }

  private static let weekdays = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]

  private static func weekday(_ date: Date, calendar: Calendar) -> String {
    weekdays[(calendar.component(.weekday, from: date) - 1) % 7]
  }
}
