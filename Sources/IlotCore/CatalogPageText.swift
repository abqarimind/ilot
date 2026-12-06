import Foundation

/// Les textes des pages du catalogue : filtres, regard d’un modèle, fiche et page d’un modèle.
public extension CatalogText {
  // MARK: Filtres

  /// Le premier segment du filtre de type.
  static let allKinds = "Tout"
  static let categoryFilter = "Catégorie"
  static let allCategories = "Toutes"
  static let priceFilter = "Prix"
  static let allPrices = "Tous"
  static let openSource = "Open source"

  /// Une balise telle qu’écrite dans la fiche, en slug : « mise-en-page » se lit « mise en page ».
  static func tag(_ slug: String) -> String {
    slug.replacingOccurrences(of: "-", with: " ")
  }

  // MARK: Vu avec un modèle

  static let lensMenu = "Vu avec"
  static let noLens = "Aucun modèle"
  static let showChanges = "Voir ce qu’il a changé"

  /// « Vu avec », ou « Vu avec Modèle Texte X » quand un modèle est choisi.
  static func lensLabel(_ model: CatalogModel?) -> String {
    guard let model else { return lensMenu }
    return lensMenu + " " + model.name
  }

  static func group(_ group: DigestGroup) -> String {
    switch group {
    case .reinforced: "Renforcés"
    case .transformed: "Transformés"
    case .receding: "En recul"
    case .pending: "À revoir"
    }
  }

  /// « 2 renforcés », « 1 transformé », « 3 en recul », « 4 à revoir ».
  static func groupCount(_ group: DigestGroup, _ n: Int) -> String {
    let plural = n > 1 ? "s" : ""
    return switch group {
    case .reinforced: "\(n) renforcé" + plural
    case .transformed: "\(n) transformé" + plural
    case .receding: "\(n) en recul"
    case .pending: "\(n) à revoir"
    }
  }

  /// « 2 renforcés · 1 transformé · 3 en recul · 4 à revoir » : les groupes vides sont tus.
  static func digestCounts(_ digest: ModelDigest) -> String {
    let parts = digest.groups.map { groupCount($0.group, $0.entries.count) }
    return parts.isEmpty ? "Aucun outil concerné" : parts.joined(separator: " · ")
  }

  // MARK: Page d’un modèle

  static let showCatalogWithModel = "Voir le catalogue avec ce modèle"
  static let modelUnchanged = "Ce modèle ne change rien au catalogue pour l’instant."
  static let missingModel = "Ce modèle n’est plus dans le catalogue."

  /// « Éditeur inventé · Texte et code · 3 décembre 2026 ».
  static func modelFacts(_ model: CatalogModel) -> String {
    var parts: [String] = []
    if !model.publisher.isEmpty { parts.append(model.publisher) }
    parts.append(genre(model.genre))
    parts.append(day(model.arrival))
    return parts.joined(separator: " · ")
  }

  /// La ligne d’un outil dans un groupe : l’avis qui cite le modèle, sinon ce que fait l’outil.
  static func digestNote(_ standing: ModelStanding, entry: CatalogEntry) -> String {
    if case .judged(let line) = standing { return line.text }
    return entry.summary
  }

  // MARK: Fiche

  static let history = "Avis dans le temps"
  static let detailsTitle = "Détails"
  static let tagsLabel = "Balises"
  static let missingEntry = "Cet outil n’est plus dans le catalogue."

  /// « Open source · MIT », « Open source », ou `nil` si l’outil n’est pas open source.
  static func openness(_ entry: CatalogEntry) -> String? {
    guard entry.openSource == true else { return nil }
    guard let license = entry.license, !license.isEmpty else { return openSource }
    return openSource + " · " + license
  }

  /// Les faits courts de l’en-tête : type, catégorie, prix, open source et licence, éditeur ; seulement ceux qui
  /// sont connus.
  static func facts(_ entry: CatalogEntry) -> String {
    var parts = [kind(entry.kind)]
    if let value = entry.category { parts.append(category(value)) }
    if let value = priceLine(entry) { parts.append(value) }
    if let value = openness(entry) { parts.append(value) }
    if let name = entry.publisherName, !name.isEmpty {
      parts.append(name)
    } else if let value = entry.publisher {
      parts.append(publisher(value))
    }
    return parts.joined(separator: " · ")
  }

  /// « Moins utile avec », pour la frise des avis, suivi du nom du modèle.
  static func effectWith(_ line: RelevanceLine) -> String {
    effect(line.effect ?? .unchanged) + " avec"
  }

  /// La grille « Détails » : les propriétés du type, puis statut, sensibilité et vérification ; seulement les
  /// valeurs connues. Un slug de fiche (« remplacé par », « connecteur ») prend le nom de la fiche s’il la trouve.
  static func detailRows(_ entry: CatalogEntry, catalog: Catalog) -> [(label: String, value: String)] {
    var rows: [(label: String, value: String)] = []
    func add(_ label: String, _ value: String?) {
      guard let value, !value.isEmpty else { return }
      rows.append((label: label, value: value))
    }
    func name(_ slug: String?) -> String? {
      slug.map { catalog.entry(Playbook.slug($0))?.name ?? $0 }
    }
    switch entry.details {
    case .skill(let trigger, let replacedBy):
      add("Déclenchement", trigger)
      add("Remplacé par", name(replacedBy))
    case .connector(let access, let hosting, let account, let quota):
      add("Accès", access.map(self.access))
      add("Hébergement", hosting.map(self.hosting))
      add("Compte", account.map { $0 ? "Nécessaire" : "Pas nécessaire" })
      add("Quota", quota.map(narrowUnits))
    case .plugin(let contents):
      add("Contenu", contents)
    case .software(let connector, let freeTier):
      add("Connecteur", name(connector))
      add("Offre gratuite", freeTier.map(narrowUnits))
    case .playbook(let playbook, let steps):
      add("Playbook", playbook)
      add("Étapes", steps.map(String.init))
    }
    add("Statut", status(entry.status))
    add("Sensibilité au modèle", entry.sensitivity.map(sensitivity))
    add("Vérifié le", entry.verified.map(day))
    return rows
  }
}
