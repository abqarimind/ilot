import Testing
@testable import IlotCore

@Test func `hour labels thin out when the frise is narrow`() {
  // Huit heures sur 840 pt : 120 pt entre deux heures, chacune garde son libellé.
  #expect(DayAxis.labelStride(ticks: 8, width: 840) == 1)
  // Les mêmes huit heures sur 250 pt : une sur deux.
  #expect(DayAxis.labelStride(ticks: 8, width: 250) == 2)
  // Très étroit : une sur trois au moins.
  #expect(DayAxis.labelStride(ticks: 8, width: 100) >= 3)
  #expect(DayAxis.labelStride(ticks: 1, width: 100) == 1)
  #expect(DayAxis.labelStride(ticks: 8, width: 0) == 1)
}
