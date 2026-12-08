import Foundation
import Testing
@testable import IlotCore

/// Le calendrier des tests : grégorien, Paris, la semaine commence le lundi.
var loopCalendar: Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
  calendar.firstWeekday = 2
  return calendar
}

/// Une date de décembre 2026 à Paris (le 8 est un mardi, le 10 un jeudi).
func loopDate(_ month: Int, _ day: Int, _ hour: Int = 10, year: Int = 2026) -> Date {
  loopCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

func loopDay(_ month: Int, _ day: Int, year: Int = 2026) -> Date {
  loopCalendar.date(from: DateComponents(year: year, month: month, day: day))!
}

@Suite("Le rythme d’une boucle")
struct LoopRhythmTests {
  @Test func `le rythme se lit en français, avec tolérance`() {
    #expect(LoopRhythm.parse("chaque jour") == .daily)
    #expect(LoopRhythm.parse("Tous les jours") == .daily)
    #expect(LoopRhythm.parse("quotidien") == .daily)
    #expect(LoopRhythm.parse("chaque jeudi") == .weekly(weekday: 5))
    #expect(LoopRhythm.parse("Chaque semaine, le jeudi") == .weekly(weekday: 5))
    #expect(LoopRhythm.parse("tous les jeudis") == .weekly(weekday: 5))
    #expect(LoopRhythm.parse("chaque dimanche") == .weekly(weekday: 1))
    #expect(LoopRhythm.parse("chaque semaine") == .weekly(weekday: 2))
    #expect(LoopRhythm.parse("toutes les deux semaines le lundi") == .biweekly(weekday: 2, anchor: nil))
    #expect(LoopRhythm.parse("une semaine sur deux, le mardi") == .biweekly(weekday: 3, anchor: nil))
    #expect(LoopRhythm.parse("un vendredi sur deux") == .biweekly(weekday: 6, anchor: nil))
    #expect(LoopRhythm.parse("chaque mois le 5") == .monthly(.day(5)))
    #expect(LoopRhythm.parse("le 1er de chaque mois") == .monthly(.day(1)))
    #expect(LoopRhythm.parse("chaque mois le dernier jour") == .monthly(.last))
    #expect(LoopRhythm.parse("le dernier jour du mois") == .monthly(.last))
    #expect(LoopRhythm.parse("chaque mois") == .monthly(.day(1)))
    #expect(LoopRhythm.parse("chaque mois le 31") == .monthly(.last))
  }

  @Test func `le rythme se lit en anglais`() {
    #expect(LoopRhythm.parse("daily") == .daily)
    #expect(LoopRhythm.parse("every day") == .daily)
    #expect(LoopRhythm.parse("every thursday") == .weekly(weekday: 5))
    #expect(LoopRhythm.parse("Weekly on Thursday") == .weekly(weekday: 5))
    #expect(LoopRhythm.parse("thursdays") == .weekly(weekday: 5))
    #expect(LoopRhythm.parse("every two weeks on monday") == .biweekly(weekday: 2, anchor: nil))
    #expect(LoopRhythm.parse("every other friday") == .biweekly(weekday: 6, anchor: nil))
    #expect(LoopRhythm.parse("biweekly on tuesday") == .biweekly(weekday: 3, anchor: nil))
    #expect(LoopRhythm.parse("monthly on 5") == .monthly(.day(5)))
    #expect(LoopRhythm.parse("monthly on the 5th") == .monthly(.day(5)))
    #expect(LoopRhythm.parse("every month on the 21st") == .monthly(.day(21)))
    #expect(LoopRhythm.parse("monthly on the last day") == .monthly(.last))
  }

  @Test func `aucun, vide ou incompréhensible : pas de rythme`() {
    #expect(LoopRhythm.parse("aucun") == nil)
    #expect(LoopRhythm.parse("none") == nil)
    #expect(LoopRhythm.parse("") == nil)
    #expect(LoopRhythm.parse("quand j’ai le temps") == nil)
    #expect(LoopRhythm.parse("chaque mois le 0") == .monthly(.day(1)))
  }

  @Test func `chaque rythme s’écrit dans chaque langue et se relit identique`() {
    let all: [LoopRhythm] = [.daily, .weekly(weekday: 5), .weekly(weekday: 1), .biweekly(weekday: 2, anchor: nil),
                             .monthly(.day(5)), .monthly(.day(1)), .monthly(.last)]
    #expect(all.map { $0.written(in: .french) } == [
      "chaque jour", "chaque jeudi", "chaque dimanche", "toutes les deux semaines le lundi", "chaque mois le 5",
      "chaque mois le 1er", "chaque mois le dernier jour",
    ])
    #expect(all.map { $0.written(in: .english) } == [
      "daily", "every thursday", "every sunday", "every two weeks on monday", "monthly on the 5th",
      "monthly on the 1st", "monthly on the last day",
    ])
    for rhythm in all {
      #expect(LoopRhythm.parse(rhythm.written(in: .french)) == rhythm)
      #expect(LoopRhythm.parse(rhythm.written(in: .english)) == rhythm)
    }
    #expect(LoopRhythm.monthly(.day(22)).written(in: .english) == "monthly on the 22nd")
    #expect(LoopRhythm.monthly(.day(13)).written(in: .english) == "monthly on the 13th")
  }

  @Test func `le texte court de l’interface`() {
    #expect(LoopRhythm.daily.label == "Chaque jour")
    #expect(LoopRhythm.weekly(weekday: 5).label == "Chaque jeudi")
    #expect(LoopRhythm.biweekly(weekday: 2, anchor: loopDay(12, 7)).label == "Un lundi sur deux")
    #expect(LoopRhythm.monthly(.day(5)).label == "Le 5 de chaque mois")
    #expect(LoopRhythm.monthly(.day(1)).label == "Le 1er de chaque mois")
    #expect(LoopRhythm.monthly(.last).label == "Le dernier jour du mois")
  }

  @Test func `la prochaine date du rythme, à partir d’un jour`() {
    let cal = loopCalendar
    // Mardi 8 décembre.
    #expect(LoopRhythm.daily.occurrence(onOrAfter: loopDate(12, 8), calendar: cal) == loopDay(12, 8))
    #expect(LoopRhythm.weekly(weekday: 5).occurrence(onOrAfter: loopDate(12, 8), calendar: cal) == loopDay(12, 10))
    #expect(LoopRhythm.weekly(weekday: 3).occurrence(onOrAfter: loopDate(12, 8), calendar: cal) == loopDay(12, 8))
    #expect(LoopRhythm.monthly(.day(5)).occurrence(onOrAfter: loopDate(12, 8), calendar: cal) == loopDay(1, 5, year: 2027))
    #expect(LoopRhythm.monthly(.last).occurrence(onOrAfter: loopDate(2, 3, year: 2027), calendar: cal)
      == loopDay(2, 28, year: 2027))
    // Un lundi sur deux, ancré le lundi 30 novembre : le 14 décembre, pas le 7.
    let biweekly = LoopRhythm.biweekly(weekday: 2, anchor: loopDate(11, 30))
    #expect(biweekly.occurrence(onOrAfter: loopDate(12, 1), calendar: cal) == loopDay(12, 14))
    #expect(biweekly.occurrence(onOrAfter: loopDate(12, 14), calendar: cal) == loopDay(12, 14))
  }

  @Test func `l’échéance d’un cycle est la date du rythme qui suit celle qu’il a prise`() {
    let cal = loopCalendar
    let weekly = LoopRhythm.weekly(weekday: 5)
    // Commencé le jeudi 3 : prochaine échéance le jeudi 10.
    #expect(weekly.due(cycleStartedAt: loopDate(12, 3), calendar: cal) == loopDay(12, 10))
    // Commencé un jour en avance (mercredi 9), il compte pour le jeudi 10 : échéance le 17.
    #expect(weekly.due(cycleStartedAt: loopDate(12, 9), calendar: cal) == loopDay(12, 17))
    // Commencé un jour en retard (vendredi 11), il compte pour le jeudi 10 : échéance le 17.
    #expect(weekly.due(cycleStartedAt: loopDate(12, 11), calendar: cal) == loopDay(12, 17))
    #expect(LoopRhythm.daily.due(cycleStartedAt: loopDate(12, 8, 23), calendar: cal) == loopDay(12, 9))
    #expect(LoopRhythm.monthly(.day(5)).due(cycleStartedAt: loopDate(12, 4), calendar: cal)
      == loopDay(1, 5, year: 2027))
    // Sans ancre, deux semaines après le jour le plus proche du début.
    #expect(LoopRhythm.biweekly(weekday: 2, anchor: nil).due(cycleStartedAt: loopDate(12, 8), calendar: cal)
      == loopDay(12, 21))
    // Ancré le lundi 30 novembre : commencé le 8, il compte pour le 14 (le plus proche) ; échéance le 28.
    #expect(LoopRhythm.biweekly(weekday: 2, anchor: loopDate(11, 30)).due(cycleStartedAt: loopDate(12, 8), calendar: cal)
      == loopDay(12, 28))
    #expect(LoopRhythm.biweekly(weekday: 2, anchor: loopDate(11, 30)).due(cycleStartedAt: loopDate(12, 1), calendar: cal)
      == loopDay(12, 14))
  }

  @Test func `la durée d’un rythme, pour dire qu’une boucle s’est tue`() {
    let cal = loopCalendar
    let weekly = LoopRhythm.weekly(weekday: 5)
    #expect(!weekly.isSilent(since: loopDate(12, 1), now: loopDate(12, 8, 20), calendar: cal))
    #expect(weekly.isSilent(since: loopDate(12, 1), now: loopDate(12, 9, 8), calendar: cal))
    #expect(weekly.isSilent(since: nil, now: loopDate(12, 9), calendar: cal))
    #expect(LoopRhythm.daily.isSilent(since: loopDate(12, 6, 22), now: loopDate(12, 8), calendar: cal))
    #expect(!LoopRhythm.daily.isSilent(since: loopDate(12, 7, 22), now: loopDate(12, 8), calendar: cal))
    #expect(!LoopRhythm.monthly(.day(5)).isSilent(since: loopDate(11, 9), now: loopDate(12, 8), calendar: cal))
    #expect(LoopRhythm.monthly(.day(5)).isSilent(since: loopDate(11, 7), now: loopDate(12, 8), calendar: cal))
  }

  @Test func `le rythme se garde en JSON, ancre comprise ; un rythme inconnu ne se lit pas`() throws {
    let all: [LoopRhythm] = [.daily, .weekly(weekday: 5), .biweekly(weekday: 2, anchor: loopDay(11, 30)),
                             .biweekly(weekday: 4, anchor: nil), .monthly(.day(28)), .monthly(.last)]
    for rhythm in all {
      let data = try JSONEncoder().encode(rhythm)
      #expect(try JSONDecoder().decode(LoopRhythm.self, from: data) == rhythm)
    }
    #expect(throws: (any Error).self) {
      try JSONDecoder().decode(LoopRhythm.self, from: Data(#"{"kind":"yearly"}"#.utf8))
    }
    #expect(throws: (any Error).self) {
      try JSONDecoder().decode(LoopRhythm.self, from: Data(#"{"kind":"weekly","weekday":9}"#.utf8))
    }
  }

  @Test func `les jours du menu, du lundi au dimanche`() {
    #expect(LoopRhythm.weekdays == [2, 3, 4, 5, 6, 7, 1])
    #expect(LoopRhythm.weekdays.map(LoopRhythm.weekdayName) == [
      "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche",
    ])
  }
}

@Suite("La clé rythme d’un playbook")
struct PlaybookRhythmKeyTests {
  private let lettre = """
    # Lettre du jeudi
    source: Atelier Démo
    rythme: chaque jeudi

    Une lettre courte, chaque semaine.

    ## Rédaction
    fichiers: brouillon.md
    sortie: La lettre est prête.
    prompt: Écris la lettre.
    """

  @Test func `un playbook propose un rythme en tête, en français ou en anglais`() throws {
    let french = try #require(Playbook.parse(markdown: lettre, id: "lettre"))
    #expect(french.rhythm == .weekly(weekday: 5))
    #expect(french.method == "Une lettre courte, chaque semaine.")
    let english = try #require(Playbook.parse(markdown: lettre.replacingOccurrences(of: "rythme: chaque jeudi",
                                                                                     with: "rhythm: monthly on the 5th"),
                                              id: "lettre"))
    #expect(english.rhythm == .monthly(.day(5)))
  }

  @Test func `un playbook ancien, sans la clé, se lit comme avant ; un rythme incompris non plus`() throws {
    let old = try #require(Playbook.parse(markdown: lettre.replacingOccurrences(of: "rythme: chaque jeudi\n", with: ""),
                                          id: "lettre"))
    #expect(old.rhythm == nil)
    #expect(old.markdown == lettre.replacingOccurrences(of: "rythme: chaque jeudi\n", with: "") + "\n")
    let odd = try #require(Playbook.parse(markdown: lettre.replacingOccurrences(of: "chaque jeudi", with: "parfois"),
                                          id: "lettre"))
    #expect(odd.rhythm == nil)
    #expect(odd.method == "Une lettre courte, chaque semaine.")
  }

  @Test func `le rythme s’écrit sous la source, dans la langue du fichier, et se relit identique`() throws {
    let playbook = try #require(Playbook.parse(markdown: lettre, id: "lettre"))
    #expect(playbook.markdown.contains("source: Atelier Démo\nrythme: chaque jeudi\n"))
    let english = playbook.markdown(language: .english)
    #expect(english.contains("source: Atelier Démo\nrhythm: every thursday\n"))
    #expect(Playbook.parse(markdown: english, id: "lettre")?.rhythm == playbook.rhythm)
    #expect(Playbook.parse(markdown: playbook.markdown, id: "lettre") == playbook)
  }

  @Test func `un rythme écrit dans une étape n’y fait rien`() throws {
    let misplaced = lettre.replacingOccurrences(of: "rythme: chaque jeudi\n", with: "")
      .replacingOccurrences(of: "fichiers: brouillon.md", with: "rythme: chaque jour\nfichiers: brouillon.md")
    let playbook = try #require(Playbook.parse(markdown: misplaced, id: "lettre"))
    #expect(playbook.rhythm == nil)
    #expect(playbook.stages.first?.artifacts == ["brouillon.md"])
  }
}
