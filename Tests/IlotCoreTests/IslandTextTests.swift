import Foundation
import Testing
@testable import IlotCore

private let since = Date(timeIntervalSince1970: 0)

@Test func `subtitle names the reason and spells out the other sessions`() {
  #expect(IslandText.subtitle(phase: .waiting(.permission, since: since), others: 0, drifting: false) == "Une autorisation est demandée")
  #expect(IslandText.subtitle(phase: .waiting(.question, since: since), others: 1, drifting: false) == "Une question t’est posée · 1 autre")
  #expect(IslandText.subtitle(phase: .waiting(.finished, since: since), others: 2, drifting: false) == "Terminé, à relire · 2 autres")
}

@Test func `drift subtitle says you are elsewhere, the time sits beside the title`() {
  #expect(IslandText.subtitle(phase: .waiting(.finished, since: since), others: 0, drifting: true) == "Tu es ailleurs")
  #expect(IslandText.subtitle(phase: .waiting(.permission, since: since), others: 3, drifting: true) == "Tu es ailleurs · 3 autres")
}

@Test func `elapsed time uses a narrow no-break space before the unit`() {
  #expect(IslandText.elapsed(seconds: 0) == "1\u{202F}min")
  #expect(IslandText.elapsed(seconds: 179) == "2\u{202F}min")
  #expect(IslandText.elapsed(seconds: 3_599) == "59\u{202F}min")
  #expect(IslandText.elapsed(seconds: 3_600) == "1\u{202F}h")
  #expect(IslandText.elapsed(seconds: 3_900) == "1\u{202F}h\u{202F}05")
}

@Test func `subtitle is emphasised after five minutes of drift`() {
  #expect(IslandText.emphasizesSubtitle(driftSeconds: nil) == false)
  #expect(IslandText.emphasizesSubtitle(driftSeconds: 299) == false)
  #expect(IslandText.emphasizesSubtitle(driftSeconds: 300) == true)
}

@Test func `agent count and verb read as French`() {
  #expect(IslandText.agents(1) == "1 agent")
  #expect(IslandText.agents(3) == "3 agents")
  #expect(IslandText.waiting == "t’attend")
}
