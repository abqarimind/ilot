import Foundation
import Testing
@testable import IlotCore

private let since = Date(timeIntervalSince1970: 0)
private let a = Session(id: "a", cwd: "/p/a", phase: .waiting(.finished, since: since))
private let b = Session(id: "b", cwd: "/p/b", phase: .waiting(.permission, since: since))
private let w = Session(id: "w", cwd: "/p/w", phase: .working(since: since))

@Test func `changing app never animates`() {
  #expect(IslandTransition.kind(from: .yourTurn(a, others: 0), to: .drift(a, seconds: 500, others: 0), cause: .frontmost) == .none)
  #expect(IslandTransition.kind(from: .drift(a, seconds: 500, others: 0), to: .yourTurn(a, others: 0), cause: .frontmost) == .none)
}

@Test func `a session that starts waiting is an alert`() {
  #expect(IslandTransition.kind(from: .idle, to: .yourTurn(a, others: 0), cause: .events) == .alert)
  #expect(IslandTransition.kind(from: .calm(working: [w]), to: .yourTurn(a, others: 0), cause: .events) == .alert)
}

@Test func `leaving focus or switching idle and calm settles`() {
  #expect(IslandTransition.kind(from: .yourTurn(a, others: 0), to: .calm(working: [w]), cause: .events) == .settle)
  #expect(IslandTransition.kind(from: .idle, to: .calm(working: [w]), cause: .events) == .settle)
  #expect(IslandTransition.kind(from: .yourTurn(a, others: 1), to: .yourTurn(b, others: 0), cause: .events) == .settle)
}

@Test func `drift animates only when its level changes`() {
  #expect(IslandTransition.kind(from: .drift(a, seconds: 178, others: 0), to: .drift(a, seconds: 179, others: 0), cause: .events) == .none)
  #expect(IslandTransition.kind(from: .drift(a, seconds: 179, others: 0), to: .drift(a, seconds: 180, others: 0), cause: .events) == .escalate)
  #expect(IslandTransition.kind(from: .yourTurn(a, others: 0), to: .drift(a, seconds: 45, others: 0), cause: .events) == .none)
}

@Test func `content updates of the same state do not animate`() {
  #expect(IslandTransition.kind(from: .calm(working: [w]), to: .calm(working: [w, w]), cause: .events) == .none)
  #expect(IslandTransition.kind(from: .yourTurn(a, others: 0), to: .yourTurn(a, others: 2), cause: .events) == .none)
}
