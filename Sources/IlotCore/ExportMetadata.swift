import Foundation

/// Ce que les formats d’export ne savent pas dire, rangé pour être relu : l’ordre des étapes, et pour chacune ses
/// fichiers, sa décision de sortie, sa porte, son décideur, ses verdicts, sa voie, ses outils, son poste ; et les
/// connecteurs demandés. C’est `metadata.ilot` dans `plugin.json` comme dans les en-têtes Agent Companies. Clés et
/// valeurs fermées en anglais, comme dans un `PLAYBOOK.md`.
enum ExportMetadata {
  /// `metadata.ilot` d’un playbook ; `skills` donne, dans l’ordre des étapes, la skill qui porte chacune (plugin).
  static func ilot(_ playbook: Playbook, skills: [String]? = nil) -> ExportValue {
    var fields: [String: ExportValue] = [
      "format": .text(playbook.formatVersion ?? PlaybookKeys.currentFormat),
      "title": .text(playbook.title),
      "stages": .list(playbook.stages.enumerated().map { index, stage in
        self.stage(stage, order: index + 1, skill: skills.flatMap { index < $0.count ? $0[index] : nil })
      }),
    ]
    if let source = playbook.source { fields["source"] = .text(source) }
    if let rhythm = playbook.rhythm { fields["rhythm"] = .text(rhythm.written(in: .english)) }
    if !playbook.connectors.isEmpty {
      fields["connectors"] = .list(playbook.connectors.map { .text($0.written(in: .english)) })
    }
    return .map(fields)
  }

  /// Une étape, avec son rang (à partir de 1).
  static func stage(_ stage: PlaybookStage, order: Int, skill: String? = nil) -> ExportValue {
    var fields: [String: ExportValue] = [
      "order": .number(order),
      "id": .text(stage.id),
      "title": .text(stage.title),
      "files": .list(stage.artifacts.map(ExportValue.text)),
      "gate": .text(stage.gate == .none ? PlaybookKeys.noGate(in: .english) : "human"),
    ]
    if !stage.exit.isEmpty { fields["exit"] = .text(stage.exit) }
    if let decider = stage.decider { fields["decider"] = .text(decider) }
    if !stage.verdicts.isEmpty {
      fields["verdicts"] = .list(stage.verdicts.map { .map(["label": .text($0.label), "advances": .flag($0.advances)]) })
    }
    if stage.inShortLane { fields["lane"] = .text(PlaybookKeys.shortLane(in: .english)) }
    if !stage.tools.isEmpty { fields["tools"] = .list(stage.tools.map { .text($0.written(in: .english)) }) }
    if let role = stage.role { fields["role"] = .text(role) }
    if let skill { fields["skill"] = .text(skill) }
    return .map(fields)
  }

  /// Le décideur de toutes les portes, quand chaque étape qui en a une nomme le même ; sinon `nil`.
  static func commonDecider(_ playbook: Playbook) -> String? {
    let gated = playbook.stages.filter { $0.gate == .human }
    guard let first = gated.first?.decider, gated.allSatisfy({ $0.decider == first }) else { return nil }
    return first
  }

  /// Le nom d’un export : l’identifiant du playbook en slug, sans accent (« Café Noir » → « cafe-noir »).
  static func name(of playbook: Playbook) -> String {
    let slug = Playbook.slug(playbook.id)
    return slug.isEmpty ? "playbook" : slug
  }

  /// Un nom court par étape, « <playbook>-<étape> », sans accent ; un nom déjà pris (une skill du paquet, une autre
  /// étape) reçoit « -2 », « -3 »…
  static func stageNames(_ playbook: Playbook, taken: Set<String>) -> [String] {
    let prefix = name(of: playbook)
    var used = taken.union([prefix])
    return playbook.stages.enumerated().map { index, stage in
      let short = shortSlug(Playbook.slug(stage.title))
      let base = prefix + "-" + (short.isEmpty ? String(index + 1) : short)
      var candidate = base
      var counter = 2
      while used.contains(candidate) {
        candidate = "\(base)-\(counter)"
        counter += 1
      }
      used.insert(candidate)
      return candidate
    }
  }

  /// Les premiers mots d’un slug, sans dépasser `limit` caractères (le premier mot est coupé s’il le faut).
  static func shortSlug(_ slug: String, limit: Int = 24) -> String {
    var result = ""
    for word in slug.split(separator: "-") {
      let next = result.isEmpty ? String(word) : result + "-" + word
      if next.count > limit { break }
      result = next
    }
    return result.isEmpty ? String(slug.prefix(limit)) : result
  }
}
