import Foundation
import Testing
@testable import IlotCore

/// Mardi 8 décembre 2026, 15 h, à Paris.
private let now = loopDate(12, 8, 15)

/// Une fiche du playbook de la lettre, à l’étape Envoi (porte humaine), sans rythme sauf celui du playbook.
private func card(_ root: String, _ name: String, step: String = "envoi", rhythm: LoopRhythm?? = nil,
                  started: Date? = loopDate(12, 3)) -> ProjectCard {
  var card = letterCard(step: step)
  card.root = root
  card.name = name
  card.cycleStartedAt = started
  card.lastLesson = CycleLesson(cycle: 11, text: nil, date: loopDate(12, 3))
  if let rhythm { card.setRhythm(rhythm, at: started ?? now) }
  card.cycleStartedAt = started
  return card
}

private func signals(_ card: ProjectCard, file: StageFile? = nil, playbook: Playbook? = letter,
                     lastActivity: Date? = loopDate(12, 7)) -> ProjectSignals {
  ProjectSignals(card: card, playbook: playbook, lastActivity: lastActivity, stageFile: file)
}

private func session(_ id: String, _ project: String, since: Date, reason: Session.Reason = .finished) -> AttentionEntry {
  .session(id: id, project: project, since: since, reason: reason, summary: "Les tests passent.")
}

private func ledger(sessions: [AttentionEntry] = [], projects: [ProjectSignals] = [], at date: Date = now) -> AttentionLedger {
  AttentionLedger(sessions: sessions, projects: projects, now: date, calendar: loopCalendar,
                  blockedDelay: Preferences.defaultBlockedDelay)
}

@Suite("Ce qui t’attend : sessions, portes et boucles en une liste")
struct AttentionLedgerTests {
  @Test func `une session qui attend garde sa raison, son résumé et son geste`() {
    let entry = session("s1", "La Ruche", since: loopDate(12, 8, 14), reason: .permission)
    #expect(entry.kind == .session)
    #expect(entry.title == "La Ruche")
    #expect(entry.text == "Une autorisation est demandée")
    #expect(entry.summary == "Les tests passent.")
    #expect(entry.action == .resume(sessionID: "s1"))
    #expect(AttentionEntry.session(id: "s", project: "P", since: now, reason: .question, summary: nil).text
      == "Une question t’est posée")
    #expect(AttentionEntry.session(id: "s", project: "P", since: now, reason: .finished, summary: nil).text
      == "Terminé, à relire")
  }

  @Test func `une porte à décider : le fichier de l’étape est là, la décision revient à une personne, sans délai`() throws {
    // Déposé il y a une heure : pas encore « Bloquée », mais déjà à décider.
    let file = StageFile(name: "envoi.md", modified: loopDate(12, 8, 14))
    let entries = ledger(projects: [signals(card("/u/a", "Lettre du jeudi", rhythm: .some(nil)), file: file)]).entries
    let gate = try #require(entries.first)
    #expect(entries.count == 1)
    #expect(gate.kind == .gate)
    #expect(gate.title == "Lettre du jeudi")
    #expect(gate.text == "Étape Envoi : envoi.md attend ta décision")
    #expect(gate.since == file.modified)
    #expect(gate.action == .openProject(root: "/u/a"))
    #expect(gate.summary == nil)
  }

  @Test func `pas de porte : pas de fichier, fichier du cycle d’avant, étape sans porte, décision déjà prise, archive`() {
    let noRhythm: LoopRhythm?? = .some(nil)
    let old = StageFile(name: "envoi.md", modified: loopDate(12, 2))
    let fresh = StageFile(name: "envoi.md", modified: loopDate(12, 5))
    var noGate = letter
    noGate.stages[1].gate = .none
    var answered = card("/u/c", "C", rhythm: noRhythm)
    answered.lastDecision = GateDecision(playbook: "lettre", stage: "envoi", cycle: 12, verdict: "À reprendre",
                                         advanced: false, reason: nil, date: loopDate(12, 6))
    var archived = card("/u/d", "D", rhythm: noRhythm)
    archived.archived = true
    let entries = ledger(projects: [
      signals(card("/u/a", "A", rhythm: noRhythm)),
      signals(card("/u/b", "B", rhythm: noRhythm), file: old),
      signals(card("/u/e", "E", rhythm: noRhythm), file: fresh, playbook: noGate),
      signals(answered, file: fresh),
      signals(archived, file: fresh),
      signals(card("/u/f", "F", rhythm: noRhythm), file: fresh, playbook: nil),
    ]).entries
    #expect(entries.isEmpty)
  }

  @Test func `une boucle en retard, ou due aujourd’hui ; pas celle qui a encore le temps`() throws {
    // Chaque lundi, cycle commencé le lundi 30 novembre : due le 7, en retard.
    let late = card("/u/l", "Veille DELTA", rhythm: .some(.weekly(weekday: 2)), started: loopDate(11, 30))
    // Chaque mardi, cycle commencé mardi dernier : due aujourd’hui.
    let today = card("/u/t", "Point Lune", rhythm: .some(.weekly(weekday: 3)), started: loopDate(12, 1))
    // Chaque jeudi, commencé jeudi dernier : due jeudi prochain.
    let fine = card("/u/f", "Lettre du jeudi", started: loopDate(12, 3))
    let entries = ledger(projects: [signals(fine), signals(today), signals(late)]).entries
    #expect(entries.map(\.title) == ["Veille DELTA", "Point Lune"])
    let first = try #require(entries.first)
    #expect(first.kind == .loop)
    #expect(first.text == "Le cycle d’hier n’a pas commencé")
    #expect(first.since == loopDay(12, 7))
    #expect(first.action == .openProject(root: "/u/l"))
    #expect(entries[1].text == "Son nouveau cycle est attendu aujourd’hui")
    #expect(entries[1].since == loopDay(12, 8))
  }

  @Test func `une boucle dont la porte attend ne compte qu’une fois, comme porte`() {
    let late = card("/u/l", "Veille DELTA", rhythm: .some(.weekly(weekday: 2)), started: loopDate(11, 30))
    let entries = ledger(projects: [signals(late, file: StageFile(name: "envoi.md", modified: loopDate(12, 4)))])
      .entries
    #expect(entries.map(\.kind) == [.gate])
  }

  @Test func `une seule liste, de la plus ancienne à la plus récente`() {
    let late = card("/u/l", "Veille DELTA", rhythm: .some(.weekly(weekday: 2)), started: loopDate(11, 30))
    let gate = card("/u/g", "Lettre du jeudi", rhythm: .some(nil))
    let entries = ledger(
      sessions: [session("s1", "CRM DELTA", since: loopDate(12, 8, 14)),
                 session("s2", "La Ruche", since: loopDate(12, 8, 12))],
      projects: [signals(late), signals(gate, file: StageFile(name: "envoi.md", modified: loopDate(12, 4, 17)))]).entries
    #expect(entries.map(\.title) == ["Lettre du jeudi", "Veille DELTA", "La Ruche", "CRM DELTA"])
    #expect(Set(entries.map(\.id)).count == 4)
  }

  @Test func `chaque ligne dit depuis quand`() {
    let calendar = loopCalendar
    func when(_ date: Date, day: Bool = false) -> String {
      AttentionText.since(date, isDay: day, now: now, calendar: calendar)
    }
    #expect(when(loopDate(12, 8, 14).addingTimeInterval(55 * 60)) == "depuis 5\u{202F}min")
    #expect(when(loopDate(12, 8, 9).addingTimeInterval(12 * 60)) == "depuis 9\u{202F}h\u{202F}12")
    #expect(when(loopDate(12, 7, 18)) == "depuis hier")
    #expect(when(loopDate(12, 4, 18)) == "depuis vendredi")
    #expect(when(loopDate(11, 27)) == "depuis le 27 novembre")
    #expect(when(loopDate(12, 1)) == "depuis le 1er décembre")
    #expect(when(loopDay(12, 8), day: true) == "depuis ce matin")
    #expect(when(loopDay(12, 7), day: true) == "depuis hier")
  }

  @Test func `la charge du jour en une phrase`() {
    let gates = (1...3).map { index in
      signals(card("/u/g\(index)", "G\(index)", rhythm: .some(nil)),
              file: StageFile(name: "envoi.md", modified: loopDate(12, 7 - index, 11)))
    }
    let sessions = [session("s1", "A", since: loopDate(12, 8, 14)), session("s2", "B", since: loopDate(12, 8, 13))]
    #expect(ledger(sessions: sessions, projects: gates).headline
      == "3 décisions et 2 sessions t’attendent, la plus ancienne depuis vendredi.")
    #expect(ledger(sessions: sessions, projects: [gates[0]]).headline
      == "1 décision et 2 sessions t’attendent, la plus ancienne depuis dimanche.")
    #expect(ledger(projects: Array(gates.prefix(2))).headline
      == "2 décisions t’attendent, la plus ancienne depuis samedi.")
    #expect(ledger(sessions: sessions).headline == "2 sessions t’attendent, la plus ancienne depuis 13\u{202F}h.")
    #expect(ledger(projects: [gates[2]]).headline == "Une décision t’attend depuis vendredi.")
    #expect(ledger(sessions: [sessions[0]]).headline == "Une session t’attend depuis 14\u{202F}h.")
    let late = card("/u/l", "Veille DELTA", rhythm: .some(.weekly(weekday: 2)), started: loopDate(11, 30))
    #expect(ledger(projects: [signals(late)]).headline == "Une boucle t’attend depuis hier.")
    #expect(ledger(sessions: sessions, projects: [gates[0], signals(late)]).headline
      == "1 décision, 1 boucle et 2 sessions t’attendent, la plus ancienne depuis dimanche.")
    #expect(ledger().headline == "Rien ne t’attend.")
    #expect(ledger().isEmpty)
  }

  @Test func `la porte d’un projet sans rythme qui dort depuis plus de 14 jours ne vient pas encombrer la liste`() {
    let started = loopDate(11, 1)
    let dormant = card("/u/d", "Ancien site", rhythm: .some(nil), started: started)
    let loop = card("/u/l", "Veille DELTA", rhythm: .some(.weekly(weekday: 2)), started: started)
    let oldFile = StageFile(name: "envoi.md", modified: loopDate(11, 20))
    let entries = ledger(projects: [signals(dormant, file: oldFile), signals(loop, file: oldFile)]).entries
    #expect(entries.map(\.title) == ["Veille DELTA"])
    #expect(entries.first?.kind == .gate)
  }
}
