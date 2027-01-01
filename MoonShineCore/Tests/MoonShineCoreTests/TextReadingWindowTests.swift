import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// What the Log by text window needs from Core (spec LT4a; `design/screens/log-by-text.md` § What
/// the window needs from Core). Every text, name, clock time and length here is invented.
@Suite struct TextReadingWindowTests {
  typealias A = AddTimeWorld
  typealias R = TextReadingTests

  let world = A()
  static let d = A.day
  static let next = A.day.adding(days: 1)!
  static func at(_ h: Int, _ m: Int) -> Date { A.at(h, m) }
  static func n(_ h: Int, _ m: Int) -> Date { A.at(h, m, day: next) }
  static let morning = n(9, 0)

  func context(stored: [AddTimeDay] = [], lines: [Line]? = nil) -> TextReadingContext {
    TextReadingContext(
      zone: A.zone, lines: .read(lines ?? world.lines),
      activities: ActivityLines(mapping: .absent, lines: world.lines, typed: [], phone: []),
      stored: stored)
  }

  static func reading(_ text: String, _ items: [ExtractedItem], capture: CaptureID? = nil)
    -> TextReading
  {
    TextReading(
      text: text, extraction: .success(TextExtraction(items: items)), sent: A.sentAll,
      capture: capture)
  }

  static func day(_ day: LocalDay, _ entries: [TimeEntry], _ state: AddTimeDay.ReadState = .read)
    -> AddTimeDay
  {
    AddTimeDay(day: day, zone: A.zone, entries: entries, readState: state)
  }

  static func clock(_ h: Int, _ m: Int) -> TextValueChoice { .clock(A.clock(h, m)) }

  static func hasGap(_ row: TextRow?) -> Bool {
    row?.facts.contains { if case .gap = $0 { true } else { false } } ?? false
  }

  static func stored(_ row: TextRow?) -> AddTimeOverlap? {
    row?.facts.lazy.compactMap { if case .overlapsStored(let o) = $0 { o } else { nil } }.first
  }

  // MARK: 1. A gap before a bedtime

  @Test func aGapBeforeABedtimeIsAFactOfTheBed() {
    func bed(_ text: String, _ items: [ExtractedItem]) -> TextRow? {
      Self.reading(text, items).recheck(context(), now: Self.morning).rows.last {
        $0.kind == .bed
      }
    }
    let knit = R.activity("вязал", start: "с 21:10", end: "до 22:05")
    let gap = bed(
      "вязал с 21:10 до 22:05, лёг в 22:30", [knit, .bed(word: "лёг", at: R.clock("в 22:30"))])
    #expect(gap?.facts.contains(.gap(minutes: 25)) == true)
    let atEnd = bed(
      "вязал с 21:10 до 22:05, лёг в 22:05", [knit, .bed(word: "лёг", at: R.clock("в 22:05"))])
    #expect(atEnd != nil && !Self.hasGap(atEnd))
    let before = bed(
      "вязал с 21:10 до 22:05, лёг в 21:50", [knit, .bed(word: "лёг", at: R.clock("в 21:50"))])
    #expect(before?.facts.contains(.bedBeforeEnd) == true)
    #expect(!Self.hasGap(before))
    let untimed = bed(
      "вязал 40 минут, лёг в 22:30",
      [R.activity("вязал", duration: "40 минут"), .bed(word: "лёг", at: R.clock("в 22:30"))])
    #expect(untimed != nil && !Self.hasGap(untimed))
    let second = bed(
      "вязал с 21:10 до 22:05, лёг в 22:30, заснул в 23:10",
      [
        knit, .bed(word: "лёг", at: R.clock("в 22:30")),
        .bed(word: "заснул", at: R.clock("в 23:10")),
      ])
    #expect(second != nil && !Self.hasGap(second))
    let afterWake = Self.reading(
      "проснулся в 6:20, лёг в 14:10",
      [.wake(word: "проснулся", at: R.clock("в 6:20")), .bed(word: "лёг", at: R.clock("в 14:10"))]
    ).recheck(context(), now: Self.at(16, 0)).rows.last { $0.kind == .bed }
    #expect(afterWake != nil && !Self.hasGap(afterWake))
  }

  /// A gap is measured from the row just above: after a bed, from the later of the bed and the
  /// activity before it, so one hole is told once (owner, PR #131 round 1). Only the gap changes.
  @Test func anActivityAfterABedMeasuresItsGapFromTheBed() {
    func rows(_ text: String, _ items: [ExtractedItem]) -> [TextRow] {
      Self.reading(text, items).recheck(context(), now: Self.morning).rows
    }
    func gaps(_ row: TextRow) -> [Int] {
      row.facts.compactMap { if case .gap(let minutes) = $0 { minutes } else { nil } }
    }
    let knit = R.activity("вязал", start: "с 20:40", end: "до 21:30")
    let read = R.activity("читал", start: "с 22:05", end: "до 22:30")
    let after = rows(
      "вязал с 20:40 до 21:30, лёг в 21:50, читал с 22:05 до 22:30",
      [knit, .bed(word: "лёг", at: R.clock("в 21:50")), read])
    #expect(after.map(\.kind) == [.activity, .bed, .activity])
    #expect(gaps(after[1]) == [20])
    #expect(gaps(after[2]) == [15])
    // The activity's times are those it had before the bed told its gap.
    let alone = rows("вязал с 20:40 до 21:30, читал с 22:05 до 22:30", [knit, read])
    #expect(after[2].span == alone[1].span)
    #expect(after[2].span == DateInterval(start: Self.at(22, 5), end: Self.at(22, 30)))

    let atBed = rows(
      "смотрел с 20:00 до 21:00, лёг в 21:20, читал с 21:20 до 21:45",
      [
        R.activity("смотрел", start: "с 20:00", end: "до 21:00"),
        .bed(word: "лёг", at: R.clock("в 21:20")),
        R.activity("читал", start: "с 21:20", end: "до 21:45"),
      ])
    #expect(gaps(atBed[1]) == [20])
    #expect(gaps(atBed[2]).isEmpty)

    // A bed before the activity's end: the later moment is that end.
    let early = rows(
      "вязал с 20:40 до 21:30, лёг в 21:15, читал с 21:40 до 22:00",
      [
        knit, .bed(word: "лёг", at: R.clock("в 21:15")),
        R.activity("читал", start: "с 21:40", end: "до 22:00"),
      ])
    #expect(early[1].facts.contains(.bedBeforeEnd))
    #expect(gaps(early[2]) == [10])
  }

  // MARK: 2. Both values of a disagreement

  @Test func disagreeingValuesCarryBothReadings() {
    let start = Self.reading(
      "пилил с 9:40 до 22:15",
      [
        .activity(
          ExtractedActivity(
            name: "пилил", start: R.clock("с 9:40", "20:10"), end: R.clock("до 22:15")))
      ]
    ).recheck(context(), now: Self.morning)
    // Code's open «9:40» is offered as its half nearest the model's 20:10.
    #expect(
      start.rows[0].problems == [
        .valuesDisagree(field: .start, code: Self.clock(21, 40), model: Self.clock(20, 10))
      ])
    let both = Self.reading(
      "пилил с 19:05 до 23:15",
      [
        .activity(
          ExtractedActivity(
            name: "пилил", start: R.clock("с 19:05", "18:35"), end: R.clock("до 23:15", "22:50")))
      ]
    ).recheck(context(), now: Self.morning)
    #expect(
      both.rows[0].problems == [
        .valuesDisagree(field: .start, code: Self.clock(19, 5), model: Self.clock(18, 35)),
        .valuesDisagree(field: .end, code: Self.clock(23, 15), model: Self.clock(22, 50)),
      ])
    let length = Self.reading(
      "с 20:00 пилил 25 минут",
      [
        .activity(
          ExtractedActivity(
            name: "пилил", start: R.clock("с 20:00"),
            duration: Spoken(span: "25 минут", model: .value(35))))
      ]
    ).recheck(context(), now: Self.morning)
    #expect(
      length.rows[0].problems == [
        .valuesDisagree(field: .duration, code: .minutes(25), model: .minutes(35))
      ])
    let wake = Self.reading(
      "проснулся в 5:50", [.wake(word: "проснулся", at: R.clock("в 5:50", "07:05"))]
    ).recheck(context(), now: Self.morning)
    #expect(
      wake.rows[0].problems == [
        .valuesDisagree(field: .at, code: Self.clock(5, 50), model: Self.clock(7, 5))
      ])
    // A tie between both halves offers the later one.
    let tie = Self.reading(
      "пилил с 3:00 до 23:00",
      [
        .activity(
          ExtractedActivity(
            name: "пилил", start: R.clock("с 3:00", "09:00"), end: R.clock("до 23:00")))
      ]
    ).recheck(context(), now: Self.morning)
    #expect(
      tie.rows[0].problems == [
        .valuesDisagree(field: .start, code: Self.clock(15, 0), model: Self.clock(9, 0))
      ])
    // The nearest half is found across midnight (PR #131 round 1).
    let late = Self.reading(
      "лёг в 12:10", [.bed(word: "лёг", at: R.clock("в 12:10", "23:55"))]
    ).recheck(context(), now: Self.morning)
    #expect(
      late.rows[0].problems == [
        .valuesDisagree(field: .at, code: Self.clock(0, 10), model: Self.clock(23, 55))
      ])
  }

  /// A part of the day the item says settles code's half before any nearest half, as it does when
  /// the model is silent (A6; PR #131 round 1).
  @Test func aPartOfTheDaySettlesCodesOfferedHalf() throws {
    func evening(model: String?) -> TextReading {
      Self.reading(
        "вечером строгал с 7:25 до 21:00",
        [
          .activity(
            ExtractedActivity(
              name: "строгал", part: "вечером", start: R.clock("с 7:25", model),
              end: R.clock("до 21:00")))
        ])
    }
    let silent = evening(model: nil).recheck(context(), now: Self.morning)
    #expect(silent.rows[0].span?.start == Self.at(19, 25))
    var reading = evening(model: "08:35")
    let first = reading.recheck(context(), now: Self.morning)
    #expect(
      first.rows[0].problems == [
        .valuesDisagree(field: .start, code: Self.clock(19, 25), model: Self.clock(8, 35))
      ])
    reading.settle(first.rows[0].id, .start, to: Self.clock(19, 25))
    let settled = reading.recheck(context(), now: Self.morning)
    #expect(settled.rows[0].problems.isEmpty)
    #expect(settled.rows[0].span == DateInterval(start: Self.at(19, 25), end: Self.at(21, 0)))
    // The half the part rules out is offered by neither and changes nothing.
    var morning = evening(model: "08:35")
    morning.settle(first.rows[0].id, .start, to: Self.clock(7, 25))
    #expect(
      morning.recheck(context(), now: Self.morning).rows[0].problems == first.rows[0].problems)
  }

  // MARK: 3. Settling a disagreement

  static let sawing = reading(
    "пилил с 9:40 до 22:15",
    [
      .activity(
        ExtractedActivity(
          name: "пилил", start: R.clock("с 9:40", "20:10"), end: R.clock("до 22:15")))
    ])

  @Test func aChosenValueSettlesItsField() throws {
    let id = Self.sawing.recheck(context(), now: Self.morning).rows[0].id
    func settled(_ field: TextValueField, _ value: TextValueChoice) -> TextRow {
      var reading = Self.sawing
      reading.settle(id, field, to: value)
      return reading.recheck(context(), now: Self.morning).rows[0]
    }
    let code = settled(.start, Self.clock(21, 40))
    #expect(code.problems.isEmpty)
    #expect(code.span == DateInterval(start: Self.at(21, 40), end: Self.at(22, 15)))
    #expect(code.facts.contains(.edited))
    let model = settled(.start, Self.clock(20, 10))
    #expect(model.problems.isEmpty)
    #expect(model.span?.start == Self.at(20, 10))
    // Neither offered value, the other kind, or a field that agrees: nothing changes.
    let blocked = Self.sawing.recheck(context(), now: Self.morning).rows[0].problems
    #expect(settled(.start, Self.clock(19, 0)).problems == blocked)
    #expect(settled(.start, .minutes(30)).problems == blocked)
    #expect(settled(.end, Self.clock(22, 15)).problems == blocked)
    // An edited time wins over a choice.
    var edited = Self.sawing
    edited.settle(id, .start, to: Self.clock(21, 40))
    edited.edit(id, time: "20:00-20:45")
    #expect(
      edited.recheck(context(), now: Self.morning).rows[0].span
        == DateInterval(start: Self.at(20, 0), end: Self.at(20, 45)))

    var length = Self.reading(
      "с 20:00 пилил 25 минут",
      [
        .activity(
          ExtractedActivity(
            name: "пилил", start: R.clock("с 20:00"),
            duration: Spoken(span: "25 минут", model: .value(35))))
      ])
    let lengthFirst = length.recheck(context(), now: Self.morning).rows[0]
    // A length offered by neither changes nothing; code's own and the model's are taken (PR #131
    // round 1).
    var other = length
    other.settle(lengthFirst.id, .duration, to: .minutes(30))
    #expect(other.recheck(context(), now: Self.morning).rows[0].problems == lengthFirst.problems)
    var codes = length
    codes.settle(lengthFirst.id, .duration, to: .minutes(25))
    let codeRow = codes.recheck(context(), now: Self.morning).rows[0]
    #expect(codeRow.minutes == 25)
    #expect(codeRow.facts.contains(.edited))
    length.settle(lengthFirst.id, .duration, to: .minutes(35))
    #expect(length.recheck(context(), now: Self.morning).rows[0].minutes == 35)

    var wake = Self.reading(
      "проснулся в 5:50", [.wake(word: "проснулся", at: R.clock("в 5:50", "07:05"))])
    let wakeID = wake.recheck(context(), now: Self.morning).rows[0].id
    wake.settle(wakeID, .at, to: Self.clock(7, 5))
    let woke = wake.recheck(context(), now: Self.morning)
    #expect(woke.rows[0].problems.isEmpty)
    #expect(woke.rows[0].at == Self.n(7, 5))
    #expect(try #require(woke.command).boundaries.count == 1)
  }

  // MARK: 4. Overlaps with the stored entries

  static let fixing = reading(
    "чинил полку с 20:00 до 21:00",
    [R.activity("чинил полку", start: "с 20:00", end: "до 21:00", candidates: ["ai"])])

  @Test func storedEntriesOverlapByAddTimesRule() throws {
    func fixed(_ entries: [TimeEntry]) -> TextRow {
      Self.fixing.recheck(context(stored: [Self.day(Self.d, entries)]), now: Self.morning).rows[0]
    }
    let same = Self.stored(fixed([try A.phone(.line(world.ai.id), 20, 20, 21, 30)]))
    #expect(same?.minutes == 40)
    #expect(same?.sameEntry == true)
    #expect(same?.span == A.span(20, 20, 21, 30))
    let other = Self.stored(fixed([try A.phone(.line(world.core.id), 20, 20, 21, 30)]))
    #expect(other?.sameEntry == false)
    #expect(Self.stored(fixed([try A.phone(.line(world.ai.id), 21, 0, 21, 30)])) == nil)

    let unmapped = Self.reading(
      "чинил полку с 20:00 до 21:00",
      [R.activity("чинил полку", start: "с 20:00", end: "до 21:00")]
    ).recheck(
      context(stored: [
        Self.day(Self.d, [try A.typed(.unmapped, name: "полка", 20, 0, 21, 0)])
      ]), now: Self.morning)
    #expect(unmapped.rows[0].subject == .unmapped)
    #expect(Self.stored(unmapped.rows[0])?.sameEntry == false)

    // A row waiting for its line is compared too; after the pick it is the exact fact.
    var waiting = Self.reading(
      "чинил полку с 20:00 до 21:00",
      [R.activity("чинил полку", start: "с 20:00", end: "до 21:00", candidates: ["ai", "core"])])
    let stored = [Self.day(Self.d, [try A.phone(.line(world.ai.id), 20, 20, 21, 30)])]
    let first = waiting.recheck(context(stored: stored), now: Self.morning)
    #expect(first.rows[0].problems == [.subjectAmbiguous])
    #expect(Self.stored(first.rows[0])?.sameEntry == false)
    waiting.pick(first.rows[0].id, subject: .line(world.ai.id))
    #expect(
      Self.stored(waiting.recheck(context(stored: stored), now: Self.morning).rows[0])?.sameEntry
        == true)
  }

  static let night = reading(
    "читал с 22:00 до 23:00, проснулся в 6:30",
    [
      R.activity("читал", start: "с 22:00", end: "до 23:00"),
      .wake(word: "проснулся", at: R.clock("в 6:30")),
    ])

  @Test func theSleepIsComparedOnBothDaysAndUnreadDaysAreNamed() throws {
    let phoneSleep = try A.phone(.lifeOps(.sleep), 0, 0, 6, 0, day: Self.next)
    let both = Self.night.recheck(
      context(stored: [Self.day(Self.d, []), Self.day(Self.next, [phoneSleep])]),
      now: Self.morning)
    let sleep = both.rows.first { $0.kind == .sleep }
    #expect(Self.stored(sleep)?.minutes == 360)
    #expect(Self.stored(sleep)?.sameEntry == true)
    #expect(both.days == [Self.d, Self.next])
    #expect(both.unchecked.isEmpty)

    let one = Self.night.recheck(context(stored: [Self.day(Self.d, [])]), now: Self.morning)
    #expect(Self.stored(one.rows.first { $0.kind == .sleep }) == nil)
    #expect(one.unchecked == [Self.next])
    for state in [AddTimeDay.ReadState.unreadable, .partly(unread: 1)] {
      let read = Self.night.recheck(
        context(stored: [Self.day(Self.d, []), Self.day(Self.next, [], state)]),
        now: Self.morning)
      #expect(read.unchecked == [Self.next])
    }
    #expect(Self.night.recheck(context(), now: Self.morning).unchecked == [Self.d, Self.next])

    let late = Self.reading(
      "читал с 23:30 до 00:30", [R.activity("читал", start: "с 23:30", end: "до 00:30")]
    ).recheck(context(), now: Self.morning)
    #expect(late.days == [Self.d, Self.next])
    // A row that ends at midnight touches its own day only.
    let midnight = Self.reading(
      "читал с 23:00 до 00:00", [R.activity("читал", start: "с 23:00", end: "до 00:00")]
    ).recheck(context(), now: Self.morning)
    #expect(midnight.rows[0].span?.end == Self.n(0, 0))
    #expect(midnight.days == [Self.d])
  }

  // MARK: 5. A bedtime-or-waking answer

  @Test func aBoundaryWordAnsweredIsCheckedAgain() throws {
    let reading = Self.reading(
      "читал с 22:00 до 23:00, рухнул в 23:20, проснулся в 6:40",
      [
        R.activity("читал", start: "с 22:00", end: "до 23:00"),
        .bed(word: "рухнул", at: R.clock("в 23:20")),
        .wake(word: "проснулся", at: R.clock("в 6:40")),
      ])
    let first = reading.recheck(context(), now: Self.morning)
    let bed = try #require(first.rows.first { $0.kind == .bed })
    #expect(bed.problems == [.boundaryWordUnread])
    var answered = reading
    answered.answer(bed.id, boundary: .bed)
    let second = answered.recheck(context(), now: Self.morning)
    let after = try #require(second.rows.first { $0.id == bed.id })
    #expect(after.problems.isEmpty)
    #expect(after.facts.contains(.edited))
    #expect(try #require(second.command).boundaries.map(\.value.kind) == [.bed, .wake])

    // Answered as the other kind than the item: the row follows, and Sleep runs to it.
    var other = Self.reading(
      "читал с 22:00 до 23:00, очнулся в 6:40",
      [
        R.activity("читал", start: "с 22:00", end: "до 23:00"),
        .bed(word: "очнулся", at: R.clock("в 6:40")),
      ])
    let otherID = other.recheck(context(), now: Self.morning).rows[1].id
    other.answer(otherID, boundary: .wake)
    let woke = other.recheck(context(), now: Self.morning)
    #expect(woke.rows.map(\.kind) == [.activity, .sleep, .wake])
    #expect(woke.rows[1].span == DateInterval(start: Self.at(23, 0), end: Self.n(6, 40)))
    #expect(try #require(woke.command).boundaries.map(\.value.kind) == [.wake])

    // A word that reads as the other kind is settled the same way (owner, 2026-12-26).
    var mismatch = Self.reading(
      "проснулся в 6:40", [.bed(word: "проснулся", at: R.clock("в 6:40"))])
    let mismatchID = mismatch.recheck(context(), now: Self.morning).rows[0].id
    #expect(
      mismatch.recheck(context(), now: Self.morning).rows[0].problems == [.boundaryWordMismatch])
    mismatch.answer(mismatchID, boundary: .wake)
    #expect(mismatch.recheck(context(), now: Self.morning).rows[0].problems.isEmpty)

    // An empty word answered reads; a word not in the text still blocks.
    var empty = Self.reading("в 23:20", [.bed(word: "", at: R.clock("в 23:20"))])
    let emptyID = empty.recheck(context(), now: Self.morning).rows[0].id
    empty.answer(emptyID, boundary: .bed)
    #expect(empty.recheck(context(), now: Self.morning).rows[0].problems.isEmpty)
    var absent = Self.reading("рухнул в 23:20", [.bed(word: "свалился", at: R.clock("в 23:20"))])
    let absentID = absent.recheck(context(), now: Self.morning).rows[0].id
    absent.answer(absentID, boundary: .bed)
    #expect(absent.recheck(context(), now: Self.morning).rows[0].problems == [.spanNotInText])

    // An answer on an activity changes nothing.
    var activity = reading
    activity.answer(first.rows[0].id, boundary: .bed)
    let unchanged = activity.recheck(context(), now: Self.morning)
    #expect(unchanged.rows.map(\.kind) == first.rows.map(\.kind))
    #expect(unchanged.rows.map(\.problems) == first.rows.map(\.problems))
  }

  /// The pre-pass takes the answered kind: a «встал» after an answered wake is no second wake.
  @Test func aRiseAfterAnAnsweredWakeIsNoSecondBoundary() throws {
    var reading = Self.reading(
      "читал с 22:00 до 23:00, очнулся в 6:40, пил чай до 7:10, встал",
      [
        R.activity("читал", start: "с 22:00", end: "до 23:00"),
        .wake(word: "очнулся", at: R.clock("в 6:40")),
        R.activity("пил чай", end: "до 7:10"),
        .wake(word: "встал", at: nil),
      ])
    let first = reading.recheck(context(), now: Self.morning)
    let wake = try #require(first.rows.first { $0.kind == .wake })
    reading.answer(wake.id, boundary: .wake)
    let second = reading.recheck(context(), now: Self.morning)
    #expect(second.rows.filter { $0.kind == .wake }.count == 1)
    #expect(second.rows.first { $0.kind == .wake }?.facts.contains(.riseNotBoundary) == true)
    #expect(try #require(second.command).boundaries.count == 1)

    // A wake answered with an empty word counts too (PR #131 round 1).
    var empty = Self.reading(
      "читал с 22:00 до 23:00, в 6:40, пил чай до 7:10, встал",
      [
        R.activity("читал", start: "с 22:00", end: "до 23:00"),
        .wake(word: "", at: R.clock("в 6:40")),
        R.activity("пил чай", end: "до 7:10"),
        .wake(word: "встал", at: nil),
      ])
    let emptyWake = try #require(
      empty.recheck(context(), now: Self.morning).rows.first { $0.kind == .wake })
    empty.answer(emptyWake.id, boundary: .wake)
    let answered = empty.recheck(context(), now: Self.morning)
    #expect(answered.rows.filter { $0.kind == .wake }.count == 1)
    #expect(answered.rows.first { $0.kind == .wake }?.facts.contains(.riseNotBoundary) == true)
  }

  // MARK: 6. A kept reading opened again

  @Test func aKeptReadingOpensWithNoCall() async throws {
    let store = InMemoryStore()
    let provider = FakeProvider(
      .success(AIReply(text: LogByTextTests.reply, inputTokens: 1, outputTokens: 1)))
    let id = CaptureID.generate()
    let now = A.now
    let input = LogByTextInput(context: context(), leftOut: .absent, names: [], effort: .low)
    let outcome = try await LogByTextFlow(store: store, now: { now }).read(
      LogByTextTests.text, capture: id, replacing: nil, input: input, consent: true,
      makeProvider: { .success(provider) })
    guard case .read(let first) = outcome else {
      Issue.record("not read")
      return
    }
    let open = await store.openCaptures(limit: 20).items
    guard case .read(let capture)? = open.first else {
      Issue.record("no capture")
      return
    }
    let kept = try #require(TextReading(kept: capture))
    #expect(await provider.calls == 1)
    #expect(kept.text == LogByTextTests.text)
    #expect(kept.sent == first.sent)
    #expect(kept.capture == id)
    let before = first.recheck(context(), now: now)
    let again = kept.recheck(context(), now: now)
    #expect(again.rows.map(\.kind) == before.rows.map(\.kind))
    #expect(again.rows.map(\.span) == before.rows.map(\.span))
    #expect(again.rows.map(\.subject) == before.rows.map(\.subject))
    #expect(again.rows[0].subject == .line(world.ai.id))

    // The lines and stored entries of now.
    let gone = kept.recheck(context(lines: world.lines.filter { $0.id != world.ai.id }), now: now)
    #expect(gone.rows[0].subject != .line(world.ai.id))
    #expect(gone.rows[0].facts.contains(.proposalUnknown))
    let stored = kept.recheck(
      context(stored: [Self.day(A.day, [try A.phone(.line(world.ai.id), 20, 30, 21, 15)])]),
      now: now)
    #expect(Self.stored(stored.rows[0])?.sameEntry == true)

    #expect(TextReading(kept: try Capture.new(text: "не прочитан", at: now)) == nil)

    let broken = try Capture.validated(
      id: .generate(), text: "текст остаётся", state: .interpreted, recordedAt: now,
      interpretedAt: now, reply: KeptReply.validated(text: Data("{}".utf8), sent: A.sentAll))
    let unread = try #require(TextReading(kept: broken))
    #expect(unread.text == "текст остаётся")
    let check = unread.recheck(context(), now: now)
    guard case .extraction? = check.problems.first else {
      Issue.record("not an extraction problem")
      return
    }
    #expect(check.rows.isEmpty)
  }

  // MARK: 7. New ids after ⌘Z, the corrections kept

  @Test func renewedIDsAreNewAndNameNoCapture() throws {
    var reading = Self.reading(
      R.evening, R.eveningItems(), capture: .generate())
    let before = reading.recheck(context(), now: Self.morning)
    let command = try #require(before.command)
    reading.renewIDs()
    let after = reading.recheck(context(), now: Self.morning)
    let renewed = try #require(after.command)
    #expect(reading.capture == nil)
    #expect(renewed.capture == nil)
    #expect(renewed.id != command.id)
    #expect(Set(after.rows.map(\.id)).isDisjoint(with: before.rows.map(\.id)))
    #expect(Set(renewed.entries.map(\.id)).isDisjoint(with: command.entries.map(\.id)))
    #expect(Set(renewed.boundaries.map(\.id)).isDisjoint(with: command.boundaries.map(\.id)))
    #expect(renewed.entries.map(\.value) == command.entries.map(\.value))
  }

  /// LT4b-1: the rows of an earlier reading delete the capture the store holds now.
  @Test func theCommandNamesTheCaptureInTheStoreNow() throws {
    var reading = Self.reading(R.evening, R.eveningItems(), capture: .generate())
    let first = try #require(reading.recheck(context(), now: Self.morning).command)
    let edited = CaptureID.generate()
    reading.confirms(edited)
    let command = try #require(reading.recheck(context(), now: Self.morning).command)
    #expect(reading.capture == edited)
    #expect(command.capture == edited)
    // The same list: a second ⌘↩ still stores it once.
    #expect(command.id == first.id)
    #expect(command.entries == first.entries)
    reading.confirms(nil)
    #expect(try #require(reading.recheck(context(), now: Self.morning).command).capture == nil)
  }

  /// U-19a's list tells the derived Sleep by its missing name (owner, LT4b decisions, addition 2).
  @Test func onlyARowThatCodeMadeHasNoActivityName() throws {
    let check = Self.night.recheck(context(), now: Self.morning)
    let command = try #require(check.command)
    #expect(check.rows.contains { $0.kind == .sleep })
    for row in check.rows where row.kind == .sleep { #expect(row.activity == nil) }
    for row in check.rows where row.kind == .activity {
      #expect(row.activity?.isEmpty == false)
    }
    let unnamed = command.entries.filter { $0.value.activity == nil }
    #expect(!unnamed.isEmpty)
    #expect(unnamed.allSatisfy { $0.value.subject == .lifeOps(.sleep) })
    #expect(command.entries.count > unnamed.count)
  }

  @Test func aPickStaysAfterRenewedIDs() throws {
    var reading = Self.reading(
      "чинил полку с 20:00 до 21:00",
      [R.activity("чинил полку", start: "с 20:00", end: "до 21:00", candidates: ["ai", "core"])])
    reading.pick(
      reading.recheck(context(), now: Self.morning).rows[0].id, subject: .line(world.core.id))
    reading.renewIDs()
    let check = reading.recheck(context(), now: Self.morning)
    #expect(check.rows[0].subject == .line(world.core.id))
    #expect(check.command != nil)
  }

  @Test func aSettledValueStaysAfterRenewedIDs() throws {
    var reading = Self.sawing
    reading.settle(
      reading.recheck(context(), now: Self.morning).rows[0].id, .start, to: Self.clock(20, 10))
    reading.renewIDs()
    let check = reading.recheck(context(), now: Self.morning)
    #expect(check.rows[0].span?.start == Self.at(20, 10))
    #expect(check.command != nil)
  }

  @Test func anAnswerStaysAfterRenewedIDs() throws {
    var reading = Self.reading("рухнул в 23:20", [.bed(word: "рухнул", at: R.clock("в 23:20"))])
    reading.answer(reading.recheck(context(), now: Self.morning).rows[0].id, boundary: .bed)
    reading.renewIDs()
    #expect(reading.recheck(context(), now: Self.morning).rows[0].problems.isEmpty)
  }

  /// PR #131 round 1: a pinned day moves with its row too.
  @Test func aPinnedDayStaysAfterRenewedIDs() throws {
    var reading = Self.reading(
      "шил 40 минут", [R.activity("шил", duration: "40 минут")])
    let first = reading.recheck(context(), now: Self.morning)
    let before = try #require(first.rows[0].day?.previous)
    reading.pin(first.rows[0].id, day: before)
    reading.renewIDs()
    let check = reading.recheck(context(), now: Self.morning)
    #expect(check.rows[0].day == before)
    #expect(check.rows[0].facts.contains(.edited))
    #expect(try #require(check.command).entries[0].value.day == before)
  }

  @Test func anEditedTimeAndADeletionStayAfterRenewedIDs() throws {
    var reading = Self.night
    let first = reading.recheck(context(), now: Self.morning)
    reading.edit(first.rows[0].id, time: "21:35-22:50")
    let sleep = try #require(first.rows.first { $0.kind == .sleep })
    reading.delete(sleep.id)
    reading.renewIDs()
    let check = reading.recheck(context(), now: Self.morning)
    #expect(check.rows[0].span == DateInterval(start: Self.at(21, 35), end: Self.at(22, 50)))
    #expect(check.rows[0].facts.contains(.edited))
    #expect(!check.rows.contains { $0.kind == .sleep })
  }

  // MARK: 8. The new values print their type only

  @Test func theNewValuesPrintTheirTypeOnly() throws {
    var reading = Self.reading(
      "строгал с 17:43 до 18:52",
      [
        .activity(
          ExtractedActivity(
            name: "строгал", start: R.clock("с 17:43", "16:29"), end: R.clock("до 18:52")))
      ])
    let first = reading.recheck(context(), now: Self.morning)
    reading.settle(first.rows[0].id, .start, to: Self.clock(16, 29))
    reading.answer(first.rows[0].id, boundary: .wake)
    let stored = reading.recheck(
      context(stored: [Self.day(Self.d, [try A.phone(.line(world.ai.id), 17, 11, 18, 37)])]),
      now: Self.morning)
    let printed = [
      String(describing: first.rows[0].problems), String(reflecting: first.rows[0].problems),
      String(describing: stored.rows[0].facts), String(reflecting: stored.rows[0].facts),
      String(describing: reading), String(reflecting: reading),
      String(describing: TextValueChoice.minutes(4817)),
    ]
    #expect(Self.stored(stored.rows[0]) != nil)
    for text in printed {
      for planted in ["17", "43", "16", "29", "18", "52", "11", "37", "4817", "строгал"] {
        #expect(!text.contains(planted), "\(planted)")
      }
    }
  }
}
