import CoreGraphics
import Foundation
import Testing
@testable import IlotCore

private let notch = CGSize(width: 185, height: 32)
private let since = Date(timeIntervalSince1970: 0)
private let waiting = Session(id: "a", cwd: "/p/a", phase: .waiting(.finished, since: since))
private let busy = Session(id: "w", cwd: "/p/w", phase: .working(since: since))
private let summary = SeanceSummary(usefulWork: 3600, resumes: 4, drift: 300)

private let menuBar = IslandContext(menuBarHidden: false, peeking: false)
private let peeking = IslandContext(menuBarHidden: false, peeking: true)
private let fullScreen = IslandContext(menuBarHidden: true, peeking: false)
/// Plein écran, barre des menus descendue par le pointeur pour s’en servir.
private let fullScreenMenus = IslandContext(menuBarHidden: false, peeking: false, fullScreen: true)

private let notices: [IslandNotice] = [
  .limitReached(resetAt: nil), .limitsReset, .seanceStarted(until: since), .seanceEnded(summary),
]

@Test func `visibility follows the table of the spec`() {
  for context in [menuBar, peeking, fullScreen] {
    #expect(IslandLook.of(.idle, in: context) == .tucked)
  }
  #expect(IslandLook.of(.calm(working: [busy]), in: menuBar) == .tucked)
  #expect(IslandLook.of(.calm(working: [busy]), in: peeking) == .ears)
  #expect(IslandLook.of(.calm(working: [busy]), in: fullScreen) == .ears)
  for state in [IslandState.yourTurn(waiting, others: 0), .drift(waiting, seconds: 500, others: 0)] + notices.map(IslandState.notice) {
    #expect(IslandLook.of(state, in: menuBar) == .card(stem: true))
    #expect(IslandLook.of(state, in: peeking) == .card(stem: true))
  }
  // Plein écran au repos : tout tient dans la bande noire de l’encoche, rien ne descend sur l’app…
  for state in [IslandState.yourTurn(waiting, others: 0), .drift(waiting, seconds: 500, others: 0),
                .notice(.limitReached(resetAt: nil)), .notice(.limitsReset), .notice(.seanceStarted(until: since))] {
    #expect(IslandLook.of(state, in: fullScreen) == .strip)
  }
  // … sauf le bilan de fin de séance, qui a des boutons.
  #expect(IslandLook.of(.notice(.seanceEnded(summary)), in: fullScreen) == .card(stem: false))
  // Survolé, le bandeau s’ouvre d’un bloc depuis le haut de l’écran, sans tige : rien ne glisse sous la barre.
  for state in [IslandState.yourTurn(waiting, others: 0), .drift(waiting, seconds: 500, others: 0)] {
    #expect(IslandLook.of(state, in: fullScreen, expanded: true) == .card(stem: false))
  }
  // Une annonce ne s’ouvre pas.
  #expect(IslandLook.of(.notice(.limitsReset), in: fullScreen, expanded: true) == .strip)
  // Barre des menus descendue pour s’en servir : l’îlot s’efface le temps qu’elle reste là.
  for state in [IslandState.yourTurn(waiting, others: 0), .drift(waiting, seconds: 500, others: 0), .notice(.limitsReset)] {
    #expect(IslandLook.of(state, in: fullScreenMenus) == .tucked)
  }
  #expect(IslandLook.of(.notice(.seanceEnded(summary)), in: fullScreenMenus) == .card(stem: true))
  #expect(IslandLook.of(.calm(working: [busy]), in: fullScreenMenus) == .tucked)
}

@Test func `cards and the strip take the pointer`() {
  #expect(IslandLook.card(stem: true).takesPointer)
  #expect(IslandLook.card(stem: false).takesPointer)
  #expect(IslandLook.strip.takesPointer)
  #expect(!IslandLook.ears.takesPointer)
  #expect(!IslandLook.tucked.takesPointer)
}

@Test func `in full screen the strip spreads across the band, and opens from the top of the screen`() {
  let width = 185 + 2 * IslandMetrics.stripEarWidth
  for state in [IslandState.yourTurn(waiting, others: 2), .drift(waiting, seconds: 600, others: 0), .notice(.limitsReset)] {
    let strip = IslandMetrics.metrics(for: state, expanded: false, notch: notch, context: fullScreen)
    #expect(strip == IslandMetrics(width: width, height: 32, radius: 10, shoulder: 0, stemWidth: width))
  }
  let open = IslandMetrics.metrics(for: .yourTurn(waiting, others: 0), expanded: true, notch: notch, context: fullScreen)
  #expect(open.width == IslandMetrics.focusWidth && open.stemWidth == open.width && open.shoulder == 0)
  #expect(open.height == 32 + IslandMetrics.titleBand(for: .yourTurn(waiting, others: 0)) + IslandMetrics.briefHeight)
}

@Test func `with the menu bar visible nothing is wider than the notch inside it, except the peek`() {
  // La tige déborde de 2 pt de chaque côté de l’encoche : aucun liseré clair entre l’encoche et l’îlot.
  let states = [IslandState.idle, .calm(working: [busy]), .yourTurn(waiting, others: 0), .drift(waiting, seconds: 600, others: 1)]
    + notices.map(IslandState.notice)
  for state in states {
    for expanded in [false, true] {
      #expect(IslandMetrics.metrics(for: state, expanded: expanded, notch: notch, context: menuBar).stemWidth <= notch.width + IslandMetrics.notchBleed)
    }
  }
  let ears = IslandMetrics.metrics(for: .calm(working: [busy]), expanded: false, notch: notch, context: peeking)
  #expect(ears == IslandMetrics(width: 185 + 2 * IslandMetrics.earWidth, height: 32, radius: 10, shoulder: 0, stemWidth: 185 + 2 * IslandMetrics.earWidth))
  // Au calme, barre des menus visible, sans survol : rien, comme au repos.
  #expect(IslandMetrics.metrics(for: .calm(working: [busy]), expanded: false, notch: notch, context: menuBar)
    == IslandMetrics.metrics(for: .idle, expanded: false, notch: notch, context: menuBar))
}

@Test func `in full screen the seance end card loses its stem and keeps its size`() {
  let end = IslandState.notice(.seanceEnded(summary))
  let withStem = IslandMetrics.metrics(for: end, expanded: false, notch: notch, context: menuBar)
  let without = IslandMetrics.metrics(for: end, expanded: false, notch: notch, context: fullScreen)
  #expect(without.width == withStem.width)
  #expect(without.stemWidth == without.width)
  #expect(without.shoulder == 0)
  #expect(without.height == withStem.height - withStem.shoulder)
}

@Test func `notices are compact cards and the seance end card fits in the panel`() {
  let limit = IslandMetrics.metrics(for: .notice(.limitReached(resetAt: nil)), expanded: false, notch: notch, context: menuBar)
  #expect(limit == IslandMetrics(width: IslandMetrics.compactWidth, height: 32 + 6 + 40, radius: 20, shoulder: 6, stemWidth: 185 + IslandMetrics.notchBleed))
  // L’ouverture au survol ne s’applique pas aux annonces.
  #expect(IslandMetrics.metrics(for: .notice(.limitsReset), expanded: true, notch: notch, context: menuBar).height == limit.height)
  let end = IslandMetrics.metrics(for: .notice(.seanceEnded(summary)), expanded: false, notch: notch, context: menuBar)
  #expect(end.width == IslandMetrics.focusWidth)
  #expect(end.height == 32 + 6 + 46 + IslandMetrics.seanceEndBody)
  #expect(end.height <= 280)
}

@Test func `notices move like alerts and settle away`() {
  let limit = IslandState.notice(.limitReached(resetAt: nil))
  #expect(IslandTransition.kind(from: .idle, to: limit, cause: .events) == .alert)
  #expect(IslandTransition.kind(from: .calm(working: [busy]), to: limit, cause: .events) == .alert)
  #expect(IslandTransition.kind(from: limit, to: .idle, cause: .events) == .settle)
  #expect(IslandTransition.kind(from: limit, to: .yourTurn(waiting, others: 0), cause: .events) == .settle)
  #expect(IslandTransition.kind(from: .yourTurn(waiting, others: 0), to: limit, cause: .events) == .settle)
  #expect(IslandTransition.kind(from: limit, to: .notice(.limitsReset), cause: .events) == .settle)
  #expect(IslandTransition.kind(from: limit, to: limit, cause: .events) == .none)
  // Raccourci clavier : jamais animé.
  #expect(IslandTransition.kind(from: .idle, to: .notice(.seanceStarted(until: since)), cause: .keyboard) == .none)
}

// MARK: Annonces

@Test func `a notice shows for its duration, longer while hovered`() {
  var queue = NoticeQueue()
  let t0 = Date(timeIntervalSince1970: 1_000)
  queue.post(.limitReached(resetAt: nil), now: t0)
  #expect(queue.current?.notice == .limitReached(resetAt: nil))
  #expect(queue.advance(now: t0.addingTimeInterval(7.9), hovered: false).isEmpty)
  #expect(queue.advance(now: t0.addingTimeInterval(9), hovered: true).isEmpty)
  #expect(queue.current != nil)
  #expect(queue.advance(now: t0.addingTimeInterval(9.1), hovered: false) == [.limitReached(resetAt: nil)])
  #expect(queue.current == nil)
}

@Test func `the seance end card goes first and the others wait their turn`() {
  var queue = NoticeQueue()
  let t0 = Date(timeIntervalSince1970: 1_000)
  queue.post(.limitReached(resetAt: nil), now: t0)
  queue.post(.seanceEnded(summary), now: t0.addingTimeInterval(1))
  #expect(queue.current == NoticeQueue.Shown(notice: .seanceEnded(summary), since: t0.addingTimeInterval(1)))
  queue.post(.limitsReset, now: t0.addingTimeInterval(2))
  #expect(queue.pending == [.limitsReset, .limitReached(resetAt: nil)])
  // Une même annonce n’est jamais en double.
  queue.post(.limitReached(resetAt: t0), now: t0.addingTimeInterval(3))
  #expect(queue.pending == [.limitsReset, .limitReached(resetAt: t0)])
  #expect(queue.advance(now: t0.addingTimeInterval(21), hovered: false) == [.seanceEnded(summary)])
  #expect(queue.current == NoticeQueue.Shown(notice: .limitsReset, since: t0.addingTimeInterval(21)))
  queue.dismiss(now: t0.addingTimeInterval(22)) { _ in true }
  #expect(queue.current == nil)
  #expect(queue.pending.isEmpty)
}

@Test func `dismissing the shown notice brings the next one`() {
  var queue = NoticeQueue()
  let t0 = Date(timeIntervalSince1970: 1_000)
  queue.post(.seanceEnded(summary), now: t0)
  queue.post(.limitsReset, now: t0)
  queue.dismiss(now: t0.addingTimeInterval(5)) { if case .seanceEnded = $0 { true } else { false } }
  #expect(queue.current == NoticeQueue.Shown(notice: .limitsReset, since: t0.addingTimeInterval(5)))
}

// MARK: Textes

private let paris: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  return calendar
}()

private func paris(_ hour: Int, _ minute: Int = 0, day: Int = 4) -> Date {
  paris.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

@Test func `clock times and durations in French typography`() {
  #expect(IslandText.clock(paris(2, 20), calendar: paris) == "2\u{202F}h\u{202F}20")
  #expect(IslandText.clock(paris(14, 0), calendar: paris) == "14\u{202F}h")
  #expect(IslandText.duration(seconds: 0) == "0\u{202F}min")
  #expect(IslandText.duration(seconds: 2_520) == "42\u{202F}min")
  #expect(IslandText.duration(seconds: 3_900) == "1\u{202F}h\u{202F}05")
  #expect(IslandText.duration(seconds: 7_200) == "2\u{202F}h")
}

@Test func `limit and seance texts`() {
  #expect(IslandText.limitReached(resetAt: paris(2, 20, day: 5), now: paris(22, 0), calendar: paris)
    == "Limite atteinte · reprise à 2\u{202F}h\u{202F}20")
  #expect(IslandText.limitReached(resetAt: nil, now: paris(22, 0), calendar: paris) == "Limite atteinte · reprise inconnue")
  #expect(IslandText.limitReached(resetAt: paris(9, 0, day: 7), now: paris(22, 0), calendar: paris)
    == "Limite atteinte · reprise lundi à 9\u{202F}h")
  #expect(IslandText.seanceUntil(paris(18, 0), calendar: paris) == "Séance jusqu’à 18\u{202F}h")
  #expect(IslandText.extend == "Prolonger")
  #expect(IslandText.resetNotification(sessions: 0).body == "Tes agents peuvent reprendre.")
  #expect(IslandText.resetNotification(sessions: 1).body == "1 session à relancer.")
  #expect(IslandText.resetNotification(sessions: 3).body == "3 sessions à relancer.")
  #expect(IslandText.resetNotification(sessions: 3).title == "Limites réinitialisées")
  for text in [IslandText.seanceEnded, IslandText.limitsReset, IslandText.usefulWork, IslandText.resumes, IslandText.drift] {
    #expect(!text.contains("'"))
  }
}

@Test func `every shape fits in the panel canvas, whatever the notch`() {
  // Une forme plus large que le panneau l’élargit vers la droite seulement : tout l’îlot se décale de l’encoche.
  let states = [IslandState.idle, .calm(working: [busy]), .yourTurn(waiting, others: 2), .drift(waiting, seconds: 900, others: 1)]
    + notices.map(IslandState.notice)
  for notchWidth in [CGFloat(160), 185, 230] {
    let size = CGSize(width: notchWidth, height: 38)
    let canvas = IslandMetrics.canvas(notch: size)
    for state in states {
      for context in [menuBar, peeking, fullScreen] {
        for expanded in [false, true] {
          let metrics = IslandMetrics.metrics(for: state, expanded: expanded, notch: size, context: context)
          #expect(metrics.width <= canvas.width)
          #expect(metrics.height <= canvas.height)
        }
      }
    }
  }
}
