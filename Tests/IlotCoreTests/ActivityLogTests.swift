import Foundation
import Testing
@testable import IlotCore

private let paris: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  return calendar
}()

private func paris(_ hour: Int, _ minute: Int = 0, day: Int = 4) -> Date {
  paris.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func tempDir() throws -> URL {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-log-" + UUID().uuidString)
  try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  return url
}

private func ev(_ kind: HookEvent.Kind, _ id: String, at date: Date, prompt: String? = nil, last: String? = nil,
                notif: String? = nil, background: Bool = false, tool: String? = nil, error: String? = nil) -> HookEvent {
  HookEvent(kind: kind, sessionID: id, cwd: "/dev/\(id)", at: date, prompt: prompt, lastAssistantMessage: last,
            notificationType: notif, hasBackgroundWork: background, toolName: tool, error: error)
}

// MARK: Enregistrements

@Test func `a record is one compact JSON line with the documented keys`() throws {
  let record = ActivityRecord(at: Date(timeIntervalSince1970: 1_796_333_000.25), kind: .prompt, session: "s1",
                              cwd: "/dev/app", text: "Ajoute l’export \"PDF\"\nvite")
  let line = record.jsonLine
  #expect(!line.contains("\n"))
  #expect(line.hasPrefix(#"{"ts":1796333000.250,"k":"prompt","s":"s1","cwd":"/dev/app","t":"#))
  #expect(ActivityRecord(jsonLine: line) == record)
  let app = ActivityRecord(at: Date(timeIntervalSince1970: 10), kind: .front, app: "com.apple.Safari")
  #expect(app.jsonLine == #"{"ts":10.000,"k":"front","s":"","a":"com.apple.Safari"}"#)
  #expect(ActivityRecord(jsonLine: app.jsonLine)?.session == nil)
}

@Test(arguments: ["", "pas du json", #"{"ts":1,"k":"inconnu","s":""}"#, #"{"k":"prompt","s":"a"}"#])
func `unreadable or unknown lines are skipped`(line: String) {
  #expect(ActivityRecord(jsonLine: line) == nil)
}

@Test func `board transitions become records`() {
  var board = SessionBoard(calendar: paris)
  var records: [ActivityRecord] = []
  func feed(_ event: HookEvent) { records += board.applyRecording(event) }
  feed(ev(.userPromptSubmit, "a", at: paris(10, 0), prompt: "Ajoute l’export"))
  feed(ev(.postToolUse, "a", at: paris(10, 1)))
  feed(ev(.permissionRequest, "a", at: paris(10, 2), tool: "Bash"))
  feed(ev(.notification, "a", at: paris(10, 2), notif: "permission_prompt"))
  feed(ev(.postToolUse, "a", at: paris(10, 3), tool: "Bash"))
  feed(ev(.notification, "a", at: paris(10, 4), notif: "agent_needs_input"))
  feed(ev(.notification, "a", at: paris(10, 5), notif: "elicitation_response"))
  feed(ev(.stop, "a", at: paris(10, 6), background: true))
  feed(ev(.stop, "a", at: paris(10, 7), last: "Export ajouté."))
  feed(ev(.stop, "a", at: paris(10, 8)))
  feed(ev(.userPromptSubmit, "a", at: paris(10, 9), prompt: "Encore"))
  feed(ev(.notification, "a", at: paris(10, 11), notif: "idle_prompt"))
  feed(ev(.userPromptSubmit, "a", at: paris(10, 12), prompt: "Et ça"))
  feed(ev(.stopFailure, "a", at: paris(10, 13), last: "resets 2:20am", error: "rate_limit"))
  feed(ev(.sessionEnd, "a", at: paris(10, 14)))
  feed(ev(.postToolUse, "a", at: paris(10, 15)))
  #expect(records.map(\.kind) == [.prompt, .permission, .work, .question, .work, .stop, .prompt, .idle, .prompt, .limit, .end])
  #expect(records[0].text == "Ajoute l’export")
  #expect(records[0].cwd == "/dev/a")
  #expect(records[1].extra == "Bash")
  #expect(records[5].text == "Export ajouté.")
  #expect(records[9].text == "resets 2:20am")
  #expect(records[9].extra == ActivityRecord.timestamp(paris(2, 20, day: 5)))
  #expect(records.allSatisfy { $0.session == "a" })
}

@Test func `long texts are clipped`() {
  var board = SessionBoard()
  let long = String(repeating: "é", count: 2_000)
  let record = board.applyRecording(ev(.userPromptSubmit, "a", at: paris(10), prompt: long)).first
  #expect((record?.text?.count ?? 0) <= ActivityRecord.textLimit)
}

// MARK: Journal par jour

@Test func `records go to the file of their local day and read back in order`() throws {
  let log = ActivityLog(directory: try tempDir(), calendar: paris)
  let late = ActivityRecord(at: paris(23, 59, day: 4), kind: .stop, session: "a")
  let early = ActivityRecord(at: paris(0, 1, day: 5), kind: .prompt, session: "a", text: "Suite")
  try log.append([early, late])
  #expect(log.fileURL(for: paris(12, 0, day: 4)).lastPathComponent == "2026-12-04.jsonl")
  #expect(log.records(on: paris(9, 0, day: 4)) == [late])
  #expect(log.records(on: paris(9, 0, day: 5)) == [early])
  #expect(log.records(in: DateInterval(start: paris(20, 0), end: paris(1, 0, day: 5))) == [late, early])
  #expect(log.records(in: DateInterval(start: paris(0, 0, day: 5), end: paris(1, 0, day: 5))) == [early])
  try log.append([ActivityRecord(at: paris(23, 0, day: 4), kind: .look, session: "a")])
  #expect(log.records(on: paris(9, 0, day: 4)).map(\.kind) == [.look, .stop])
}

@Test func `a damaged line does not hide the others`() throws {
  let dir = try tempDir()
  let log = ActivityLog(directory: dir, calendar: paris)
  try log.append([ActivityRecord(at: paris(9, 0), kind: .prompt, session: "a")])
  let handle = try FileHandle(forWritingTo: log.fileURL(for: paris(9, 0)))
  try handle.seekToEnd()
  try handle.write(contentsOf: Data("{\"ts\":12,\"k\"\n".utf8))
  try handle.close()
  try log.append([ActivityRecord(at: paris(10, 0), kind: .stop, session: "a")])
  #expect(log.records(on: paris(9, 0)).map(\.kind) == [.prompt, .stop])
}

// MARK: Idempotence

@Test func `replaying the spool at launch does not duplicate history`() throws {
  let dir = try tempDir()
  let files = IlotFiles(support: dir)
  let records = [
    ActivityRecord(at: paris(9, 0), kind: .prompt, session: "a"),
    ActivityRecord(at: paris(9, 5), kind: .stop, session: "a"),
  ]
  var journal = HookJournal(log: ActivityLog(directory: files.history, calendar: paris), stateURL: files.state)
  #expect(try journal.record(records, replay: false).count == 2)
  // Relance de l’app : l’horodatage vient de state.json.
  var relaunched = HookJournal(log: ActivityLog(directory: files.history, calendar: paris), stateURL: files.state)
  #expect(relaunched.state.lastLoggedEvent == paris(9, 5))
  let next = ActivityRecord(at: paris(9, 20), kind: .prompt, session: "a")
  #expect(try relaunched.record(records + [next], replay: true) == [next])
  #expect(relaunched.log.records(on: paris(9, 0)).count == 3)
}

@Test func `the launch replay compares with the mark saved before launch`() throws {
  let files = IlotFiles(support: try tempDir())
  var journal = HookJournal(log: ActivityLog(directory: files.history, calendar: paris), stateURL: files.state)
  try journal.record([ActivityRecord(at: paris(9, 5), kind: .stop, session: "a")], replay: false)
  var relaunched = HookJournal(log: ActivityLog(directory: files.history, calendar: paris), stateURL: files.state)
  try relaunched.record([ActivityRecord(at: paris(9, 20), kind: .prompt, session: "b")], replay: true)
  // Fin de limite due pendant que l’app était fermée, journalisée au premier battement : plus ancienne que la
  // demande relue, plus récente que le repère d’avant le lancement.
  let reset = ActivityRecord(at: paris(9, 10), kind: .reset, session: "a")
  #expect(try relaunched.record([reset], replay: true) == [reset])
  #expect(try relaunched.record([ActivityRecord(at: paris(9, 5), kind: .stop, session: "a")], replay: true).isEmpty)
}

@Test func `after the launch replay a record older than the mark is still logged`() throws {
  let files = IlotFiles(support: try tempDir())
  var journal = HookJournal(log: ActivityLog(directory: files.history, calendar: paris), stateURL: files.state)
  // Le hook prend l’heure avant de lire son entrée et d’attendre le verrou : un gros Stop peut arriver après
  // une petite demande plus récente.
  let prompt = ActivityRecord(at: paris(9, 10), kind: .prompt, session: "b")
  let stop = ActivityRecord(at: paris(9, 9), kind: .stop, session: "a", text: "Longue réponse")
  #expect(try journal.record([prompt], replay: false) == [prompt])
  #expect(try journal.record([stop], replay: false) == [stop])
  #expect(journal.log.records(on: paris(9, 0)) == [stop, prompt])
  // Le repère ne recule jamais.
  #expect(journal.state.lastLoggedEvent == paris(9, 10))
  #expect(AppState.load(from: files.state).lastLoggedEvent == paris(9, 10))
}

@Test func `app records never move the hook watermark`() throws {
  let files = IlotFiles(support: try tempDir())
  var journal = HookJournal(log: ActivityLog(directory: files.history, calendar: paris), stateURL: files.state)
  try journal.record([ActivityRecord(at: paris(9, 0), kind: .prompt, session: "a")], replay: false)
  try journal.recordApp(ActivityRecord(at: paris(9, 30), kind: .front, app: "com.apple.Safari"))
  #expect(journal.state.lastLoggedEvent == paris(9, 0))
  // Un hook écrit juste avant le changement d’app, lu juste après la relance, est gardé.
  var relaunched = HookJournal(log: ActivityLog(directory: files.history, calendar: paris), stateURL: files.state)
  #expect(try relaunched.record([ActivityRecord(at: paris(9, 29), kind: .stop, session: "a")], replay: true).count == 1)
}

@Test func `a missing state file takes its mark from the newest hook record in history`() throws {
  let files = IlotFiles(support: try tempDir())
  let log = ActivityLog(directory: files.history, calendar: paris)
  try log.append([ActivityRecord(at: paris(9, 0), kind: .prompt, session: "a")])
  try log.append([ActivityRecord(at: paris(10, 0, day: 5), kind: .stop, session: "a"),
                  ActivityRecord(at: paris(10, 30, day: 5), kind: .front, app: "com.apple.Safari")])
  let journal = HookJournal(log: log, stateURL: files.state)
  #expect(journal.state.lastLoggedEvent == paris(10, 0, day: 5))
  // Historique vide : aucun repère.
  let empty = IlotFiles(support: try tempDir())
  #expect(HookJournal(log: ActivityLog(directory: empty.history, calendar: paris), stateURL: empty.state)
    .state.lastLoggedEvent == nil)
}

@Test func `a mark read from history does not let the replay duplicate the newest record`() throws {
  let files = IlotFiles(support: try tempDir())
  let log = ActivityLog(directory: files.history, calendar: paris)
  // Le journal garde la milliseconde ; le spool, davantage.
  let precise = ActivityRecord(at: paris(9, 0).addingTimeInterval(0.87629), kind: .prompt, session: "a")
  try log.append([precise])
  var journal = HookJournal(log: log, stateURL: files.state)
  #expect(try journal.record([precise], replay: true).isEmpty)
  #expect(log.records(on: paris(9, 0)).count == 1)
}

@Test func `a corrupt state file is moved aside and the mark comes from history`() throws {
  let files = IlotFiles(support: try tempDir())
  let log = ActivityLog(directory: files.history, calendar: paris)
  try log.append([ActivityRecord(at: paris(9, 0), kind: .prompt, session: "a")])
  try Data("pas du json".utf8).write(to: files.state)
  let journal = HookJournal(log: log, stateURL: files.state)
  #expect(journal.state.lastLoggedEvent == paris(9, 0))
  #expect(!FileManager.default.fileExists(atPath: files.state.path))
  let aside = try FileManager.default.contentsOfDirectory(atPath: files.support.path).filter { $0.hasPrefix("state.json.illisible-") }
  #expect(aside.count == 1)
}

@Test func `support files have fixed names`() {
  let files = IlotFiles(support: URL(fileURLWithPath: "/x/Ilot"))
  #expect(files.spool.path == "/x/Ilot/events.jsonl")
  #expect(files.seances.path == "/x/Ilot/seances.json")
  #expect(files.preferences.path == "/x/Ilot/preferences.json")
  #expect(files.state.path == "/x/Ilot/state.json")
  #expect(files.history.path == "/x/Ilot/history")
}

@Test func `day boundaries follow the Mac’s time zone when it changes`() {
  // Un calendrier figé au lancement garderait l’ancien fuseau après un voyage.
  #expect(ActivityLog(directory: URL(fileURLWithPath: "/x")).calendar == Calendar.autoupdatingCurrent)
  #expect(SessionBoard().calendar == Calendar.autoupdatingCurrent)
  #expect(AICache(directory: URL(fileURLWithPath: "/x")).calendar == Calendar.autoupdatingCurrent)
  #expect(Calendar.current != Calendar.autoupdatingCurrent)
}

// MARK: Relecture gardée

@Test func `days before yesterday are read once, yesterday and today are read again`() throws {
  let dir = try tempDir()
  defer { try? FileManager.default.removeItem(at: dir) }
  let log = ActivityLog(directory: dir, calendar: paris)
  try log.append([
    ActivityRecord(at: paris(22, day: 2), kind: .prompt, session: "a", cwd: "/dev/a"),
    ActivityRecord(at: paris(21, day: 3), kind: .prompt, session: "c", cwd: "/dev/c"),
    ActivityRecord(at: paris(9), kind: .prompt, session: "b", cwd: "/dev/b"),
  ])
  let span = DateInterval(start: paris(20, day: 2), end: paris(12))
  var cache = JournalCache()
  #expect(cache.records(in: span, from: log, now: paris(12)) == log.records(in: span))
  // Écrits après la première lecture : l’avant-veille n’est pas relue ; la veille (un évènement de 23 h 59 peut
  // arriver après minuit) et aujourd’hui le sont.
  try log.append([
    ActivityRecord(at: paris(23, day: 2), kind: .stop, session: "a", cwd: "/dev/a"),
    ActivityRecord(at: paris(23, day: 3), kind: .stop, session: "c", cwd: "/dev/c"),
    ActivityRecord(at: paris(10), kind: .stop, session: "b", cwd: "/dev/b"),
  ])
  #expect(cache.records(in: span, from: log, now: paris(12)).map(\.at)
    == [paris(22, day: 2), paris(21, day: 3), paris(23, day: 3), paris(9), paris(10)])
  #expect(cache.days.keys.sorted() == [paris(0, day: 2)])
  // Oublier les jours d’avant aujourd’hui les fait relire.
  cache.forget(before: paris(0))
  #expect(cache.days.isEmpty)
  #expect(cache.records(in: span, from: log, now: paris(12)) == log.records(in: span))
}

@Test func `the digest of a session ignores what the Atelier does not show`() {
  let base = Session(id: "s", cwd: "/dev/a", lastPrompt: "a", phase: .working(since: paris(9)), lastEventAt: paris(9))
  var later = base
  later.lastEventAt = paris(10)
  later.lastPrompt = "b"
  #expect(SessionDigest(base) == SessionDigest(later))
  var waiting = base
  waiting.phase = .waiting(.permission, since: paris(10))
  #expect(SessionDigest(waiting) != SessionDigest(base))
  var question = waiting
  question.phase = .waiting(.question, since: paris(10))
  #expect(SessionDigest(question) != SessionDigest(waiting))
  var again = base
  again.phase = .working(since: paris(11))
  #expect(SessionDigest(again) != SessionDigest(base))
}
