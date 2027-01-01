import Foundation
import MoonShineCore
import MoonShineFixtures
import OmniFocusAdapter
import SwiftUI
import Synchronization
import Testing

@testable import MoonShineMac

/// The tracked fixture, read from the checkout (CLAUDE.md rule 5).
private let trackedSnapshot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")

/// The add-time window's model over Demo's invented data and a scripted in-memory store (LT2c-2):
/// what ⌘↩, ⌘Z and "Undo the earlier list" do, and what a store that fails leaves. Every rule of
/// a row is Core's and tested there.
@MainActor @Suite(.serialized) struct AddTimeModelTests {
  let store = ScriptedStore()

  func loaded(clock: MovableClock? = nil) async throws -> (AppModel, AddTimeModel) {
    let environment: AppEnvironment
    if let clock {
      environment = .make(
        tasks: SnapshotFileTaskProvider(url: trackedSnapshot), notes: DemoVault(), store: store,
        importer: Importer(metaTagGroups: DemoMapping.metaTagGroups),
        vaultTimeZone: { DemoVault.calendar.timeZone }, workbook: nil, workbookMapping: nil,
        timeLog: nil, timeLogMapping: nil, mapping: .demo(groups: DemoMapping.metaTagGroups),
        clock: clock.clock, source: DemoSignals())
    } else {
      environment = try .demo(snapshot: trackedSnapshot, store: store)
    }
    let model = AppModel(environment: environment)
    await model.load()
    let addTime = try #require(model.addTime)
    return (model, addTime)
  }

  /// Typed rows stored now: every `manual` entry in the store.
  func typed() async -> [TimeEntry] {
    let days = LocalDay(year: 2000, month: 1, day: 1)!...LocalDay(year: 2100, month: 1, day: 1)!
    return await store.inner.timeEntries(in: days).rows.map(\.value).filter {
      $0.source == .manual
    }
  }

  /// Time shows a typed entry.
  func shown(_ addTime: AddTimeModel) -> Bool {
    addTime.overview?.logged.entries.contains { $0.source == .manual } == true
  }

  func type(_ addTime: AddTimeModel, _ activity: String, _ time: String) throws {
    let id = try #require(addTime.draft?.rows.last?.id)
    addTime.edit(id) {
      $0.activity = activity
      $0.line = .chosen(.lifeOps(.house))
      $0.time = time
    }
  }

  /// Waits up to ten seconds, and records an issue when the condition never holds.
  func waitFor(
    _ condition: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation
  ) async {
    for _ in 0..<1_000 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
    if !condition() { Issue.record("waited ten seconds in vain", sourceLocation: sourceLocation) }
  }

  @Test func theSheetOpensOnTheDefaultDay() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    #expect(addTime.isPresented)
    #expect(addTime.draft?.day == AddTimeDraft.defaultDay(now: addTime.now, zone: addTime.zone))
    #expect(!addTime.canStep(by: 1))
    addTime.close()
    #expect(!addTime.isPresented)
    // Esc keeps the draft in memory.
    #expect(addTime.draft != nil)
  }

  /// ⌘[ ⌘] move the list between the first day the app reads and today, never past either.
  @Test func theDayStepsBetweenTheFirstReadDayAndToday() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    let today = try #require(addTime.today)
    addTime.step(by: 1)
    #expect(addTime.draft?.day == today)
    addTime.step(by: -1)
    #expect(addTime.draft?.day == today.adding(days: -1))
    addTime.step(by: 1)
    #expect(addTime.draft?.day == today)
    let workspace = try #require(addTime.overview?.workspace)
    let first = try #require(LoggedTime.readDays(workspace: workspace, now: addTime.now)).lowerBound
    while addTime.canStep(by: -1) { addTime.step(by: -1) }
    #expect(addTime.draft?.day == first)
    addTime.step(by: -1)
    #expect(addTime.draft?.day == first)
  }

  /// The 04:00 rule: a draft typed late in the evening comes back until 04:00, and is dropped
  /// from then, when the default day has moved on.
  @Test func aDraftIsKeptUntilFourAndDroppedFromThen() async throws {
    let zone = DemoVault.calendar.timeZone
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    func at(_ day: Int, _ hour: Int, _ minute: Int) throws -> Date {
      try #require(
        calendar.date(
          from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute)))
    }
    let clock = MovableClock(try at(1, 23, 0))
    let (_, addTime) = try await loaded(clock: clock)
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    let evening = try #require(addTime.draft)
    #expect(evening.day == LocalDay(year: 2026, month: 10, day: 1))
    addTime.close()
    clock.set(try at(2, 3, 59))
    addTime.open(undoManager: nil)
    #expect(addTime.draft == evening)
    addTime.close()
    clock.set(try at(2, 4, 0))
    addTime.open(undoManager: nil)
    #expect(addTime.draft?.day == LocalDay(year: 2026, month: 10, day: 2))
    #expect(addTime.draft?.rows.allSatisfy(\.isEmpty) == true)
  }

  @Test func aRefusedListStoresNothing() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "")
    await addTime.confirm()
    #expect(addTime.footer == .refused(count: 1, minutesOnly: true))
    #expect(addTime.isPresented)
    let id = try #require(addTime.draft?.rows.last?.id)
    addTime.insertRow(after: id)
    try type(addTime, "Reading", "soon")
    await addTime.confirm()
    #expect(addTime.footer == .refused(count: 2, minutesOnly: false))
    #expect(await typed().isEmpty)
  }

  /// Owner, PR #119 round 1: the row with the keyboard shows no reason, a row the owner left
  /// shows its own at once, and after a refused ⌘↩ every refused row shows it until fixed.
  @Test func aReasonWaitsUntilTheRowIsLeftOrConfirmed() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    func row(_ id: AddTimeRowID) throws -> AddTimeCheck.Row {
      try #require(addTime.check?.rows.first { $0.id == id })
    }
    try type(addTime, "Dishes", "soon")
    let first = try #require(addTime.draft?.rows.last?.id)
    #expect(try row(first).refusal != nil)
    // A half-typed time in the focused row says nothing.
    #expect(addTime.shownRefusal(try row(first), focused: first) == nil)
    // The keyboard moves to the next row: the first row's reason shows.
    let second = try #require(addTime.insertRow(after: first))
    #expect(addTime.shownRefusal(try row(first), focused: second) != nil)
    try type(addTime, "Reading", "soon")
    #expect(addTime.shownRefusal(try row(second), focused: second) == nil)
    // A refused ⌘↩ shows it on the focused row too, and on every refused row.
    await addTime.confirm()
    #expect(addTime.shownRefusal(try row(second), focused: second) != nil)
    #expect(addTime.shownRefusal(try row(first), focused: first) != nil)
    // Fixing it clears it; a new reason in that row waits until the owner leaves it.
    addTime.edit(second) { $0.time = "30" }
    #expect(try row(second).refusal == nil)
    addTime.edit(second) { $0.time = "soon" }
    #expect(addTime.shownRefusal(try row(second), focused: second) == nil)
    #expect(addTime.shownRefusal(try row(second), focused: first) != nil)
    // The first row, never fixed, still shows its reason with the keyboard.
    #expect(addTime.shownRefusal(try row(first), focused: first) != nil)
  }

  @Test func aConfirmedListIsStoredOnceAndUndoneOnTheTimeWindow() async throws {
    let (_, addTime) = try await loaded()
    let undo = UndoManager()
    addTime.open(undoManager: undo)
    try type(addTime, "Dishes", "15")
    await addTime.confirm()
    #expect(!addTime.isPresented)
    #expect(addTime.draft == nil)
    #expect(addTime.notice == .stored(entries: 1, minutes: 15, day: try #require(addTime.today)))
    #expect(await typed().map(\.minutes) == [15])
    // Time shows the new minutes at once.
    #expect(shown(addTime))
    #expect(undo.canUndo)
    #expect(!undo.canRedo)
    undo.undo()
    await waitFor { addTime.notice == nil && !shown(addTime) }
    #expect(addTime.notice == nil)
    #expect(!shown(addTime))
    #expect(await typed().isEmpty)
    #expect(!undo.canRedo)
  }

  /// The stored notice lasts until the next action: opening the sheet again clears it.
  @Test func openingTheSheetClearsTheStoredNotice() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    await addTime.confirm()
    #expect(addTime.notice != nil)
    addTime.open(undoManager: nil)
    #expect(addTime.notice == nil)
  }

  /// A store that refuses keeps the sheet, the draft and its rows: nothing is lost.
  @Test func aStoreThatFailsKeepsTheList() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    let draft = addTime.draft
    store.failRun(.beforeWriting)
    await addTime.confirm()
    #expect(addTime.footer == .notStored)
    #expect(addTime.isPresented)
    #expect(addTime.draft == draft)
    #expect(!addTime.isStoring)
    #expect(await typed().isEmpty)
    #expect(!shown(addTime))
  }

  /// Owner, 2026-12-22: an earlier ⌘↩ stored and then reported a failure; after an edit ⌘↩ is
  /// refused until "Undo the earlier list"; then exactly the corrected list is stored.
  @Test func anEarlierListIsUndoneBeforeTheCorrectedOneIsStored() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    store.failRun(.afterWriting)
    await addTime.confirm()
    #expect(addTime.footer == .notStored)
    // The store may have written: Time shows what it holds.
    #expect(shown(addTime))
    store.failRun(nil)
    try type(addTime, "Dishes", "40")
    await addTime.confirm()
    #expect(addTime.footer == .earlierListStored)
    await addTime.confirm()
    #expect(addTime.footer == .earlierListStored)
    await addTime.undoEarlier()
    #expect(addTime.footer == nil)
    #expect(!shown(addTime))
    await addTime.confirm()
    #expect(addTime.footer == nil)
    #expect(await typed().map(\.minutes) == [40])
    #expect(shown(addTime))
  }

  @Test func anEarlierListThatCannotBeUndoneSaysSo() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    store.failRun(.afterWriting)
    await addTime.confirm()
    store.failRun(nil)
    try type(addTime, "Dishes", "40")
    await addTime.confirm()
    store.failUndo(true)
    await addTime.undoEarlier()
    #expect(addTime.footer == .earlierNotUndone)
    await addTime.confirm()
    #expect(addTime.footer == .earlierListStored)
    #expect(await typed().map(\.minutes) == [15])
  }

  /// A list stored and undone before is stored again under new ids, once.
  @Test func aListUndoneBeforeIsStoredUnderNewIDs() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    let draft = try #require(addTime.draft)
    let context = try #require(addTime.context)
    let command = try #require(draft.check(context, now: addTime.now).command)
    #expect(try await store.inner.run(command.run, at: addTime.now) == .done)
    #expect(try await store.inner.undo(command.id, at: addTime.now) == .undone)
    await addTime.confirm()
    #expect(addTime.footer == nil)
    #expect(addTime.draft == nil)
    #expect(await typed().map(\.minutes) == [15])
    #expect(await typed().count == 1)
  }

  @Test func anUndoThatFailsSaysSo() async throws {
    let (_, addTime) = try await loaded()
    let undo = UndoManager()
    addTime.open(undoManager: undo)
    try type(addTime, "Dishes", "15")
    await addTime.confirm()
    store.failUndo(true)
    undo.undo()
    await waitFor { addTime.notice == .undoFailed }
    #expect(addTime.notice == .undoFailed)
    #expect(await typed().map(\.minutes) == [15])
  }

  /// The LT2c plan's critic finding 1: an import's re-read that started before a command's read
  /// and ends after it never puts the older entries back on Time.
  @Test func anOlderReloadReadNeverReplacesACommandsNewerRead() async throws {
    let (model, addTime) = try await loaded()
    store.holdNextRead()
    model.refresh()
    // The ⌘R import's re-read has read the store and waits: it holds no typed entry.
    await waitFor { store.isHolding }
    #expect(store.isHolding)
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    await addTime.confirm()
    #expect(addTime.draft == nil)
    #expect(shown(addTime))
    store.release()
    await waitFor { model.importOutcomes == 2 }
    #expect(model.importOutcomes == 2)
    #expect(shown(addTime))
    // The typed names come from the newer read too: the completion offers the stored one.
    addTime.open(undoManager: nil)
    #expect(
      addTime.context?.activities.completions(for: "Dish", categoryNames: [:]).map(\.name)
        == ["Dishes"])
  }

  /// The day reads as partly read only for rows of that day, or of no known day, that did not
  /// read; a read that threw is unreadable; another day's row changes nothing (PR #119 round 1).
  @Test func theDaysReadStateFollowsOnlyItsOwnRows() async throws {
    let day = try #require(LocalDay(year: 2026, month: 10, day: 1))
    let other = try #require(day.adding(days: -60))
    #expect(AddTimeModel.readState(unread: [other], failed: false, day: day) == .read)
    #expect(
      AddTimeModel.readState(unread: [day, other], failed: false, day: day) == .partly(unread: 1))
    #expect(AddTimeModel.readState(unread: [nil], failed: false, day: day) == .partly(unread: 1))
    #expect(AddTimeModel.readState(unread: [], failed: true, day: day) == .unreadable)

    let (model, addTime) = try await loaded()
    store.addProblems([
      UnreadableRow(
        id: TimeEntryID(uuid: UUID()), day: other, problem: .unreadable(column: "minutes"))
    ])
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    addTime.open(undoManager: nil)
    #expect(addTime.context?.stored.readState == .read)
    store.failReads(true)
    model.refresh()
    await waitFor { model.importOutcomes == 3 }
    #expect(addTime.context?.stored.readState == .unreadable)
  }

  @Test func deletingEveryRowStartsAnEmptyDraft() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    let id = try #require(addTime.draft?.rows.first?.id)
    addTime.removeRow(id)
    #expect(addTime.draft?.rows.count == 1)
    #expect(addTime.draft?.rows.first?.isEmpty == true)
  }

  /// ⌘⌫ is matched on the Mac's Backspace (U+007F) as well as U+0008; refusals ring their field.
  @Test func theKeysAndFieldsOfARow() {
    #expect(AddTimeFocus.isBackspace(KeyEquivalent("\u{7F}")))
    #expect(AddTimeFocus.isBackspace(.delete))
    #expect(!AddTimeFocus.isBackspace(KeyEquivalent("a")))
    #expect(AddTimeFocus.field(for: .noActivity) == .activity)
    #expect(AddTimeFocus.field(for: .nameNotStorable) == .activity)
    #expect(AddTimeFocus.field(for: .unknownLine) == .line)
    #expect(AddTimeFocus.field(for: .noTime) == .time)
  }

  /// LT2c-5 brief § 2: ↩ goes to the next row's Activity from any field, adds a row after the
  /// last, and does nothing after an empty last row.
  @Test func returnGoesToTheNextRow() {
    #expect(AddTimeFocus.afterReturn(index: 0, count: 3, lastIsEmpty: false) == .row(1))
    #expect(AddTimeFocus.afterReturn(index: 1, count: 3, lastIsEmpty: true) == .row(2))
    #expect(AddTimeFocus.afterReturn(index: 2, count: 3, lastIsEmpty: false) == .newRow)
    #expect(AddTimeFocus.afterReturn(index: 2, count: 3, lastIsEmpty: true) == .stay)
    #expect(AddTimeFocus.afterReturn(index: 0, count: 1, lastIsEmpty: true) == .stay)
  }

  /// An accepted activity that brings its line goes to Time; one with none, or with a line the
  /// workspace no longer lists, to Line (plan revision 2, author 7).
  @Test func acceptingAnActivityGoesToTimeWhenItsLineIsKnown() {
    let line = Line(
      id: LineID(uuid: UUID()), refs: [], key: "violin", name: "Violin", emoji: nil, block: "",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
    #expect(AddTimeFocus.afterAccept(.line(line.id), lines: [line]) == .time)
    #expect(AddTimeFocus.afterAccept(.lifeOps(.house), lines: []) == .time)
    #expect(AddTimeFocus.afterAccept(.line(LineID(uuid: UUID())), lines: [line]) == .line)
    #expect(AddTimeFocus.afterAccept(.unmapped, lines: [line]) == .line)
  }

  /// Chosen before ↑↓: the first name match, else the first match by the owner's own `also`
  /// word; a guess (a word group, a line's name) never, so ↩ keeps a new name (PR #126 round 1,
  /// owner). The name's facts wait while the list is open (owner, 2026-12-24).
  @Test func onlyANameOrAnAlsoMatchIsChosenAtFirst() {
    #expect(AddTimeFocus.preselected([.byGuess, .byAlsoWord, .byGuess]) == 1)
    #expect(AddTimeFocus.preselected([.byAlsoWord, .byGuess, .byName]) == 2)
    #expect(AddTimeFocus.preselected([.byGuess, .byGuess]) == nil)
    #expect(AddTimeFocus.preselected([]) == nil)
    #expect(AddTimeFocus.isNameFact(.notMapped))
    #expect(AddTimeFocus.isNameFact(.ignoredByMapping))
    #expect(AddTimeFocus.isNameFact(.mappingLineMissing))
    #expect(!AddTimeFocus.isNameFact(.onTheNextDay))
  }

  /// "so far" only for today (LT2c-5 brief § 4), in both languages; Leaks is named.
  @Test func soFarIsOnlyForToday() throws {
    let day = try #require(LocalDay(year: 2026, month: 12, day: 21))
    let stored = AddTimeDay(day: day, zone: .gmt, entries: [], readState: .read)
    let en = Locale(identifier: "en")
    let ru = Locale(identifier: "ru")
    let date = AddTimeWords.day(day, .gmt, en)
    #expect(AddTimeWords.summary(stored, today: day, en).hasPrefix("\(date) so far ·"))
    #expect(AddTimeWords.summary(stored, today: day.adding(days: 2), en).hasPrefix("\(date) ·"))
    #expect(AddTimeWords.summary(stored, today: day, ru).contains("пока"))
    #expect(!AddTimeWords.summary(stored, today: day.adding(days: 2), ru).contains("пока"))
    #expect(TimeWeekScreen.category(.leaks, en) == "Leaks")
    #expect(TimeWeekScreen.category(.leaks, ru) == "Утечки")
  }

  /// The day stepper's slot (U-13): every `Today · …` and `Yesterday · …` of a whole year with a
  /// two-digit day, its digits folded, is among the samples, so the widest weekday with the
  /// widest month is too; the day alone ends both. EN and RU, in another year than the samples'.
  @Test func theDaySlotHoldsEveryWeekdayInEveryMonth() throws {
    func folded(_ text: String) -> String { String(text.map { $0.isNumber ? "0" : $0 }) }
    let prefixes = ["en": ("Today · ", "Yesterday · "), "ru": ("Сегодня · ", "Вчера · ")]
    for (identifier, prefix) in prefixes {
      let locale = Locale(identifier: identifier)
      let samples = AddTimeWords.widestDayTitles(.gmt, locale)
      #expect(samples.count == 12 * 7 * 2)
      #expect(samples.contains(where: { $0.hasPrefix(prefix.0) }))
      #expect(samples.contains(where: { $0.hasPrefix(prefix.1) }))
      let shapes = Set(samples.map(folded))
      var next = LocalDay(year: 2026, month: 1, day: 1)
      while let day = next, day.year == 2026 {
        next = day.adding(days: 1)
        guard day.day >= 10 else { continue }
        let today = AddTimeWords.dayTitle(day, today: day, .gmt, locale)
        let yesterday = AddTimeWords.dayTitle(day, today: next, .gmt, locale)
        #expect(shapes.contains(folded(today)), "\(identifier) \(day)")
        #expect(shapes.contains(folded(yesterday)), "\(identifier) \(day)")
        #expect(today.hasSuffix(AddTimeWords.dayTitle(day, today: nil, .gmt, locale)))
      }
    }
  }

  @Test func theWordsSayWhatTheRowLacks() {
    let locale = Locale(identifier: "en")
    #expect(
      AddTimeWords.footer(.refused(count: 1, minutesOnly: true), locale)
        == "Nothing stored — 1 row needs minutes.")
    #expect(
      AddTimeWords.footer(.refused(count: 2, minutesOnly: false), locale)
        == "Nothing stored — 2 rows need a fix.")
    #expect(AddTimeWords.clock(ClockTime(hour: 9, minute: 5)!) == "09:05")
    #expect(
      AddTimeLineText.choice("house", lines: [], locale) == .chosen(.lifeOps(.house)))
    #expect(AddTimeLineText.choice("", lines: [], locale) == .fromActivity)
    #expect(AddTimeLineText.choice("guitar", lines: [], locale) == .unknown("guitar"))
    #expect(AddTimeLineText.choice("Not mapped", lines: [], locale) == .chosen(.unmapped))
    // LT2c-3: past 12:00, a Sleep row and a row below a night have their own sentences.
    func past(_ sleep: Bool) -> String {
      AddTimeWords.refusal(
        .endsAfterNoon(sleep: sleep), time: "", line: .fromActivity, now: Date(), .gmt, locale)
    }
    #expect(past(true) == "This sleep ends after 12:00 the next day.")
    #expect(past(false) == "This row ends after 12:00 the next day.")
  }

  /// An unknown line quotes only what was typed; a line chosen before and gone since says so.
  @Test func anUnknownLineSaysWhyByHowItWasChosen() {
    let locale = Locale(identifier: "en")
    func words(_ line: LineChoice) -> String {
      AddTimeWords.refusal(
        .unknownLine, time: "", line: line, now: Date(), .gmt, locale)
    }
    #expect(
      words(.unknown("guitar"))
        == "No line or Life ops category is called “guitar”. Choose one, or leave Not mapped.")
    let gone = "This line is no longer in the budget note. Choose one, or leave Not mapped."
    #expect(words(.chosen(.line(LineID(uuid: UUID())))) == gone)
    #expect(words(.fromActivity) == gone)
  }

  /// The Line field completes lines and Life ops categories, prefix before word, folded, at most
  /// eight.
  @Test func theLineFieldCompletesLinesAndCategories() {
    let locale = Locale(identifier: "en")
    func line(_ name: String) -> Line {
      Line(
        id: LineID(uuid: UUID()), refs: [], key: LineKey(name), name: name, emoji: nil,
        block: "", state: .active, budgetHoursPerWeek: nil, parentLink: nil,
        taskRules: LineTaskRules())
    }
    let school = line("Cooking school")
    let word = line("Slow cooking")
    #expect(AddTimeLineText.matches("HOU", lines: [], locale) == [.lifeOps(.house)])
    // The word match comes first among the candidates, and is listed after the prefix matches.
    #expect(
      AddTimeLineText.matches("cook", lines: [word, school], locale)
        == [.line(school.id), .lifeOps(.cooking), .line(word.id)])
    #expect(AddTimeLineText.matches("school", lines: [school], locale) == [.line(school.id)])
    #expect(AddTimeLineText.matches("çooking", lines: [school], locale).first == .line(school.id))
    #expect(AddTimeLineText.matches(" ", lines: [school], locale).isEmpty)
    #expect(AddTimeLineText.matches("not", lines: [], locale).isEmpty)
    let many = (1...9).map { line("Study \($0)") }
    #expect(
      AddTimeLineText.matches("stu", lines: many, locale) == many.prefix(8).map { .line($0.id) })
  }

  /// No mapping file, or none chosen, is absent; a file that does not read is invalid.
  @Test func theMappingReaderTellsAbsentFromInvalid() async {
    func state(_ failure: TimeLogUnavailable) async -> TimeLogMappingState {
      AddTimeModel.mappingState(await TimeLogMappingReader { .failure(failure) }())
    }
    if case .absent = await state(.mappingMissing) {} else { Issue.record("missing is absent") }
    if case .absent = await state(.notChosen) {} else { Issue.record("not chosen is absent") }
    if case .invalid = await state(.mappingInvalid) {} else { Issue.record("invalid is invalid") }
  }
}

/// A clock a test moves.
final class MovableClock: Sendable {
  private let date: Mutex<Date>

  init(_ date: Date) { self.date = Mutex(date) }

  var now: Date { date.withLock { $0 } }
  func set(_ new: Date) { date.withLock { $0 = new } }
  var clock: ImportClock {
    ImportClock(wall: { self.now }, monotonic: ImportClock.system.monotonic)
  }
}

/// An in-memory store a test scripts: its next entry read can be held after it read the store
/// (what it returns is what the store held before the wait), its reads can fail or return rows
/// that did not read, and its commands can fail before or after they wrote.
final class ScriptedStore: Store, CaptureStore {
  enum Failure: Sendable { case beforeWriting, afterWriting }
  struct Failed: Error {}

  private struct Script {
    var hold = false
    var held: CheckedContinuation<Void, Never>?
    var run: Failure?
    var undo = false
    var reads = false
    var problems: [UnreadableRow<TimeEntry>] = []
    var saves = false
    var lists = false
    var deletes = false
    var never = false
    var holdSave = false
    var heldSave: CheckedContinuation<Void, Never>?
    var unreadable: [CaptureItem] = []
  }

  let inner = InMemoryStore(timeZone: DemoVault.calendar.timeZone)
  private let script = Mutex(Script())

  func holdNextRead() { script.withLock { $0.hold = true } }
  var isHolding: Bool { script.withLock { $0.held != nil } }
  func release() { script.withLock { $0.held.take() }?.resume() }
  func failRun(_ failure: Failure?) { script.withLock { $0.run = failure } }
  func failUndo(_ fails: Bool) { script.withLock { $0.undo = fails } }
  /// Captures (LT4b): a save, a list or a delete that fails, and a save that never ends.
  func failSaves(_ fails: Bool) { script.withLock { $0.saves = fails } }
  func failLists(_ fails: Bool) { script.withLock { $0.lists = fails } }
  func failDeletes(_ fails: Bool) { script.withLock { $0.deletes = fails } }
  func neverSave(_ never: Bool) { script.withLock { $0.never = never } }
  /// The next save waits at a gate before it writes.
  func holdNextSave() { script.withLock { $0.holdSave = true } }
  var isHoldingSave: Bool { script.withLock { $0.heldSave != nil } }
  func releaseSave() { script.withLock { $0.heldSave.take() }?.resume() }
  func addUnreadableCapture(_ id: CaptureID) {
    script.withLock { $0.unreadable.append(.unreadable(id, .unreadable(column: "text"))) }
  }
  func failReads(_ fails: Bool) { script.withLock { $0.reads = fails } }
  func addProblems(_ problems: [UnreadableRow<TimeEntry>]) {
    script.withLock { $0.problems += problems }
  }

  func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry> {
    let read = await inner.timeEntries(in: days)
    let (hold, fails, problems) = script.withLock { state in
      defer { state.hold = false }
      return (state.hold, state.reads, state.problems)
    }
    if fails { throw Failed() }
    if hold {
      await withCheckedContinuation { continuation in script.withLock { $0.held = continuation } }
    }
    return TimeRows(rows: read.rows, problems: read.problems + problems)
  }

  func run(_ command: CommandRun, at now: Date) async throws -> CommandOutcome {
    let failure = script.withLock { $0.run }
    if failure == .beforeWriting { throw Failed() }
    let outcome = try await inner.run(command, at: now)
    if failure == .afterWriting { throw Failed() }
    return outcome
  }

  func undo(_ id: CommandID, at now: Date) async throws -> CommandOutcome {
    if script.withLock({ $0.undo }) { throw Failed() }
    return try await inner.undo(id, at: now)
  }

  func saveCapture(_ capture: Capture, replacing replaced: CaptureID?) async throws {
    let (fails, never) = script.withLock { ($0.saves, $0.never) }
    if never { try? await Task.sleep(for: .seconds(3_600)) }
    if fails || never { throw Failed() }
    let holds = script.withLock { state in
      defer { state.holdSave = false }
      return state.holdSave
    }
    if holds { await withCheckedContinuation { gate in script.withLock { $0.heldSave = gate } } }
    try await inner.saveCapture(capture, replacing: replaced)
  }
  func markInterpreted(_ id: CaptureID, at now: Date, reply: KeptReply) async throws {
    try await inner.markInterpreted(id, at: now, reply: reply)
  }
  func openCaptures(limit: Int) async throws -> OpenCaptures {
    if script.withLock({ $0.lists }) { throw Failed() }
    let (open, unreadable) = (
      await inner.openCaptures(limit: limit), script.withLock { $0.unreadable }
    )
    return OpenCaptures(items: open.items + unreadable, total: open.total + unreadable.count)
  }
  func deleteCapture(_ id: CaptureID) async throws {
    if script.withLock({ $0.deletes }) { throw Failed() }
    await inner.deleteCapture(id)
  }
  func purgeCaptures(interpretedBefore date: Date) async throws -> Int {
    await inner.purgeCaptures(interpretedBefore: date)
  }

  func identityMap() async throws -> VersionedIdentityMap { try await inner.identityMap() }
  func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) async throws {
    try await inner.commit(
      workspace, identities: identities, expectedVersion: expectedVersion, at: now, run: run)
  }
  func lastCommittedImport() async throws -> ImportRun? { try await inner.lastCommittedImport() }
  func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) async throws {
    try await inner.recordFailure(run, kind)
  }
  func lastImportAttempt() async throws -> ImportRun? { try await inner.lastImportAttempt() }
  func workspace() async throws -> Workspace { try await inner.workspace() }
  func stored() async throws -> StoredWorkspace { try await inner.stored() }
  func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary> {
    try await inner.dayBoundaries(in: days)
  }
  func apply(_ change: TimeChange, at now: Date) async throws {
    try await inner.apply(change, at: now)
  }
  func commands(limit: Int) async throws -> [CommandLogItem] {
    try await inner.commands(limit: limit)
  }
}
