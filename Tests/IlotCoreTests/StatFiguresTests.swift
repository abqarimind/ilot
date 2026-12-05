import Foundation
import Testing
@testable import IlotCore

private func stats(seance: TimeInterval = 0, agents: TimeInterval = 0, drift: TimeInterval = 0,
                   latencies: [TimeInterval] = [], projects: [ProjectStats] = []) -> ActivityStats {
  ActivityStats(period: DateInterval(start: .distantPast, duration: 1), seanceTime: seance, agentsWorking: agents,
                yourTurn: 0, drift: drift, usefulWork: max(0, seance - drift), resumeLatencies: latencies,
                projects: projects)
}

@Test func `today shows four figures in a fixed order`() {
  let figures = StatFigures.today(stats(seance: 4800, agents: 4500, latencies: [3600, 10800],
                                        projects: [ProjectStats(key: "a", agentTime: 1, prompts: 3, sessions: 1)]),
                                  working: 1)
  #expect(figures.map(\.label) == ["Travail utile", "Agents au travail", "Latence de reprise", "Dérive"])
  #expect(figures[0].value == "1\u{202F}h\u{202F}20")
  #expect(figures[0].caption == "sur 1\u{202F}h\u{202F}20 de séance")
  #expect(figures[1].caption == "3 demandes · 1 projet")
  #expect(figures[1].mark == .working)
  #expect(figures[2].caption == "médiane sur 2 reprises")
  #expect(figures[3].mark == .none)
}

@Test func `without a seance the measured figures say so instead of a zero`() {
  let figures = StatFigures.today(stats(), working: 0)
  #expect(figures[0].value == nil)
  #expect(figures[0].caption == "pas de séance aujourd’hui")
  #expect(figures[1].caption == "aucune demande")
  #expect(figures[1].mark == .none)
  #expect(figures[2].value == nil)
  #expect(figures[2].caption == "aucune reprise")
  #expect(figures[3].value == nil)
  #expect(figures[3].caption == "mesurée pendant une séance")
  #expect(StatFigures.today(nil, working: 0).count == 4)
}

@Test func `a minute of drift in a seance is marked`() {
  #expect(StatFigures.today(stats(seance: 3600, drift: 60), working: 0)[3].mark == .waiting)
  #expect(StatFigures.today(stats(seance: 3600, drift: 59), working: 0)[3].mark == .none)
}

@Test func `the week adds the days and takes the median of every resume`() {
  let days = [stats(seance: 3600, agents: 1800, drift: 600, latencies: [60, 180],
                    projects: [ProjectStats(key: "a", agentTime: 1, prompts: 2, sessions: 1)]),
              stats(seance: 3600, agents: 600, latencies: [120],
                    projects: [ProjectStats(key: "b", agentTime: 1, prompts: 1, sessions: 1)])]
  let figures = StatFigures.week(days: days, planned: [9 * 3600, 9 * 3600])
  #expect(figures.map(\.label) == ["Séances", "Agents au travail", "Dérive", "Latence de reprise"])
  #expect(figures[0].value == "2\u{202F}h")
  #expect(figures[0].caption == "pour 18\u{202F}h souhaitées")
  #expect(figures[1].caption == "3 demandes")
  #expect(figures[2].caption == "8\u{202F}% du temps de séance")
  #expect(figures[2].mark == .waiting)
  #expect(figures[3].value == "2\u{202F}min")
  #expect(figures[3].caption == "médiane sur 3 reprises")
}

@Test func `an empty week has no invented figure`() {
  let figures = StatFigures.week(days: [stats()], planned: [0])
  #expect(figures[0].value == nil)
  #expect(figures[0].caption == "aucune heure souhaitée")
  #expect(figures[1].caption == "aucune demande")
  #expect(figures[2].value == nil)
  #expect(figures[3].value == nil)
  #expect(figures[3].caption == "aucune reprise")
}
