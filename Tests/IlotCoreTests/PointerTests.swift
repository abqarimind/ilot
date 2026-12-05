import CoreGraphics
import Testing
@testable import IlotCore

private let stem = CGRect(x: 100, y: 248, width: 185, height: 32)
private let bigCard = CGRect(x: 0, y: 0, width: 400, height: 242)
private let smallCard = CGRect(x: 0, y: 196, width: 400, height: 46)

@Test func `a shrinking zone keeps the old rects for a moment`() {
  var zone = HitZone()
  #expect(zone.zone(for: [stem, bigCard], now: 10) == [stem, bigCard])
  #expect(zone.zone(for: [stem, smallCard], now: 10.1).contains(bigCard))
  #expect(zone.zone(for: [stem, smallCard], now: 10.44).contains(bigCard))
  #expect(zone.zone(for: [stem, smallCard], now: 10.46) == [stem, smallCard])
}

@Test func `a growing zone applies at once`() {
  var zone = HitZone()
  #expect(zone.zone(for: [stem, smallCard], now: 0) == [stem, smallCard])
  #expect(zone.zone(for: [stem, bigCard], now: 0.01) == [stem, bigCard])
  #expect(zone.zone(for: [], now: 1) == [stem, bigCard])
  #expect(zone.zone(for: [], now: 2) == [])
}

@Test func `pointer speed comes from the last two samples`() {
  var speed = PointerSpeed()
  #expect(speed.record(CGPoint(x: 0, y: 0), at: 1) == 0)
  #expect(abs(speed.record(CGPoint(x: 30, y: 40), at: 1.05) - 1_000) < 0.01)
  #expect(speed.record(CGPoint(x: 30, y: 40), at: 1.05) == 0)
  #expect(abs(speed.record(CGPoint(x: 33, y: 44), at: 1.1) - 100) < 0.01)
}
