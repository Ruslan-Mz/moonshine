import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import MoonShineMac

/// The status bar's freshness ladder (`design/screens/settings.md` § Status bar).
@Suite struct FreshnessTests {
  let finished = DemoEnvironment.now

  func after(_ seconds: TimeInterval) -> Freshness {
    Freshness(finishedAt: finished, now: finished.addingTimeInterval(seconds))
  }

  @Test func theLadderStepsAtAMinuteAnHourAndADay() {
    #expect(after(0) == .justNow)
    #expect(after(59) == .justNow)
    #expect(after(-300) == .justNow)
    #expect(after(60) == .minutes(1))
    #expect(after(59 * 60) == .minutes(59))
    #expect(after(60 * 60) == .hours(1))
    #expect(after(23 * 3_600 + 59 * 60) == .hours(23))
    #expect(after(24 * 3_600) == .day(finished))
  }

  /// `Updated on <day>` names the year only when it is not the current one.
  @Test func theDayNamesTheYearOnlyWhenItIsNotTheCurrentOne() {
    let english = Locale(identifier: "en_GB")
    func day(today: Date) -> String {
      TodayFormat.lastDate(
        finished, today: today, timeZone: DemoVault.calendar.timeZone, locale: english)
    }
    #expect(day(today: finished.addingTimeInterval(30 * 86_400)) == "1 October")
    #expect(day(today: finished.addingTimeInterval(120 * 86_400)) == "1 October 2026")
  }

  /// The catalog's Russian forms, looked up in the app's `ru.lproj`.
  @Test func russianFormsResolveFromTheCatalog() throws {
    let path = try #require(Bundle.main.path(forResource: "ru", ofType: "lproj"))
    let ru = try #require(Bundle(path: path))
    let russian = Locale(identifier: "ru")
    func format(_ key: String, _ value: CVarArg) -> String {
      String(
        format: ru.localizedString(forKey: key, value: nil, table: nil), locale: russian, value)
    }
    #expect(
      ru.localizedString(forKey: "Updated just now", value: nil, table: nil)
        == "Обновлено только что")
    #expect(format("Updated %lld min ago", 3) == "Обновлено 3 мин назад")
    #expect(format("Updated %lld h ago", 21) == "Обновлено 21 ч назад")
    let day = TodayFormat.lastDate(
      finished, today: finished, timeZone: DemoVault.calendar.timeZone, locale: russian)
    #expect(format("Updated on %@", day) == "Обновлено 1 октября")
    // The hours read without a commit (U-17, decisions A).
    #expect(
      ru.localizedString(forKey: "Hours updated just now", value: nil, table: nil)
        == "Часы обновлены только что")
    #expect(format("Hours updated %lld min ago", 2) == "Часы обновлены 2 мин назад")
    #expect(format("Hours updated %lld h ago", 5) == "Часы обновлены 5 ч назад")
    #expect(format("Hours updated on %@", day) == "Часы обновлены 1 октября")
  }

  /// U-17, decisions A: the not-running note is short in the bar, which cut it in Russian at 1100
  /// wide beside one more note; its longer words are its tooltip and VoiceOver label.
  @Test func onlyTheNotRunningNoteHasLongerWords() throws {
    #expect(StatusBar.longWords(.notRunning) != nil)
    for note: LiveNote in [.omniFocusUnreadable, .importUnfinished, .mappingInvalid] {
      #expect(StatusBar.longWords(note) == nil)
    }
    let path = try #require(Bundle.main.path(forResource: "ru", ofType: "lproj"))
    let ru = try #require(Bundle(path: path))
    #expect(
      ru.localizedString(forKey: "OmniFocus is not running", value: nil, table: nil)
        == "OmniFocus не запущен")
    #expect(
      ru.localizedString(
        forKey: "OmniFocus is not running — tasks and vault from the last import", value: nil,
        table: nil) == "OmniFocus не запущен — задачи и хранилище из последнего импорта")
  }
}
