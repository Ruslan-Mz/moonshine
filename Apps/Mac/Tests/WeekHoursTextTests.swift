import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// U-15: the week's hours as Markdown (`design/screens/weekly-review.md` § The copied text, its
/// hours part). Invented lines, names and entries only.
@Suite struct WeekHoursTextTests {
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")
  static let zone = TimeZone(identifier: "Europe/Moscow")!
  /// ISO week 41 of 2026: Mon 5 … Sun 11 October.
  static let week41 = ISOWeek(year: 2026, week: 41)

  static let violin = line("violin", "Violin", "🎻", budget: 3)
  static let math = line("math", "Math", "📐", budget: 6)
  static let walks = line("walks", "Long walks", "🥾")
  static let canoe = line("canoe", "Canoe", "🛶", state: .paused)

  static func line(
    _ key: String, _ name: String, _ emoji: String?, budget: Double? = nil,
    state: LineState = .active
  ) -> Line {
    Line(
      id: .generate(), refs: [], key: LineKey(key), name: name, emoji: emoji, block: "Invented",
      state: state, budgetHoursPerWeek: budget, parentLink: nil, taskRules: LineTaskRules())
  }

  static func day(_ m: Int, _ d: Int) throws -> LocalDay {
    try #require(LocalDay(year: 2026, month: m, day: d))
  }

  /// `h:min` of the day in `zone`, Moscow unless named; `24:00` is its end.
  static func at(_ day: LocalDay, _ h: Int, _ min: Int, _ zone: TimeZone = zone) throws -> Date {
    let interval = try #require(day.interval(in: zone))
    if h == 24 { return interval.end }
    return try #require(
      Calendar.iso8601(in: zone).date(bySettingHour: h, minute: min, second: 0, of: interval.start))
  }

  static func clocked(
    _ subject: TimeSubject, _ m: Int, _ d: Int, _ from: (Int, Int), _ to: (Int, Int),
    activity: String? = nil, zone: TimeZone = zone
  ) throws -> TimeEntry {
    let day = try day(m, d)
    let start = try at(day, from.0, from.1, zone)
    let end = try at(day, to.0, to.1, zone)
    return try TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: end, timeZone: zone),
      minutes: Int(end.timeIntervalSince(start) / 60), subject: subject,
      source: activity == nil ? .timer : .manual, activity: activity)
  }

  static func workbook(_ subject: TimeSubject, _ m: Int, _ d: Int, _ minutes: Int, _ item: String)
    throws -> TimeEntry
  {
    let day = try day(m, d)
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: item))
  }

  /// Week 41 with every part: two lines with hours, one without, a paused one; Sleep over
  /// midnight, at the week's edge and without clock times; Life ops, Leaks and Not mapped.
  static func fullEntries() throws -> [TimeEntry] {
    [
      try clocked(.line(violin.id), 10, 5, (7, 0), (8, 10), activity: "Scales"),
      try clocked(.line(violin.id), 10, 7, (7, 0), (7, 45), activity: "Long tones"),
      try workbook(.line(math.id), 10, 6, 90, "Proofs"),
      try clocked(.lifeOps(.sleep), 10, 5, (0, 0), (6, 5)),
      try clocked(.lifeOps(.sleep), 10, 6, (22, 40), (24, 0)),
      try clocked(.lifeOps(.sleep), 10, 7, (0, 0), (6, 5)),
      try workbook(.lifeOps(.sleep), 10, 8, 420, "Night"),
      try clocked(.lifeOps(.food), 10, 5, (12, 0), (12, 30)),
      try clocked(.lifeOps(.food), 10, 10, (18, 0), (18, 55)),
      try clocked(.lifeOps(.transport), 10, 6, (9, 0), (9, 20)),
      try clocked(.lifeOps(.leaks), 10, 7, (21, 0), (21, 15)),
      try workbook(.unmapped, 10, 9, 40, "Woodwork"),
    ]
  }

  static func screen(
    _ entries: [TimeEntry], lines: [Line] = [violin, math, walks, canoe],
    now: (Int, Int, Int, Int) = (10, 12, 8, 40), week: ISOWeek = week41, unreadable: Bool = false
  ) throws -> TimeWeekScreen {
    var workspace = Workspace(timeZone: zone)
    workspace.lines = lines
    let instant = try at(try day(now.0, now.1), now.2, now.3)
    let overview = Overview(
      workspace: workspace, now: instant, logged: LoggedTime(entries: entries))
    return TimeWeekScreen(overview, week: week, unreadable: unreadable)
  }

  static func text(
    _ screen: TimeWeekScreen, _ locale: Locale = en, reads: [WeekHoursText.Read] = [],
    demo: Bool = false
  ) -> String {
    WeekHoursText.text(screen, reads: reads, demo: demo, locale: locale)
  }

  // MARK: The whole text

  @Test func aFullEndedWeekInEnglish() throws {
    let text = Self.text(try Self.screen(try Self.fullEntries()))
    #expect(
      text == """
        ## Week 41 · 5 – 11 October 2026
        As of Monday 12 October, 08:40. Hours up to Sat 18:55.

        ### By line

        | Line | Mon | Tue | Wed | Thu | Fri | Sat | Sun | Week | Budget |
        | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
        | 🎻 Violin | 1:10 |  | 0:45 |  |  |  |  | 1:55 | 3 h / week |
        | 📐 Math |  | 1:30 |  |  |  |  |  | 1:30 | 6 h / week |
        | **Sleep** | 6:05 | 1:20 | 6:05 | 7:00 |  |  |  | 20:30 |  |
        | **Life ops** | 0:30 | 0:20 |  |  |  | 0:55 |  | 1:45 |  |
        | **Leaks** |  |  | 0:15 |  |  |  |  | 0:15 |  |
        | **Not mapped** |  |  |  |  | 0:40 |  |  | 0:40 |  |
        | **Tracked** | 7:45 | 3:10 | 7:05 | 7:00 | 0:40 | 0:55 |  | 26:35 |  |
        | **By the clock** | 7:45 | 1:40 | 7:05 |  |  | 0:55 |  | 17:25 |  |

        Nothing this week: 🥾 Long walks.

        ### Activities

        - Life ops: Food 1:25 · Transport 0:20
        - 🎻 Violin: Scales 1:10 · Long tones 0:45
        - Sleep: Night 7:00 · Unnamed 13:30
        - Not mapped: Woodwork 0:40

        ### Nights

        - Mon 00:00–06:05
        - Tue 22:40–06:05

        Without clock times: 1 day.
        """)
    #expect(WeekHoursText.lineCount(text) == 31)
    #expect(!text.hasSuffix("\n"))
  }

  /// Foundation writes a narrow no-break space (U+202F) before `г.`, as Week's own title has it.
  @Test func aFullEndedWeekInRussian() throws {
    let text = Self.text(try Self.screen(try Self.fullEntries()), Self.ru)
    #expect(
      text == """
        ## Неделя 41 · 5 – 11 октября 2026\u{202F}г.
        Понедельник, 12 октября, 08:40. Часы записаны по сб 18:55.

        ### По линиям

        | Линия | пн | вт | ср | чт | пт | сб | вс | Неделя | Бюджет |
        | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
        | 🎻 Violin | 1:10 |  | 0:45 |  |  |  |  | 1:55 | 3 ч / нед |
        | 📐 Math |  | 1:30 |  |  |  |  |  | 1:30 | 6 ч / нед |
        | **Сон** | 6:05 | 1:20 | 6:05 | 7:00 |  |  |  | 20:30 |  |
        | **Быт и система** | 0:30 | 0:20 |  |  |  | 0:55 |  | 1:45 |  |
        | **Утечки** |  |  | 0:15 |  |  |  |  | 0:15 |  |
        | **Без сопоставления** |  |  |  |  | 0:40 |  |  | 0:40 |  |
        | **Учтено** | 7:45 | 3:10 | 7:05 | 7:00 | 0:40 | 0:55 |  | 26:35 |  |
        | **По часам** | 7:45 | 1:40 | 7:05 |  |  | 0:55 |  | 17:25 |  |

        За неделю ничего: 🥾 Long walks.

        ### Активности

        - Быт и система: Еда 1:25 · Дорога 0:20
        - 🎻 Violin: Scales 1:10 · Long tones 0:45
        - Сон: Night 7:00 · Без названия 13:30
        - Без сопоставления: Woodwork 0:40

        ### Ночи

        - пн 00:00–06:05
        - вт 22:40–06:05

        Без времени: 1 день.
        """)
  }

  @Test func theRunningWeekSaysSo() throws {
    let entries = [
      try Self.clocked(.line(Self.violin.id), 10, 5, (7, 0), (8, 10), activity: "Scales")
    ]
    let screen = try Self.screen(entries, now: (10, 8, 19, 30))
    #expect(screen.isCurrent)
    let lines = { (locale: Locale) in Self.text(screen, locale).split(separator: "\n").prefix(2) }
    #expect(
      Array(lines(Self.en)) == [
        "## Week 41 · 5 – 11 October 2026",
        "As of Thursday 8 October, 19:30, the week still running. Hours up to Mon 08:10.",
      ])
    #expect(
      Array(lines(Self.ru)) == [
        "## Неделя 41 · 5 – 11 октября 2026\u{202F}г.",
        "Четверг, 8 октября, 19:30, неделя ещё идёт. Часы записаны по пн 08:10.",
      ])
  }

  @Test func aWeekReadInPartSaysTheTotalsMayBeShort() throws {
    let entries = [try Self.workbook(.line(Self.math.id), 10, 6, 90, "Proofs")]
    let text = Self.text(try Self.screen(entries, unreadable: true))
    let second = text.split(separator: "\n")[1]
    #expect(
      second
        == "As of Monday 12 October, 08:40. Stored hours can't be read — totals may be short.")
    #expect(text.contains("| 📐 Math |  | 1:30 |"))
  }

  @Test func aWeekWithNoHoursSaysWhetherItWasRead() throws {
    #expect(
      Self.text(try Self.screen([])) == """
        ## Week 41 · 5 – 11 October 2026
        As of Monday 12 October, 08:40.

        No hours stored for this week.
        """)
    #expect(
      Self.text(try Self.screen([], unreadable: true)) == """
        ## Week 41 · 5 – 11 October 2026
        As of Monday 12 October, 08:40. Hours could not be read.
        """)
    #expect(
      Self.text(try Self.screen([], unreadable: true), Self.ru) == """
        ## Неделя 41 · 5 – 11 октября 2026\u{202F}г.
        Понедельник, 12 октября, 08:40. Часы не удалось прочитать.
        """)
  }

  @Test func aWeekAcrossTwoMonthsNamesBoth() throws {
    let screen = try Self.screen([], week: ISOWeek(year: 2026, week: 40))
    #expect(Self.text(screen).hasPrefix("## Week 40 · 28 September – 4 October 2026\n"))
    let first = try #require(screen.columns.first?.date)
    let last = try #require(screen.columns.last?.date)
    // Week's own title keeps both months.
    #expect(
      WeekFormat.range(first, last, timeZone: Self.zone, locale: Self.en)
        == "28 September – 4 October 2026")
    let inside = try Self.screen([], week: Self.week41)
    let start = try #require(inside.columns.first?.date)
    let end = try #require(inside.columns.last?.date)
    #expect(
      WeekFormat.range(start, end, timeZone: Self.zone, locale: Self.en)
        == "5 October – 11 October 2026")
    // PR #137 round 1: a language that writes the month first keeps both months.
    for identifier in ["en_US", "en"] {
      let locale = Locale(identifier: identifier)
      #expect(
        WeekFormat.range(start, end, timeZone: Self.zone, locale: locale, oneMonth: true)
          == "October 5 – October 11, 2026")
    }
    #expect(
      WeekFormat.range(start, end, timeZone: Self.zone, locale: Self.ru, oneMonth: true)
        == "5 – 11 октября 2026\u{202F}г.")
  }

  /// PR #137 round 1: entries captured in another zone than the workspace's keep their own
  /// clock in the nights and in `Hours up to`; Berlin's 22:40 is Moscow's 23:40.
  @Test func aNightCapturedInAnotherZoneReadsInItsOwn() throws {
    let berlin = try #require(TimeZone(identifier: "Europe/Berlin"))
    let entries = [
      try Self.clocked(.lifeOps(.sleep), 10, 6, (22, 40), (24, 0), zone: berlin),
      try Self.clocked(.lifeOps(.sleep), 10, 7, (0, 0), (6, 5), zone: berlin),
    ]
    let text = Self.text(try Self.screen(entries))
    #expect(
      text.split(separator: "\n")[1] == "As of Monday 12 October, 08:40. Hours up to Wed 06:05.")
    #expect(text.hasSuffix("### Nights\n\n- Tue 22:40–06:05"))
  }

  /// PR #137 round 1: a line the workspace no longer lists has its row before Sleep, and
  /// Tracked holds it.
  @Test func linesNoLongerListedHaveTheirRow() throws {
    let gone = Self.line("gone", "Gone", nil)
    let entries = [
      try Self.workbook(.line(gone.id), 10, 6, 50, "Old item"),
      try Self.workbook(.line(Self.math.id), 10, 6, 90, "Proofs"),
    ]
    let text = Self.text(try Self.screen(entries, lines: [Self.math]))
    #expect(text.contains("| 📐 Math |  | 1:30 |"))
    #expect(text.contains("| Lines no longer listed |  | 0:50 |  |  |  |  |  | 0:50 |  |"))
    #expect(text.contains("| **Tracked** |  | 2:20 |  |  |  |  |  | 2:20 |  |"))
  }

  // MARK: Every number is Time's

  /// The table's cells are `TimeWeekScreen.cell` of the same rows, and the Life ops row is its
  /// categories without Sleep and Leaks (plan C5).
  @Test func theTablesCellsAreTimesOwnNumbers() throws {
    let screen = try Self.screen(try Self.fullEntries())
    let rows = Self.text(screen).split(separator: "\n").filter { $0.hasPrefix("| ") }
      .map { $0.dropFirst(2).dropLast(2).components(separatedBy: " | ") }
    func cells(_ name: String) throws -> [String] {
      try #require(rows.first { $0.first == name }).dropFirst().dropLast().map { $0 }
    }
    let table = screen.table
    for row in table.lineGroups.flatMap(\.rows) where row.week != nil {
      let name = TimeWeekScreen.name(row.kind, Self.en)
      #expect(
        try cells(name) == row.days.map(TimeWeekScreen.cell) + [TimeWeekScreen.cell(row.week)])
    }
    let lifeOps = try #require(table.lifeOpsTotal(excluding: [.sleep, .leaks]))
    #expect(
      try cells("**Life ops**")
        == lifeOps.days.map(TimeWeekScreen.cell) + [TimeWeekScreen.cell(lifeOps.week)])
    let excluded: [TimeWeek.Row.Kind] = [.lifeOps(.sleep), .lifeOps(.leaks)]
    let categories = table.lifeOps.filter { !excluded.contains($0.kind) }
    #expect(categories.compactMap(\.week).reduce(0, +) == lifeOps.week)
    #expect(
      try cells("**Tracked**")
        == table.tracked.map(TimeWeekScreen.cell) + [TimeWeekScreen.cell(table.trackedWeek)])
  }

  // MARK: Names

  @Test func aNameIsTextNeverMarkdown() {
    #expect(
      WeekHoursText.escaped("A|B *c* _d_ [e] ~f~ <g> &h \\i `j`")
        == "A\\|B \\*c\\* \\_d\\_ \\[e\\] \\~f\\~ \\<g> \\&h \\\\i \\`j\\`")
    #expect(WeekHoursText.escaped("#tag") == "\\#tag")
    #expect(WeekHoursText.escaped("C# and F#") == "C# and F#")
    #expect(
      WeekHoursText.escaped("a\nb\tc\u{2028}d\u{202E}e\r\nf\u{85}g\u{2029}h") == "a b c d e  f g h")
    #expect(WeekHoursText.escaped("🎻 Violin") == "🎻 Violin")
    // PR #137 round 1: what would start a block where a name starts an item.
    #expect(WeekHoursText.escaped("1. Pottery") == "1\\. Pottery")
    #expect(WeekHoursText.escaped("12) Pottery") == "12\\) Pottery")
    #expect(WeekHoursText.escaped("> Pottery") == "\\> Pottery")
    #expect(WeekHoursText.escaped("- Pottery") == "\\- Pottery")
    #expect(WeekHoursText.escaped("+ Pottery") == "\\+ Pottery")
    #expect(WeekHoursText.escaped("  #tag") == "  \\#tag")
    #expect(WeekHoursText.escaped("Pre-war 1.5 > 1") == "Pre-war 1.5 > 1")
    // Tag characters no one sees go; a flag's own stay.
    #expect(WeekHoursText.escaped("a\u{E0041}\u{E0042}\u{E007F}b") == "ab")
    let scotland = "🏴\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}"
    #expect(WeekHoursText.escaped(scotland) == scotland)
  }

  @Test func aNumberedNameIsNoListInActivities() throws {
    let pottery = Self.line("pottery", "1. Pottery", nil)
    let entries = [
      try Self.clocked(.line(pottery.id), 10, 5, (7, 0), (8, 0), activity: "Wheel"),
      try Self.clocked(.line(pottery.id), 10, 6, (7, 0), (7, 30), activity: "Glaze"),
    ]
    let text = Self.text(try Self.screen(entries, lines: [pottery]))
    #expect(text.contains("- 1\\. Pottery: Wheel 1:00 · Glaze 0:30"))
  }

  @Test func namesAreEscapedInTheTableActivitiesAndNothingThisWeek() throws {
    let piped = Self.line("piped", "Lines | *bold*", "🧪")
    let quiet = Self.line("quiet", "#Grant\npapers", nil)
    let entries = [
      try Self.clocked(.line(piped.id), 10, 5, (7, 0), (8, 0), activity: "Long | tones"),
      try Self.clocked(.line(piped.id), 10, 6, (7, 0), (7, 30), activity: "`code`"),
    ]
    let text = Self.text(try Self.screen(entries, lines: [piped, quiet]))
    #expect(text.contains("| 🧪 Lines \\| \\*bold\\* | 1:00 | 0:30 |"))
    #expect(text.contains("- 🧪 Lines \\| \\*bold\\*: Long \\| tones 1:00 · \\`code\\` 0:30"))
    #expect(text.contains("Nothing this week: \\#Grant papers."))
  }

  // MARK: The second line (decisions A, B, C)

  @Test func aRefusedReadIsNamedOnlyForAWeekThatCanHoldItsHours() throws {
    let screen = try Self.screen([try Self.workbook(.line(Self.math.id), 10, 6, 90, "Proofs")])
    func second(_ reads: [WeekHoursText.Read]) -> Substring {
      Self.text(screen, reads: reads).split(separator: "\n")[1]
    }
    let base = "As of Monday 12 October, 08:40."
    // The workbook ends before the week; aTimeLogger starts after it.
    #expect(
      second([
        .workbook(.fileMissing, until: try Self.day(10, 4)),
        .timeLog(.folderMissing, from: try Self.day(10, 12)),
      ]) == Substring(base))
    // The week's first day and its last are inside.
    #expect(
      second([
        .workbook(.fileMissing, until: try Self.day(10, 5)),
        .timeLog(.folderMissing, from: try Self.day(10, 11)),
      ]) == Substring(base + " Workbook not found. aTimeLogger folder not found."))
    // No date read: always named.
    #expect(
      second([.workbook(.mappingInvalid, until: nil), .timeLog(.mappingMissing, from: nil)])
        == Substring(
          base
            + " Workbook mapping file can't be read. aTimeLogger mapping file not found."))
  }

  @Test func aRefusedReadIsNamedInTheTextsLanguage() throws {
    let screen = try Self.screen([try Self.workbook(.line(Self.math.id), 10, 6, 90, "Proofs")])
    let reads: [WeekHoursText.Read] = [
      .workbook(.fileMissing, until: nil), .timeLog(.folderMissing, from: nil),
    ]
    #expect(
      Self.text(screen, Self.ru, reads: reads).split(separator: "\n")[1]
        == "Понедельник, 12 октября, 08:40. Таблица не найдена. Папка aTimeLogger не найдена.")
  }

  /// PR #137 round 1: the status bar's workbook and aTimeLogger notes, in their order, with
  /// the dates of the mapping files that were read; every other note left out.
  @Test func theReadsComeFromTheNotesWithTheirMappingDates() throws {
    let notes: [LiveNote] = [
      .notRunning, .workbook(.fileMissing), .vault(.notChosen), .timeLog(.folderMissing),
      .loggedTimeUnreadable, .backupUnfinished,
    ]
    let until = try Self.day(12, 31)
    let from = try Self.day(11, 1)
    let workbook = try WorkbookMapping.validated(
      markers: WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: ["SIGNALS"]),
      versions: [
        WorkbookMappingVersion(
          from: try #require(CalendarMonth(year: 2026, month: 1)),
          groups: [WorkbookGroupRule(group: "Music", target: .line("violin"))], items: [])
      ], until: until)
    let timeLog = try TimeLogMapping.validated(from: from, timeZone: Self.zone, rules: [])
    let read = LineDetailScreen.WorkbookSource(
      mapping: .success(workbook), workbookChosen: true,
      timeLog: .init(mapping: .success(timeLog), folderChosen: true))
    /// `at`: a pass ended, and the last one that read a source ended then.
    func reads(
      _ notes: [LiveNote], _ sources: LineDetailScreen.WorkbookSource, live: Bool = true,
      at: Date? = nil, unreadable: Bool = false
    ) -> [WeekHoursText.Read] {
      WeekHoursText.reads(
        notes, sources: sources, live: live, passEnded: at != nil, lastReadAt: at,
        storeUnreadable: unreadable)
    }
    #expect(
      reads(notes, read) == [
        .notImported(last: nil, from: from), .workbook(.fileMissing, until: until),
        .timeLog(.folderMissing, from: from),
      ])
    let unread = LineDetailScreen.WorkbookSource(
      mapping: .failure(.mappingInvalid), workbookChosen: true,
      timeLog: .init(mapping: .failure(.mappingMissing), folderChosen: true))
    #expect(
      reads(notes, unread) == [
        .notImported(last: nil, from: nil), .workbook(.fileMissing, until: nil),
        .timeLog(.folderMissing, from: nil),
      ])
    // U-17: the hours are read without OmniFocus, so its notes no longer say they were not:
    // after a pass, none gives the sentence; with no pass, even no note does (critic 3).
    let last = try Self.at(try Self.day(10, 11), 18, 5)
    for stale: LiveNote in [.notRunning, .omniFocusUnreadable, .importUnfinished, .mappingInvalid] {
      #expect(reads([stale], read, at: last).isEmpty)
    }
    #expect(reads([], read) == [.notImported(last: nil, from: from)])
    // A pass whose store could not be read keeps it, dated from the last pass that read.
    #expect(reads([], read, at: last, unreadable: true) == [.notImported(last: last, from: from)])
    // Demo's hours are invented: no sentence.
    #expect(reads([], read, live: false).isEmpty)
    // Passes that read no source: the store failing after them gives the undated sentence (PR
    // #141 round 1).
    #expect(
      WeekHoursText.reads(
        [], sources: read, live: true, passEnded: true, lastReadAt: nil, storeUnreadable: true)
        == [.notImported(last: nil, from: from)])
  }

  /// PR #137 round 1, the owner's decision: while the import did not run or finish, the second
  /// line says that newer hours from the phone may be missing, after `Hours up to`.
  @Test func anImportThatDidNotRunIsSaid() throws {
    let entries = [
      try Self.clocked(.line(Self.violin.id), 10, 5, (7, 0), (8, 10), activity: "Scales")
    ]
    let screen = try Self.screen(entries)
    let last = try Self.at(try Self.day(10, 11), 18, 5)
    func second(_ reads: [WeekHoursText.Read], _ locale: Locale = Self.en, demo: Bool = false)
      -> Substring
    {
      Self.text(screen, locale, reads: reads, demo: demo).split(separator: "\n")[1]
    }
    #expect(
      second([.notImported(last: nil, from: nil), .workbook(.fileMissing, until: nil)])
        == "As of Monday 12 October, 08:40. Hours up to Mon 08:10. No import since MoonShine opened: newer hours from the phone may be missing. Workbook not found."
    )
    #expect(
      second([.notImported(last: last, from: nil)])
        == "As of Monday 12 October, 08:40. Hours up to Mon 08:10. The hours were last read on Sun 18:05: newer hours from the phone may be missing."
    )
    #expect(
      second([.notImported(last: nil, from: nil)], Self.ru)
        == "Понедельник, 12 октября, 08:40. Часы записаны по пн 08:10. С запуска MoonShine импорта не было: свежих часов с телефона может не быть."
    )
    #expect(
      second([.notImported(last: last, from: nil)], Self.ru)
        == "Понедельник, 12 октября, 08:40. Часы записаны по пн 08:10. Часы последний раз прочитаны вс 18:05: свежих часов с телефона может не быть."
    )
    // Not for a week before aTimeLogger's first day, and not in Demo.
    let base = "As of Monday 12 October, 08:40. Hours up to Mon 08:10."
    #expect(second([.notImported(last: nil, from: try Self.day(10, 12))]) == Substring(base))
    #expect(
      second([.notImported(last: nil, from: try Self.day(10, 11))]) != Substring(base))
    #expect(
      second([.notImported(last: nil, from: nil)], demo: true)
        == Substring(base + " Demo data: the hours are invented."))
  }

  /// Demo has no status notes, so no reads.
  @MainActor @Test func demoHasNoReads() {
    #expect(WeekHoursText.reads(AppModel(isTestHost: true)).isEmpty)
  }

  @Test func demoSaysItsHoursAreInvented() throws {
    let screen = try Self.screen([try Self.workbook(.line(Self.math.id), 10, 6, 90, "Proofs")])
    #expect(
      Self.text(screen, demo: true).split(separator: "\n")[1]
        == "As of Monday 12 October, 08:40. Demo data: the hours are invented.")
    #expect(
      Self.text(screen, Self.ru, demo: true).split(separator: "\n")[1]
        == "Понедельник, 12 октября, 08:40. Демо-данные: часы придуманы.")
  }

  @Test func theHoursGoToTheDaysEndAs2400() throws {
    let entries = [try Self.clocked(.lifeOps(.sleep), 10, 11, (22, 50), (24, 0))]
    let text = Self.text(try Self.screen(entries))
    #expect(
      text.split(separator: "\n")[1] == "As of Monday 12 October, 08:40. Hours up to Sun 24:00.")
    #expect(text.hasSuffix("### Nights\n\n- Sun 22:50–24:00"))
  }

  // MARK: Words

  @Test func theNoticeAndTheDaysWithoutClockTimesCountInBothLanguages() {
    #expect(WeekHoursText.copied(41, lines: 1, Self.en) == "Week 41 copied, 1 line")
    #expect(WeekHoursText.copied(41, lines: 34, Self.en) == "Week 41 copied, 34 lines")
    #expect(WeekHoursText.copied(1, lines: 1, Self.ru) == "Неделя 1 скопирована, 1 строка")
    #expect(WeekHoursText.copied(1, lines: 34, Self.ru) == "Неделя 1 скопирована, 34 строки")
    #expect(WeekHoursText.copied(1, lines: 95, Self.ru) == "Неделя 1 скопирована, 95 строк")
    #expect(WeekHoursText.notCopied(1, Self.en) == "Week 1 was not copied — press ⇧⌘C again")
    #expect(
      WeekHoursText.notCopied(1, Self.ru) == "Неделя 1 не скопирована — нажмите ⇧⌘C ещё раз")
    #expect(
      TodayFormat.localized("Without clock times: \(2) days.", Self.en)
        == "Without clock times: 2 days.")
    #expect(
      TodayFormat.localized("Without clock times: \(2) days.", Self.ru) == "Без времени: 2 дня.")
    #expect(
      TodayFormat.localized("Without clock times: \(5) days.", Self.ru) == "Без времени: 5 дней.")
  }
}
