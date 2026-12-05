import Foundation
import Testing
@testable import IlotCore

@Test func `the sidebar lists every pane once, in groups`() {
  let listed = SettingsPane.groups.flatMap { $0 }
  #expect(listed.count == SettingsPane.allCases.count)
  #expect(Set(listed) == Set(SettingsPane.allCases))
  #expect(listed.first == .general)
}

@Test func `the last pane comes back, an unknown one falls back to General`() {
  #expect(SettingsPane.restored("drift") == .drift)
  #expect(SettingsPane.restored("disparu") == .general)
  #expect(SettingsPane.restored(nil) == .general)
}

@Test func `every pane has a French title and a symbol`() {
  for pane in SettingsPane.allCases {
    #expect(!pane.title.isEmpty)
    #expect(!pane.symbol.isEmpty)
    #expect(!pane.title.contains("'"))
  }
  #expect(SettingsPane.general.title == "Général")
}

@Test func `clock times use a narrow no-break space`() {
  #expect(SettingsText.clock(minutes: 9 * 60) == "9\u{202F}h")
  #expect(SettingsText.clock(minutes: 17 * 60 + 30) == "17\u{202F}h\u{202F}30")
  #expect(SettingsText.clock(minutes: 24 * 60) == "24\u{202F}h")
}

@Test func `drift grace reads in seconds then minutes`() {
  #expect(SettingsText.grace(seconds: 45) == "45\u{202F}s")
  #expect(SettingsText.grace(seconds: 120) == "2\u{202F}min")
  #expect(SettingsText.grace(seconds: 135) == "2\u{202F}min 15\u{202F}s")
}

@Test func `the week total adds the working days only`() {
  var days: [DayHours?] = Array(repeating: DayHours(start: 9 * 60, end: 18 * 60), count: 5)
  days += [nil, nil]
  #expect(SettingsText.weeklyMinutes(WorkHours(days: days)) == 45 * 60)
  #expect(SettingsText.weeklyMinutes(WorkHours(days: [])) == 0)
}

@Test func `hours move by half an hour and never cross`() {
  let day = DayHours(start: 9 * 60, end: 18 * 60)
  #expect(SettingsBounds.movingStart(day, by: 1) == DayHours(start: 9 * 60 + 30, end: 18 * 60))
  #expect(SettingsBounds.movingEnd(day, by: -1) == DayHours(start: 9 * 60, end: 17 * 60 + 30))
  let tight = DayHours(start: 9 * 60, end: 9 * 60 + 30)
  #expect(!SettingsBounds.canMoveStart(tight, by: 1))
  #expect(!SettingsBounds.canMoveEnd(tight, by: -1))
  #expect(SettingsBounds.canMoveStart(tight, by: -1))
  #expect(!SettingsBounds.canMoveStart(DayHours(start: 0, end: 60), by: -1))
  #expect(!SettingsBounds.canMoveEnd(DayHours(start: 0, end: 24 * 60), by: 1))
}

@Test func `drift grace stays between 15 s and 15 min`() {
  #expect(SettingsBounds.movingGrace(15, by: -1) == 15)
  #expect(SettingsBounds.movingGrace(45, by: 1) == 60)
  #expect(SettingsBounds.movingGrace(15 * 60, by: 1) == 15 * 60)
}
