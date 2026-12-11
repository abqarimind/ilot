import Foundation

/// La réponse à « Ce que tu retiens de ce cycle ? » : une leçon, ou « Rien à retenir ». Les deux ferment le cycle ;
/// seule l’absence de réponse compte comme « sans leçon ».
public enum LessonAnswer: Equatable, Sendable {
  case lesson(String)
  case nothing
}

/// La leçon d’un cycle fermé, gardée sur la fiche (`ProjectCard.lastLesson`) et, avec une base, écrite dans
/// `lecons/AAAA-MM.md` (voir `LessonLog`).
public struct CycleLesson: Codable, Equatable, Sendable {
  /// Le numéro du cycle fermé.
  public var cycle: Int
  /// Ce que tu retiens ; `nil` : « Rien à retenir ».
  public var text: String?
  public var date: Date

  public init(cycle: Int, text: String?, date: Date) {
    self.cycle = cycle
    let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines)
    self.text = trimmed?.isEmpty == false ? trimmed : nil
    self.date = date
  }

  /// Une leçon vide vaut « Rien à retenir ».
  public init(cycle: Int, answer: LessonAnswer, date: Date) {
    switch answer {
    case .lesson(let text): self.init(cycle: cycle, text: text, date: date)
    case .nothing: self.init(cycle: cycle, text: nil, date: date)
    }
  }
}

public extension ProjectCard {
  /// Le rythme de la boucle : celui que tu as choisi, ou tant que tu n’as rien choisi, celui que propose le playbook
  /// suivi. `nil` : un projet qui se finit, pas une boucle.
  func loopRhythm(proposedBy playbook: Playbook?) -> LoopRhythm? {
    rhythmIsProposed ? playbook?.rhythm : rhythm
  }

  /// Le rythme choisi à la main (`nil` : « Aucun ») ; il ne sera plus remplacé par une proposition. Toutes les deux
  /// semaines, sans ancre, s’ancre au jour du choix. Une boucle qui commence est suivie à partir de `now`.
  mutating func setRhythm(_ rhythm: LoopRhythm?, at now: Date) {
    if case .biweekly(let weekday, nil) = rhythm {
      self.rhythm = .biweekly(weekday: weekday, anchor: now)
    } else {
      self.rhythm = rhythm
    }
    rhythmIsProposed = false
    if self.rhythm != nil, cycleStartedAt == nil { cycleStartedAt = now }
  }

  /// Reprend le rythme proposé par le playbook, si tu n’en as pas choisi. Vrai si la fiche a changé.
  @discardableResult
  mutating func proposeRhythm(from playbook: Playbook?, at now: Date) -> Bool {
    guard rhythmIsProposed else { return false }
    let proposed = playbook?.rhythm
    var changed = false
    if rhythm != proposed {
      rhythm = proposed
      changed = true
    }
    if proposed != nil, cycleStartedAt == nil {
      cycleStartedAt = now
      changed = true
    }
    return changed
  }

  /// Le numéro du dernier cycle fermé sans leçon ; `nil` s’il en a une (ou « Rien à retenir »), ou au premier cycle.
  var cycleClosedWithoutLesson: Int? {
    guard cycle > 1, lastLesson?.cycle != cycle - 1 else { return nil }
    return cycle - 1
  }
}

public extension ProjectStore {
  /// Le rythme proposé par le playbook de chaque fiche dont le rythme n’a pas été choisi à la main. Vrai si une fiche
  /// a changé.
  @discardableResult
  mutating func refreshRhythms(_ playbooks: [Playbook], at now: Date) -> Bool {
    var changed = false
    for var card in cards {
      let playbook = card.playbook.flatMap { id in playbooks.first { $0.id == id } }
      if card.proposeRhythm(from: playbook, at: now) {
        update(card)
        changed = true
      }
    }
    return changed
  }
}
