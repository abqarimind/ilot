import Foundation
import Testing
@testable import IlotCore

private let paris: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  return calendar
}()

private func paris(_ hour: Int, _ minute: Int = 0, second: Int = 0, day: Int = 4) -> Date {
  paris.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second))!
}

private func limit(_ board: inout SessionBoard, at date: Date) {
  board.apply(HookEvent(kind: .stopFailure, sessionID: "a", cwd: "/p", at: date,
                        lastAssistantMessage: "You've hit your 5-hour limit · resets 2:20am (Europe/Paris)", error: "rate_limit"))
}

@Test func `a limit is shown once, and only while the island is visible`() {
  var board = SessionBoard(calendar: paris)
  var announcer = LimitAnnouncer(board: board)
  limit(&board, at: paris(22, 0))
  // Hors séance : rien à l’écran, l’annonce attend.
  #expect(announcer.update(board: board, now: paris(22, 0), visible: false).isEmpty)
  #expect(announcer.update(board: board, now: paris(22, 5), visible: true) == [.showLimit(resetAt: paris(2, 20, day: 5))])
  #expect(announcer.update(board: board, now: paris(22, 6), visible: true).isEmpty)
  // Une seconde session touchée par la même limite ne la rejoue pas.
  board.apply(HookEvent(kind: .stopFailure, sessionID: "b", cwd: "/p", at: paris(22, 7), error: "rate_limit"))
  #expect(announcer.update(board: board, now: paris(22, 7), visible: true).isEmpty)
}

@Test func `a fresh reset is announced even outside a seance`() {
  var board = SessionBoard(calendar: paris)
  limit(&board, at: paris(22, 0))
  var announcer = LimitAnnouncer(board: board)
  board.advance(to: paris(2, 20, second: 1, day: 5))
  let reset = LimitReset(at: paris(2, 20, day: 5), cause: .time, sessions: ["a"])
  #expect(announcer.update(board: board, now: paris(2, 20, second: 1, day: 5), visible: false) == [.notifyReset(reset)])
  #expect(announcer.update(board: board, now: paris(2, 20, second: 2, day: 5), visible: false).isEmpty)
}

@Test func `an old reset found at launch stays silent`() {
  var board = SessionBoard(calendar: paris)
  limit(&board, at: paris(22, 0))
  var announcer = LimitAnnouncer(board: board)
  // L’app relancée à 9 h : la reprise de 2 h 20 est rejouée, mais trop ancienne pour prévenir.
  board.advance(to: paris(9, 0, day: 5))
  #expect(announcer.update(board: board, now: paris(9, 0, day: 5), visible: true).isEmpty)
  // Une reprise déjà connue au lancement non plus.
  let relaunched = LimitAnnouncer(board: board)
  var copy = relaunched
  #expect(copy.update(board: board, now: paris(9, 0, day: 5), visible: true).isEmpty)
}

@Test func `a new limit after a reset is shown again`() {
  var board = SessionBoard(calendar: paris)
  var announcer = LimitAnnouncer(board: board)
  limit(&board, at: paris(22, 0))
  _ = announcer.update(board: board, now: paris(22, 0), visible: true)
  board.apply(HookEvent(kind: .notification, sessionID: "a", cwd: "/p", at: paris(23, 0), notificationType: "quota_auto_resume_fired"))
  #expect(announcer.update(board: board, now: paris(23, 0), visible: true).count == 1)
  limit(&board, at: paris(23, 30))
  #expect(announcer.update(board: board, now: paris(23, 30), visible: true) == [.showLimit(resetAt: paris(2, 20, day: 5))])
}
