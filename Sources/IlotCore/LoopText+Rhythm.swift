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

/// Réglages › Base : le délai après lequel une porte qui attend ta décision rend sa boucle « Bloquée ».
public extension LoopText {
  static let delaySection = "Tes boucles"
  static let delayLabel = "Une porte est bloquée après"
  static let delayNote = "Quand le fichier d’une étape attend ta décision plus longtemps, sa boucle passe « Bloquée ». Choisis d’après ton rythme de relecture."
  /// Les choix, en jours.
  static let delayChoices = [1, 2, 3, 5, 7]

  /// « 1 jour », « 2 jours ».
  static func delayChoice(_ days: Int) -> String {
    days == 1 ? "1 jour" : "\(days) jours"
  }

  /// Le délai réglé, en jours entiers (au moins un).
  static func delayDays(_ delay: TimeInterval) -> Int {
    max(1, Int((delay / 86_400).rounded()))
  }
}
