import Foundation
import MoonShineCore

/// The add-time window's words (`design/copy.md` § Add time): facts about the day and the rows,
/// never about the owner. Activity and line names are the owner's, shown as typed; durations in
/// Time's words.
enum AddTimeWords {
  static func localized(_ value: String.LocalizationValue, _ locale: Locale) -> String {
    TodayFormat.localized(value, locale)
  }

  /// `21:34`.
  static func clock(_ time: ClockTime) -> String {
    String(format: "%02d:%02d", time.hour, time.minute)
  }

  /// `21:34`, for an instant on the zone's clock.
  static func clock(_ date: Date, _ zone: TimeZone) -> String {
    ClockTime(of: date, in: zone).map(clock) ?? ""
  }

  /// `Wed 3 Feb`.
  static func day(_ day: LocalDay, _ zone: TimeZone, _ locale: Locale) -> String {
    guard let start = day.interval(in: zone)?.start else { return day.description }
    let style = Date.FormatStyle(
      locale: locale, calendar: TodayFormat.calendar(zone), timeZone: zone
    ).weekday(.abbreviated).day().month(.abbreviated)
    return start.formatted(style)
  }

  /// The header: `Today · Wed 3 Feb`, `Yesterday · Tue 2 Feb`, or the day alone.
  static func dayTitle(_ shown: LocalDay, today: LocalDay?, _ zone: TimeZone, _ locale: Locale)
    -> String
  {
    let date = day(shown, zone, locale)
    if shown == today { return localized("Today · \(date)", locale) }
    if shown == today?.previous { return localized("Yesterday · \(date)", locale) }
    return date
  }

  /// Every header this language can show at its widest, so the stepper's slot takes the widest
  /// and its arrows never move (U-13): `Today · …` and `Yesterday · …` for every weekday in
  /// every month, with a two-digit day; the day alone is narrower than both.
  static func widestDayTitles(_ zone: TimeZone, _ locale: Locale) -> [String] {
    (1...12).flatMap { month in
      (21...27).compactMap { LocalDay(year: 2027, month: month, day: $0) }.flatMap { day in
        [
          dayTitle(day, today: day, zone, locale),
          dayTitle(day, today: day.adding(days: 1), zone, locale),
        ]
      }
    }
  }

  static func length(_ minutes: Int, _ locale: Locale) -> String {
    minutes > 0 ? ActivityWords.length(minutes, locale) : localized("\(0) min", locale)
  }

  /// `Wed 3 Feb so far · 15 entries · last entry ends 21:34 · 2 without clock times · 45 min`;
  /// "so far" only for today, a past day is over (LT2c-5). `imported from the phone at …` waits
  /// for the import's time (AT-b).
  static func summary(_ stored: AddTimeDay, today: LocalDay?, _ locale: Locale) -> String {
    let date = day(stored.day, stored.zone, locale)
    var parts = [
      stored.day == today ? localized("\(date) so far", locale) : date,
      localized("\(stored.entryCount) entries", locale),
    ]
    if let end = stored.lastEnd {
      parts.append(localized("last entry ends \(clock(end, stored.zone))", locale))
    }
    if stored.untimedCount > 0 {
      parts.append(localized("\(stored.untimedCount) without clock times", locale))
      parts.append(length(stored.untimedMinutes, locale))
    }
    return parts.joined(separator: " · ")
  }

  /// Said when the day did not read in full, so a short count never passes for a short day.
  static func readNote(_ state: AddTimeDay.ReadState, _ locale: Locale) -> String? {
    switch state {
    case .read: nil
    case .partly, .unreadable:
      localized("Stored entries of this day can’t all be read — the count may be short", locale)
    }
  }

  /// A line's emoji and name, a category with `Life ops`, or `Not mapped`.
  static func subject(_ subject: TimeSubject, lines: [Line], _ locale: Locale) -> String {
    switch subject {
    case .line(let id):
      guard let line = lines.first(where: { $0.id == id }) else {
        return localized("Lines no longer listed", locale)
      }
      return TimeWeekScreen.name(.line(line), locale)
    case .lifeOps(let key?):
      let name = TimeWeekScreen.category(key, locale)
      return localized("\(name) · Life ops", locale)
    case .lifeOps(nil): return TimeWeekScreen.name(.lifeOps(nil), locale)
    case .unmapped: return localized("Not mapped", locale)
    }
  }

  /// One fact under a row, or nil for one the row's own columns already say.
  static func fact(
    _ fact: AddTimeFact, activity: String, day: LocalDay, lines: [Line], _ zone: TimeZone,
    _ locale: Locale
  ) -> String {
    switch fact {
    case .chained(let from, let stored):
      let time = clock(from)
      return stored
        ? localized("↳ from the last entry, \(time)", locale)
        : localized("↳ from the row above, \(time)", locale)
    case .notMapped:
      return localized("counted as tracked, kept as “\(activity)”", locale)
    case .ignoredByMapping:
      return localized("ignored in the phone app’s mapping · kept as “\(activity)”", locale)
    case .mappingLineMissing:
      return localized("the phone app’s mapping names a line the budget note doesn’t list", locale)
    case .overlap(let overlap):
      if overlap.sameEntry {
        return localized("⧉ looks like the same entry · both will count", locale)
      }
      let other = subject(overlap.subject, lines: lines, locale)
      let range = "\(clock(overlap.span.start, zone))–\(clock(overlap.span.end, zone))"
      let minutes = length(overlap.minutes, locale)
      return localized("⧉ Overlaps \(other) \(range) by \(minutes) · both will count", locale)
    case .splitsAtMidnight(let before, let after):
      let first = length(before, locale)
      let second = length(after, locale)
      let thisDay = weekday(day, zone, locale)
      let next = day.adding(days: 1).map { weekday($0, zone, locale) } ?? ""
      return localized(
        "splits at midnight · \(first) on \(thisDay), \(second) on \(next)", locale)
    case .onTheNextDay:
      let next = day.adding(days: 1).map { weekday($0, zone, locale) } ?? ""
      return localized("after midnight · on \(next)", locale)
    case .onDay(let other):
      // An entry of the day's list changed onto another day (U-19a).
      return localized("on \(weekday(other, zone, locale))", locale)
    }
  }

  /// `Wed`.
  static func weekday(_ day: LocalDay, _ zone: TimeZone, _ locale: Locale) -> String {
    guard let start = day.interval(in: zone)?.start else { return "" }
    return WeekFormat.weekdayInText(start, timeZone: zone, locale: locale)
  }

  /// A refused row's reason (`add-time.md` § Confirm, undo, refusals). The typed text is shown on
  /// screen only, never logged.
  static func refusal(
    _ refusal: AddTimeRefusal, time: String, line: LineChoice, now: Date, _ zone: TimeZone,
    _ locale: Locale
  ) -> String {
    switch refusal {
    case .noTime:
      return localized(
        "This row has no minutes. Type minutes (25) or a time (22:14–22:40).", locale)
    case .zero: return localized("This row has 0 minutes.", locale)
    case .unreadable:
      let typed = time.trimmingCharacters(in: .whitespaces)
      return localized("“\(typed)” isn’t a time. Type 40, 1:20 or 21:40–22:20.", locale)
    case .endBeforeStart(let start, let end):
      return localized("The end, \(clock(end)), is before the start, \(clock(start)).", locale)
    case .inTheFuture:
      return localized("This row ends after now (\(clock(now, zone))).", locale)
    case .overADay: return localized("This row is longer than a day.", locale)
    case .endsAfterNextMorning:
      return localized("This row ends after 04:00 the next morning.", locale)
    case .endsAfterNoon(let sleep):
      return sleep
        ? localized("This sleep ends after 12:00 the next day.", locale)
        : localized("This row ends after 12:00 the next day.", locale)
    case .noActivity: return localized("This row has time but no activity.", locale)
    case .unknownLine:
      // Only text the owner typed is quoted; a line chosen before and gone since is not typed.
      guard case .unknown(let text) = line else {
        return localized(
          "This line is no longer in the budget note. Choose one, or leave Not mapped.", locale)
      }
      let typed = text.trimmingCharacters(in: .whitespaces)
      return typed.isEmpty
        ? localized(
          "This line is no longer in the budget note. Choose one, or leave Not mapped.", locale)
        : localized(
          "No line or Life ops category is called “\(typed)”. Choose one, or leave Not mapped.",
          locale)
    case .nameNotStorable:
      return localized(
        "This name can’t be stored: it has a line break or a hidden control character, or is over 200 characters.",
        locale)
    }
  }

  /// `4 rows · 1 h 50 min · 2 with clock times`.
  static func rows(_ check: AddTimeCheck, _ locale: Locale) -> String {
    [
      localized("\(check.rowCount) rows", locale), length(check.minutes, locale),
      localized("\(check.withClockTimes) with clock times", locale),
    ].joined(separator: " · ")
  }

  static func footer(_ footer: AddTimeModel.Footer, _ locale: Locale) -> String {
    switch footer {
    case .refused(let count, true):
      localized("Nothing stored — \(count) rows need minutes.", locale)
    case .refused(let count, false):
      localized("Nothing stored — \(count) rows need a fix.", locale)
    case .tooManyEntries: localized("More than 200 entries — store them as two lists.", locale)
    case .notStored:
      localized("Couldn’t store the list — nothing was stored. ⌘↩ tries again.", locale)
    case .earlierListStored:
      localized(
        "An earlier ⌘↩ stored this list with other values — nothing was stored now.", locale)
    case .earlierNotUndone:
      localized("Couldn’t undo the earlier list — nothing changed.", locale)
    case .quitHeld(let count):
      localized("\(count) typed, not stored yet · ⌘↩ stores them, ⌘Q again quits", locale)
    }
  }

  static func notice(_ notice: AddTimeModel.Notice, _ zone: TimeZone, _ locale: Locale) -> String {
    switch notice {
    case .stored(let count, let minutes, let shown):
      let entries = localized("\(count) entries", locale)
      let date = day(shown, zone, locale)
      return localized("✓ Stored \(entries) for \(date) · \(length(minutes, locale))", locale)
    case .undoFailed: return localized("Couldn’t undo Add Time — nothing changed.", locale)
    case .listUndoFailed: return localized("Couldn’t undo — nothing changed.", locale)
    }
  }
}
