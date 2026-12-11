import Foundation

/// Nature d’un projet ; vide tant que l’utilisateur ne l’a pas choisie.
public enum ProjectNature: String, Codable, Sendable, CaseIterable {
  case nouveau
  case evolution

  public var label: String {
    switch self {
    case .nouveau: "Nouveau"
    case .evolution: "Évolution"
    }
  }
}

/// Pour qui est le projet : l’agence elle-même (ses marques, ses outils : ce qui la fait grandir), ou un
/// client. Le personnel (loisirs) n’est pas dans l’Atelier.
public enum ProjectAudience: String, Codable, Sendable, CaseIterable {
  case agency
  case client

  public var label: String {
    switch self {
    case .agency: "Agence"
    case .client: "Clients"
    }
  }

  /// Proposé tant que l’utilisateur n’a pas choisi : agence si le projet est dans `~/dev` (ses outils), dans un dossier
  /// d’école ou si son client est
  /// l’une de ses marques ; client sinon.
  public static func proposed(root: String, client: String?, agencyBrands: [String], home: String) -> ProjectAudience {
    if root.hasPrefix(home + "/dev/") { return .agency }
    // L’école, c’est ma propre activité : elle se range avec ~/dev, pas parmi les clients.
    if ProjectPaths.groupFolder(ofRoot: root, home: home) != nil { return .agency }
    if let client = client?.trimmingCharacters(in: .whitespaces), !client.isEmpty {
      // Casse, accents et ponctuation ignorés : « Domaine Étoilé » = « domaine-etoile ».
      let key = Playbook.slug(client)
      return agencyBrands.contains { Playbook.slug($0) == key } ? .agency : .client
    }
    return .client
  }
}

public struct Milestone: Codable, Equatable, Sendable, Identifiable {
  public var id: UUID
  public var title: String
  public var done: Bool

  public init(id: UUID = UUID(), title: String, done: Bool = false) {
    self.id = id
    self.title = title
    self.done = done
  }
}

/// Fiche d’un projet, persistée dans `projects.json`. Tout y est modifiable ; la découverte ne la change jamais.
public struct ProjectCard: Codable, Equatable, Sendable, Identifiable {
  /// Racine du projet sur le disque : son identité.
  public var root: String
  public var name: String
  public var client: String?
  /// Client deviné d’après le chemin, affiché « proposé » ; faux dès que l’utilisateur a touché au champ.
  public var clientIsProposed: Bool
  public var nature: ProjectNature?
  /// Playbook suivi (`developpement`, `marque`, `campagne`, ou un playbook ajouté) et étape en cours. Les anciennes
  /// étapes (R.O.U.E., phases) ne sont plus lues.
  public var playbook: String?
  public var step: String?
  /// Playbook et étape devinés d’après les fichiers du dossier, affichés « proposés » ; faux dès que l’utilisateur les choisit.
  public var stepIsProposed: Bool
  /// Combien de fois le projet a fait le tour de son playbook (1 au premier passage).
  public var cycle: Int
  /// Agence ou client ; `nil` tant qu’il n’a pas été proposé.
  public var audience: ProjectAudience?
  public var audienceIsProposed: Bool
  public var milestones: [Milestone]
  public var archived: Bool
  public var intent: String?
  /// Fichier d’où l’intention a été proposée ; `nil` une fois que l’utilisateur l’a réécrite.
  public var intentSource: String?
  /// La dernière décision prise à une porte (voir `decide`).
  public var lastDecision: GateDecision?
  /// La voie suivie dans le playbook ; absente, la voie complète (voir `following`).
  public var lane: PlaybookLane?
  /// Le rythme de la boucle ; `nil` : un projet qui se finit. Tant que `rhythmIsProposed`, c’est celui du playbook
  /// (voir `loopRhythm(proposedBy:)`) ; faux dès que l’utilisateur en choisit un, « Aucun » compris.
  public var rhythm: LoopRhythm?
  public var rhythmIsProposed: Bool
  /// Le début du cycle en cours, d’où part l’échéance du rythme ; `nil` tant que la boucle n’est pas suivie.
  public var cycleStartedAt: Date?
  /// La leçon du dernier cycle fermé ; absente si ce cycle s’est fermé sans (voir `cycleClosedWithoutLesson`).
  public var lastLesson: CycleLesson?

  public var id: String { root }

  public init(root: String, name: String, client: String?, clientIsProposed: Bool = true, nature: ProjectNature? = nil,
              playbook: String? = nil, step: String? = nil, stepIsProposed: Bool = true, cycle: Int = 1, audience: ProjectAudience? = nil, audienceIsProposed: Bool = true, milestones: [Milestone] = [], archived: Bool = false, intent: String? = nil,
              intentSource: String? = nil, lastDecision: GateDecision? = nil, lane: PlaybookLane? = nil,
              rhythm: LoopRhythm? = nil, rhythmIsProposed: Bool = true, cycleStartedAt: Date? = nil,
              lastLesson: CycleLesson? = nil) {
    self.root = root
    self.name = name
    self.client = client
    self.clientIsProposed = clientIsProposed
    self.nature = nature
    self.playbook = playbook
    self.step = step
    self.stepIsProposed = stepIsProposed
    self.cycle = cycle
    self.audience = audience
    self.audienceIsProposed = audienceIsProposed
    self.milestones = milestones
    self.archived = archived
    self.intent = intent
    self.intentSource = intentSource
    self.lastDecision = lastDecision
    self.lane = lane
    self.rhythm = rhythm
    self.rhythmIsProposed = rhythmIsProposed
    self.cycleStartedAt = cycleStartedAt
    self.lastLesson = lastLesson
  }

  /// Le client choisi par l’utilisateur (même identique à la proposition) : il n’est plus une proposition.
  public mutating func setClient(_ client: String?) {
    self.client = client
    clientIsProposed = false
  }

  /// Le client à écrire à côté du nom : rien s’il manque ou s’il redit le nom du projet (« Phare » chez Phare). La
  /// casse, les accents et les espaces autour ne comptent pas.
  public var distinctClient: String? {
    guard let client = client?.trimmingCharacters(in: .whitespaces), !client.isEmpty else { return nil }
    let same = client.compare(name.trimmingCharacters(in: .whitespaces),
                              options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    return same ? nil : client
  }

  public var doneCount: Int { milestones.filter(\.done).count }

  /// Jalons faits / jalons ; `nil` sans jalon (pas de pourcentage inventé).
  public var progress: Double? {
    milestones.isEmpty ? nil : Double(doneCount) / Double(milestones.count)
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    root = try container.decode(String.self, forKey: .root)
    name = try container.decodeIfPresent(String.self, forKey: .name) ?? ProjectPaths.name(ofRoot: root)
    client = try container.decodeIfPresent(String.self, forKey: .client)
    // Fiche d’avant ce réglage : toutes venaient de la découverte.
    clientIsProposed = (try? container.decodeIfPresent(Bool.self, forKey: .clientIsProposed)) ?? true
    nature = try? container.decodeIfPresent(ProjectNature.self, forKey: .nature)
    playbook = try? container.decodeIfPresent(String.self, forKey: .playbook)
    step = try? container.decodeIfPresent(String.self, forKey: .step)
    stepIsProposed = (try? container.decodeIfPresent(Bool.self, forKey: .stepIsProposed)) ?? true
    cycle = max(1, (try? container.decodeIfPresent(Int.self, forKey: .cycle)) ?? 1)
    audience = try? container.decodeIfPresent(ProjectAudience.self, forKey: .audience)
    audienceIsProposed = (try? container.decodeIfPresent(Bool.self, forKey: .audienceIsProposed)) ?? true
    milestones = (try? container.decodeIfPresent([Milestone].self, forKey: .milestones)) ?? []
    archived = (try? container.decodeIfPresent(Bool.self, forKey: .archived)) ?? false
    intent = try container.decodeIfPresent(String.self, forKey: .intent)
    intentSource = try container.decodeIfPresent(String.self, forKey: .intentSource)
    // Fiche d’avant les verdicts, ou décision illisible : aucune décision gardée.
    lastDecision = try? container.decodeIfPresent(GateDecision.self, forKey: .lastDecision)
    // Fiche d’avant la voie courte, ou voie inconnue : la voie complète.
    lane = try? container.decodeIfPresent(PlaybookLane.self, forKey: .lane)
    // Fiche d’avant les boucles, ou valeur illisible : pas de rythme, de date ni de leçon ; le rythme reste à proposer.
    rhythm = try? container.decodeIfPresent(LoopRhythm.self, forKey: .rhythm)
    rhythmIsProposed = (try? container.decodeIfPresent(Bool.self, forKey: .rhythmIsProposed)) ?? true
    cycleStartedAt = try? container.decodeIfPresent(Date.self, forKey: .cycleStartedAt)
    lastLesson = try? container.decodeIfPresent(CycleLesson.self, forKey: .lastLesson)
  }
}

public extension ProjectCard {
  /// « Porte franchie » (ou tout verdict qui avance, voir `decide`) : l’étape suivante ; après la dernière, un nouveau
  /// cycle repart de la première, à la date `date` s’il y en a une, sans leçon (seul `decide` en note une). Sans
  /// étape posée, la première. Le choix devient celui de l’utilisateur.
  mutating func pass(gateOf playbook: Playbook, at date: Date? = nil) {
    guard let first = playbook.stages.first else { return }
    if let step, let next = playbook.stage(after: step) {
      self.step = next.id
    } else if step != nil, playbook.index(of: step) != nil {
      self.step = first.id
      cycle += 1
      lastLesson = nil
      if let date { cycleStartedAt = date }
    } else {
      self.step = first.id
    }
    stepIsProposed = false
  }
}
