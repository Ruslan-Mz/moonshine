import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// L-1: the band above Lines (`lines-2.md` § 1 The week, PR #127), as values: its layout, its words
/// in English and Russian, and Demo's account. Every line, entry and number is invented.
@Suite struct WeekAccountBandTests {
  static let zone = TimeZone(identifier: "Europe/Riga") ?? .gmt
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")

  static func day(_ m: Int, _ d: Int) throws -> LocalDay {
    try #require(LocalDay(year: 2027, month: m, day: d))
  }

  static func line(
    _ key: LineKey, state: LineState = .active, budget: Double? = nil, foundation: Bool = false
  ) -> Line {
    Line(
      id: .generate(), refs: [], key: key, name: key.rawValue.capitalized, emoji: nil,
      block: "Craft", state: state, budgetHoursPerWeek: budget, parentLink: nil,
      taskRules: LineTaskRules(), foundation: foundation)
  }

  static func book(_ subject: TimeSubject, _ day: LocalDay, _ minutes: Int) throws -> TimeEntry {
    try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Item"))
  }

  /// 1–7 March 2027 as the window, seen on Wednesday 10 March at noon.
  static func account(_ entries: [TimeEntry], lines: [Line]) throws -> WeekAccount {
    let calendar = Calendar.iso8601(in: zone)
    let now = try #require(
      calendar.date(from: DateComponents(year: 2027, month: 3, day: 10, hour: 12)))
    return WeekAccount(
      entries: entries, lines: lines, window: try day(3, 1)...day(3, 7),
      readDays: try day(1, 1)...day(3, 10), now: now, timeZone: zone)
  }

  /// A week of 7 × 8 h sleep, a line's 7 × 1 h, and a line's budget.
  static func week(budget: Double = 6) throws -> (WeekAccount, Line) {
    let line = Self.line("kiln", budget: budget)
    var entries: [TimeEntry] = []
    for day in 1...7 {
      entries.append(try book(.lifeOps(.sleep), try Self.day(3, day), 480))
      entries.append(try book(.line(line.id), try Self.day(3, day), 60))
    }
    return (try account(entries, lines: [line]), line)
  }

  // MARK: Layout

  @Test func theWeekFillsTheWidthAndThePlanStandsOnTheSameScale() throws {
    let (account, line) = try Self.week()
    let layout = WeekAccountLayout(account, width: 1008)
    func near(_ value: CGFloat, _ expected: CGFloat) -> Bool { abs(value - expected) < 0.001 }
    #expect(near(layout.scale, 0.1))
    #expect(near(layout.wall, 1008))
    #expect(near(layout.sleepEnd, 336))
    #expect(near(layout.budgetsEnd, 372))
    #expect(layout.marks.map(\.line) == [line.id])
    #expect(layout.marks.map(\.minutes) == [360])
    #expect(near(layout.marks.first?.x ?? 0, 372))
    #expect(layout.segments.map(\.kind) == [.sleep, .line(line.id), .notTracked])
    #expect(abs(layout.weekEnd - 1008) < 0.001)
  }

  @Test func aPlanPastTheWeekShrinksTheScaleSoItFits() throws {
    let (account, _) = try Self.week(budget: 140)
    // Sleep 56 h and budgets 140 h: 196 h on 1008 pt.
    let layout = WeekAccountLayout(account, width: 1008)
    #expect(abs(layout.budgetsEnd - 1008) < 0.001)
    #expect(layout.wall < 1008)
    #expect(account.plan.left == -28 * 60)
  }

  /// PR #129 round 1: a week past 168 h (an over-full day) shrinks the scale so the body fits,
  /// and the wall stays at 168 h on it.
  @Test func aWeekPastTheWallShrinksTheScaleSoItFits() throws {
    let core = Self.line("core")
    let kiln = Self.line("kiln")
    let mon = try Self.day(3, 1)
    var entries = [
      try Self.book(.line(core.id), mon, 1000), try Self.book(.line(kiln.id), mon, 1000),
    ]
    for day in 2...7 { entries.append(try Self.book(.lifeOps(.sleep), try Self.day(3, day), 1440)) }
    let account = try Self.account(entries, lines: [core, kiln])
    let week = try #require(account.week)
    #expect(week.inParallel == 560)
    let layout = WeekAccountLayout(account, width: 1064)
    // 168 h + 560 min on 1 064 pt: 0.1 pt a minute.
    #expect(abs(layout.weekEnd - 1064) < 0.001)
    #expect(abs(layout.wall - 1008) < 0.001)
  }

  /// PR #129 round 1: with no sleep in the week, the body has no sleep segment, so no sleep label.
  @Test func aWeekWithoutSleepHasNoSleepSegment() throws {
    let line = Self.line("kiln")
    let account = try Self.account(
      [try Self.book(.line(line.id), try Self.day(3, 1), 60)], lines: [line])
    #expect(account.week?.sleep == 0)
    let layout = WeekAccountLayout(account, width: 1008)
    #expect(layout.start(of: { $0 == .sleep }) == nil)
    #expect(layout.segments.first?.kind == .line(line.id))
  }

  @Test func tiersStartWithAWiderGap() throws {
    let core = Self.line("core", budget: 2, foundation: true)
    let kiln = Self.line("kiln", budget: 3)
    let rest = Self.line("rest", state: .paused)
    var entries: [TimeEntry] = []
    for day in 1...7 {
      entries.append(try Self.book(.line(core.id), try Self.day(3, day), 30))
      entries.append(try Self.book(.line(kiln.id), try Self.day(3, day), 20))
    }
    entries.append(try Self.book(.line(rest.id), try Self.day(3, 2), 15))
    let layout = WeekAccountLayout(
      try Self.account(entries, lines: [core, kiln, rest]), width: 1008)
    #expect(layout.segments.filter(\.startsTier).map(\.kind) == [.line(kiln.id), .line(rest.id)])
    #expect(layout.marks.map(\.endsTier) == [true, true])
  }

  // MARK: Words

  @Test func thePlanInEnglishAndRussian() throws {
    let (account, _) = try Self.week()
    let plan = account.plan
    #expect(WeekAccountWords.sleep(3360, Self.en) == "Sleep 56 h")
    #expect(WeekAccountWords.sleep(3360, Self.ru) == "Сон 56 ч")
    #expect(WeekAccountWords.asSlept(Self.ru) == "по факту")
    #expect(WeekAccountWords.budgets(plan, Self.en) == "Budgets 6 h")
    #expect(WeekAccountWords.left(plan, Self.en) == "Left for everything else 106 h")
    #expect(WeekAccountWords.left(plan, Self.ru) == "На всё остальное 106 ч")
    let over = try Self.week(budget: 140).0.plan
    #expect(WeekAccountWords.left(over, Self.en) == "More than a week has 28 h")
    #expect(WeekAccountWords.left(over, Self.ru) == "Больше, чем в неделе 28 ч")
    let awake = try Self.account([], lines: [Self.line("kiln", budget: 1.5)]).plan
    #expect(
      WeekAccountWords.left(awake, Self.en) == "Left for sleep and everything else 166 h 30 min")
    #expect(WeekAccountWords.left(awake, Self.ru) == "На сон и всё остальное 166 ч 30 мин")
    #expect(WeekAccountWords.budgets(try Self.account([], lines: []).plan, Self.ru) == "Бюджеты")
  }

  @Test func theWeekAndItsPartsInEnglishAndRussian() throws {
    let line = Self.line("kiln")
    var entries: [TimeEntry] = []
    for day in 1...7 { entries.append(try Self.book(.line(line.id), try Self.day(3, day), 90)) }
    entries.append(try Self.book(.lifeOps("cooking"), try Self.day(3, 1), 50))
    entries.append(try Self.book(.lifeOps(.leaks), try Self.day(3, 2), 25))
    entries.append(try Self.book(.unmapped, try Self.day(3, 3), 5))
    let account = try Self.account(entries, lines: [line])
    let week = try #require(account.week)
    #expect(WeekAccountWords.lines(week.linesTotal, Self.en) == "Lines 10 h 30 min")
    #expect(
      WeekAccountWords.everythingElse(week.everythingElse, Self.ru) == "Всё остальное 157 ч 30 мин")
    #expect(
      WeekAccountWords.parts(week, Self.en)
        == "Life ops 50 min · Leaks 25 min · not mapped 5 min · not tracked 156 h 10 min")
    #expect(
      WeekAccountWords.parts(week, Self.ru)
        == "Быт и система 50 мин · Утечки 25 мин · без сопоставления 5 мин · не учтено 156 ч 10 мин"
    )
    #expect(WeekAccountWords.weeks(account.mode, timeZone: Self.zone, Self.en) == "W9")
    #expect(WeekAccountWords.weeks(account.mode, timeZone: Self.zone, Self.ru) == "Н9")
    #expect(WeekAccountWords.mode(account.mode, Self.ru) == "В среднем")
    #expect(WeekAccountWords.wall(Self.ru) == "168 ч")
    #expect(WeekAccountWords.inParallel(80, Self.en) == "in parallel 1 h 20 min")
  }

  @Test func tooltipsInEnglishAndRussian() throws {
    #expect(WeekAccountWords.piece("Kiln", 255, Self.en) == "Kiln · 4 h 15 min")
    #expect(WeekAccountWords.piece(nil, 40, Self.ru) == "нет в заметке бюджета · 40 мин")
    #expect(WeekAccountWords.graduation("Kiln", 300, Self.en) == "Kiln · budget 5 h")
    #expect(WeekAccountWords.graduation("Kiln", 300, Self.ru) == "Kiln · бюджет 5 ч")
    let days = try Self.day(3, 1)...Self.day(3, 7)
    #expect(WeekAccountWords.notTracked(.average(days), Self.ru) == "168 ч минус всё записанное")
    // PR #129 round 1 (owner, 2026-12-27): So far counts the days so far, not 168 h.
    #expect(
      WeekAccountWords.notTracked(.soFar(days), Self.en) == "The days so far less what was logged")
    #expect(
      WeekAccountWords.notTracked(.soFar(days), Self.ru) == "Прошедшие дни минус всё записанное")
  }

  @Test func voiceOverReadsThePlanAndTheWeekAsSentences() throws {
    let (account, _) = try Self.week()
    let plan = WeekAccountWords.planSentence(account.plan, Self.en)
    #expect(plan.hasPrefix("Plan: sleep 56 hours as slept, budgets 6 hours, "))
    #expect(plan.hasSuffix("left for everything else"))
    let week = try #require(WeekAccountWords.weekSentence(account, timeZone: Self.zone, Self.en))
    #expect(week.hasPrefix("Average of week 9: sleep 56 hours, lines 7 hours"))
    let russianWeek = try #require(
      WeekAccountWords.weekSentence(account, timeZone: Self.zone, Self.ru))
    #expect(russianWeek.hasPrefix("В среднем за неделю 9: сон 56 часов"))
    let russian = WeekAccountWords.planSentence(account.plan, Self.ru)
    #expect(russian.hasPrefix("План: сон 56 часов по факту, бюджеты 6 часов"))
  }

  // MARK: Demo

  /// Demo's workbook holds May–December 2026 (R1-Yd), so on its day the seven whole weeks before
  /// have hours and the band shows an average (`l1-decisions.md`, answer 4).
  @MainActor @Test func demoShowsAnAverage() async throws {
    let screen = LinesScreen(try await demoOverview())
    let account = try #require(screen.account)
    guard case .average = account.mode else {
      Issue.record("Demo's band is not an average")
      return
    }
    #expect((account.week?.linesTotal ?? 0) > 0)
    #expect(!account.plan.budgets.isEmpty)
  }
}
