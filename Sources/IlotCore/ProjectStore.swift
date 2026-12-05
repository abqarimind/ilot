import Foundation

/// Les fiches projet (`projects.json`). La découverte ajoute les nouveaux projets ; une fiche existante n’est
/// modifiée que par l’utilisateur.
public struct ProjectStore: Codable, Equatable, Sendable {
  public private(set) var cards: [ProjectCard]

  public init(cards: [ProjectCard] = []) {
    self.cards = cards
  }

  public func card(_ root: String) -> ProjectCard? {
    cards.first { $0.root == root }
  }

  /// Ajoute une fiche pour chaque projet inconnu, avec l’intention proposée (lue une seule fois, ici). Un client
  /// qui ne diffère que par la casse ou la ponctuation reprend l’orthographe déjà connue. Renvoie les racines ajoutées.
  @discardableResult
  public mutating func merge(_ discovered: [DiscoveredProject],
                             intent: (String) -> IntentProposal?) -> [String] {
    var added: [String] = []
    for project in discovered where card(project.root) == nil {
      let proposal = intent(project.root)
      cards.append(ProjectCard(root: project.root, name: project.name, client: knownSpelling(of: project.client),
                               intent: proposal?.text, intentSource: proposal?.source))
      added.append(project.root)
    }
    return added
  }

  /// Playbook et étape devinés d’après les fichiers de chaque dossier : appliqués aux fiches dont l’étape est encore
  /// proposée (jamais à un choix de l’utilisateur). Renvoie vrai si une fiche a changé.
  @discardableResult
  public mutating func refreshSteps(_ guesses: [String: PlaybookDetector.Guess]) -> Bool {
    var changed = false
    for index in cards.indices where cards[index].stepIsProposed {
      guard let guess = guesses[cards[index].root] else { continue }
      if cards[index].playbook != guess.playbook || cards[index].step != guess.stage {
        cards[index].playbook = guess.playbook
        cards[index].step = guess.stage
        changed = true
      }
    }
    return changed
  }

  /// Client deviné d’après le chemin pour les fiches sans client que l’utilisateur n’a pas touchées : une règle ajoutée
  /// après la découverte d’un projet s’applique aussi à lui. Renvoie vrai si une fiche a changé.
  @discardableResult
  public mutating func refreshClients(home: String) -> Bool {
    var changed = false
    for index in cards.indices where cards[index].clientIsProposed && cards[index].client == nil {
      guard let client = ProjectPaths.client(ofRoot: cards[index].root, home: home) else { continue }
      cards[index].client = knownSpelling(of: client)
      changed = true
    }
    return changed
  }

  /// Agence ou client, proposé pour chaque fiche que l’utilisateur n’a pas tranchée. Renvoie vrai si une fiche a changé.
  @discardableResult
  public mutating func refreshAudiences(agencyBrands: [String], home: String) -> Bool {
    var changed = false
    for index in cards.indices where cards[index].audienceIsProposed {
      let audience = ProjectAudience.proposed(root: cards[index].root, client: cards[index].client,
                                              agencyBrands: agencyBrands, home: home)
      if cards[index].audience != audience {
        cards[index].audience = audience
        changed = true
      }
    }
    return changed
  }

  /// Remplace la fiche de même racine ; une fiche inconnue est ajoutée.
  public mutating func update(_ card: ProjectCard) {
    if let index = cards.firstIndex(where: { $0.root == card.root }) {
      cards[index] = card
    } else {
      cards.append(card)
    }
  }

  private func knownSpelling(of client: String?) -> String? {
    guard let client else { return nil }
    let key = ProjectPaths.clientKey(client)
    return cards.lazy.compactMap(\.client).first { ProjectPaths.clientKey($0) == key } ?? client
  }

  /// Vide si le fichier n’existe pas ; erreur s’il est illisible (l’appelant ne l’écrase pas).
  public static func load(from url: URL) throws -> ProjectStore {
    guard FileManager.default.fileExists(atPath: url.path) else { return ProjectStore() }
    return try JSONDecoder().decode(ProjectStore.self, from: Data(contentsOf: url))
  }

  public func save(to url: URL) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try encoder.encode(self).write(to: url, options: .atomic)
  }
}
