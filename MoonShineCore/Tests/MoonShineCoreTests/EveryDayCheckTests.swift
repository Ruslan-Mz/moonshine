import Foundation
import Testing

@testable import MoonShineCore

/// What the typed cells of `Every day` store, replace and refuse (U-19b). Invented data only.
@Suite struct EveryDayCheckTests {
  typealias World = EveryDayWorld
  let w: EveryDayWorld
  /// The morning of day 3.
  let now: Date

  init() throws {
    w = try EveryDayWorld()
    now = w.at(3, 9, 30)
  }

  private func refusal(_ cells: [(Int, EveryDayRow, String)], at index: Int = 0) async
    -> EveryDayRefusal?
  {
    let check = await w.table().check(w.typed(cells), now: now)
    return check.cells[w.id(cells[index].0, cells[index].1)]?.refusal
  }

  // MARK: - What is stored

  @Test func aMorningsFiveValuesMakeTwoTimesTheNightAndTheTimeInBed() async throws {
    let check = await w.table().check(
      w.typed([
        (2, w.ukulele, "25"), (2, w.juggling, "2030 2110"), (2, w.bed, "0035"),
        (3, w.woke, "0720"), (3, w.up, "7:45"),
      ]), now: now)
    #expect(check.refusedCount == 0)
    #expect(check.replacing.isEmpty && check.replacingBoundaries.isEmpty)
    #expect(check.boundaries.map(\.value.at) == [w.at(3, 0, 35), w.at(3, 7, 20)])
    #expect(check.boundaries.map(\.value.day) == [w.day(2), w.day(3)])
    #expect(check.boundaries.allSatisfy { $0.value.source == .manual })
    let entries = check.entries.map(\.value)
    #expect(entries.count == 4)
    #expect(entries.allSatisfy { $0.source == .manual && !$0.edited })
    let night = try #require(entries.first { $0.subject == World.sleep })
    // Code's own night has no name: the day's list tells it by that (u19-decisions Q2).
    #expect(night.activity == nil)
    #expect(night.minutes == 405)
    let inBed = try #require(entries.first { $0.activity == "Lying awake" })
    #expect(inBed.clock?.start == w.at(3, 7, 20) && inBed.minutes == 25)
    #expect(entries.first { $0.activity == "Ukulele" }?.minutes == 25)
    #expect(entries.first { $0.activity == "Ukulele" }?.subject == .line(w.music.id))
    #expect(entries.first { $0.activity == "Juggling" }?.clock?.end == w.at(2, 21, 10))
    #expect(
      check.cells[w.id(3, w.woke)]?.facts == [.night(from: w.at(3, 0, 35), minutes: 405)])
    #expect(
      check.cells[w.id(3, w.up)]?.facts
        == [.beforeGettingUp(w.span(w.at(3, 7, 20), w.at(3, 7, 45)))])
    #expect(check.cells[w.id(2, w.bed)]?.at == w.at(3, 0, 35))
  }

  @Test func aNightOverMidnightIsTwoEntries() async throws {
    try await w.confirm([(1, w.bed, "2250"), (2, w.woke, "0615")], now: now)
    let sleep = await w.entries().map(\.value).filter { $0.subject == World.sleep }
    #expect(sleep.map(\.day) == [w.day(1), w.day(2)])
    #expect(sleep.map(\.minutes) == [70, 375])
    #expect(await w.table().cell(w.id(2, w.woke)).beside == .night(minutes: 445))
  }

  /// One of the two is stored, the other typed later: the night comes then.
  @Test func theNightComesWithTheSecondOfItsTimes() async throws {
    try await w.confirm([(1, w.bed, "2250")], now: now)
    #expect(await w.nights().isEmpty)
    try await w.confirm([(2, w.woke, "0615")], now: now)
    #expect(await w.nights() == [w.span(w.at(1, 22, 50), w.at(2, 6, 15))])
  }

  @Test func noNightIsKeptOverFourteenHoursOrWhereThePhoneHasIt() async throws {
    let long = await w.table().check(
      w.typed([(1, w.bed, "1650"), (2, w.woke, "0705")]), now: now)
    #expect(long.entries.isEmpty && long.boundaries.count == 2)
    #expect(long.cells[w.id(2, w.woke)]?.facts == [.nightTooLong(minutes: 855)])

    try await w.put(w.at(2, 0, 5), w.at(2, 6), World.sleep, name: "Zzz", source: .atimelogger)
    let phone = await w.table().check(
      w.typed([(1, w.bed, "2345"), (2, w.woke, "0610")]), now: now)
    #expect(phone.entries.isEmpty && phone.boundaries.count == 2)
    #expect(
      phone.cells[w.id(1, w.bed)]?.facts == [.nightOnPhone(w.span(w.at(2, 0, 5), w.at(2, 6)))])
  }

  /// `0025 0050` under a day is that evening's, on the next day.
  @Test func anActivityBeforeTheWakingIsAfterMidnight() async throws {
    let check = await w.table().check(w.typed([(1, w.juggling, "0025 0050")]), now: now)
    let cell = try #require(check.cells[w.id(1, w.juggling)])
    #expect(cell.span == w.span(w.at(2, 0, 25), w.at(2, 0, 50)))
    #expect(cell.facts.contains(.row(.onTheNextDay)))
    #expect(check.entries.map(\.value.day) == [w.day(2)])

    // With a waking at 03:10 typed in the same table, 03:30 is that day's own morning.
    let early = await w.table().check(
      w.typed([(1, w.woke, "0310"), (1, w.juggling, "0330 0350")]), now: now)
    #expect(
      early.cells[w.id(1, w.juggling)]?.span == w.span(w.at(1, 3, 30), w.at(1, 3, 50)))

    let over = await w.table().check(w.typed([(1, w.juggling, "2340 0020")]), now: now)
    #expect(over.entries.map(\.value.minutes) == [20, 20])
    #expect(
      over.cells[w.id(1, w.juggling)]?.facts
        .contains(.row(.splitsAtMidnight(before: 20, after: 20))) == true)
  }

  @Test func anOverlapIsSaidAndStored() async throws {
    try await w.put(w.at(2, 20), w.at(2, 20, 40), .lifeOps(.food), name: "Soup")
    let check = await w.table().check(w.typed([(2, w.juggling, "2030 2050")]), now: now)
    let facts = try #require(check.cells[w.id(2, w.juggling)]?.facts)
    #expect(
      facts.contains {
        if case .row(.overlap(let overlap)) = $0 { overlap.minutes == 10 } else { false }
      })
    #expect(check.entries.count == 1)
  }

  // MARK: - Typing over

  @Test func aNewWakingMovesTheNightsEndAndTheStartOfTheTimeInBed() async throws {
    try await w.confirm(
      [(1, w.bed, "2250"), (2, w.woke, "0615"), (2, w.up, "0650")], now: now)
    let other = Identified(
      try TimeEntry.validated(
        day: w.day(2), clock: nil, minutes: 12, subject: .unmapped, source: .manual,
        activity: "Juggling"))
    try await w.store.apply(TimeChange(insertedEntries: [other]), at: now)
    let before = await w.state()
    let id = try await w.confirm([(2, w.woke, "0630")], now: now)
    #expect(await w.nights() == [w.span(w.at(1, 22, 50), w.at(2, 6, 30))])
    #expect(
      await w.spans { $0.activity == "Lying awake" } == [w.span(w.at(2, 6, 30), w.at(2, 6, 50))])
    #expect(await w.entries().contains { $0.id == other.id })
    #expect(await w.store.dayBoundaries(in: w.day(1)...w.day(2)).rows.count == 2)
    #expect(try await w.store.undo(id, at: now) == .undone)
    #expect(Set(await w.state()) == Set(before))
  }

  /// A night told in a text, with a waking in the middle, keeps its gap.
  @Test func aBrokenNightKeepsItsGap() async throws {
    try await w.put(.bed, w.at(1, 22, 40), on: 1)
    try await w.put(.wake, w.at(2, 6, 45), on: 2)
    try await w.put(
      w.at(1, 22, 40), w.at(2, 2, 30), World.sleep, source: .dictation, recorded: w.at(2, 8))
    try await w.put(
      w.at(2, 3, 15), w.at(2, 6, 45), World.sleep, source: .dictation, recorded: w.at(2, 8))
    try await w.confirm([(2, w.woke, "0705")], now: now)
    #expect(
      await w.nights()
        == [w.span(w.at(1, 22, 40), w.at(2, 2, 30)), w.span(w.at(2, 3, 15), w.at(2, 7, 5))])
    try await w.confirm([(1, w.bed, "0010")], now: now)
    #expect(
      await w.nights()
        == [w.span(w.at(2, 0, 10), w.at(2, 2, 30)), w.span(w.at(2, 3, 15), w.at(2, 7, 5))])
    // A bed past the first stretch leaves the second alone.
    let late = try await w.confirm([(1, w.bed, "0250")], now: now)
    #expect(await w.nights() == [w.span(w.at(2, 2, 50), w.at(2, 7, 5))])
    _ = try await w.store.undo(late, at: now)
    try await w.confirm([(2, w.woke, "")], now: now)
    #expect(await w.nights() == [w.span(w.at(2, 0, 10), w.at(2, 2, 30))])
  }

  /// Log by text's night with no bed said (it starts at the evening's last entry): a new waking
  /// still moves its end.
  @Test func aNightWithNoBedSaidFollowsItsWaking() async throws {
    try await w.put(.wake, w.at(2, 6, 45), on: 2)
    try await w.put(w.at(1, 23, 5), w.at(2, 6, 45), World.sleep, source: .dictation)
    try await w.confirm([(2, w.woke, "0700")], now: now)
    #expect(await w.nights() == [w.span(w.at(1, 23, 5), w.at(2, 7))])
    try await w.confirm([(1, w.bed, "2320")], now: now)
    #expect(await w.nights() == [w.span(w.at(1, 23, 20), w.at(2, 7))])
  }

  @Test func aSleepTypedAsARowIsMovedAndANapIsLeftAlone() async throws {
    try await w.put(w.at(1, 23, 30), w.at(2, 6, 40), World.sleep, name: "Zzz")
    try await w.put(w.at(1, 20), w.at(1, 20, 45), World.sleep, name: "Zzz")
    // Five minutes of it are in the night: still a nap.
    try await w.put(w.at(2, 21, 30), w.at(2, 23, 5), World.sleep, name: "Zzz")
    try await w.confirm(
      [(1, w.bed, "2345"), (2, w.woke, "0655"), (2, w.bed, "2300"), (3, w.woke, "0700")], now: now)
    #expect(
      await w.spans { $0.subject == World.sleep && $0.activity == nil }
        == [w.span(w.at(1, 23, 45), w.at(2, 6, 55)), w.span(w.at(2, 23), w.at(3, 7))])
    #expect(
      await w.spans { $0.subject == World.sleep && $0.activity != nil }
        == [w.span(w.at(1, 20), w.at(1, 20, 45)), w.span(w.at(2, 21, 30), w.at(2, 23, 5))])
  }

  /// No night is no reason to take his own row away.
  @Test func aNamedSleepStaysWhenNoNightIsMade() async throws {
    try await w.put(w.at(1, 23, 30), w.at(2, 6, 40), World.sleep, name: "Zzz")
    try await w.confirm([(1, w.bed, "1620"), (2, w.woke, "0640")], now: now)
    #expect(await w.nights() == [w.span(w.at(1, 23, 30), w.at(2, 6, 40))])
  }

  /// The night code made goes when the two times no longer make one, and the cell says why.
  @Test func aNightThatIsNoneAnyMoreGoes() async throws {
    try await w.confirm([(1, w.bed, "2250"), (2, w.woke, "0615")], now: now)
    let long = await w.table().check(w.typed([(1, w.bed, "1605")]), now: now)
    #expect(long.replacing.count == 2 && long.entries.isEmpty)
    #expect(long.cells[w.id(1, w.bed)]?.facts == [.nightTooLong(minutes: 850)])
    // The phone's export came later; the next change of a time leaves the phone's alone.
    try await w.put(w.at(2, 0, 10), w.at(2, 6), World.sleep, name: "Zzz", source: .atimelogger)
    try await w.confirm([(2, w.woke, "0620")], now: now)
    #expect(await w.nights().isEmpty)
    #expect(await w.entries().count == 1)
  }

  @Test func aClearedBedTakesTheNightAndLeavesTheMorning() async throws {
    try await w.confirm(
      [(1, w.bed, "2250"), (2, w.woke, "0615"), (2, w.up, "0650")], now: now)
    try await w.confirm([(1, w.bed, "")], now: now)
    #expect(await w.nights().isEmpty)
    #expect(await w.entries().map(\.value.activity) == ["Lying awake"])
    #expect(await w.table().cell(w.id(2, w.woke)).value == .time(w.at(2, 6, 15)))
    #expect(await w.table().cell(w.id(2, w.woke)).beside == nil)
  }

  /// A nap he writes down every day has the line Sleep: where it is the night, it goes once.
  @Test func anActivityThatTheNightTakesIsTakenOnce() async throws {
    let doze = try EveryDayRow.validated(
      kind: .activity, name: "Doze", line: World.sleep, order: 5)
    try await w.put(w.at(1, 23, 30), w.at(2, 5, 50), World.sleep, name: "Doze")
    let check = await w.table(rows: [w.woke, w.bed, doze]).check(
      w.typed([(1, w.bed, "2310"), (2, w.woke, "0600"), (1, doze, "30")]), now: now)
    #expect(check.replacing.count == 2)
    #expect(check.entries.map(\.value.minutes).sorted() == [30, 50, 360])
  }

  @Test func clearingTheWakingClearsGettingUpAndTheNight() async throws {
    try await w.confirm(
      [(1, w.bed, "2250"), (2, w.woke, "0615"), (2, w.up, "0650")], now: now)
    let before = await w.state()
    let id = try await w.confirm([(2, w.woke, " ")], now: now)
    #expect(await w.entries().isEmpty)
    let table = await w.table()
    #expect(table.cell(w.id(2, w.woke)).value == .empty)
    #expect(table.cell(w.id(2, w.up)).value == .empty)
    #expect(table.cell(w.id(1, w.bed)).value == .time(w.at(1, 22, 50)))
    _ = try await w.store.undo(id, at: now)
    #expect(Set(await w.state()) == Set(before))
    try await w.confirm([(2, w.up, "")], now: now)
    #expect(await w.entries().map(\.value.subject).allSatisfy { $0 == World.sleep })
  }

  /// Every stated time of the day goes, typed or dictated (F8), so none comes back from under it.
  @Test func aTypedTimeReplacesEveryStatedOneAndNeverTheMeasured() async throws {
    try await w.put(.wake, w.at(2, 6, 10), on: 2)
    try await w.put(.wake, w.at(2, 6, 20), on: 2, source: .manual)
    let check = await w.table().check(w.typed([(2, w.woke, "0640")]), now: now)
    #expect(check.replacingBoundaries.count == 2)
    try await w.confirm([(2, w.woke, "")], now: now)
    #expect(await w.table().cell(w.id(2, w.woke)).value == .empty)

    try await w.put(.wake, w.at(1, 6, 5), on: 1, source: .health)
    let measured = await w.table().check(w.typed([(1, w.woke, "")]), now: now)
    #expect(measured.replacingBoundaries.isEmpty)
    #expect(measured.refusedCount == 0)
  }

  @Test func anActivityTypedOverIsReplacedAndMarkedEdited() async throws {
    try await w.put(w.at(2, 23, 45), w.at(3, 0, 15), .line(w.music.id), name: "ukulele")
    let check = await w.table().check(w.typed([(2, w.ukulele, "50")]), now: now)
    #expect(check.replacing.count == 2)
    #expect(check.entries.map(\.value.minutes) == [50])
    #expect(check.entries.map(\.value.edited) == [true])
    let cleared = await w.table().check(w.typed([(2, w.ukulele, "")]), now: now)
    #expect(cleared.replacing.count == 2 && cleared.entries.isEmpty)
  }

  /// The same text again changes nothing: a repeated hour is never read a second way.
  @Test func whatStandsTypedAgainStoresNothing() async throws {
    // Riga's clock shows 03:00–04:00 twice on 26 Oct 2031.
    let w = try EveryDayWorld(start: LocalDay(year: 2031, month: 10, day: 25)!)
    let second = w.at(1, 3, 20).addingTimeInterval(3_600)
    #expect(ClockTime(of: second, in: World.zone) == ClockTime(hour: 3, minute: 20))
    try await w.put(.wake, second, on: 1)
    try await w.put(second, second.addingTimeInterval(600), .unmapped, name: "Juggling")
    try await w.put(minutes: 30, on: 1, .line(w.music.id), name: "Ukulele")
    let check = await w.table().check(
      w.typed([(1, w.woke, "0320"), (1, w.juggling, "0320 0330"), (1, w.ukulele, "0:30")]),
      now: w.at(3, 9))
    #expect(check.refusedCount == 0)
    #expect(check.cells[w.id(1, w.juggling)]?.minutes == 10)
    #expect(check.replacing.isEmpty && check.entries.isEmpty && check.boundaries.isEmpty)
    #expect(throws: LogEntriesProblem.empty) {
      try check.command(id: .generate(), rows: World.noRows)
    }
  }

  /// The time in bed keeps its own name and line when only the waking moves, and moves also while
  /// its row is off, so no minute is counted twice.
  @Test func theTimeInBedKeepsItsNameWhenItsStartMoves() async throws {
    try await w.confirm([(2, w.woke, "0615"), (2, w.up, "0650")], now: now)
    let off = try w.up.renamed("Slow start").with(line: .lifeOps(.leaks), isOn: false)
    try await w.confirm([(2, w.woke, "0625")], now: now, rows: [w.woke, off, w.bed])
    let entry = try #require(await w.entries().first?.value)
    #expect(entry.activity == "Lying awake" && entry.subject == .unmapped)
    #expect(entry.clock?.start == w.at(2, 6, 25) && entry.minutes == 25 && entry.edited)
  }

  // MARK: - Refusals

  @Test func aTimeThatCannotStandIsRefusedWithItsReason() async throws {
    #expect(await refusal([(2, w.woke, "7")]) == .notATime)
    #expect(await refusal([(2, w.woke, "24:10")]) == .notATime)
    #expect(await refusal([(2, w.bed, "late")]) == .notATime)
    #expect(await refusal([(3, w.woke, "0931")]) == .afterNow)
    #expect(await refusal([(3, w.woke, "0930")]) == nil)
    #expect(await refusal([(2, w.up, "0700")]) == .needsWaking)
    #expect(
      await refusal([(2, w.up, "0650"), (2, w.woke, "0655")])
        == .upNotAfterWaking(up: w.at(2, 6, 50), woke: w.at(2, 6, 55)))
    #expect(
      await refusal([(2, w.woke, "0015"), (1, w.bed, "0020")])
        == .wakingNotAfterBed(woke: w.at(2, 0, 15), bed: w.at(2, 0, 20)))
    #expect(
      await refusal([(2, w.bed, "0640"), (2, w.woke, "0615"), (2, w.up, "0645")])
        == .bedNotAfterUp(bed: w.at(2, 6, 40), up: w.at(2, 6, 45)))
  }

  /// The cell he typed has the reason, also when the other time is the stored one.
  @Test func aTimeIsCheckedAgainstTheStoredOnesAround() async throws {
    try await w.confirm(
      [(1, w.bed, "2250"), (2, w.woke, "0615"), (2, w.up, "0650"), (2, w.bed, "2230")], now: now)
    #expect(
      await refusal([(2, w.woke, "0655")])
        == .upNotAfterWaking(up: w.at(2, 6, 50), woke: w.at(2, 6, 55)))
    #expect(
      await refusal([(1, w.bed, "")]) == nil)
    #expect(
      await refusal([(2, w.up, "2235")])
        == .bedNotAfterUp(bed: w.at(2, 22, 30), up: w.at(2, 22, 35)))
    try await w.confirm([(1, w.bed, "")], now: now)
    try await w.confirm([(2, w.woke, "0300"), (2, w.up, "0310")], now: now)
    #expect(
      await refusal([(1, w.bed, "0305")])
        == .wakingNotAfterBed(woke: w.at(2, 3), bed: w.at(2, 3, 5)))
  }

  @Test func anActivityIsRefusedInTheRowsWords() async throws {
    let clock = { ClockTime(hour: $0, minute: $1)! }
    #expect(await refusal([(2, w.ukulele, "soon")]) == .row(.unreadable))
    #expect(await refusal([(2, w.ukulele, "+40")]) == .row(.unreadable))
    #expect(await refusal([(2, w.ukulele, "0")]) == .row(.zero))
    #expect(await refusal([(2, w.ukulele, "2010 2010")]) == .row(.zero))
    #expect(await refusal([(2, w.ukulele, "2010–")]) == .row(.noTime))
    #expect(await refusal([(2, w.ukulele, "25h")]) == .row(.overADay))
    #expect(
      await refusal([(2, w.ukulele, "2200 2110")])
        == .row(.endBeforeStart(start: clock(22, 0), end: clock(21, 10))))
    #expect(await refusal([(2, w.ukulele, "0330 0410")]) == .row(.endsAfterNextMorning))
    #expect(await refusal([(3, w.ukulele, "0900 0945")]) == .row(.inTheFuture))
    #expect(await refusal([(4, w.ukulele, "20")]) == .row(.inTheFuture))
    let gone = try EveryDayRow.validated(
      id: w.ukulele.id, kind: .activity, name: "Ukulele", line: .line(.generate()))
    let check = await w.table(rows: [gone]).check(w.typed([(2, gone, "20")]), now: now)
    #expect(check.cells[w.id(2, gone)]?.refusal == .row(.unknownLine))
  }

  @Test func aCellOfSeveralEntriesAndADayThatDidNotReadAreNoFields() async throws {
    try await w.put(minutes: 10, on: 2, .line(w.music.id), name: "Ukulele")
    try await w.put(minutes: 15, on: 2, .line(w.music.id), name: "Ukulele")
    #expect(await refusal([(2, w.ukulele, "40")]) == .several)
    #expect(await refusal([(2, w.ukulele, "")]) == .several)
    let draft = w.typed([(2, w.woke, "0615")])
    for state in [EveryDayTable.ReadState.notRead, .failed] {
      let check = await w.table(state: state).check(draft, now: now)
      #expect(check.cells[w.id(2, w.woke)]?.refusal == .notRead)
      #expect(check.boundaries.isEmpty)
    }
    #expect(await w.table(state: .partly).check(draft, now: now).refusedCount == 0)
  }

  // MARK: - One command

  @Test func cellsAndRowsAreOneCommandAndARefusalHoldsAllOfItBack() async throws {
    let zone = World.zone
    func rows(_ time: String) -> AddTimeCheck {
      let day = w.day(2)
      return AddTimeDraft(day: day, [("Dusting", .chosen(.lifeOps(.house)), time)]).check(
        AddTimeContext(
          zone: zone, lines: w.world.workspace.lines,
          activities: ActivityLines(mapping: .absent, lines: [], typed: [], phone: []),
          stored: AddTimeDay(day: day, zone: zone, entries: [], readState: .read)),
        now: now)
    }
    let cells = await w.table().check(w.typed([(2, w.woke, "0615")]), now: now)
    let typed = rows("12")
    let command = try #require(try cells.command(id: .generate(), rows: typed))
    #expect(command.entries.map(\.id) == typed.command?.entries.map(\.id))
    #expect(command.boundaries.count == 1)
    #expect(try cells.command(id: .generate(), rows: rows("")) == nil)
    let refused = await w.table().check(w.typed([(2, w.woke, "x")]), now: now)
    #expect(try refused.command(id: .generate(), rows: typed) == nil)
    // Too many rows is its own word, never the cells stored without them.
    let many = AddTimeCheck(rows: [], command: nil, listProblem: .tooManyRows)
    #expect(throws: LogEntriesProblem.tooMany) {
      try cells.command(id: .generate(), rows: many)
    }
  }

  @Test func theSameCellsTwiceStoreOnce() async throws {
    var draft = w.typed([
      (1, w.bed, "2250"), (2, w.woke, "0615"), (2, w.up, "0650"), (2, w.juggling, "2340 0020"),
    ])
    let table = await w.table()
    let id = CommandID.generate()
    let first = try #require(try table.check(draft, now: now).command(id: id, rows: World.noRows))
    let again = try #require(try table.check(draft, now: now).command(id: id, rows: World.noRows))
    #expect(Set(first.entries.map(\.id)).count == first.entries.count)
    #expect(try await w.store.run(first.run, at: now) == .done)
    #expect(try await w.store.run(again.run, at: now) == .alreadyDone)
    draft.renewIDs()
    let renewed = table.check(draft, now: now)
    #expect(Set(renewed.entries.map(\.id)).isDisjoint(with: first.entries.map(\.id)))
    #expect(Set(renewed.boundaries.map(\.id)).isDisjoint(with: first.boundaries.map(\.id)))
  }

  /// u19-additions 2: a later day drops nothing; Esc brings the stored value back.
  @Test func aTypedCellWaitsOnItsOwnDay() async throws {
    var draft = w.typed([(0, w.ukulele, "20")])
    let later = await w.table().check(draft, now: w.at(7, 9))
    #expect(later.entries.map(\.value.day) == [w.day(0)])
    draft[w.id(0, w.ukulele)] = "35"
    #expect(draft[w.id(0, w.ukulele)] == "35")
    draft[w.id(0, w.ukulele)] = nil
    #expect(draft.isEmpty)
  }

  // MARK: - Invented lives

  /// Typed in the mornings and the evenings, sometimes not for a day: what was typed is what
  /// stands, every night is there once and as long as the clock says, and an undo brings the same
  /// rows back.
  @Test(arguments: 0..<12) func aLifeTypedDayByDayStandsAsTyped(seed: Int) async throws {
    var random = SeededNumbers(state: UInt64(seed))
    let w = try EveryDayWorld()
    var beds: [Int: Date] = [:]
    var wakes: [Int: Date] = [:]
    for n in 0..<8 {
      let woke = w.at(n, 6, Int.random(in: 0..<60, using: &random))
      let up = woke.addingTimeInterval(
        Double([0, 300, 1_200, 2_400].randomElement(using: &random)!))
      let bed = w.at(n, 23).addingTimeInterval(
        Double(Int.random(in: -40...110, using: &random)) * 60)
      var cells: [(Int, EveryDayRow, String)] = [(n, w.woke, Self.text(woke))]
      if up > woke { cells.append((n, w.up, Self.text(up))) }
      if Bool.random(using: &random) { cells.append((n, w.ukulele, "\(5 + n)")) }
      if Bool.random(using: &random) { cells.append((n, w.juggling, "2115 21\(30 + n)")) }
      cells.append((n, w.bed, Self.text(bed)))
      // Now and then a day's bed is not typed.
      if Int.random(in: 0..<5, using: &random) == 0 { cells.removeLast() } else { beds[n] = bed }
      wakes[n] = woke
      let before = await w.state()
      let id = try await w.confirm(cells, now: w.at(n + 1, 2))
      let after = await w.state()
      _ = try await w.store.undo(id, at: w.at(n + 1, 2))
      #expect(Set(await w.state()) == Set(before))
      try await w.confirm(cells, now: w.at(n + 1, 2))
      #expect(await w.state().count == after.count)
      let table = await w.table()
      #expect(table.cell(w.id(n, w.woke)).value == .time(woke))
      #expect(table.cell(w.id(n, w.up)).value == (up > woke ? .time(up) : .empty))
      if let bed = beds[n] { #expect(table.cell(w.id(n, w.bed)).value == .time(bed)) }
    }
    let expected = (1..<8).compactMap { n in
      beds[n - 1].map { DateInterval(start: $0, end: wakes[n]!) }
    }
    #expect(await w.nights() == expected)
  }

  /// Typing over and clearing at random: Sleep never twice, the time in bed only with its waking,
  /// nothing of the phone's touched, and undone one by one the store is as it was.
  @Test(arguments: 0..<12) func typingOverAtRandomNeverDoublesAMinute(seed: Int) async throws {
    var random = SeededNumbers(state: UInt64(1_000 + seed))
    let w = try EveryDayWorld()
    let now = w.at(4, 22)
    for n in 0..<5 {
      try await w.put(
        w.at(n, 18), w.at(n, 18, 30), .line(w.music.id), name: "Ukulele", source: .atimelogger)
      let evening = n < 4 ? [(n, w.bed, "23\(20 + n)")] : []
      try await w.confirm(
        [(n, w.woke, "06\(10 + n)"), (n, w.up, "06\(30 + n)")] + evening, now: now)
    }
    let phone = await w.entries().filter { $0.value.source == .atimelogger }
    var states = [Set(await w.state())]
    var commands: [CommandID] = []
    let texts = ["", "0005", "0420", "0615", "0640", "0705", "2210", "2355", "15", "2110 2140"]
    for _ in 0..<25 {
      let row = [w.woke, w.up, w.bed, w.ukulele].randomElement(using: &random)!
      let draft = w.typed([
        (Int.random(in: 0..<5, using: &random), row, texts.randomElement(using: &random)!)
      ])
      let check = await w.table().check(draft, now: now)
      guard check.refusedCount == 0,
        let command = try? check.command(id: .generate(), rows: World.noRows)
      else { continue }
      #expect(try await w.store.run(command.run, at: now) == .done)
      commands.append(command.id)
      states.append(Set(await w.state()))
      let made = await w.entries().map(\.value)
        .filter { $0.subject == World.sleep || $0.activity == "Lying awake" }
        .compactMap(\.clock).sorted { $0.start < $1.start }
      #expect(zip(made, made.dropFirst()).allSatisfy { $0.end <= $1.start })
      let table = await w.table()
      let inBed = await w.spans { $0.activity == "Lying awake" }.count
      let ups = (0..<5).count { table.cell(w.id($0, w.up)).value != .empty }
      #expect(inBed == ups)
      #expect(await w.entries().filter { $0.value.source == .atimelogger } == phone)
    }
    #expect(commands.count > 3)
    for id in commands.reversed() {
      #expect(Set(await w.state()) == states.removeLast())
      #expect(try await w.store.undo(id, at: now) == .undone)
    }
    #expect(Set(await w.state()) == states.removeLast())
  }

  static func text(_ date: Date) -> String {
    let clock = ClockTime(of: date, in: World.zone)!
    return String(format: "%02d%02d", clock.hour, clock.minute)
  }
}
