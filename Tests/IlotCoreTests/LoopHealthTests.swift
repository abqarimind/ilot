import Foundation
import Testing
@testable import IlotCore

/// Mardi 8 décembre 2026, 15 h, à Paris.
private let now = loopDate(12, 8, 15)

/// La lettre du jeudi en forme : cycle 12 commencé jeudi 3, étape Envoi, leçon du cycle 11 notée, une session hier.
private func loop(_ change: (inout ProjectCard) -> Void = { _ in }) -> ProjectCard {
  var card = letterCard()
  card.cycleStartedAt = loopDate(12, 3)
  card.lastLesson = CycleLesson(cycle: 11, text: "Écrire le titre en dernier.", date: loopDate(12, 3))
  change(&card)
  return card
}

private func health(_ card: ProjectCard, playbook: Playbook? = letter, at date: Date = now,
                    delay: TimeInterval = Preferences.defaultBlockedDelay, lastActivity: Date? = loopDate(12, 7),
                    file: StageFile? = StageFile(name: "envoi.md", modified: loopDate(12, 7))) -> LoopHealth? {
  LoopHealth.assess(card: card, playbook: playbook, now: date, calendar: loopCalendar, blockedDelay: delay,
                    lastActivity: lastActivity, stageFile: file)
}

@Suite("La santé d’une boucle")
struct LoopHealthTests {
  @Test func `une fiche sans rythme n’est pas une boucle`() {
    #expect(health(loop { $0.setRhythm(nil, at: now) }) == nil)
    #expect(health(loop(), playbook: nil) == nil)
    #expect(health(loop { $0.archived = true }) == nil)
  }

  @Test func `en forme : la prochaine échéance`() throws {
    let fine = try #require(health(loop()))
    #expect(fine.state == .fine)
    #expect(fine.text == "Prochaine échéance jeudi")
    #expect(fine.due == loopDay(12, 10))
    #expect(fine.rhythm == .weekly(weekday: 5))
    #expect(!fine.isDue(on: now, calendar: loopCalendar))
    #expect(health(loop(), at: loopDate(12, 10, 9), file: nil)?.text == "Prochaine échéance aujourd’hui")
    #expect(health(loop(), at: loopDate(12, 10, 9), file: nil)?.isDue(on: loopDate(12, 10, 9), calendar: loopCalendar)
      == true)
    #expect(health(loop(), at: loopDate(12, 9, 9), file: nil)?.text == "Prochaine échéance demain")
    let monthly = loop { $0.setRhythm(.monthly(.day(5)), at: now) }
    #expect(health(monthly)?.text == "Prochaine échéance le 5 janvier")
  }

  @Test func `bloquée : le fichier de l’étape attend ta décision depuis plus du délai`() throws {
    let blocked = try #require(health(loop(), file: StageFile(name: "envoi.md", modified: loopDate(12, 5, 10))))
    #expect(blocked.state == .blocked)
    #expect(blocked.text == "Ta décision sur envoi.md attend depuis samedi")
    #expect(health(loop { $0.cycleStartedAt = nil }, file: StageFile(name: "envoi.md", modified: loopDate(11, 27)))?.text
      == "Ta décision sur envoi.md attend depuis le 27 novembre")
    #expect(health(loop(), delay: 3600, file: StageFile(name: "envoi.md", modified: loopDate(12, 7, 9)))?.text
      == "Ta décision sur envoi.md attend depuis hier")
    #expect(health(loop(), delay: 3600, file: StageFile(name: "envoi.md", modified: loopDate(12, 8, 9)))?.text
      == "Ta décision sur envoi.md attend depuis 9\u{202F}h")
  }

  @Test func `pas bloquée : délai pas atteint, pas de fichier, pas de décision, ou décision déjà prise depuis`() {
    let old = StageFile(name: "envoi.md", modified: loopDate(12, 5, 10))
    #expect(health(loop(), delay: 5 * 86_400, file: old)?.state == .fine)
    #expect(health(loop(), file: nil)?.state == .fine)
    // « À reprendre » décidé après le dépôt du fichier : c’est à l’agent de jouer.
    let answered = loop {
      $0.lastDecision = GateDecision(playbook: "lettre", stage: "envoi", cycle: 12, verdict: "À reprendre",
                                     advanced: false, reason: nil, date: loopDate(12, 6))
    }
    #expect(health(answered, file: old)?.state == .fine)
    // Le fichier du cycle d’avant (une boucle réécrit les mêmes fichiers) n’attend rien.
    #expect(health(loop { $0.cycleStartedAt = nil }, file: StageFile(name: "envoi.md", modified: loopDate(11, 27)))?
      .state == .blocked)
    #expect(health(loop { $0.cycleStartedAt = loopDate(12, 3) },
                   file: StageFile(name: "envoi.md", modified: loopDate(12, 2)))?.state == .fine)
    // Une étape sans porte n’attend personne.
    var noGate = letter
    noGate.stages[1].gate = .none
    #expect(health(loop(), playbook: noGate, file: old)?.state == .fine)
  }

  @Test func `en retard : l’échéance est passée et le cycle n’a pas repris`() throws {
    let late = try #require(health(loop { $0.cycleStartedAt = loopDate(11, 26) }))
    #expect(late.state == .late)
    #expect(late.text == "Le cycle de jeudi n’a pas commencé")
    #expect(late.due == loopDay(12, 3))
    #expect(late.isDue(on: now, calendar: loopCalendar))
    #expect(health(loop { $0.cycleStartedAt = loopDate(11, 19) })?.text == "Le cycle du 26 novembre n’a pas commencé")
    let daily = loop {
      $0.setRhythm(.daily, at: now)
      $0.cycleStartedAt = loopDate(12, 6)
    }
    #expect(health(daily)?.text == "Le cycle d’hier n’a pas commencé")
    // Le jour même de l’échéance, ce n’est pas encore un retard.
    #expect(health(loop(), at: loopDate(12, 10, 20), file: nil)?.state == .fine)
    // Une boucle pas encore suivie n’est jamais en retard.
    #expect(health(loop { $0.cycleStartedAt = nil })?.state == .fine)
    #expect(health(loop { $0.cycleStartedAt = nil })?.due == loopDay(12, 10))
  }

  @Test func `muette : pas une session dans son dossier depuis plus d’un rythme`() throws {
    let silent = try #require(health(loop(), lastActivity: loopDate(11, 28)))
    #expect(silent.state == .silent)
    #expect(silent.text == "Rien depuis 10 jours")
    #expect(health(loop(), lastActivity: nil)?.text == "Aucune session récente dans son dossier")
    #expect(health(loop(), lastActivity: loopDate(12, 1))?.state == .fine)
  }

  @Test func `sans leçon : le dernier cycle s’est fermé sans leçon`() throws {
    let missing = try #require(health(loop { $0.lastLesson = nil }))
    #expect(missing.state == .lessonMissing)
    #expect(missing.text == "Le cycle 11 s’est fermé sans leçon")
    #expect(health(loop { $0.lastLesson = CycleLesson(cycle: 11, text: nil, date: now) })?.state == .fine)
    #expect(health(loop {
      $0.lastLesson = nil
      $0.cycle = 1
    })?.state == .fine)
  }

  @Test func `l’état le plus grave l’emporte : bloquée, en retard, muette, sans leçon, en forme`() {
    let everything = loop {
      $0.cycleStartedAt = loopDate(11, 26)
      $0.lastLesson = nil
    }
    let old = StageFile(name: "envoi.md", modified: loopDate(12, 5))
    let conditions = LoopHealth.conditions(card: everything, playbook: letter, now: now, calendar: loopCalendar,
                                           blockedDelay: Preferences.defaultBlockedDelay,
                                           lastActivity: loopDate(11, 20), stageFile: old)
    #expect(conditions.map(\.state) == [.blocked, .late, .silent, .lessonMissing])
    #expect(health(everything, lastActivity: loopDate(11, 20), file: old)?.state == .blocked)
    #expect(health(everything, lastActivity: loopDate(11, 20))?.state == .late)
    #expect(health(loop { $0.lastLesson = nil }, lastActivity: loopDate(11, 20))?.state == .silent)
    #expect(LoopHealth.State.allCases.sorted() == [.blocked, .late, .silent, .lessonMissing, .fine])
  }

  @Test func `chaque état a son nom ; seuls bloquée et en retard attendent ton geste`() {
    #expect(LoopHealth.State.allCases.map(\.label) == ["Bloquée", "En retard", "Muette", "Sans leçon", "En forme"])
    #expect(LoopHealth.State.allCases.filter(\.needsYou) == [.blocked, .late])
  }

  @Test func `le délai « bloquée » se choisit en jours, deux par défaut`() {
    #expect(LoopText.delayChoices == [1, 2, 3, 5, 7])
    #expect(LoopText.delayChoices.contains(Int(Preferences.defaultBlockedDelay / 86_400)))
    #expect(LoopText.delayChoice(1) == "1 jour")
    #expect(LoopText.delayChoice(2) == "2 jours")
    #expect(LoopText.delayDays(Preferences.defaultBlockedDelay) == 2)
    #expect(LoopText.delayDays(3600) == 1)
    #expect(LoopText.delayLabel == "Une porte est bloquée après")
    #expect(LoopText.delaySection == "Tes boucles")
    #expect(!LoopText.delayNote.contains("'"))
  }

  @Test func `les textes du choix du rythme`() {
    #expect(LoopText.rhythmLabel == "Rythme")
    #expect(LoopText.noRhythm == "Aucun")
    #expect(LoopText.menus == ["Chaque semaine", "Toutes les deux semaines", "Chaque mois"])
    #expect(LoopText.weekdayChoice(5) == "Le jeudi")
    #expect(LoopText.monthDayChoice(.day(1)) == "Le 1er")
    #expect(LoopText.monthDayChoice(.day(12)) == "Le 12")
    #expect(LoopText.monthDayChoice(.last) == "Le dernier jour")
    #expect(LoopText.proposed == "proposé par le playbook")
    #expect(LoopText.rhythmHelp(nil) == "Sans rythme, le projet se finit : ce n’est pas une boucle.")
    #expect(LoopText.rhythmHelp(.weekly(weekday: 5))
      == "Une boucle : un nouveau cycle commence chaque jeudi, et Îlot te dit comment elle tourne.")
  }

  @Test func `le fichier de l’étape, trouvé à la racine ou dans un sous-dossier usuel, avec sa date`() throws {
    let folder = try scratchFolder("projet")
    let docs = folder.appendingPathComponent("docs")
    try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
    let stage = letter.stages[1]
    #expect(PlaybookDetector.stageFile(stage, in: folder) == nil)
    let file = docs.appendingPathComponent("Envoi.md")
    try Data("brouillon".utf8).write(to: file)
    try FileManager.default.setAttributes([.modificationDate: loopDate(12, 5)], ofItemAtPath: file.path)
    #expect(PlaybookDetector.stageFile(stage, in: folder) == StageFile(name: "Envoi.md", modified: loopDate(12, 5)))
  }
}
