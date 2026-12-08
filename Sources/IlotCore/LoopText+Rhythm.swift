import Foundation

/// Les textes du choix du rythme, sur la fiche d’un projet.
public extension LoopText {
  static let rhythmLabel = "Rythme"
  static let noRhythm = "Aucun"
  /// Les sous-menus, dans l’ordre : chaque semaine, toutes les deux semaines, chaque mois.
  static let menus = ["Chaque semaine", "Toutes les deux semaines", "Chaque mois"]
  /// À côté d’un rythme repris du playbook.
  static let proposed = "proposé par le playbook"

  /// « Le jeudi ».
  static func weekdayChoice(_ weekday: Int) -> String {
    "Le " + LoopRhythm.weekdayName(weekday)
  }

  /// « Le 1er », « Le 12 », « Le dernier jour ».
  static func monthDayChoice(_ day: MonthDay) -> String {
    switch day {
    case .day(let number): "Le " + LoopRhythm.frenchDay(number)
    case .last: "Le dernier jour"
    }
  }

  /// L’aide au survol du choix.
  static func rhythmHelp(_ rhythm: LoopRhythm?) -> String {
    guard let rhythm else { return "Sans rythme, le projet se finit : ce n’est pas une boucle." }
    return "Une boucle : un nouveau cycle commence \(rhythm.written(in: .french)), et Îlot te dit comment elle tourne."
  }
}
