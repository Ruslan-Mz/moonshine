import Foundation
import MoonShineCore

/// The band's words (`lines-2.md` § 1 The week and its copy, PR #127): numbers in words, since
/// they are read as a sentence. No per cent and no word that judges a plan (CLAUDE.md rule 8).
enum WeekAccountWords {
  /// `52 h`, `90 h 45 min`.
  static func length(_ minutes: Int, _ locale: Locale) -> String {
    ActivityWords.length(minutes, locale)
  }

  /// `90 hours, 45 minutes`, for VoiceOver.
  static func spoken(_ minutes: Int, _ locale: Locale) -> String {
    Duration.seconds(Int64(max(minutes, 0)) * 60).formatted(
      Duration.UnitsFormatStyle(allowedUnits: [.hours, .minutes], width: .wide).locale(locale))
  }

  // MARK: The plan

  static func sleep(_ minutes: Int, _ locale: Locale) -> String {
    TodayFormat.localized("Sleep \(length(minutes, locale))", locale)
  }

  static func asSlept(_ locale: Locale) -> String { TodayFormat.localized("as slept", locale) }

  /// `Budgets 90 h 45 min`; `Budgets` alone with no line in the plan.
  static func budgets(_ plan: WeekAccount.Plan, _ locale: Locale) -> String {
    plan.budgets.isEmpty
      ? TodayFormat.localized("Budgets", locale)
      : TodayFormat.localized("Budgets \(length(plan.total, locale))", locale)
  }

  /// What the plan leaves, or by how much it passes the week.
  static func left(_ plan: WeekAccount.Plan, _ locale: Locale) -> String {
    let rest = length(abs(plan.left), locale)
    if plan.left < 0 { return TodayFormat.localized("More than a week has \(rest)", locale) }
    return plan.sleep == nil
      ? TodayFormat.localized("Left for sleep and everything else \(rest)", locale)
      : TodayFormat.localized("Left for everything else \(rest)", locale)
  }

  // MARK: The week

  static func lines(_ minutes: Int, _ locale: Locale) -> String {
    TodayFormat.localized("Lines \(length(minutes, locale))", locale)
  }

  static func everythingElse(_ minutes: Int, _ locale: Locale) -> String {
    TodayFormat.localized("Everything else \(length(minutes, locale))", locale)
  }

  static func wall(_ locale: Locale) -> String { TodayFormat.localized("168 h", locale) }

  static func inParallel(_ minutes: Int, _ locale: Locale) -> String {
    TodayFormat.localized("in parallel \(length(minutes, locale))", locale)
  }

  /// `Life ops 29 h 55 min · Leaks 4 h 50 min · not mapped 45 min · not tracked 7 h 5 min`; a part
  /// without minutes is left out.
  static func parts(_ week: WeekAccount.Week, _ locale: Locale) -> String {
    var parts: [String] = []
    if week.lifeOps > 0 {
      parts.append(TodayFormat.localized("Life ops \(length(week.lifeOps, locale))", locale))
    }
    if week.leaks > 0 {
      parts.append(TodayFormat.localized("Leaks \(length(week.leaks, locale))", locale))
    }
    if week.notMapped > 0 {
      parts.append(TodayFormat.localized("not mapped \(length(week.notMapped, locale))", locale))
    }
    if week.notTracked > 0 {
      parts.append(TodayFormat.localized("not tracked \(length(week.notTracked, locale))", locale))
    }
    return joined(parts, locale)
  }

  /// Under `Average`: `W10–W16`; under `So far`, nothing.
  static func weeks(_ mode: WeekAccount.Mode, timeZone: TimeZone, _ locale: Locale) -> String? {
    guard case .average(let days) = mode,
      let first = week(days.lowerBound, timeZone), let last = week(days.upperBound, timeZone)
    else { return nil }
    return first == last
      ? TodayFormat.localized("W\(first)", locale)
      : TodayFormat.localized("W\(first)–W\(last)", locale)
  }

  static func mode(_ mode: WeekAccount.Mode, _ locale: Locale) -> String {
    switch mode {
    case .soFar: TodayFormat.localized("So far", locale)
    case .average, .none: TodayFormat.localized("Average", locale)
    }
  }

  // MARK: Tooltips

  /// `Violin · 4 h 15 min`; the lines no longer in the note say so.
  static func piece(_ name: String?, _ minutes: Int, _ locale: Locale) -> String {
    let name = name ?? TodayFormat.localized("not in the budget note", locale)
    return joined([name, length(minutes, locale)], locale)
  }

  /// `Violin · budget 5 h`.
  static func graduation(_ name: String, _ minutes: Int, _ locale: Locale) -> String {
    TodayFormat.localized("\(name) · budget \(length(minutes, locale))", locale)
  }

  /// So far counts the days so far, not 168 h (owner, 2026-12-27, PR #129 round 1).
  static func notTracked(_ mode: WeekAccount.Mode, _ locale: Locale) -> String {
    switch mode {
    case .soFar: TodayFormat.localized("The days so far less what was logged", locale)
    case .average, .none: TodayFormat.localized("168 h less what was logged", locale)
    }
  }

  // MARK: VoiceOver

  static func planSentence(_ plan: WeekAccount.Plan, _ locale: Locale) -> String {
    let budgets = spoken(plan.total, locale)
    let rest = spoken(abs(plan.left), locale)
    switch (plan.sleep, plan.left < 0) {
    case (let sleep?, false):
      let slept = spoken(sleep.minutes, locale)
      return TodayFormat.localized(
        "Plan: sleep \(slept) as slept, budgets \(budgets), \(rest) left for everything else",
        locale)
    case (let sleep?, true):
      let slept = spoken(sleep.minutes, locale)
      return TodayFormat.localized(
        "Plan: sleep \(slept) as slept, budgets \(budgets), more than a week has \(rest)", locale)
    case (nil, false):
      return TodayFormat.localized(
        "Plan: budgets \(budgets), \(rest) left for sleep and everything else", locale)
    case (nil, true):
      return TodayFormat.localized(
        "Plan: budgets \(budgets), more than a week has \(rest)", locale)
    }
  }

  /// Nil with no hours: the band has no week then.
  static func weekSentence(_ account: WeekAccount, timeZone: TimeZone, _ locale: Locale)
    -> String?
  {
    guard let week = account.week else { return nil }
    let sleep = spoken(week.sleep, locale)
    let lines = spoken(week.linesTotal, locale)
    let rest = spoken(week.everythingElse, locale)
    switch account.mode {
    case .average(let days):
      let first = Self.week(days.lowerBound, timeZone) ?? 0
      let last = Self.week(days.upperBound, timeZone) ?? 0
      if first == last {
        return TodayFormat.localized(
          "Average of week \(first): sleep \(sleep), lines \(lines), everything else \(rest)",
          locale)
      }
      return TodayFormat.localized(
        "Average of weeks \(first) to \(last): sleep \(sleep), lines \(lines), everything else \(rest)",
        locale)
    case .soFar, .none:
      return TodayFormat.localized(
        "So far: sleep \(sleep), lines \(lines), everything else \(rest)", locale)
    }
  }

  /// The parts with ` · ` between them, in the catalog's `%@ · %@`.
  static func joined(_ parts: [String], _ locale: Locale) -> String {
    guard let first = parts.first else { return "" }
    return parts.dropFirst().reduce(first) { TodayFormat.localized("\($0) · \($1)", locale) }
  }

  private static func week(_ day: LocalDay, _ timeZone: TimeZone) -> Int? {
    day.interval(in: timeZone).map {
      ISOWeek(containing: $0.start, calendar: .iso8601(in: timeZone)).week
    }
  }
}
