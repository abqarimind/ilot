import Foundation

/// Un jour du calendrier, écrit AAAA-MM-JJ dans les fiches : sans heure ni fuseau, pour comparer des dates de
/// vérification et d’arrivée sans surprise.
public struct CatalogDay: Comparable, Hashable, Sendable {
  public let year: Int
  public let month: Int
  public let day: Int

  /// `nil` si le texte n’est pas exactement AAAA-MM-JJ ou si ce jour n’existe pas (30 février).
  public init?(iso: String) {
    let text = iso.trimmingCharacters(in: .whitespaces)
    let parts = text.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
          parts.allSatisfy({ $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }),
          let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
    let components = DateComponents(calendar: calendar, year: year, month: month, day: day)
    guard components.isValidDate else { return nil }
    self.year = year
    self.month = month
    self.day = day
  }

  /// Le jour d’une date dans un calendrier (celui de l’utilisateur par défaut).
  public init(date: Date, calendar: Calendar = .autoupdatingCurrent) {
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    year = parts.year ?? 1970
    month = parts.month ?? 1
    day = parts.day ?? 1
  }

  /// « 2026-12-04 ».
  public var iso: String {
    String(format: "%04d-%02d-%02d", year, month, day)
  }

  public static func < (lhs: CatalogDay, rhs: CatalogDay) -> Bool {
    (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
  }
}

/// Une valeur fermée d’une fiche : sa valeur brute est le slug du texte français, si bien que « Catégorie: Pilotage »
/// et « categorie: pilotage » se lisent pareil.
public protocol CatalogValue: RawRepresentable, CaseIterable, Sendable where RawValue == String {}

public extension CatalogValue {
  /// `nil` pour un texte inconnu.
  init?(text: String) {
    self.init(rawValue: Playbook.slug(text))
  }
}

/// Ce qu’est l’outil.
public enum CatalogKind: String, CatalogValue {
  case skill
  case connector = "connecteur"
  case plugin
  case software = "logiciel"
  case playbook
}

/// Le domaine de travail de l’outil.
public enum CatalogCategory: String, CatalogValue {
  case design = "design-et-marque"
  case development = "developpement"
  case marketing = "marketing-et-campagne"
  case content = "contenu"
  case research = "recherche-et-documentation"
  case steering = "pilotage"
}

public enum CatalogPrice: String, CatalogValue {
  case free = "gratuit"
  case freemium = "gratuit-avec-limite"
  case paid = "payant"
}

/// Qui publie l’outil.
public enum CatalogPublisher: String, CatalogValue {
  case official = "officiel"
  case company = "entreprise"
  case independent = "independant"
  case community = "communaute"
}

/// L’avis de la personne qui tient le catalogue, du meilleur au moins bon (l’ordre sert au tri).
public enum CatalogStatus: String, CatalogValue, Comparable {
  case recommended = "recommande"
  case toTry = "a-essayer"
  case declining = "en-perte-de-vitesse"
  case outdated = "depasse"

  public static func < (lhs: CatalogStatus, rhs: CatalogStatus) -> Bool {
    let order = allCases
    return order.firstIndex(of: lhs)! < order.firstIndex(of: rhs)!
  }
}

/// Avec quels modèles l’outil donne de bons résultats.
public enum ModelSensitivity: String, CatalogValue {
  case all = "tous"
  case modestModels = "modeles-modestes"
}

/// Ce qu’un connecteur a le droit de faire.
public enum ToolAccess: String, CatalogValue {
  case read = "lecture"
  case write = "ecriture"
  case spendsMoney = "engage-de-l-argent"
}

/// Où tourne un connecteur.
public enum Hosting: String, CatalogValue {
  case local
  case remote = "distant"
}

/// Les propriétés propres à chaque type d’outil.
public enum CatalogDetails: Equatable, Sendable {
  /// `déclenchement` : ce qui la déclenche ; `remplacé par` : le slug de la fiche qui la remplace.
  case skill(trigger: String?, replacedBy: String?)
  case connector(access: ToolAccess?, hosting: Hosting?, account: Bool?, quota: String?)
  /// `contenu` : ce que le plugin apporte.
  case plugin(contents: String?)
  /// `connecteur` : le slug de son connecteur ; `offre gratuite` : ce qu’elle permet.
  case software(connector: String?, freeTier: String?)
  case playbook(playbook: String?, steps: Int?)
}

/// Une fiche du catalogue : un outil, ce qu’il coûte, qui le publie, et ce qu’en pense quelqu’un qui s’en sert.
/// Le format est lu par `CatalogEntry.parse(markdown:id:origin:)`.
public struct CatalogEntry: Identifiable, Equatable, Sendable {
  /// D’où vient la fiche : fournie avec Îlot, ou écrite par l’utilisateur.
  public enum Origin: String, Equatable, Sendable {
    case bundled
    case personal
  }

  /// Le nom du fichier sans `.md`.
  public var id: String
  public var name: String
  public var summary: String
  public var kind: CatalogKind
  public var category: CatalogCategory?
  /// Toujours en https.
  public var link: URL?
  public var price: CatalogPrice?
  /// Le montant en texte libre (« 12 € par mois »), et le jour où il a été relevé.
  public var amount: String?
  public var amountDate: CatalogDay?
  /// En slug, sans doublon.
  public var tags: [String]
  public var publisher: CatalogPublisher?
  public var publisherName: String?
  public var openSource: Bool?
  public var license: String?
  public var status: CatalogStatus
  public var sensitivity: ModelSensitivity?
  /// Le dernier jour où la fiche a été vérifiée en entier.
  public var verified: CatalogDay?
  public var details: CatalogDetails
  /// Le rôle de l’outil en slug (`rôle:`) : deux fiches de même rôle font doublon.
  public var role: String?
  /// Les étapes de playbook où l’outil est conseillé (`étapes conseillées:`), sans doublon.
  public var stages: [StageRef]
  /// Les traces qui disent que l’outil est déjà installé (`détection:`).
  public var detection: [ToolSignature]
  /// Dans l’ordre du fichier.
  public var relevance: [RelevanceLine]
  public var origin: Origin
  /// Les clés que la fiche ne connaît pas, telles qu’écrites : signalées, jamais mêlées aux autres valeurs.
  public var unknownKeys: [String]

  public init(id: String, name: String, summary: String = "", kind: CatalogKind, category: CatalogCategory? = nil,
              link: URL? = nil, price: CatalogPrice? = nil, amount: String? = nil, amountDate: CatalogDay? = nil,
              tags: [String] = [], publisher: CatalogPublisher? = nil, publisherName: String? = nil,
              openSource: Bool? = nil, license: String? = nil, status: CatalogStatus = .toTry,
              sensitivity: ModelSensitivity? = nil, verified: CatalogDay? = nil, details: CatalogDetails,
              role: String? = nil, stages: [StageRef] = [], detection: [ToolSignature] = [],
              relevance: [RelevanceLine] = [], origin: Origin = .bundled, unknownKeys: [String] = []) {
    self.id = id
    self.name = name
    self.summary = summary
    self.kind = kind
    self.category = category
    self.link = link
    self.price = price
    self.amount = amount
    self.amountDate = amountDate
    self.tags = tags
    self.publisher = publisher
    self.publisherName = publisherName
    self.openSource = openSource
    self.license = license
    self.status = status
    self.sensitivity = sensitivity
    self.verified = verified
    self.details = details
    self.role = role
    self.stages = stages
    self.detection = detection
    self.relevance = relevance
    self.origin = origin
    self.unknownKeys = unknownKeys
  }

  /// L’avis le plus récent ; à date égale, le dernier écrit dans le fichier.
  public var currentRelevance: RelevanceLine? {
    RelevanceLine.latest(relevance)
  }

  /// L’avis le plus récent qui dit pourquoi prendre l’outil.
  public var latestWhy: RelevanceLine? {
    RelevanceLine.latest(relevance.filter { $0.why != nil })
  }

  /// L’avis le plus récent qui dit quand s’en passer.
  public var latestNotIf: RelevanceLine? {
    RelevanceLine.latest(relevance.filter { $0.notIf != nil })
  }
}
