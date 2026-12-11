import Foundation

/// Comment les agents travaillent pendant une étape (`geste:` / `pattern:`) : les cinq schémas décrits par Anthropic
/// dans « Building effective agents ». L’affiche du playbook en dessine un par étape ; sans clé, l’étape n’en dit rien.
public enum AgentPattern: String, CaseIterable, Equatable, Sendable {
  /// Chaque agent passe son travail au suivant (prompt chaining).
  case chain
  /// Plusieurs agents en même temps, puis on rassemble (parallelization).
  case parallel
  /// Le cas choisit la voie ; une seule est suivie (routing).
  case route
  /// Un agent répartit le travail entre d’autres, puis assemble (orchestrator-workers).
  case orchestrate
  /// Un agent propose, un autre critique, on reprend (evaluator-optimizer, réflexion).
  case confront

  /// Lit `enchaîner`, `chain`, `en parallèle`, `réflexion`… ; `nil` pour un mot inconnu.
  public init?(written: String) {
    let spellings: [String: AgentPattern] = [
      "enchainer": .chain, "chain": .chain, "chaine": .chain,
      "en-parallele": .parallel, "parallele": .parallel, "parallel": .parallel,
      "aiguiller": .route, "route": .route, "routing": .route,
      "orchestrer": .orchestrate, "orchestrate": .orchestrate,
      "confronter": .confront, "confront": .confront, "reflexion": .confront, "reflection": .confront,
    ]
    guard let pattern = spellings[Playbook.slug(written)] else { return nil }
    self = pattern
  }

  /// Le mot écrit dans le playbook.
  public func written(in language: PlaybookKeyLanguage) -> String {
    switch (self, language) {
    case (.chain, .french): return "enchaîner"
    case (.parallel, .french): return "en parallèle"
    case (.route, .french): return "aiguiller"
    case (.orchestrate, .french): return "orchestrer"
    case (.confront, .french): return "confronter"
    case (_, .english): return rawValue
    }
  }
}

/// Un geste que seule une personne peut faire pendant une étape (`interventions:`) : trancher, donner l’orientation,
/// payer, créer un compte, se connecter. L’affiche les montre à part : c’est là que ta responsabilité est engagée.
public struct HumanAct: Equatable, Sendable {
  public enum Kind: String, CaseIterable, Equatable, Sendable {
    /// Trancher : choisir, valider, refuser.
    case decide
    /// Donner l’orientation affirmée : l’intention, la patte qui fera la personnalité du résultat.
    case steer
    /// Payer : un abonnement, des crédits.
    case pay
    /// Créer un compte.
    case account
    /// Se connecter, s’authentifier, donner une clé.
    case signIn
  }

  public var kind: Kind
  /// Le libellé court affiché sur la balise (« Crédits fal ») ; `nil` : celui du geste.
  public var label: String?

  public init(kind: Kind, label: String? = nil) {
    self.kind = kind
    let trimmed = label?.trimmingCharacters(in: .whitespacesAndNewlines)
    self.label = trimmed?.isEmpty == false ? trimmed : nil
  }

  /// « orienter (Ton intention), payer (Crédits fal) » ; un geste inconnu est laissé de côté.
  static func list(_ value: String) -> [HumanAct] {
    Playbook.items(value).compactMap { item in
      var word = item
      var label: String?
      if item.hasSuffix(")"), let open = item.lastIndex(of: "(") {
        word = String(item[..<open])
        label = String(item[item.index(after: open)..<item.index(before: item.endIndex)])
      }
      return Kind(written: word).map { HumanAct(kind: $0, label: label) }
    }
  }

  /// « payer (Crédits fal) », « pay (Crédits fal) ».
  func written(in language: PlaybookKeyLanguage) -> String {
    kind.written(in: language) + (label.map { " (\($0))" } ?? "")
  }
}

extension HumanAct.Kind {
  init?(written: String) {
    let spellings: [String: HumanAct.Kind] = [
      "decider": .decide, "decide": .decide, "orienter": .steer, "steer": .steer,
      "payer": .pay, "pay": .pay, "compte": .account, "account": .account,
      "connexion": .signIn, "sign-in": .signIn, "signin": .signIn, "login": .signIn,
    ]
    guard let kind = spellings[Playbook.slug(written)] else { return nil }
    self = kind
  }

  func written(in language: PlaybookKeyLanguage) -> String {
    switch (self, language) {
    case (.decide, .french): return "décider"
    case (.steer, .french): return "orienter"
    case (.pay, .french): return "payer"
    case (.account, .french): return "compte"
    case (.signIn, .french): return "connexion"
    case (.signIn, .english): return "sign-in"
    case (_, .english): return rawValue
    }
  }
}
