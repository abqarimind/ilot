import Foundation
import Testing
@testable import IlotCore

/// Un playbook de boucle inventé : deux étapes, un rythme proposé.
let letter = Playbook.parse(markdown: """
  # Lettre du jeudi
  source: Atelier Démo
  rythme: chaque jeudi

  ## Rédaction
  fichiers: brouillon.md
  sortie: Le brouillon est relu.
  prompt: Écris le brouillon.

  ## Envoi
  verdicts: Envoyé, À reprendre
  fichiers: envoi.md
  sortie: La lettre est partie.
  prompt: Prépare l’envoi.
  """, id: "lettre")!

func letterCard(step: String? = "envoi", cycle: Int = 12) -> ProjectCard {
  ProjectCard(root: "/u/lettre", name: "Lettre du jeudi", client: nil, playbook: "lettre", step: step,
              stepIsProposed: false, cycle: cycle)
}

@Suite("La fiche d’une boucle : rythme, début du cycle, leçon")
struct LoopCardTests {
  @Test func `un projets.json ancien se lit toujours, sans rythme ni leçon`() throws {
    let json = #"{"cards":[{"root":"/u/a","name":"La Ruche","cycle":3,"playbook":"developpement","step":"build"}]}"#
    let store = try JSONDecoder().decode(ProjectStore.self, from: Data(json.utf8))
    let card = try #require(store.cards.first)
    #expect(card.rhythm == nil)
    #expect(card.rhythmIsProposed)
    #expect(card.cycleStartedAt == nil)
    #expect(card.lastLesson == nil)
    #expect(card.cycle == 3)
  }

  @Test func `un rythme illisible ne perd pas la fiche`() throws {
    let json = #"{"cards":[{"root":"/u/a","rhythm":{"kind":"yearly"},"rhythmIsProposed":false,"#
      + #""lastLesson":"oops"}]}"#
    let card = try #require(try JSONDecoder().decode(ProjectStore.self, from: Data(json.utf8)).cards.first)
    #expect(card.rhythm == nil)
    #expect(!card.rhythmIsProposed)
    #expect(card.lastLesson == nil)
  }

  @Test func `rythme, début du cycle et leçon se gardent dans projects.json`() throws {
    var card = letterCard()
    card.setRhythm(.weekly(weekday: 5), at: loopDate(12, 3))
    card.lastLesson = CycleLesson(cycle: 11, text: "Écrire le titre en dernier.", date: loopDate(12, 3))
    let url = try scratchFolder("store").appendingPathComponent("projects.json")
    try ProjectStore(cards: [card]).save(to: url)
    #expect(try ProjectStore.load(from: url).cards == [card])
  }

  @Test func `le rythme du playbook est proposé tant que tu n’as rien choisi`() {
    var card = letterCard()
    #expect(card.loopRhythm(proposedBy: letter) == .weekly(weekday: 5))
    let changed = card.proposeRhythm(from: letter, at: loopDate(12, 3))
    #expect(changed)
    #expect(card.rhythm == .weekly(weekday: 5))
    #expect(card.rhythmIsProposed)
    // La boucle se suit à partir de là.
    #expect(card.cycleStartedAt == loopDate(12, 3))
    let unchanged = card.proposeRhythm(from: letter, at: loopDate(12, 4))
    #expect(!unchanged)
    #expect(card.cycleStartedAt == loopDate(12, 3))
  }

  @Test func `un rythme choisi à la main n’est jamais écrasé par une proposition, « Aucun » compris`() {
    var card = letterCard()
    card.setRhythm(nil, at: loopDate(12, 3))
    #expect(!card.rhythmIsProposed)
    let unchanged = card.proposeRhythm(from: letter, at: loopDate(12, 4))
    #expect(!unchanged)
    #expect(card.rhythm == nil)
    #expect(card.loopRhythm(proposedBy: letter) == nil)
    card.setRhythm(.daily, at: loopDate(12, 4))
    #expect(card.loopRhythm(proposedBy: letter) == .daily)
  }

  @Test func `choisir un rythme de deux semaines l’ancre au jour du choix`() {
    var card = letterCard()
    card.setRhythm(.biweekly(weekday: 2, anchor: nil), at: loopDate(12, 8))
    #expect(card.rhythm == .biweekly(weekday: 2, anchor: loopDate(12, 8)))
    #expect(card.cycleStartedAt == loopDate(12, 8))
  }

  @Test func `les fiches proposées reprennent le rythme de leur playbook, les autres non`() {
    var chosen = letterCard()
    chosen.root = "/u/choisie"
    chosen.setRhythm(.daily, at: loopDate(12, 1))
    var store = ProjectStore(cards: [letterCard(), chosen,
                                     ProjectCard(root: "/u/sans", name: "Sans", client: nil)])
    let changed = store.refreshRhythms([letter], at: loopDate(12, 3))
    #expect(changed)
    #expect(store.cards.map(\.rhythm) == [.weekly(weekday: 5), .daily, nil])
    let unchanged = store.refreshRhythms([letter], at: loopDate(12, 4))
    #expect(!unchanged)
  }

  @Test func `« Nouveau cycle » avec une leçon : le cycle repart, la leçon et la date sont gardées`() {
    var card = letterCard()
    let decision = card.decide(letter.stages[1].verdicts[0], of: letter, reason: nil, at: loopDate(12, 10),
                               lesson: .lesson("  Écrire le titre en dernier.\n"))
    #expect(decision.cycle == 12)
    #expect(card.cycle == 13)
    #expect(card.step == "redaction")
    #expect(card.cycleStartedAt == loopDate(12, 10))
    #expect(card.lastLesson == CycleLesson(cycle: 12, text: "Écrire le titre en dernier.", date: loopDate(12, 10)))
    #expect(card.cycleClosedWithoutLesson == nil)
  }

  @Test func `« Rien à retenir » ferme aussi le cycle, sans compter comme un oubli`() {
    var card = letterCard()
    card.decide(letter.stages[1].verdicts[0], of: letter, reason: nil, at: loopDate(12, 10), lesson: .nothing)
    #expect(card.lastLesson == CycleLesson(cycle: 12, text: nil, date: loopDate(12, 10)))
    #expect(card.cycleClosedWithoutLesson == nil)
    var blank = letterCard()
    blank.decide(letter.stages[1].verdicts[0], of: letter, reason: nil, at: loopDate(12, 10), lesson: .lesson("  "))
    #expect(blank.lastLesson?.text == nil)
  }

  @Test func `un cycle relancé sans passer par la demande reste sans leçon`() {
    var card = letterCard()
    card.lastLesson = CycleLesson(cycle: 11, text: "Ancienne leçon.", date: loopDate(12, 3))
    card.decide(letter.stages[1].verdicts[0], of: letter, reason: nil, at: loopDate(12, 10))
    #expect(card.cycle == 13)
    #expect(card.lastLesson == nil)
    #expect(card.cycleClosedWithoutLesson == 12)
    var passed = letterCard()
    passed.lastLesson = CycleLesson(cycle: 11, text: nil, date: loopDate(12, 3))
    passed.pass(gateOf: letter, at: loopDate(12, 10))
    #expect(passed.lastLesson == nil)
    #expect(passed.cycleStartedAt == loopDate(12, 10))
  }

  @Test func `une décision qui ne ferme pas le cycle ne touche ni à la leçon ni au début du cycle`() {
    var card = letterCard(step: "redaction")
    card.lastLesson = CycleLesson(cycle: 11, text: "Garder.", date: loopDate(12, 3))
    card.cycleStartedAt = loopDate(12, 3)
    card.decide(.gatePassed, of: letter, reason: nil, at: loopDate(12, 9), lesson: .nothing)
    #expect(card.step == "envoi")
    #expect(card.lastLesson?.text == "Garder.")
    #expect(card.cycleStartedAt == loopDate(12, 3))
    card.decide(letter.stages[1].verdicts[1], of: letter, reason: "Trop long", at: loopDate(12, 10))
    #expect(card.cycle == 12)
    #expect(card.lastLesson?.text == "Garder.")
  }

  @Test func `le premier cycle n’a pas de leçon à attendre`() {
    #expect(letterCard(cycle: 1).cycleClosedWithoutLesson == nil)
    #expect(letterCard(cycle: 4).cycleClosedWithoutLesson == 3)
  }

  @Test func `la porte dit quel choix ferme le cycle, pour demander la leçon`() throws {
    let card = letterCard()
    let last = GateOptions(card: card, playbook: letter, stage: letter.stages[1], now: loopDate(12, 10),
                           calendar: loopCalendar)
    #expect(last.choices.map(\.closesCycle) == [true, false])
    let first = GateOptions(card: letterCard(step: "redaction"), playbook: letter, stage: letter.stages[0],
                            now: loopDate(12, 10), calendar: loopCalendar)
    #expect(first.choices.map(\.closesCycle) == [false])
  }
}

@Suite("Le prompt d’une étape d’une boucle")
struct LoopPromptTests {
  private let base = CompanyBase(root: URL(fileURLWithPath: "/Users/demo/Documents/La Ruche", isDirectory: true))

  @Test func `avec une base et un rythme, le prompt invite à relire décisions et leçons, par leur chemin`() {
    let text = PlaybookPrompt.text(project: "Lettre du jeudi", playbook: letter, stage: letter.stages[0],
                                   memory: base, rhythm: .weekly(weekday: 5))
    let line = "Ce projet tourne en boucle. Avant de commencer, relis dans ma base les décisions et les leçons "
      + "qui portent le nom « Lettre du jeudi », sans les modifier : /Users/demo/Documents/La Ruche/decisions "
      + "et /Users/demo/Documents/La Ruche/lecons."
    #expect(text.components(separatedBy: "\n").contains(line))
    #expect(text.hasPrefix("Projet : Lettre du jeudi. Playbook Lettre du jeudi, étape « Rédaction ».\n" + line))
  }

  @Test func `sans base ou sans rythme, pas de ligne de plus`() {
    let plain = PlaybookPrompt.text(project: "Lettre du jeudi", playbook: letter, stage: letter.stages[0])
    #expect(PlaybookPrompt.text(project: "Lettre du jeudi", playbook: letter, stage: letter.stages[0], memory: base,
                                rhythm: nil) == plain)
    #expect(PlaybookPrompt.text(project: "Lettre du jeudi", playbook: letter, stage: letter.stages[0], memory: nil,
                                rhythm: .daily) == plain)
    #expect(!plain.contains("boucle"))
  }
}
