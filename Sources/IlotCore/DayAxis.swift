import Foundation

/// L’axe des heures de la frise.
public enum DayAxis {
  /// Une heure sur combien porte son libellé, pour que deux libellés voisins gardent au moins `minSpacing` points entre
  /// leurs centres : à 900 pt de large, « 9 h10 h11 h » se chevauchaient.
  public static func labelStride(ticks: Int, width: Double, minSpacing: Double = 36) -> Int {
    guard ticks > 1, width > 0 else { return 1 }
    let spacing = width / Double(ticks - 1)
    return max(1, Int((minSpacing / spacing).rounded(.up)))
  }
}
