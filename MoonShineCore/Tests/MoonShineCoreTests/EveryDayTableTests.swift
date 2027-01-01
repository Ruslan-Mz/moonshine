import Foundation
import Testing

@testable import MoonShineCore

/// What stands in the cells of `Every day`, and where the keyboard goes (U-19b). Invented data only.
@Suite struct EveryDayTableTests {
  typealias World = EveryDayWorld
  let w: EveryDayWorld

  init() throws { w = try EveryDayWorld() }

  // MARK: - The rows and the columns

  @Test func theRowsStandInTheDaysOrder() async {
    #expect(
      await w.table().rows.map(\.id)
        == [w.woke, w.up, w.ukulele, w.juggling, w.bed].map(\.id))
  }

  @Test func gettingUpGoesOffWithWakingAndSixActivitiesAreTheMost() async throws {
    let noWaking = [try w.woke.with(isOn: false), w.up, w.bed]
    #expect(await w.table(rows: noWaking).rows.map(\.kind) == [.wentToBed])
    let many = try (0..<8).map {
      try EveryDayRow.validated(kind: .activity, name: "Invented \($0)", line: .unmapped, order: $0)
    }
    #expect(await w.table(rows: many.reversed()).rows.map(\.order) == Array(0..<6))
  }

  @Test func theColumnsAreTheLastThreeDaysAndMoveOnlyPastTheirEdge() {
    let shown = EveryDayTable.columns(today: w.day(3))
    #expect(shown == [w.day(1), w.day(2), w.day(3)])
    #expect(EveryDayTable.columns(shown, showing: w.day(1)) == shown)
    #expect(EveryDayTable.columns(shown, showing: w.day(0)) == [w.day(0), w.day(1), w.day(2)])
    let early = [w.day(-2), w.day(-1), w.day(0)]
    #expect(EveryDayTable.columns(early, showing: w.day(1)) == [w.day(-1), w.day(0), w.day(1)])
    #expect(EveryDayTable.daysNeeded(for: [w.day(1)]) == [w.day(0), w.day(1), w.day(2)])
  }

  // MARK: - What stands in a cell

  @Test func anActivitysOwnEntriesStandInItsCell() async throws {
    try await w.put(minutes: 35, on: 0, .line(w.music.id), name: "Ukulele")
    try await w.put(w.at(1, 20, 5), w.at(1, 20, 45), .line(w.music.id), name: "Ukulele")
    try await w.put(w.at(2, 19), w.at(2, 19, 20), .line(w.music.id), name: "Ukulele")
    try await w.put(minutes: 15, on: 2, .line(w.music.id), name: "Ukulele")
    let table = await w.table()
    #expect(table.cell(w.id(0, w.ukulele)).value == .minutes(35))
    #expect(
      table.cell(w.id(1, w.ukulele)).value == .span(w.span(w.at(1, 20, 5), w.at(1, 20, 45))))
    #expect(table.cell(w.id(2, w.ukulele)).value == .several(count: 2, minutes: 35))
    #expect(table.cell(w.id(2, w.ukulele)).entries.count == 2)
    #expect(table.cell(w.id(0, w.juggling)).value == .empty)
  }

  /// u19-additions 1 and u19b1-decisions 1: case and the spaces around, never a diacritic.
  @Test func aNameIsFoundWhateverItsCaseButNotByAnotherLetter() async throws {
    let boots = try EveryDayRow.validated(kind: .activity, name: "Мой", line: .unmapped)
    try await w.put(minutes: 10, on: 0, .unmapped, name: "мои")
    try await w.put(minutes: 20, on: 0, .unmapped, name: "  МОЙ ")
    try await w.put(minutes: 30, on: 1, .unmapped, name: "мо\u{438}\u{306}")
    let table = await w.table(rows: [boots])
    #expect(table.cell(w.id(0, boots)).value == .minutes(20))
    #expect(table.cell(w.id(1, boots)).value == .minutes(30))
    #expect(TimeEntry.foldedName("Ёлка") != TimeEntry.foldedName("елка"))
  }

  @Test func whatThePhoneHasStandsBesideAndIsNeverAdded() async throws {
    try await w.put(
      w.at(0, 18), w.at(0, 18, 40), .line(w.music.id), name: "Ukulele", source: .atimelogger)
    let alone = await w.table().cell(w.id(0, w.ukulele))
    #expect(alone.value == .empty)
    #expect(
      alone.beside
        == .phone(count: 1, minutes: 40, span: w.span(w.at(0, 18), w.at(0, 18, 40))))
    try await w.put(
      w.at(0, 21), w.at(0, 21, 5), .line(w.music.id), name: "Ukulele", source: .atimelogger)
    try await w.put(minutes: 25, on: 0, .line(w.music.id), name: "Ukulele")
    let both = await w.table().cell(w.id(0, w.ukulele))
    #expect(both.value == .minutes(25))
    #expect(both.beside == .phone(count: 2, minutes: 45, span: nil))
  }

  /// A column runs from waking to the next waking, and from 04:00 where none is known.
  @Test func aColumnIsTheDayAsItWasLived() async throws {
    try await w.put(w.at(0, 23, 50), w.at(1, 0, 15), .unmapped, name: "Juggling")
    try await w.put(w.at(2, 3, 59), w.at(2, 4, 9), .unmapped, name: "Juggling")
    try await w.put(w.at(3, 4), w.at(3, 4, 10), .unmapped, name: "Juggling")
    try await w.put(w.at(5, 4, 30), w.at(5, 4, 50), .unmapped, name: "Juggling")
    try await w.put(.wake, w.at(5, 5, 5), on: 5)
    let table = await w.table()
    #expect(
      table.cell(w.id(0, w.juggling)).value == .span(w.span(w.at(0, 23, 50), w.at(1, 0, 15))))
    #expect(
      table.cell(w.id(1, w.juggling)).value == .span(w.span(w.at(2, 3, 59), w.at(2, 4, 9))))
    #expect(table.cell(w.id(2, w.juggling)).value == .empty)
    #expect(table.cell(w.id(3, w.juggling)).value == .span(w.span(w.at(3, 4), w.at(3, 4, 10))))
    #expect(
      table.cell(w.id(4, w.juggling)).value == .span(w.span(w.at(5, 4, 30), w.at(5, 4, 50))))
  }

  @Test func theNightAndTheTimeBeforeGettingUpStandBesideTheTimes() async throws {
    try await w.put(.bed, w.at(1, 0, 25), on: 0)
    try await w.put(.wake, w.at(1, 7, 35), on: 1)
    try await w.put(w.at(1, 0, 25), w.at(1, 7, 35), World.sleep, source: .dictation)
    // The phone has an hour of the same night: counted once.
    try await w.put(
      w.at(1, 5), w.at(1, 6), World.sleep, name: "Sleep", source: .atimelogger)
    try await w.put(w.at(1, 7, 35), w.at(1, 7, 50), .unmapped, name: "lying awake")
    let table = await w.table()
    #expect(table.cell(w.id(1, w.woke)).value == .time(w.at(1, 7, 35)))
    #expect(table.cell(w.id(1, w.woke)).beside == .night(minutes: 430))
    #expect(table.cell(w.id(0, w.bed)).value == .time(w.at(1, 0, 25)))
    #expect(table.cell(w.id(1, w.up)).value == .time(w.at(1, 7, 50)))
    #expect(table.cell(w.id(1, w.up)).beside == .beforeGettingUp(minutes: 15))
  }

  /// A Sleep with no two times: its end beside an empty waking, its start beside an empty bed, and
  /// neither is a value, though the rule for a day's times takes the waking from it.
  @Test(arguments: [TimeEntrySource.atimelogger, .manual])
  func aSleepWithoutTheTwoTimesStandsBesideThem(source: TimeEntrySource) async throws {
    try await w.put(w.at(0, 23, 15), w.at(1, 6, 25), World.sleep, name: "Zzz", source: source)
    try await w.put(w.at(2, 21), w.at(2, 22), World.sleep, name: "Zzz", source: source)
    let table = await w.table()
    #expect(table.cell(w.id(0, w.bed)).value == .empty)
    #expect(table.cell(w.id(0, w.bed)).beside == .sleep(w.at(0, 23, 15)))
    #expect(table.cell(w.id(1, w.woke)).value == .empty)
    #expect(table.cell(w.id(1, w.woke)).beside == .sleep(w.at(1, 6, 25)))
    // A nap of an hour in the evening is no night.
    #expect(table.cell(w.id(2, w.bed)).beside == nil)
  }

  @Test func theNameAnEntryHadBeforeARenameFindsIt() async throws {
    try await w.put(.wake, w.at(1, 7), on: 1)
    try await w.put(w.at(1, 7), w.at(1, 7, 20), .unmapped, name: "Lying awake")
    let renamed = try w.up.renamed("Slow start")
    #expect(
      await w.table(rows: [w.woke, renamed]).cell(w.id(1, w.up)).value == .time(w.at(1, 7, 20)))
    let other = try EveryDayRow.validated(
      id: w.up.id, kind: .gotUp, name: "Slow start", line: .unmapped)
    #expect(await w.table(rows: [w.woke, other]).cell(w.id(1, w.up)).value == .empty)
  }

  @Test func aDayThatDidNotReadIsNotEmpty() async {
    for state in [EveryDayTable.ReadState.notRead, .failed] {
      let table = await w.table(state: state)
      #expect(table.cell(w.id(1, w.woke)).value == .unread)
      #expect(table.caret([w.day(0), w.day(1), w.day(2)], draft: EveryDayDraft()) == nil)
    }
    #expect(await w.table(state: .partly).cell(w.id(1, w.woke)).value == .empty)
    // A day whose neighbour is missing does not read either.
    #expect(await w.table(days: 0...2).cell(w.id(2, w.ukulele)).value == .unread)
    #expect(await w.table(days: 0...2).cell(w.id(1, w.ukulele)).value == .empty)
  }

  // MARK: - The keyboard

  @Test func theKeyboardStartsAfterTheLastFilledCellAndGoesOnInTime() async throws {
    let columns = [w.day(1), w.day(2), w.day(3)]
    let nothing = EveryDayDraft()
    // Nothing filled: yesterday, the first cell after getting up.
    #expect(await w.table().caret(columns, draft: nothing) == w.id(2, w.ukulele))
    #expect(
      await w.table(rows: [w.ukulele, w.bed]).caret(columns, draft: nothing)
        == w.id(2, w.ukulele))
    #expect(await w.table(rows: []).caret(columns, draft: nothing) == nil)

    try await w.put(.wake, w.at(2, 7), on: 2)
    let morning = await w.table()
    // The older empty cells are passed over.
    #expect(morning.caret(columns, draft: nothing) == w.id(2, w.up))
    let typed = w.typed([(2, w.ukulele, "15")])
    #expect(morning.caret(columns, draft: typed) == w.id(2, w.juggling))
    #expect(morning.next(after: w.id(2, w.up), in: columns, draft: typed) == w.id(2, w.juggling))
    #expect(morning.next(after: w.id(2, w.bed), in: columns, draft: typed) == w.id(3, w.woke))
    #expect(morning.next(after: w.id(3, w.bed), in: columns, draft: typed) == nil)
    #expect(
      morning.next(after: w.id(2, w.up), in: columns, draft: typed, back: true)
        == w.id(1, w.bed))
    // An empty text in an empty cell fills nothing.
    let blank = w.typed([(2, w.ukulele, " ")])
    #expect(
      morning.next(after: w.id(2, w.up), in: columns, draft: blank) == w.id(2, w.ukulele))
  }

  /// The owner's words and times stay out of every printed form (CLAUDE.md rule 5).
  @Test func nothingTypedIsInAPrintedForm() async throws {
    try await w.put(w.at(1, 20, 5), w.at(1, 20, 45), .line(w.music.id), name: "Ukulele")
    let draft = w.typed([(0, w.bed, "2312"), (1, w.woke, "0711"), (1, w.juggling, "2030 2110")])
    let table = await w.table()
    let check = table.check(draft, now: w.at(3, 12))
    let cell = table.cell(w.id(1, w.ukulele))
    let checked = try #require(check.cells[w.id(1, w.woke)])
    let fact = try #require(checked.facts.first)
    let typed = try #require(draft.cells.values.first)
    let day = try #require(table.days[w.day(1)])
    let values: [Any] = [
      draft, typed, table, day, cell, cell.value, EveryDayCell.Beside.sleep(w.at(1, 7)), check,
      checked, fact, EveryDayRefusal.upNotAfterWaking(up: w.at(1, 7), woke: w.at(1, 8)), w.ukulele,
    ]
    for value in values {
      // The type's name and nothing else, whatever form an instant or a name would have.
      let name = String(describing: type(of: value))
      #expect("\(value)" == name && String(reflecting: value) == name)
      #expect(Mirror(reflecting: value).children.isEmpty, "\(name)")
    }
  }
}
