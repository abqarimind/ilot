import Foundation
import Testing
@testable import IlotCore

private let utc: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "UTC")!
  return calendar
}()

/// Lundi 7 décembre 2026 à `hour` h `minute` (UTC).
private func t(_ hour: Int, _ minute: Int = 0) -> Date {
  utc.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: hour, minute: minute))!
}

private func span(_ a: Date, _ b: Date) -> DateInterval { DateInterval(start: a, end: b) }

/// Une journée comme celle de la capture : un peu de nuit, rien jusqu’au matin, puis l’après-midi.
private let night = ThreadScale.day(working: [span(t(0, 4), t(0, 31)), span(t(9, 50), t(10, 2)), span(t(12, 30), t(15, 8))],
                                    seances: [], moments: [t(0, 4), t(9, 50), t(15, 8)], plannedEnd: nil,
                                    now: t(15, 20), calendar: utc)

@Test func `the day runs from the first activity to now, in whole hours`() {
  #expect(night.range == span(t(0), t(16)))
  let short = ThreadScale.day(working: [span(t(14, 10), t(14, 40))], seances: [], moments: [t(14, 10)], plannedEnd: nil,
                              now: t(14, 50), calendar: utc)
  // Quatre heures au moins, pour que la frise reste lisible.
  #expect(short.range == span(t(13), t(17)))
  #expect(short.folds.isEmpty)
}

@Test func `three quiet hours or more fold into a narrow break`() {
  #expect(night.folds == [ThreadScale.Fold(shown: span(t(1), t(9)), quiet: span(t(0, 31), t(9, 50)))])
  // Deux heures creuses ne se replient pas.
  let lunch = ThreadScale.day(working: [span(t(9), t(11)), span(t(13), t(15))], seances: [], moments: [],
                              plannedEnd: nil, now: t(15), calendar: utc)
  #expect(lunch.folds.isEmpty)
  // Une séance n’est pas un creux, même sans agent.
  let seance = ThreadScale.day(working: [span(t(9), t(10)), span(t(15), t(16))], seances: [span(t(10), t(15))],
                               moments: [], plannedEnd: nil, now: t(16), calendar: utc)
  #expect(seance.folds.isEmpty)
}

@Test func `positions skip the fold and read back`() {
  let width = 640.0, fold = 24.0
  // 8 h montrées sur 16 : 616 pt pour 8 h, 77 pt par heure.
  #expect(night.x(t(0), width: width, foldWidth: fold) == 0)
  #expect(night.x(t(1), width: width, foldWidth: fold) == 77)
  #expect(night.x(t(9), width: width, foldWidth: fold) == 77 + 24)
  #expect(night.x(t(5), width: width, foldWidth: fold) == 77 + 12)
  #expect(night.x(t(16), width: width, foldWidth: fold) == width)
  #expect(night.x(t(18), width: width, foldWidth: fold) == width)
  let back = night.reading(atX: night.x(t(14, 30), width: width, foldWidth: fold), width: width, foldWidth: fold)
  #expect(back == .time(t(14, 30)))
  #expect(night.reading(atX: 85, width: width, foldWidth: fold) == .fold(night.folds[0]))
}

@Test func `hour ticks skip the fold, and the hour before it stays unlabeled`() {
  let ticks = night.ticks(width: 640, foldWidth: 24, calendar: utc)
  #expect(ticks.map(\.date) == [t(0), t(1)] + (9...16).map { t($0) })
  #expect(ticks.first { $0.date == t(1) }?.labeled == false)
  #expect(ticks.first { $0.date == t(9) }?.labeled == true)
  #expect(ticks.first { $0.date == t(0) }?.labeled == true)
}
