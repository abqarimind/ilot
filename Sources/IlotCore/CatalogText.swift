import Foundation

/// Les textes du catalogue, en français soigné.
public enum CatalogText {
  public static let title = "Catalogue"
  /// Le titre signature de la page : la question à laquelle le catalogue répond.
  public static let headline = "Ce qui vaut encore le coup"
  public static let lead = "Des outils jugés par quelqu’un qui s’en sert ; Îlot n’installe jamais rien."
  public static let models = "Modèles marquants"
  public static let searchPrompt = "Rechercher un outil"
  public static let allTools = "Tout voir"
  public static let emptyCatalog = "Le catalogue est vide pour l’instant."
  public static let openSite = "Ouvrir le site"
  /// Le lien vers la source d’un avis.
  public static let sourceLabel = "Source"

  /// « Aucun outil ne correspond à « pinceau ». », ou aux filtres si rien n’est tapé.
  public static let noResultHint = "Vérifie l’orthographe, essaie un autre mot ou retire un filtre."

  public static func noResult(query: String) -> String {
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return "Aucun outil ne correspond à ces filtres." }
    return "Aucun outil ne correspond à «\u{202F}\(text)\u{202F}»."
  }

  // MARK: Valeurs fermées

  public static func kind(_ kind: CatalogKind) -> String {
    switch kind {
    case .skill: "Skill"
    case .connector: "Connecteur"
    case .plugin: "Plugin"
    case .software: "Logiciel"
    case .playbook: "Playbook"
    }
  }

  /// Au pluriel, pour les filtres.
  public static func kinds(_ kind: CatalogKind) -> String {
    self.kind(kind) + "s"
  }

  public static func category(_ category: CatalogCategory) -> String {
    switch category {
    case .design: "Design et marque"
    case .development: "Développement"
    case .marketing: "Marketing et campagne"
    case .content: "Contenu"
    case .research: "Recherche et documentation"
    case .steering: "Pilotage"
    }
  }

  public static func price(_ price: CatalogPrice) -> String {
    switch price {
    case .free: "Gratuit"
    case .freemium: "Gratuit avec limite"
    case .paid: "Payant"
    }
  }

  public static func publisher(_ publisher: CatalogPublisher) -> String {
    switch publisher {
    case .official: "Officiel"
    case .company: "Entreprise"
    case .independent: "Indépendant"
    case .community: "Communauté"
    }
  }

  public static func status(_ status: CatalogStatus) -> String {
    switch status {
    case .recommended: "Recommandé"
    case .toTry: "À essayer"
    case .declining: "En perte de vitesse"
    case .outdated: "Dépassé"
    }
  }

  public static func sensitivity(_ sensitivity: ModelSensitivity) -> String {
    switch sensitivity {
    case .all: "Tous les modèles"
    case .modestModels: "Modèles modestes"
    }
  }

  public static func effect(_ effect: RelevanceEffect) -> String {
    switch effect {
    case .reinforced: "Renforcé"
    case .unchanged: "Inchangé"
    case .transformed: "Transformé"
    case .lessUseful: "Moins utile"
    case .partlyReplaced: "Remplacé en partie"
    case .replaced: "Remplacé"
    }
  }

  public static func genre(_ genre: ModelGenre) -> String {
    switch genre {
    case .textCode: "Texte et code"
    case .image: "Image"
    case .video: "Vidéo"
    case .audio: "Audio"
    }
  }

  public static func access(_ access: ToolAccess) -> String {
    switch access {
    case .read: "Lecture"
    case .write: "Écriture"
    case .spendsMoney: "Engage de l’argent"
    }
  }

  public static func hosting(_ hosting: Hosting) -> String {
    switch hosting {
    case .local: "Local"
    case .remote: "Distant"
    }
  }

  // MARK: Phrases

  /// « Aucun outil », « 1 outil », « 12 outils ».
  public static func count(_ n: Int) -> String {
    switch n {
    case ..<1: "Aucun outil"
    case 1: "1 outil"
    default: "\(n) outils"
    }
  }

  /// « 4 décembre 2026 », « 1er décembre 2026 ».
  public static func day(_ d: CatalogDay) -> String {
    (d.day == 1 ? "1er" : String(d.day)) + " " + month(d)
  }

  /// « novembre 2026 ».
  public static func month(_ d: CatalogDay) -> String {
    let index = min(max(d.month, 1), 12) - 1
    return AtelierText.months[index] + " " + String(d.year)
  }

  /// « Selon Le Rouage, le 4 décembre 2026 ».
  public static func signature(_ line: RelevanceLine) -> String {
    "Selon \(line.author), le \(day(line.date))"
  }

  /// « Gratuit », « Payant · 12 € par mois, relevé en novembre 2026 » : le montant et son relevé seulement s’ils
  /// sont connus. `nil` sans prix ni montant.
  public static func priceLine(_ entry: CatalogEntry) -> String? {
    var parts: [String] = []
    if let value = entry.price { parts.append(price(value)) }
    if let amount = entry.amount {
      var text = narrowUnits(amount)
      if let date = entry.amountDate { text += ", relevé en " + month(date) }
      parts.append(text)
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  /// « Pas revu depuis l’arrivée de Modèle Texte X ».
  public static func pending(_ model: CatalogModel) -> String {
    "Pas revu depuis l’arrivée de \(model.name)"
  }

  /// « Moins utile avec Modèle Texte X », « Pas encore jugé avec… », « Non concerné par… ». Un avis qui cite le
  /// modèle sans effet précisé se lit « Inchangé », comme dans le bilan du modèle.
  public static func standing(_ standing: ModelStanding, model: CatalogModel) -> String {
    switch standing {
    case .judged(let line): "\(effect(line.effect ?? .unchanged)) avec \(model.name)"
    case .pending: "Pas encore jugé avec \(model.name)"
    case .unaffected: "Non concerné par \(model.name)"
    }
  }

  /// Une espace fine insécable avant « € » et « % », quelle que soit l’espace écrite dans la fiche.
  static func narrowUnits(_ text: String) -> String {
    var result = text
    for unit in ["€", "%"] {
      for space in [" ", "\u{00A0}"] {
        result = result.replacingOccurrences(of: space + unit, with: "\u{202F}" + unit)
      }
    }
    return result
  }
}
