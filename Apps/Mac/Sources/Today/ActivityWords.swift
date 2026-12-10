import Foundation
import MoonShineCore

/// What a line's last activity was, in words (U-3, owner 2026-12-07; `design/copy.md`): the
/// tooltip and VoiceOver of Last activity, and the quiet card's `Last:` for logged time. Neutral
/// facts (CLAUDE.md rule 8); "h" sits next to real time data, the logged minutes.
enum ActivityWords {
  /// `task completed 2 December` · `1 h 30 min on 2 December, workbook`. A native day has no
  /// source word: no native source writes entries yet (`TimeEntrySource`; the timer is TM1).
  static func detail(_ event: ActivityEvent, today: Date, timeZone: TimeZone, locale: Locale)
    -> String
  {
    switch event {
    case .completed(_, let day):
      let date = TodayFormat.lastDay(day, today: today, timeZone: timeZone, locale: locale)
      return TodayFormat.localized("task completed \(date)", locale)
    case .logged(let logged):
      let (length, date) = parts(logged, today, timeZone, locale)
      return logged.side == .workbook
        ? TodayFormat.localized("\(length) on \(date), workbook", locale)
        : TodayFormat.localized("\(length) on \(date)", locale)
    }
  }

  /// `Last: 1 h 30 min on 20 November, workbook`.
  static func quietLast(_ logged: LoggedDay, today: Date, timeZone: TimeZone, locale: Locale)
    -> String
  {
    let (length, date) = parts(logged, today, timeZone, locale)
    return logged.side == .workbook
      ? TodayFormat.localized("Last: \(length) on \(date), workbook", locale)
      : TodayFormat.localized("Last: \(length) on \(date)", locale)
  }

  /// `1 h 30 min` in the estimate's shapes, never with `≈`: these are logged minutes.
  static func length(_ minutes: Int, _ locale: Locale) -> String {
    switch TodayFormat.duration(minutes) {
    case .minutes(let minutes): TodayFormat.localized("\(minutes) min", locale)
    case .hours(let hours): TodayFormat.localized("\(hours) h", locale)
    case .hoursAndMinutes(let hours, let minutes):
      TodayFormat.localized("\(hours) h \(minutes) min", locale)
    }
  }

  private static func parts(
    _ logged: LoggedDay, _ today: Date, _ timeZone: TimeZone, _ locale: Locale
  ) -> (length: String, date: String) {
    let date = TodayFormat.lastDay(logged.day, today: today, timeZone: timeZone, locale: locale)
    return (length(logged.minutes, locale), date)
  }
}
