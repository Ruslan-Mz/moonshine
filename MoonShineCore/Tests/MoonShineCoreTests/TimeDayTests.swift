import Foundation
import Testing

@testable import MoonShineCore

/// Time's Day (TD; `design/screens/time.md` § Day). The Thursday is `design/demo-data.md` § A
/// timer at the desk, the phone alone; every other case is invented here.
@Suite struct TimeDayTests {
  static let zone = TimeZone(identifier: "Europe/Berlin")!
  static let london = TimeZone(identifier: "Europe/London")!
  static let wednesday = LocalDay(year: 2027, month: 3, day: 3)!
  static let thursdayDay = LocalDay(year: 2027, month: 3, day: 4)!
  static let friday = LocalDay(year: 2027, month: 3, day: 5)!
  /// The toolbar, the status bar and the page's own head at 1440 × 900, invented for the test.
  static let heads = 120.0

  // MARK: The world

  static func line(_ key: String, _ emoji: String, floor: Double? = nil) -> Line {
    Line(
      id: .generate(), refs: [], key: LineKey(key), name: key, emoji: emoji, block: "",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules(),
      floorHoursPerDay: floor)
  }

  static let lines: [String: Line] = Dictionary(
    uniqueKeysWithValues: [
      line("yoga", "🧘"), line("strength", "💪"), line("japanese", "🇯🇵"),
      line("research", "🔬"), line("maths", "📐"), line("violin", "🎻", floor: 20.0 / 60),
      line("archive", "🗂️"), line("family", "👨‍👩‍👧"), line("theatre", "🎭"),
      line("georgian", "🇬🇪"), line("garden", "🌱", floor: 1),
    ].map { ($0.key.rawValue, $0) })

  static func l(_ key: String) -> TimeSubject { .line(lines[key]!.id) }

  static func at(_ day: LocalDay, _ time: String, in zone: TimeZone = zone) -> Date {
    let parts = time.split(separator: ":").map { Int($0)! }
    let (hour, minute) = (parts[0], parts[1])
    let start = day.adding(days: hour / 24) ?? day
    return Calendar.iso8601(in: zone).date(
      from: DateComponents(
        year: start.year, month: start.month, day: start.day, hour: hour % 24, minute: minute))!
  }

  static func id(_ number: Int) -> TimeEntryID {
    let digits = String(number)
    let padded = String(repeating: "0", count: 12 - digits.count) + digits
    return EntityID(uuid: UUID(uuidString: "00000000-0000-7000-8000-" + padded)!)
  }

  static func stored(_ entry: TimeEntry, id: TimeEntryID? = nil) -> StoredRow<TimeEntry> {
    StoredRow(id: id ?? .generate(), value: entry, recordedAt: Date(timeIntervalSince1970: 0))
  }

  /// A phone's record from `from` to `to` on `day`, as the import stores it.
  static func phone(
    _ day: LocalDay, _ from: String, _ to: String, _ name: String, _ subject: TimeSubject,
    zone: TimeZone = zone, id: TimeEntryID? = nil
  ) -> StoredRow<TimeEntry> {
    let (start, end) = (at(day, from, in: zone), at(day, to, in: zone))
    let entry = try! TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: end, timeZone: zone),
      minutes: Int(end.timeIntervalSince(start) / 60), subject: subject, source: .atimelogger,
      sourceKey: SourceKey.atimelogger(
        day: day, start: TimeLogClock.start(start, in: zone), activity: name))
    return stored(entry, id: id)
  }

  static func typed(
    _ day: LocalDay, _ from: String, _ to: String, _ subject: TimeSubject,
    activity: String? = nil, id: TimeEntryID? = nil
  ) -> StoredRow<TimeEntry> {
    let (start, end) = (at(day, from), at(day, to))
    let entry = try! TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: end, timeZone: zone),
      minutes: Int(end.timeIntervalSince(start) / 60), subject: subject, source: .manual,
      activity: activity)
    return stored(entry, id: id)
  }

  static func minutes(_ day: LocalDay, _ minutes: Int, _ subject: TimeSubject) -> StoredRow<
    TimeEntry
  > {
    stored(
      try! TimeEntry.validated(
        day: day, clock: nil, minutes: minutes, subject: subject, source: .manual))
  }

  static func workbook(_ day: LocalDay, _ minutes: Int, _ subject: TimeSubject, _ item: String)
    -> StoredRow<TimeEntry>
  {
    stored(
      try! TimeEntry.validated(
        day: day, clock: nil, minutes: minutes, subject: subject, source: .excel,
        sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: item)))
  }

  static func wake(_ day: LocalDay, _ time: String, source: DayBoundary.Source = .health)
    -> StoredRow<DayBoundary>
  {
    StoredRow(
      id: .generate(),
      value: try! DayBoundary.validated(
        kind: .wake, at: at(day, time), timeZone: zone, day: day, source: source),
      recordedAt: Date(timeIntervalSince1970: 0))
  }

  /// Given, from an export at `exported` with nothing running unless `plainFrom` and `until` say.
  static func exported(_ exported: Date, plainFrom: Date? = nil, until: Date? = nil)
    -> TimeDay.Phone
  {
    .given(
      exported: exported,
      known: TimeDay.Known(plainFrom: plainFrom ?? exported, until: until ?? exported))
  }

  static let given = exported(at(thursdayDay, "21:41"))

  static func make(
    _ rows: [StoredRow<TimeEntry>], day: LocalDay = thursdayDay,
    read: HoursRead = .read, unreadDays: [LocalDay?] = [],
    boundaries: DayBoundariesRead = .read([]), background: Set<String>? = ["Train"],
    phone: TimeDay.Phone = given, now: Date? = nil
  ) -> TimeDay {
    TimeDay(
      day: day, timeZone: zone, rows: rows, read: read, unreadDays: unreadDays,
      boundaries: boundaries, lines: Array(lines.values), background: background, phone: phone,
      now: now ?? at(friday, "09:00"))
  }

  /// The phone's 37 records of the Thursday (`design/demo-data.md:1011`), with invented targets.
  static let thursdayRecords: [(String, String, String, TimeSubject)] = [
    ("06:38", "06:46", "Hygiene", .lifeOps(.hygiene)),
    ("06:46", "07:21", "Morning session", l("yoga")),
    ("07:21", "07:31", "Push session", l("strength")),
    ("07:31", "07:49", "Breakfast", .lifeOps(.food)),
    ("07:49", "07:54", "Dishes", .lifeOps(.house)),
    ("07:54", "10:31", "Train", .lifeOps(.transport)),
    ("08:09", "08:31", "Kana deck", l("japanese")),
    ("08:31", "08:42", "Email", .lifeOps(.inbox)),
    ("08:42", "09:24", "Paper reading", l("research")),
    ("09:24", "09:33", "News", .lifeOps(.leaks)),
    ("09:33", "09:58", "Topology textbook", l("maths")),
    ("09:58", "10:12", "Sight-reading", l("violin")),
    ("10:31", "10:40", "Coffee", .lifeOps(.food)),
    ("10:40", "11:34", "Map room", l("archive")),
    ("11:34", "11:41", "Email", .lifeOps(.inbox)),
    ("11:41", "12:06", "Scan rights", l("archive")),
    ("12:06", "12:38", "Lunch", .lifeOps(.food)),
    ("12:38", "12:49", "Harbour wall", .unmapped),
    ("12:49", "13:29", "Index cards", l("archive")),
    ("13:29", "14:22", "Car home", .lifeOps(.transport)),
    ("14:22", "15:57", "Tea", .lifeOps(.food)),
    ("15:57", "16:06", "Laundry", .lifeOps(.house)),
    ("16:47", "17:01", "Scales", l("violin")),
    ("17:01", "17:09", "Stretching", l("strength")),
    ("17:16", "17:35", "Groceries", .lifeOps(.errands)),
    ("17:35", "18:08", "Cooking", .lifeOps(.cooking)),
    ("18:08", "18:31", "Supper", .lifeOps(.food)),
    ("18:31", "18:39", "Dishes", .lifeOps(.house)),
    ("18:39", "19:12", "Board game", l("family")),
    ("19:12", "19:24", "Bedtime story", l("family")),
    ("19:24", "19:58", "Cutting the gulls", l("theatre")),
    ("19:58", "20:07", "Letters", l("georgian")),
    ("20:07", "20:23", "Reader, story 4", l("georgian")),
    ("20:23", "20:29", "Email", .lifeOps(.inbox)),
    ("20:29", "20:51", "Seed list", l("garden")),
    ("20:51", "20:57", "Hygiene", .lifeOps(.hygiene)),
    ("20:57", "21:28", "Evening session", l("yoga")),
  ]

  static func thursdayRows() -> [StoredRow<TimeEntry>] {
    thursdayRecords.map { phone(thursdayDay, $0.0, $0.1, $0.2, $0.3) }
  }

  static func thursday() -> TimeDay { make(thursdayRows()) }

  static func interval(_ day: LocalDay, _ from: String, _ to: String) -> DateInterval {
    DateInterval(start: at(day, from), end: at(day, to))
  }

  static func record(_ day: TimeDay, _ name: String) -> TimeDay.Record? {
    day.records.first { $0.row.value.sourceKey?.item == name || $0.row.value.activity == name }
  }

  // MARK: The Thursday

  @Test func theThursdaySpansFromTheFirstRecordToTheLast() {
    let day = Self.thursday()
    #expect(day.span == Self.interval(Self.thursdayDay, "06:38", "21:28"))
    #expect(day.night == nil && day.beforeWaking.isEmpty)
    #expect(day.records.count == 37)
    #expect(day.recordCount == 37)
    #expect(day.clock == TimeWeek.ClockTotals(byTheClock: 842, inParallel: 123, intervals: 37))
    #expect(!day.isToday)
  }

  @Test func theThursdaysTwoGapsAre48Minutes() {
    let day = Self.thursday()
    #expect(
      day.gaps == [
        Self.interval(Self.thursdayDay, "16:06", "16:47"),
        Self.interval(Self.thursdayDay, "17:09", "17:16"),
      ])
    #expect(day.knownUntil == nil)
    #expect(day.slots.count == 39)
  }

  @Test func theThursdaysBarAddsUpToTheSpan() throws {
    let bar = try #require(Self.thursday().bar)
    #expect(bar == TimeDay.Bar(lines: 446, lifeOps: 385, notMapped: 11, notTracked: 48))
    let sum = bar.lines + bar.lifeOps + bar.notMapped + bar.notTracked
    #expect(sum == 890)
  }

  @Test func theTrainIsOnTopFor34Minutes() throws {
    let train = try #require(Self.record(Self.thursday(), "Train"))
    #expect(train.isBackground)
    #expect(
      train.open == [
        Self.interval(Self.thursdayDay, "07:54", "08:09"),
        Self.interval(Self.thursdayDay, "10:12", "10:31"),
      ])
    let open = train.open.reduce(0) { $0 + $1.duration }
    #expect(open == 2040)
  }

  @Test func theListCountsEachRecordInFull() throws {
    let items = try #require(Self.thursday().items)
    #expect(items.first == .init(kind: .lifeOps(.transport), minutes: 210, underOthers: 123))
    #expect(items.map(\.minutes) == items.map(\.minutes).sorted(by: >))
    #expect(items.reduce(0) { $0 + $1.minutes } == 965)
    #expect(items.filter { $0.underOthers != nil }.count == 1)
    #expect(items.count == 20)
  }

  @Test func theThursdaysFacts() throws {
    let day = Self.thursday()
    let train = try #require(Self.record(day, "Train"))
    let scales = try #require(Self.record(day, "Scales"))
    #expect(day.facts[train.row.id] == .background)
    #expect(
      day.facts[scales.row.id] == .floorReached(minutes: 20, at: Self.at(Self.thursdayDay, "16:53"))
    )
    #expect(day.facts.count == 2)
  }

  @Test func theThursdayShowsEverything() {
    let day = Self.thursday()
    #expect(
      day.shows
        == TimeDay.Shows(
          notTracked: true, bar: true, lines: true, sums: true, rowsUnreadable: false))
    #expect(day.phone == Self.given)
  }

  // MARK: Two at once, and the order

  @Test func twoAtOnceShareTheWidthAndAFourthTakesTheLastLane() throws {
    let day = Self.make([
      Self.typed(Self.thursdayDay, "10:00", "11:00", Self.l("research")),
      Self.phone(Self.thursdayDay, "10:30", "11:30", "Map room", Self.l("archive")),
      Self.typed(Self.thursdayDay, "10:45", "11:15", Self.l("maths")),
      Self.phone(Self.thursdayDay, "10:50", "11:10", "Email", .lifeOps(.inbox)),
      Self.phone(Self.thursdayDay, "11:40", "12:00", "Lunch", .lifeOps(.food)),
    ])
    #expect(day.records.map(\.lane) == [0, 1, 2, 2, 0])
    #expect(day.records.map(\.lanes) == [3, 3, 3, 3, 1])
    let bar = try #require(day.bar)
    // 10:00–10:30 research, 10:30–10:45 archive, 10:45–10:50 and 11:10–11:15 maths, 10:50–11:10
    // inbox, 11:15–11:30 archive; 11:30–11:40 not tracked; 11:40–12:00 food.
    #expect(bar == TimeDay.Bar(lines: 70, lifeOps: 40, notMapped: 0, notTracked: 10))
  }

  @Test func theOrderDecidesEveryTie() throws {
    let rows = [
      Self.phone(Self.thursdayDay, "09:00", "09:30", "Tea", .lifeOps(.food), id: Self.id(1)),
      Self.typed(Self.thursdayDay, "09:00", "09:30", Self.l("maths"), id: Self.id(2)),
      Self.typed(Self.thursdayDay, "09:00", "10:00", Self.l("research"), id: Self.id(4)),
      Self.typed(Self.thursdayDay, "09:00", "09:30", Self.l("garden"), id: Self.id(3)),
    ]
    for order in [rows, rows.reversed(), [rows[2], rows[0], rows[3], rows[1]]] {
      let day = Self.make(order)
      // Longer first, then typed before the phone, then the stored id.
      #expect(day.records.map(\.row.id) == [Self.id(4), Self.id(2), Self.id(3), Self.id(1)])
      // The phone's record is latest in the order: on top for its half hour.
      #expect(day.bar == TimeDay.Bar(lines: 30, lifeOps: 30, notMapped: 0, notTracked: 0))
      #expect(day.records.map(\.lane) == [0, 1, 2, 2])
    }
  }

  // MARK: The night and waking

  @Test func theNightIsJoinedOverMidnightAndPinned() throws {
    let rows = [
      Self.phone(Self.wednesday, "23:10", "24:00", "Sleep", .lifeOps(.sleep)),
      Self.phone(Self.wednesday, "23:40", "24:00", "Reading", Self.l("japanese")),
      Self.phone(Self.thursdayDay, "00:00", "06:30", "Sleep", .lifeOps(.sleep)),
      Self.phone(Self.thursdayDay, "00:00", "00:20", "Reading", Self.l("japanese")),
      Self.phone(Self.thursdayDay, "07:08", "07:30", "Breakfast", .lifeOps(.food)),
      Self.phone(Self.thursdayDay, "07:30", "08:00", "Email", .lifeOps(.inbox)),
    ]
    let day = Self.make(rows)
    let night = try #require(day.night)
    #expect(night.start == Self.at(Self.wednesday, "23:10"))
    #expect(night.end == Self.at(Self.thursdayDay, "06:30"))
    #expect(day.beforeWaking.map(\.row.id) == [rows[3].id])
    #expect(day.records.map(\.row.id) == [rows[4].id, rows[5].id])
    #expect(day.span == Self.interval(Self.thursdayDay, "06:30", "08:00"))
    #expect(day.gaps == [Self.interval(Self.thursdayDay, "06:30", "07:08")])
    #expect(day.bar.map(\.notTracked) == 38)
    // The subtitle counts the night's piece, as the Week's cell.
    #expect(day.clock == TimeWeek.ClockTotals(byTheClock: 442, inParallel: 20, intervals: 4))
  }

  @Test func aWakeFromHealthBeforeTheFirstRecordIsNotTracked() {
    let day = Self.make(
      [Self.phone(Self.thursdayDay, "06:58", "07:30", "Breakfast", .lifeOps(.food))],
      boundaries: .read([Self.wake(Self.thursdayDay, "06:20")]))
    #expect(day.span == Self.interval(Self.thursdayDay, "06:20", "07:30"))
    #expect(day.gaps == [Self.interval(Self.thursdayDay, "06:20", "06:58")])
    #expect(day.bar.map(\.notTracked) == 38)
  }

  /// The review's nap: the day began at 08:00, so the nap is a record and the morning stays
  /// (PR #149 round 1).
  @Test func aNapAfterTheDayBeganIsARecord() {
    let rows = [
      Self.phone(Self.thursdayDay, "08:00", "12:00", "Archive", Self.l("archive")),
      Self.phone(Self.thursdayDay, "14:00", "14:30", "Nap", .lifeOps(.sleep)),
      Self.phone(Self.thursdayDay, "15:00", "16:00", "Tea", .lifeOps(.food)),
    ]
    let day = Self.make(rows)
    #expect(day.span == Self.interval(Self.thursdayDay, "08:00", "16:00"))
    #expect(day.night == nil && day.beforeWaking.isEmpty)
    #expect(day.records.map(\.row.id) == rows.map(\.id))
    #expect(day.bar == TimeDay.Bar(lines: 240, lifeOps: 90, notMapped: 0, notTracked: 150))
  }

  /// The review's night split before the alarm: it wakes at the second piece's end, which is pinned
  /// under the night with no layer.
  @Test func aNightSplitBeforeTheAlarmWakesAtItsLastPiece() {
    let rows = [
      Self.phone(Self.thursdayDay, "00:00", "03:00", "Sleep", .lifeOps(.sleep)),
      Self.phone(Self.thursdayDay, "03:20", "06:30", "Sleep", .lifeOps(.sleep)),
      Self.phone(Self.thursdayDay, "07:00", "07:30", "Breakfast", .lifeOps(.food)),
    ]
    let day = Self.make(rows)
    #expect(day.night.map(\.row.id) == rows[0].id)
    #expect(day.beforeWaking.map(\.row.id) == [rows[1].id])
    #expect(day.records.map(\.row.id) == [rows[2].id])
    #expect(day.span == Self.interval(Self.thursdayDay, "06:30", "07:30"))
    #expect(day.gaps == [Self.interval(Self.thursdayDay, "06:30", "07:00")])
  }

  @Test func theDayWindowNeverWakes() {
    // No wake stored and no Sleep: the day window's 08:00 would cut the day.
    let day = Self.make([Self.phone(Self.thursdayDay, "06:50", "07:30", "Walk", .unmapped)])
    #expect(day.span == Self.interval(Self.thursdayDay, "06:50", "07:30"))
    #expect(day.gaps.isEmpty)
  }

  @Test func boundariesThatDidNotReadGiveNoWake() {
    let rows = [Self.phone(Self.thursdayDay, "06:58", "07:30", "Breakfast", .lifeOps(.food))]
    let wake = Self.wake(Self.thursdayDay, "06:20")
    for read: DayBoundariesRead in [
      .failed, .notRead, .partly([wake], unreadDays: [Self.thursdayDay]),
      .partly([wake], unreadDays: [nil]),
    ] {
      let day = Self.make(rows, boundaries: read)
      #expect(day.span == Self.interval(Self.thursdayDay, "06:58", "07:30"))
      #expect(day.gaps.isEmpty)
    }
    let other = Self.make(rows, boundaries: .partly([wake], unreadDays: [Self.wednesday]))
    #expect(other.span.map(\.start) == Self.at(Self.thursdayDay, "06:20"))
  }

  @Test func theBoundariesRead() {
    let wake = Self.wake(Self.thursdayDay, "06:20")
    let earlier = Self.wake(Self.wednesday, "07:00")
    #expect(DayBoundariesRead(TimeRows(rows: [wake, earlier])) == .read([wake, earlier]))
    let problem = UnreadableRow<DayBoundary>(
      id: .generate(), day: Self.wednesday, problem: .boundary(.dayFarFromInstant))
    #expect(
      DayBoundariesRead(TimeRows(rows: [wake], problems: [problem]))
        == .partly([wake], unreadDays: [Self.wednesday]))
    #expect(DayBoundariesRead.read([wake, earlier]).rows(of: Self.thursdayDay) == [wake])
    #expect(
      DayBoundariesRead.partly([wake], unreadDays: [Self.wednesday]).rows(of: Self.thursdayDay)
        == [wake])
    #expect(
      DayBoundariesRead.partly([wake], unreadDays: [Self.thursdayDay]).rows(of: Self.thursdayDay)
        == nil)
    #expect(DayBoundariesRead.partly([wake], unreadDays: [nil]).rows(of: Self.thursdayDay) == nil)
    #expect(DayBoundariesRead.failed.rows(of: Self.thursdayDay) == nil)
    #expect(DayBoundariesRead.notRead.rows(of: Self.thursdayDay) == nil)
  }

  // MARK: The phone's state

  static let from = LocalDay(year: 2027, month: 1, day: 1)!

  static func exports(problems: Set<LocalDay> = []) -> TimeLogExportDays {
    TimeLogExportDays(
      from: from,
      days: [wednesday: at(thursdayDay, "07:00"), thursdayDay: at(thursdayDay, "21:41")],
      newest: at(thursdayDay, "21:41"), lastDay: thursdayDay, problemDays: problems,
      recordDays: [wednesday, thursdayDay], running: nil)
  }

  @Test func thePhonesStates() {
    func phone(
      _ day: LocalDay, _ status: TimeLogStatus?, _ exports: TimeLogExportDays? = Self.exports(),
      setUp: Bool = true
    ) -> TimeDay.Phone {
      TimeDay.phone(day: day, status: status, exports: exports, setUp: setUp)
    }
    let stored = TimeLogStatus.stored(TimeLogStoreCounts())
    var short = TimeLogStoreCounts()
    short.notRead = 1
    let (newest, older) = (Self.at(Self.thursdayDay, "21:41"), Self.at(Self.thursdayDay, "07:00"))
    #expect(phone(Self.thursdayDay, stored) == Self.exported(newest))
    #expect(phone(Self.wednesday, stored) == Self.exported(older, plainFrom: newest, until: newest))
    let quiet = LocalDay(year: 2027, month: 2, day: 2)!
    #expect(phone(quiet, stored) == Self.exported(newest))
    #expect(phone(Self.friday, stored) == .notGivenYet(lastExport: newest))
    #expect(phone(LocalDay(year: 2026, month: 12, day: 31)!, stored) == .notThePhones)
    #expect(phone(Self.thursdayDay, stored, setUp: false) == .notThePhones)
    #expect(phone(Self.thursdayDay, .unavailable(.notChosen)) == .notThePhones)
    #expect(phone(Self.thursdayDay, nil) == .notKnownYet)
    #expect(phone(Self.thursdayDay, .unavailable(.mappingInvalid)) == .unreadable)
    #expect(phone(Self.thursdayDay, .notStored) == .unreadable)
    #expect(phone(Self.thursdayDay, .stored(short)) == .unreadable)
    #expect(phone(Self.thursdayDay, stored, nil) == .unreadable)
    #expect(phone(Self.wednesday, stored, Self.exports(problems: [Self.wednesday])) == .unreadable)
    // A day before the cutover is not the phone's, whatever the last step did (PR #149 round 1).
    let december = LocalDay(year: 2026, month: 12, day: 31)!
    #expect(phone(december, .stored(short)) == .notThePhones)
    #expect(phone(december, .notStored) == .notThePhones)
    #expect(phone(december, .unavailable(.folderMissing)) == .notThePhones)
    let none = TimeLogExportDays(
      from: Self.from, days: [:], newest: nil, lastDay: nil, problemDays: [], recordDays: [],
      running: nil)
    #expect(phone(Self.thursdayDay, stored, none) == .notGivenYet(lastExport: nil))
  }

  /// A record still running at the export: from its start on a gap is plain; the page names the
  /// earliest that is no background. A day after its start stays given with records of the
  /// phone's, and is not given yet without any (PR #149 round 1).
  @Test func aRecordRunningAtTheExport() {
    let stored = TimeLogStatus.stored(TimeLogStoreCounts())
    let saturday = LocalDay(year: 2027, month: 3, day: 6)!
    let newest = Self.at(saturday, "09:00")
    let (train, scales) = (Self.at(Self.thursdayDay, "07:54"), Self.at(Self.thursdayDay, "15:00"))
    func phone(_ day: LocalDay, _ running: TimeLogRunning) -> TimeDay.Phone {
      TimeDay.phone(
        day: day, status: stored,
        exports: TimeLogExportDays(
          from: Self.from, days: [Self.thursdayDay: newest, saturday: newest], newest: newest,
          lastDay: saturday, problemDays: [], recordDays: [Self.thursdayDay, saturday],
          running: running),
        setUp: true)
    }
    let both = TimeLogRunning(since: train, day: Self.thursdayDay, notBackground: scales)
    #expect(phone(Self.thursdayDay, both) == Self.exported(newest, plainFrom: train, until: scales))
    #expect(phone(saturday, both) == Self.exported(newest, plainFrom: train, until: scales))
    #expect(phone(Self.friday, both) == .notGivenYet(lastExport: newest))
    #expect(phone(Self.wednesday, both) == Self.exported(newest, plainFrom: train, until: scales))
    let background = TimeLogRunning(since: train, day: Self.thursdayDay, notBackground: nil)
    #expect(
      phone(Self.thursdayDay, background) == Self.exported(newest, plainFrom: train, until: newest))
  }

  @Test func whatEachStateShows() {
    let rows = [
      Self.phone(Self.thursdayDay, "08:00", "09:00", "Tea", .lifeOps(.food)),
      Self.typed(Self.thursdayDay, "09:30", "10:00", Self.l("maths")),
    ]
    let all = TimeDay.Shows(
      notTracked: true, bar: true, lines: true, sums: true, rowsUnreadable: false)
    let none = TimeDay.Shows(
      notTracked: false, bar: false, lines: false, sums: false, rowsUnreadable: false)
    let sums = TimeDay.Shows(
      notTracked: false, bar: false, lines: true, sums: true, rowsUnreadable: false)
    let cases: [(TimeDay.Phone, TimeDay.Shows)] = [
      (Self.given, all), (.notGivenYet(lastExport: nil), none), (.notThePhones, sums),
      (.unreadable, sums), (.notKnownYet, none),
    ]
    for (phone, shows) in cases {
      let day = Self.make(rows, phone: phone)
      #expect(day.shows == shows)
      #expect(day.records.count == 2)
      #expect(day.gaps.isEmpty == !shows.notTracked)
      #expect((day.bar != nil) == shows.bar)
      #expect((day.items != nil) == shows.lines)
    }
    // The mapping did not read: nothing is silently "no background".
    let unread = Self.make(rows, background: nil)
    #expect(unread.phone == .unreadable && unread.shows == sums)
    #expect(Self.make(rows, background: nil, phone: .notThePhones).phone == .notThePhones)
  }

  @Test func aReadThatIsNotWholeIsNotAnEmptyDay() {
    let rows = [
      Self.phone(Self.thursdayDay, "08:00", "09:00", "Tea", .lifeOps(.food)),
      Self.phone(Self.thursdayDay, "09:30", "10:00", "Lunch", .lifeOps(.food)),
    ]
    let short = TimeDay.Shows(
      notTracked: false, bar: false, lines: true, sums: true, rowsUnreadable: true)
    let reads: [(HoursRead, [LocalDay?])] = [
      (.partly, [Self.thursdayDay]), (.partly, [nil]), (.failed, []),
    ]
    for (read, unread) in reads {
      let day = Self.make(rows, read: read, unreadDays: unread)
      #expect(day.shows == short)
      #expect(day.gaps.isEmpty && day.bar == nil && day.records.count == 2)
    }
    let whole = Self.make(rows, read: .partly, unreadDays: [Self.wednesday])
    #expect(whole.shows.bar && whole.gaps.count == 1)
    let notYet = Self.make(rows, read: .notReadYet)
    #expect(!notYet.shows.sums && notYet.gaps.isEmpty)
  }

  // MARK: The export's last day

  @Test func afterTheExportOnItsLastDayIsAPlainGap() throws {
    let rows = [
      Self.phone(Self.thursdayDay, "06:00", "12:00", "Archive", Self.l("archive")),
      Self.phone(Self.thursdayDay, "12:30", "17:50", "Archive", Self.l("archive")),
      Self.typed(Self.thursdayDay, "21:05", "21:35", Self.l("violin")),
    ]
    let newest = Self.at(Self.thursdayDay, "18:00").addingTimeInterval(40)
    let day = Self.make(rows, phone: Self.exported(newest))
    #expect(day.knownUntil == Self.at(Self.thursdayDay, "18:00"))
    #expect(
      day.gaps == [
        Self.interval(Self.thursdayDay, "12:00", "12:30"),
        Self.interval(Self.thursdayDay, "17:50", "18:00"),
      ])
    let bar = try #require(day.bar)
    #expect(bar == TimeDay.Bar(lines: 710, lifeOps: 0, notMapped: 0, notTracked: 40))
    #expect(day.slots.count == 5)
    // A last day with nothing after the export says nothing of it.
    let plain = Self.make(Array(rows.prefix(2)), phone: Self.exported(newest))
    #expect(plain.knownUntil == nil)
    #expect(plain.gaps.count == 1)
  }

  /// The review's export at 18:00 with a record running since 15:00, through the import: the
  /// phone was tracking, so 15:00–21:00 is a plain gap (PR #149 round 1).
  @Test func aRecordRunningAtTheExportIsNoGap() throws {
    let mapping = try TimeLogMapping.validated(
      from: Self.from, timeZone: Self.zone,
      rules: [
        TimeLogRule(activity: "Tea", target: .lifeOps(.food), also: [], background: false),
        TimeLogRule(activity: "Scales", target: .line("violin"), also: [], background: false),
      ])
    let day = Self.thursdayDay
    func wall(_ hour: Int) -> WallMinute { WallMinute(day: day, hour: hour, minute: 0)! }
    let read = TimeLogRows.read(
      TimeLogSnapshot(exports: [
        TimeLogFile(
          modified: Self.at(day, "18:00"),
          records: [
            TimeLogRecord(activity: "Tea", duration: 420, from: wall(8), to: wall(15)),
            TimeLogRecord(activity: "Scales", duration: 0, from: wall(15), to: nil),
          ])
      ]), mapping: mapping, lines: [LineKey("violin"): Self.lines["violin"]!.id])
    let rows =
      (read.days[day]?.entries ?? []).map { Self.stored($0) }
      + [Self.typed(day, "21:00", "21:30", Self.l("maths"))]
    let phone = TimeDay.phone(
      day: day, status: .stored(TimeLogStoreCounts()), exports: read.exports, setUp: true)
    let shown = Self.make(rows, phone: phone)
    #expect(shown.span == Self.interval(day, "08:00", "21:30"))
    #expect(shown.gaps.isEmpty)
    #expect(shown.bar == TimeDay.Bar(lines: 30, lifeOps: 420, notMapped: 0, notTracked: 0))
    #expect(shown.knownUntil == Self.at(day, "15:00"))
  }

  /// A background running since 07:54 under a full day: its gaps are plain, and the page names the
  /// export's time, once a record lies after it.
  @Test func aBackgroundRunningIsNoKnownUntil() throws {
    let rows = [
      Self.phone(Self.thursdayDay, "08:00", "12:00", "Archive", Self.l("archive")),
      Self.phone(Self.thursdayDay, "13:00", "17:00", "Archive", Self.l("archive")),
    ]
    let (newest, train) = (Self.at(Self.thursdayDay, "18:00"), Self.at(Self.thursdayDay, "07:54"))
    let day = Self.make(rows, phone: Self.exported(newest, plainFrom: train))
    #expect(day.gaps.isEmpty && day.knownUntil == nil)
    #expect(day.bar.map(\.notTracked) == 0)
    let later = Self.make(
      rows + [Self.typed(Self.thursdayDay, "19:00", "19:30", Self.l("maths"))],
      phone: Self.exported(newest, plainFrom: train))
    #expect(later.knownUntil == newest)
    #expect(later.bar == TimeDay.Bar(lines: 510, lifeOps: 0, notMapped: 0, notTracked: 0))
  }

  // MARK: Minutes without a time

  @Test func aWorkbookDayHasNoSpan() {
    let october = LocalDay(year: 2026, month: 10, day: 1)!
    let rows = [
      Self.workbook(october, 45, Self.l("maths"), "Topology"),
      Self.workbook(october, 90, Self.l("violin"), "Scales"),
      Self.workbook(october, 30, .unmapped, "Woodwork"),
    ]
    let day = Self.make(rows, day: october, phone: .notThePhones)
    #expect(day.span == nil && day.records.isEmpty && day.slots.isEmpty && day.bar == nil)
    #expect(day.untimed.map(\.id) == [rows[1].id, rows[0].id, rows[2].id])
    #expect(day.recordCount == 3 && day.untimedMinutes == 165 && day.clock == nil)
    #expect(day.items.map { $0.map(\.minutes) } == [90, 45, 30])
  }

  @Test func aDayWithBothAndTheCountedSide() {
    let rows = [
      Self.typed(Self.thursdayDay, "09:00", "09:40", Self.l("research")),
      Self.minutes(Self.thursdayDay, 25, Self.l("maths")),
      Self.workbook(Self.thursdayDay, 60, Self.l("maths"), "Topology"),
      Self.workbook(Self.thursdayDay, 15, Self.l("garden"), "Seeds"),
    ]
    let day = Self.make(rows, phone: .notThePhones)
    #expect(day.records.map(\.row.id) == [rows[0].id])
    // The workbook's maths is not added to the native 25: the ledger counts the native side.
    #expect(day.untimed.map(\.id) == [rows[1].id, rows[3].id])
    #expect(day.untimedMinutes == 40 && day.recordCount == 3)
    let minutes = Dictionary(uniqueKeysWithValues: (day.items ?? []).map { ($0.kind, $0.minutes) })
    #expect(minutes[.line(Self.lines["maths"]!)] == 25)
    #expect(minutes[.line(Self.lines["research"]!)] == 40)
  }

  // MARK: Facts, the background, zones

  @Test func aFloorReachedAndOneNot() throws {
    let rows = [
      Self.typed(Self.thursdayDay, "08:00", "08:10", Self.l("violin")),
      Self.phone(Self.thursdayDay, "09:00", "09:15", "Scales", Self.l("violin")),
      Self.phone(Self.thursdayDay, "10:00", "10:30", "Seed list", Self.l("garden")),
    ]
    let day = Self.make(rows)
    #expect(
      day.facts == [rows[1].id: .floorReached(minutes: 20, at: Self.at(Self.thursdayDay, "09:10"))])
  }

  @Test func aTypedRecordIsABackgroundByName() throws {
    let rows = [
      Self.typed(Self.thursdayDay, "08:00", "09:00", .lifeOps(.transport), activity: "Train"),
      Self.phone(Self.thursdayDay, "08:10", "08:40", "Email", .lifeOps(.inbox)),
    ]
    let day = Self.make(rows, background: ["Train"])
    let train = try #require(day.records.first)
    #expect(train.isBackground && day.facts[train.row.id] == .background)
    #expect(
      train.open == [
        Self.interval(Self.thursdayDay, "08:00", "08:10"),
        Self.interval(Self.thursdayDay, "08:40", "09:00"),
      ])
    #expect(day.records[1].lanes == 1)
    #expect(
      day.items.flatMap(\.first) == .init(kind: .lifeOps(.transport), minutes: 60, underOthers: 30))
  }

  @Test func aSummerTimeDayCountsRealMinutes() throws {
    let sunday = LocalDay(year: 2027, month: 3, day: 28)!
    let rows = [
      Self.phone(sunday, "01:30", "03:30", "Night shift", Self.l("research")),
      Self.phone(sunday, "04:00", "05:00", "Tea", .lifeOps(.food)),
    ]
    let day = Self.make(
      rows, day: sunday, phone: Self.exported(Self.at(sunday, "12:00")))
    let length: TimeInterval = 150 * 60
    #expect(day.span.map(\.duration) == length)
    #expect(day.gaps == [Self.interval(sunday, "03:30", "04:00")])
    #expect(day.bar == TimeDay.Bar(lines: 60, lifeOps: 60, notMapped: 0, notTracked: 30))
  }

  @Test func aMappingZoneOtherThanTheWorkspaces() throws {
    let rows = [
      Self.phone(Self.thursdayDay, "00:00", "06:00", "Sleep", .lifeOps(.sleep), zone: Self.london),
      Self.phone(Self.thursdayDay, "07:00", "08:00", "Tea", .lifeOps(.food), zone: Self.london),
      Self.phone(Self.thursdayDay, "08:30", "09:00", "Email", .lifeOps(.inbox), zone: Self.london),
    ]
    let day = Self.make(rows)
    #expect(day.night.map(\.row.id) == rows[0].id)
    #expect(day.span.map(\.start) == Self.at(Self.thursdayDay, "06:00", in: Self.london))
    let hours: [TimeInterval] = [3600, 1800]
    #expect(day.gaps.map(\.duration) == hours)
  }

  @Test func todayIsKnown() {
    let day = Self.make(Self.thursdayRows(), now: Self.at(Self.thursdayDay, "22:00"))
    #expect(day.isToday)
  }

  // MARK: PR #149 round 1

  /// A night's Sleep that began after midnight, with a stored wake inside it, is the night: pinned,
  /// with no layer, and waking at its end.
  @Test func aSleepAfterMidnightAcrossTheWakeIsTheNight() throws {
    let rows = [
      Self.phone(Self.thursdayDay, "00:40", "06:30", "Sleep", .lifeOps(.sleep)),
      Self.phone(Self.thursdayDay, "07:00", "08:00", "Breakfast", .lifeOps(.food)),
    ]
    let day = Self.make(rows, boundaries: .read([Self.wake(Self.thursdayDay, "06:20")]))
    #expect(day.night.map(\.row.id) == rows[0].id)
    #expect(day.records.map(\.row.id) == [rows[1].id])
    #expect(day.span == Self.interval(Self.thursdayDay, "06:30", "08:00"))
    #expect(day.bar == TimeDay.Bar(lines: 0, lifeOps: 60, notMapped: 0, notTracked: 30))
  }

  /// A waking typed in `Every day` (#150) inside the phone's Sleep gives the same night as a
  /// dictated one: every stated source is a stored waking.
  @Test func aTypedWakingJoinsTheNightAsADictatedOne() {
    let rows = [
      Self.phone(Self.thursdayDay, "00:40", "06:30", "Sleep", .lifeOps(.sleep)),
      Self.phone(Self.thursdayDay, "07:00", "08:00", "Breakfast", .lifeOps(.food)),
    ]
    func day(_ source: DayBoundary.Source) -> TimeDay {
      Self.make(rows, boundaries: .read([Self.wake(Self.thursdayDay, "06:20", source: source)]))
    }
    let (typed, dictated) = (day(.manual), day(.dictation))
    #expect(dictated.night.map(\.row.id) == rows[0].id)
    #expect(typed.night == dictated.night)
    #expect(typed.records.map(\.row.id) == [rows[1].id])
    #expect(typed.span == Self.interval(Self.thursdayDay, "06:30", "08:00"))
  }

  /// The rows' order, kinds and aims: a background's start, every other row's middle.
  @Test func theSlotsGoInOrderAndAimRight() {
    let rows = [
      Self.typed(Self.thursdayDay, "08:00", "09:00", .lifeOps(.transport), activity: "Train"),
      Self.phone(Self.thursdayDay, "08:10", "08:40", "Email", .lifeOps(.inbox)),
      Self.phone(Self.thursdayDay, "09:30", "10:00", "Lunch", .lifeOps(.food)),
    ]
    let day = Self.make(rows)
    #expect(day.slots.map(\.kind) == [.record(0), .record(1), .notTracked(0), .record(2)])
    #expect(
      day.slots.map(\.target)
        == ["08:00", "08:25", "09:15", "09:45"].map {
          Self.at(Self.thursdayDay, $0)
        })
  }

  /// A record that lies across the wake starts the span.
  @Test func aRecordAcrossTheWakeStartsTheSpan() {
    let day = Self.make(
      [Self.phone(Self.thursdayDay, "07:05", "07:20", "Hygiene", .lifeOps(.hygiene))],
      boundaries: .read([Self.wake(Self.thursdayDay, "07:10")]))
    #expect(day.span == Self.interval(Self.thursdayDay, "07:05", "07:20"))
    #expect(day.bar == TimeDay.Bar(lines: 0, lifeOps: 15, notMapped: 0, notTracked: 0))
  }

  @Test func aDictatedWakeWakesTheDay() {
    let day = Self.make(
      [Self.phone(Self.thursdayDay, "06:58", "07:30", "Breakfast", .lifeOps(.food))],
      boundaries: .read([Self.wake(Self.thursdayDay, "06:20", source: .dictation)]))
    #expect(day.span == Self.interval(Self.thursdayDay, "06:20", "07:30"))
  }

  /// When the day before did not read whole and no evening piece is found, the night's start is
  /// not known; when it read whole, a night from midnight began there.
  @Test func theNightsStartIsKnownOnlyFromADayRead() throws {
    let rows = [
      Self.phone(Self.thursdayDay, "00:00", "06:30", "Sleep", .lifeOps(.sleep)),
      Self.phone(Self.thursdayDay, "07:00", "07:30", "Tea", .lifeOps(.food)),
    ]
    let unread = try #require(
      Self.make(rows, read: .partly, unreadDays: [Self.wednesday]).night)
    #expect(!unread.startKnown && unread.start == Self.at(Self.thursdayDay, "00:00"))
    #expect(
      try #require(Self.make(rows, read: .partly, unreadDays: [nil]).night).startKnown == false)
    #expect(try #require(Self.make(rows).night).startKnown)
    let joined = rows + [Self.phone(Self.wednesday, "23:10", "24:00", "Sleep", .lifeOps(.sleep))]
    let evening = try #require(
      Self.make(joined, read: .partly, unreadDays: [Self.wednesday]).night)
    #expect(evening.startKnown && evening.start == Self.at(Self.wednesday, "23:10"))
  }

  /// A lane freed inside a group of overlapping records is taken again.
  @Test func aFreedLaneIsTakenAgain() {
    let day = Self.make([
      Self.phone(Self.thursdayDay, "10:00", "10:30", "Tea", .lifeOps(.food)),
      Self.phone(Self.thursdayDay, "10:10", "11:00", "Map room", Self.l("archive")),
      Self.phone(Self.thursdayDay, "10:40", "10:50", "Email", .lifeOps(.inbox)),
    ])
    #expect(day.records.map(\.lane) == [0, 1, 0])
    #expect(day.records.map(\.lanes) == [2, 2, 2])
  }

  /// An estimate is never a record, with clock times or without.
  @Test func estimatesNeverShow() {
    let timed = Self.stored(
      try! TimeEntry.validated(
        day: Self.thursdayDay,
        clock: ClockSpan(
          start: Self.at(Self.thursdayDay, "10:00"), end: Self.at(Self.thursdayDay, "11:00"),
          timeZone: Self.zone),
        minutes: 60, subject: Self.l("maths"), source: .omnifocusEstimate))
    let untimed = Self.stored(
      try! TimeEntry.validated(
        day: Self.thursdayDay, clock: nil, minutes: 30, subject: Self.l("maths"),
        source: .omnifocusEstimate))
    let day = Self.make([timed, untimed], phone: .notThePhones)
    #expect(day.records.isEmpty && day.untimed.isEmpty && day.recordCount == 0)
    #expect(day.items == [])
  }

  /// A background that reaches its line's floor keeps its one fact: in the background.
  @Test func aBackgroundKeepsItsFactWhenItReachesAFloor() {
    let train = Self.typed(
      Self.thursdayDay, "08:00", "09:00", Self.l("violin"), activity: "Train")
    let day = Self.make([train])
    #expect(day.facts == [train.id: .background])
  }
}
