import Foundation

/// Les textes de la base : dates des fichiers, volet Réglages › Base, messages des commits. Français soigné :
/// apostrophe typographique, espace fine insécable avant « h ».
public enum BaseText {
  /// « de décembre 2026 », « d’avril 2027 » : l’élision devant une voyelle.
  public static func ofMonth(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.year, .month], from: date)
    let month = AtelierText.months[((parts.month ?? 1) - 1) % 12]
    let article = "aeiouyéèê".contains(month.first ?? "x") ? "d’" : "de "
    return article + month + " " + String(parts.year ?? 0)
  }

  /// « 8 décembre 2026 », « 1er avril 2027 ».
  public static func day(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    let day = parts.day ?? 1
    return (day == 1 ? "1er" : String(day)) + " " + AtelierText.months[((parts.month ?? 1) - 1) % 12]
      + " " + String(parts.year ?? 0)
  }

  /// « 8 décembre 2026, 10 h 42 ».
  public static func dateAndTime(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return day(date, calendar: calendar) + ", " + SettingsText.clock(minutes: (parts.hour ?? 0) * 60 + (parts.minute ?? 0))
  }
}
