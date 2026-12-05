import Foundation
import Testing
@testable import IlotCore

private let paris: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  calendar.locale = Locale(identifier: "fr_FR")
  return calendar
}()

/// 4 décembre 2026 à `hour`:`minute`, heure de Paris.
private func paris(_ hour: Int, _ minute: Int = 0, day: Int = 4) -> Date {
  paris.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

@Test func `the CLI limit message gives the next 2:20am`() {
  let text = "You've hit your 5-hour limit · resets 2:20am (Europe/Paris)"
  #expect(ResetTime.parse(text, after: paris(22, 10), calendar: paris) == paris(2, 20, day: 5))
  #expect(ResetTime.parse(text, after: paris(1, 0), calendar: paris) == paris(2, 20))
}

@Test(arguments: [
  ("resets 14:20", 14, 20),
  ("Limit reached, resets 2pm", 14, 0),
  ("resets 12am", 0, 0),
  ("resets 12:30pm", 12, 30),
  ("Réinitialisation à 2h20", 2, 20),
  ("reprise à 16\u{202F}h\u{202F}05", 16, 5),
])
func `reset times in every announced form`(text: String, hour: Int, minute: Int) throws {
  let date = try #require(ResetTime.parse(text, after: paris(1, 0), calendar: paris))
  let parts = paris.dateComponents([.hour, .minute], from: date)
  #expect(parts.hour == hour)
  #expect(parts.minute == minute)
  #expect(date > paris(1, 0))
  #expect(date.timeIntervalSince(paris(1, 0)) <= 86_400)
}

@Test(arguments: ["You've hit your 5-hour limit", "resets soon", "resets 25:00", "resets 13pm", "", "j’ai travaillé 2 heures"])
func `an unreadable reset time is unknown`(text: String) {
  #expect(ResetTime.parse(text, after: paris(1, 0), calendar: paris) == nil)
}

// Formes que la lecture ne sait pas interpréter sans risque : mieux vaut « inconnue » qu’une heure fausse.
@Test(arguments: [
  "Weekly limit reached · resets Monday 9am",
  "You've hit your limit · resets 2:20am (UTC)",
  "Claude AI usage limit reached|1733155200",
])
func `forms that cannot be read safely are unknown`(text: String) {
  #expect(ResetTime.parse(text, after: paris(1, 0), calendar: paris) == nil)
}

@Test func `the error details are read before the last assistant message`() {
  var board = SessionBoard(calendar: paris)
  board.apply(HookEvent(kind: .stopFailure, sessionID: "a", at: paris(22, 0),
                        lastAssistantMessage: "Limite atteinte, resets 2:20am (Europe/Paris)", error: "rate_limit",
                        errorDetails: "resets 3:00am (Europe/Paris)"))
  #expect(board.limit?.resetAt == paris(3, 0, day: 5))
}

@Test func `a time zone in parentheses wins over the local one`() {
  var tokyo = paris
  tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
  // 2:20 à Paris, lu par une app réglée sur Tokyo.
  #expect(ResetTime.parse("resets 2:20am (Europe/Paris)", after: paris(1, 0), calendar: tokyo) == paris(2, 20))
}

@Test func `a reset with a date waits for that day`() {
  #expect(ResetTime.parse("Weekly limit reached · resets Dec 7, 9am", after: paris(10, 0), calendar: paris) == paris(9, 0, day: 7))
}

@Test func `the first readable text is used`() {
  #expect(ResetTime.parse([nil, "rien", "resets 3:00am"], after: paris(1, 0), calendar: paris) == paris(3, 0))
  #expect(ResetTime.parse([nil, "rien"], after: paris(1, 0), calendar: paris) == nil)
}

@Test func `a StopFailure line carries its error`() {
  let line = #"{"ts":1796333000,"payload":{"session_id":"s1","cwd":"/p","hook_event_name":"StopFailure","error":"rate_limit","error_details":"429","last_assistant_message":"You've hit your 5-hour limit · resets 2:20am (Europe/Paris)"}}"#
  let event = HookEvent.parse(line: line)
  #expect(event?.kind == .stopFailure)
  #expect(event?.error == "rate_limit")
  #expect(event?.errorDetails == "429")
  #expect(event?.isRateLimit == true)
  let structured = #"{"ts":1,"payload":{"session_id":"s1","hook_event_name":"StopFailure","error":"rate_limit","error_details":{"message":"resets 14:20"}}}"#
  #expect(HookEvent.parse(line: structured)?.errorDetails?.contains("resets 14:20") == true)
}

// MARK: Tableau des sessions

private func ev(_ kind: HookEvent.Kind, _ id: String, at date: Date, last: String? = nil, error: String? = nil,
                notif: String? = nil, background: Bool = false) -> HookEvent {
  HookEvent(kind: kind, sessionID: id, cwd: "/p/\(id)", at: date, lastAssistantMessage: last, notificationType: notif,
            hasBackgroundWork: background, error: error)
}

private let limitText = "You've hit your 5-hour limit · resets 2:20am (Europe/Paris)"

private func limitedBoard() -> SessionBoard {
  var board = SessionBoard(calendar: paris)
  board.apply(ev(.userPromptSubmit, "a", at: paris(22, 0)))
  board.apply(ev(.stopFailure, "a", at: paris(22, 5), last: limitText, error: "rate_limit"))
  board.apply(ev(.userPromptSubmit, "b", at: paris(22, 1)))
  board.apply(ev(.stopFailure, "b", at: paris(22, 6), error: "rate_limit"))
  return board
}

@Test func `a rate limit puts the session aside, neither your turn nor drift`() {
  let board = limitedBoard()
  #expect(board.sessions["a"]?.phase == .limited(since: paris(22, 5)))
  #expect(board.limit == UsageLimit(since: paris(22, 5), resetAt: paris(2, 20, day: 5)))
  #expect(board.waiting.isEmpty)
  #expect(board.working.isEmpty)
  #expect(islandState(board: board, frontmostBundleID: "com.apple.Safari", now: paris(23, 0), policy: .init()) == .idle)
}

@Test func `idle prompts do not wake a limited session`() {
  var board = limitedBoard()
  board.apply(ev(.notification, "a", at: paris(22, 7), notif: "idle_prompt"))
  #expect(board.sessions["a"]?.phase == .limited(since: paris(22, 5)))
}

@Test func `the reset time ends the limit and limited sessions become finished`() {
  var board = limitedBoard()
  board.advance(to: paris(2, 19, day: 5))
  #expect(board.limit != nil)
  board.advance(to: paris(2, 21, day: 5))
  #expect(board.limit == nil)
  #expect(board.lastReset == LimitReset(at: paris(2, 20, day: 5), cause: .time, sessions: ["a", "b"]))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: paris(2, 20, day: 5)))
  #expect(board.sessions["b"]?.phase == .waiting(.finished, since: paris(2, 20, day: 5)))
}

@Test func `a later event replays the reset in order`() {
  var board = limitedBoard()
  board.apply(ev(.userPromptSubmit, "c", at: paris(9, 0, day: 5)))
  #expect(board.lastReset?.at == paris(2, 20, day: 5))
  #expect(board.sessions["c"]?.phase == .working(since: paris(9, 0, day: 5)))
}

@Test func `auto resume ends the limit and the resumed session works again`() {
  var board = limitedBoard()
  board.apply(ev(.notification, "b", at: paris(23, 0), notif: "quota_auto_resume_fired"))
  #expect(board.limit == nil)
  #expect(board.lastReset == LimitReset(at: paris(23, 0), cause: .autoResume, sessions: ["a", "b"]))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: paris(23, 0)))
  #expect(board.sessions["b"]?.phase == .working(since: paris(23, 0)))
}

@Test func `a prompt followed by a normal stop proves the limit is over`() {
  var board = limitedBoard()
  board.apply(ev(.userPromptSubmit, "a", at: paris(23, 0)))
  #expect(board.limit != nil)
  // Nouvelle limite : la sonde a échoué.
  board.apply(ev(.stopFailure, "a", at: paris(23, 1), error: "rate_limit"))
  #expect(board.limit != nil)
  board.apply(ev(.userPromptSubmit, "a", at: paris(23, 30)))
  board.apply(ev(.stop, "a", at: paris(23, 32)))
  #expect(board.limit == nil)
  #expect(board.lastReset == LimitReset(at: paris(23, 32), cause: .success, sessions: ["b"]))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: paris(23, 32)))
}

@Test func `a session that was never limited does not lift the limit`() {
  var board = limitedBoard()
  var announcer = LimitAnnouncer(board: board)
  // La limite Opus touche a et b ; c, sur un autre modèle, continue de travailler normalement.
  board.apply(ev(.userPromptSubmit, "c", at: paris(23, 0)))
  board.apply(ev(.stop, "c", at: paris(23, 5)))
  #expect(board.limit != nil)
  #expect(board.lastReset == nil)
  #expect(board.sessions["a"]?.phase == .limited(since: paris(22, 5)))
  #expect(announcer.update(board: board, now: paris(23, 5), visible: true).allSatisfy {
    if case .notifyReset = $0 { false } else { true }
  })
}

@Test func `a stop without a new prompt does not end the limit`() {
  var board = limitedBoard()
  board.apply(ev(.stop, "c", at: paris(23, 0)))
  #expect(board.limit != nil)
}

@Test func `an unknown reset is forgotten silently once stale`() {
  var board = SessionBoard(calendar: paris)
  board.apply(ev(.stopFailure, "a", at: paris(10, 0), error: "rate_limit"))
  #expect(board.limit == UsageLimit(since: paris(10, 0), resetAt: nil))
  board.prune(olderThan: paris(11, 0))
  #expect(board.limit == nil)
  #expect(board.lastReset == nil)
}

@Test func `another API error simply finishes the turn`() {
  var board = SessionBoard(calendar: paris)
  board.apply(ev(.userPromptSubmit, "a", at: paris(9, 50)))
  let records = board.applyRecording(ev(.stopFailure, "a", at: paris(10, 0), last: "API Error: 500", error: "server_error"))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: paris(10, 0)))
  #expect(board.limit == nil)
  #expect(records.map(\.kind) == [.stop])
}

@Test func `the installer adds StopFailure for every API error and the auto resume notification`() throws {
  let merged = try #require(try JSONSerialization.jsonObject(with: HookInstaller.merged(settings: Data(), scriptPath: "/a/ilot-hook.sh")) as? [String: Any])
  let hooks = try #require(merged["hooks"] as? [String: Any])
  let failure = try #require((hooks["StopFailure"] as? [[String: Any]])?.first)
  // Toute erreur d’API finit le tour : pas de filtre.
  #expect(failure["matcher"] == nil)
  let notification = try #require((hooks["Notification"] as? [[String: Any]])?.first)
  #expect((notification["matcher"] as? String)?.split(separator: "|").contains("quota_auto_resume_fired") == true)
}

// MARK: Fin de limite journalisée

@Test func `a time based reset is journaled for each released session`() {
  var board = limitedBoard()
  #expect(board.advanceRecording(to: paris(2, 19, day: 5)).isEmpty)
  let records = board.advanceRecording(to: paris(2, 21, day: 5))
  #expect(records == [
    ActivityRecord(at: paris(2, 20, day: 5), kind: .reset, session: "a", cwd: "/p/a"),
    ActivityRecord(at: paris(2, 20, day: 5), kind: .reset, session: "b", cwd: "/p/b"),
  ])
  #expect(board.advanceRecording(to: paris(3, 0, day: 5)).isEmpty)
}

@Test func `a reset passed before an event is journaled before it`() {
  var board = limitedBoard()
  let records = board.applyRecording(ev(.userPromptSubmit, "a", at: paris(9, 0, day: 5)))
  #expect(records.map(\.kind) == [.reset, .reset, .prompt])
  #expect(records.map(\.at) == [paris(2, 20, day: 5), paris(2, 20, day: 5), paris(9, 0, day: 5)])
  #expect(records.map(\.session) == ["a", "b", "a"])
}

@Test func `an auto resume journals a reset for the others and work for the resumed session`() {
  var board = limitedBoard()
  let records = board.applyRecording(ev(.notification, "b", at: paris(23, 0), notif: "quota_auto_resume_fired"))
  #expect(records == [
    ActivityRecord(at: paris(23, 0), kind: .reset, session: "a", cwd: "/p/a"),
    ActivityRecord(at: paris(23, 0), kind: .work, session: "b", cwd: "/p/b"),
  ])
}

@Test func `the wait after a journaled reset is counted`() {
  var board = SessionBoard(calendar: paris)
  var records: [ActivityRecord] = []
  records += board.applyRecording(ev(.userPromptSubmit, "a", at: paris(22, 0)))
  records += board.applyRecording(ev(.stopFailure, "a", at: paris(22, 5), last: limitText, error: "rate_limit"))
  records += board.advanceRecording(to: paris(2, 30, day: 5))
  records += board.applyRecording(ev(.userPromptSubmit, "a", at: paris(2, 50, day: 5)))
  #expect(records.map(\.kind) == [.prompt, .limit, .reset, .prompt])
  let stats = ActivityStats.compute(records: records, period: DateInterval(start: paris(2, 0, day: 5), end: paris(4, 0, day: 5)),
                                    seances: [], workApps: [], now: paris(4, 0, day: 5))
  // Attente de 2 h 20 (reprise) à 2 h 50 (nouvelle demande).
  #expect(stats.yourTurn == 30 * 60)
  #expect(stats.resumeLatencies == [30 * 60])
}
