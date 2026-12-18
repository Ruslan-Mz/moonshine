import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// U-3 (owner, 2026-12-07): the four places that read a line's last activity, with logged time.
/// Demo's dataset plus invented workbook entries.
@Suite(.serialized) struct LoggedTimeScreenTests {
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")

  /// Demo's overview with one workbook day for Italian, `daysBefore` days before now.
  @MainActor static func withItalianLogged(daysBefore: Int, minutes: Int = 90) async throws -> (
    Overview, Line, LoggedDay
  ) {
    let demo = try await demoOverview()
    let italian = try #require(demo.workspace.lines.first { $0.key == "italian" })
    let today = try #require(LocalDay(containing: demo.now, timeZone: demo.workspace.timeZone))
    let day = try #require(today.adding(days: -daysBefore))
    let entry = try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: .line(italian.id), source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Lesson"))
    let overview = Overview(
      workspace: demo.workspace, now: demo.now, deadlineRule: demo.deadlineRule,
      logged: LoggedTime(entries: [entry]))
    return (overview, italian, LoggedDay(day: day, minutes: minutes, side: .workbook))
  }

  @MainActor @Test func todaysQuietCardNamesTheLoggedDay() async throws {
    let (recent, italian, _) = try await Self.withItalianLogged(daysBefore: 3)
    #expect(!TodayScreen(recent).quiet.contains { $0.id == italian.id })

    // Each load imports into a new store, so the line's id is that load's.
    let (older, olderItalian, logged) = try await Self.withItalianLogged(daysBefore: 20)
    let card = try #require(TodayScreen(older).quiet.first { $0.id == olderItalian.id })
    #expect(card.days == 20)
    #expect(card.last == .logged(logged))
  }

  @MainActor @Test func linesAndLineDetailReadTheLoggedDay() async throws {
    let (overview, italian, logged) = try await Self.withItalianLogged(daysBefore: 3)
    let row = try #require(
      LinesScreen(overview).tiers.flatMap(\.rows).first { $0.id == italian.id })
    #expect(row.last == .daysAgo(3))
    #expect(row.lastEvent == .logged(logged))
    #expect(!row.isStateSecondary)
    let detail = try #require(LineDetailScreen(overview, line: italian.id, workbook: .none))
    #expect(detail.last == .daysAgo(3))
    #expect(detail.lastEvent == .logged(logged))
  }

  /// Q3 (owner, 2026-12-07): a line with logged time and no completion reads Lines' phrase.
  @MainActor @Test func weeksStripReadsLinesPhraseWithoutACompletion() async throws {
    let demo = try await demoOverview()
    let japanese = try #require(demo.workspace.lines.first { $0.key == "japanese" })
    let before = try #require(WeekScreen(demo).cells.first { $0.id == japanese.id })
    #expect(before.showsLast)
    // Demo's Kana hours end on 30 Jun (R1-Yd): quiet for 93 days, from the workbook.
    #expect(before.last == .quiet(days: 93))

    let today = try #require(LocalDay(containing: demo.now, timeZone: demo.workspace.timeZone))
    let day = try #require(today.adding(days: -3))
    let entry = try TimeEntry.validated(
      day: day, clock: nil, minutes: 45, subject: .line(japanese.id), source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Kana"))
    let logged = Overview(
      workspace: demo.workspace, now: demo.now, logged: LoggedTime(entries: [entry]))
    let cell = try #require(WeekScreen(logged).cells.first { $0.id == japanese.id })
    #expect(cell.showsLast)
    #expect(cell.last == .daysAgo(3))
    #expect(cell.lastEvent == .logged(LoggedDay(day: day, minutes: 45, side: .workbook)))
    // A line with a completion keeps its two series.
    let italian = try #require(demo.workspace.lines.first { $0.key == "italian" })
    #expect(WeekScreen(logged).cells.first { $0.id == italian.id }?.showsLast == false)
  }

  /// Decision 3: the tooltip and VoiceOver say which.
  @Test func theWordsSayWhichActivity() throws {
    let zone = TimeZone(identifier: "Europe/Moscow")!
    let noon = DateComponents(year: 2026, month: 12, day: 7, hour: 12)
    let today = try #require(Calendar.iso8601(in: zone).date(from: noon))
    let day = try #require(LocalDay(year: 2026, month: 12, day: 2))
    let task = TaskItem(
      id: .generate(), refs: [], title: "Etude", projectID: nil, parentTaskID: nil, tagIDs: [],
      status: .completed, flagged: false, plannedAt: nil, deferUntil: nil, dueAt: nil,
      effectivePlannedAt: nil, effectiveDeferUntil: nil, effectiveDueAt: nil,
      estimateMinutes: nil, completedAt: today, modifiedAt: nil, occurrenceOf: nil, line: .lifeOps)
    func words(_ event: ActivityEvent, _ locale: Locale) -> String {
      ActivityWords.detail(event, today: today, timeZone: zone, locale: locale)
    }
    #expect(words(.completed(task, on: day), Self.en) == "task completed 2 December")
    #expect(
      words(.logged(LoggedDay(day: day, minutes: 90, side: .workbook)), Self.en)
        == "1 h 30 min on 2 December, workbook")
    #expect(
      words(.logged(LoggedDay(day: day, minutes: 45, side: .native)), Self.en)
        == "45 min on 2 December")
    #expect(words(.completed(task, on: day), Self.ru) == "задача выполнена 2 декабря")
    #expect(
      words(.logged(LoggedDay(day: day, minutes: 120, side: .workbook)), Self.ru)
        == "2 ч 2 декабря, таблица часов")
    // Another year shows its year.
    let lastYear = try #require(LocalDay(year: 2025, month: 12, day: 2))
    #expect(
      words(.logged(LoggedDay(day: lastYear, minutes: 45, side: .workbook)), Self.en)
        == "45 min on 2 December 2025, workbook")
  }

  /// Finding 5: a day the zone skipped is written as its label.
  @Test func aSkippedDayIsWrittenAsItsLabel() throws {
    let apia = TimeZone(identifier: "Pacific/Apia")!
    let today = try #require(
      Calendar.iso8601(in: apia).date(from: DateComponents(year: 2012, month: 1, day: 5, hour: 12)))
    let skipped = try #require(LocalDay(year: 2011, month: 12, day: 30))
    #expect(
      TodayFormat.lastDay(skipped, today: today, timeZone: apia, locale: Self.en)
        == "30 December 2011")
  }

  /// Q1 (owner, 2026-12-07): the quiet card's `Last:` for logged time.
  @Test func theQuietCardsLastLineForLoggedTime() throws {
    let zone = TimeZone(identifier: "Europe/Moscow")!
    let noon = DateComponents(year: 2026, month: 12, day: 7, hour: 12)
    let today = try #require(Calendar.iso8601(in: zone).date(from: noon))
    let day = try #require(LocalDay(year: 2026, month: 11, day: 20))
    let logged = LoggedDay(day: day, minutes: 90, side: .workbook)
    #expect(
      ActivityWords.quietLast(logged, today: today, timeZone: zone, locale: Self.en)
        == "Last: 1 h 30 min on 20 November, workbook")
    #expect(
      ActivityWords.quietLast(logged, today: today, timeZone: zone, locale: Self.ru)
        == "Последнее: 1 ч 30 мин 20 ноября, таблица часов")
  }
}
