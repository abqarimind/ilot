import Foundation

/// Les phrases des raisons et les libellés des verdicts du catalogue, en français soigné.
public enum CatalogReasonText {
  /// Une phrase par raison : « Prévu par ton playbook à l’étape Design », « Renforcé par Modèle Texte 5.5 »…
  public static func reason(_ reason: CatalogReason) -> String {
    switch reason {
    case .planned(let stage): "Prévu par ton playbook à l’étape \(stage)"
    case .fitsStage(let stage): "Conseillé pour l’étape \(stage)"
    case .fitsPlaybook(let playbook): "Conseillé pour le playbook \(playbook)"
    case .everywhere: "Utile à toutes les étapes"
    case .why(let line): line.why ?? line.text
    case .notIf(let line): "Pas si " + lowercasedStart(line.notIf ?? "")
    case .effect(let effect, let model): effectPhrase(effect, model: model)
    case .notYetJudged(let model): "Pas encore jugé avec \(model.name)"
    case .present(let presence): self.presence(presence)
    case .overlaps(let name): "Fait doublon avec \(name), que tu as déjà"
    case .status(let status): CatalogText.status(status)
    case .unverified: "Avis proposé par Claude, à valider"
    }
  }

  /// « Déjà chez toi : skill », « Tu l’as marqué comme installé ».
  public static func presence(_ presence: Presence) -> String {
    switch presence {
    case .marked: "Tu l’as marqué comme installé"
    case .installed(let label): "Déjà chez toi\u{202F}: \(label)"
    }
  }

  /// Le libellé court d’un verdict : « À considérer », « Plus besoin avec Modèle Texte 5.5 »…
  public static func verdict(_ verdict: PickVerdict, model: CatalogModel?) -> String {
    switch verdict {
    case .consider: "À considérer"
    case .alreadyHave: "Déjà chez toi"
    case .overlaps: "Fait doublon"
    case .noLongerNeeded: model.map { "Plus besoin avec \($0.name)" } ?? "Plus besoin"
    case .notForMe: "Pas pour moi"
    }
  }

  /// La signature d’une carte : un avis encore à valider se signe de son auteur tel quel (« Claude (à valider) ») ; les
  /// autres, « Selon Le Rouage, le 4 décembre 2026 ».
  public static func signature(_ line: RelevanceLine) -> String {
    isUnverified(line) ? line.author : CatalogText.signature(line)
  }

  /// Ce que VoiceOver lit d’une carte : « Pinceau, À considérer. Garde la charte. »
  public static func cardLabel(_ pick: CatalogPick, model: CatalogModel?) -> String {
    let head = pick.entry.name + ", " + verdict(pick.verdict, model: model)
    guard let why = pick.entry.latestWhy?.why else { return head }
    return head + ". " + why
  }

  /// L’avis est signé « à valider ».
  static func isUnverified(_ line: RelevanceLine) -> Bool {
    Playbook.slug(line.author).contains("a-valider")
  }

  /// Jugé avec le modèle : « Renforcé par… », « Moins utile avec… » ; hérité : « Jugé avec Modèle Texte 5, pas encore
  /// avec Modèle Texte 5.5 ».
  private static func effectPhrase(_ effect: InheritedEffect, model: CatalogModel) -> String {
    guard effect.isDirect else { return "Jugé avec \(effect.judgedWith.name), pas encore avec \(model.name)" }
    let link = switch effect.effect {
    case .reinforced, .transformed, .partlyReplaced, .replaced: "par"
    case .unchanged, .lessUseful: "avec"
    }
    return "\(CatalogText.effect(effect.effect)) \(link) \(model.name)"
  }

  /// La première lettre en minuscule, sauf si le premier mot est un sigle (« MCP »).
  private static func lowercasedStart(_ text: String) -> String {
    let word = text.prefix { $0.isLetter }
    guard let first = text.first, word.count < 2 || word.contains(where: \.isLowercase) else { return text }
    return first.lowercased() + text.dropFirst()
  }
}
