import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// Settings → Assistant, what goes with a text (LT3d-2): the lines left out, the names' switch,
/// what stops a Read, and Demo's state. No test reaches the Keychain, the app's defaults or the
/// network.
@MainActor struct WhatGoesTests {
  typealias Helpers = AssistantModelTests
  static let stored = "assistantLinesLeftOut"

  static func lines() async throws -> [Line] {
    let lines = try await demoOverview().workspace.lines
    try #require(lines.count > 2)
    return lines
  }

  static func keys(_ lines: [Line]) -> Set<LineKey> { Set(lines.map(\.key)) }

  // MARK: What is stored

  @Test func nothingStoredIsNoneLeftOutAndNoNames() {
    let model = Helpers.model()
    #expect(model.leftOut == .absent)
    #expect(!model.sendsNames)
    #expect(model.rowsNeedingALook(lines: .read([])).isEmpty)
  }

  @Test func theListAndTheSwitchAreReadBack() async throws {
    let lines = try await Self.lines()
    let storage = RecordingStorage()
    let model = Helpers.model(.init(), storage)
    model.leaveOut([lines[0].key, lines[1].key], shown: Self.keys(lines))
    model.setSendsNames(true)
    let again = Helpers.model(.init(), storage)
    #expect(again.leftOut == .read([lines[0].key, lines[1].key]))
    #expect(again.sendsNames)
    again.leaveOut([], shown: Self.keys(lines))
    again.setSendsNames(false)
    #expect(Helpers.model(.init(), storage).leftOut == .read([]))
    #expect(!Helpers.model(.init(), storage).sendsNames)
  }

  /// Anything stored that is no list of keys, each once, is "can't be read", never "none".
  @Test func aDamagedListIsNeverNone() {
    let long = String(repeating: "a", count: AssistantSettings.maxLineKey)
    let many = (0..<AssistantSettings.maxLeftOut).map { "line-\($0)" }
    let damaged: [Any] = [
      "italian", 7, Data([1]), [1, 2], ["italian", 7] as [Any], ["italian", "italian"], [""],
      [long + "a"], many + ["one-more"],
    ]
    for value in damaged {
      let storage = RecordingStorage()
      storage.set(value, forKey: Self.stored)
      #expect(AssistantSettings(storage: storage).leftOut == .unreadable)
    }
    for keys in [[], [long], many] {
      let storage = RecordingStorage()
      storage.set(keys, forKey: Self.stored)
      #expect(AssistantSettings(storage: storage).leftOut == .read(Set(keys.map { LineKey($0) })))
    }
  }

  /// Only an "on" that was stored as one sends his names.
  @Test func aDamagedSwitchIsOff() {
    for value in ["true", "yes", Data([1])] as [Any] {
      let storage = RecordingStorage()
      storage.set(value, forKey: "assistantActivityNames")
      #expect(!AssistantSettings(storage: storage).sendsNames)
    }
  }

  // MARK: A line that has gone

  /// A key saved, consent given, `keys` left out.
  static func ready(leavingOut keys: Set<LineKey>) async -> AssistantModel {
    let storage = RecordingStorage()
    storage.set(keys.map(\.rawValue).sorted(), forKey: stored)
    let model = Helpers.model(.init(), storage)
    model.setConsent(true)
    await model.saveKey(Helpers.key)
    return model
  }

  static func answer(_ model: AssistantModel, _ lines: LinesRead) -> AssistantModel.Answer? {
    model.answer(Helpers.input(lines: lines, leftOut: model.leftOut))
  }

  @Test func aLineThatHasGoneStopsTheReadAndIsCounted() async throws {
    let lines = try await Self.lines()
    let model = await Self.ready(leavingOut: [lines[0].key, "gone-b", "gone-a"])
    #expect(model.leftOut.gone(from: .read(lines)) == ["gone-a", "gone-b"])
    #expect(Self.answer(model, .read(lines)) == .stopped([.leftOutGone]))
    #expect(model.rowsNeedingALook(lines: .read(lines)) == [.assistantLines])
    #expect(
      model.parts(lines: .read(lines))?.last
        == .init(row: .assistantLines, mark: .needsYou, word: .toSettle(2)))
    // Unread lines are the thing to say; nothing is called gone from what was not read.
    #expect(Self.answer(model, .unreadable) == .stopped([.lines]))
    #expect(model.rowsNeedingALook(lines: .unreadable).isEmpty)
    #expect(model.parts(lines: .unreadable)?.count == 3)
  }

  @Test func bothWaysOutSettleIt() async throws {
    let lines = try await Self.lines()
    let model = await Self.ready(leavingOut: [lines[0].key, "gone-a", "gone-b"])
    model.putBack("gone-a", leavingOut: lines[1].key)
    #expect(model.leftOut == .read([lines[0].key, lines[1].key, "gone-b"]))
    #expect(Self.answer(model, .read(lines)) == .stopped([.leftOutGone]))
    model.putBack("gone-b")
    #expect(model.leftOut == .read([lines[0].key, lines[1].key]))
    #expect(Self.answer(model, .read(lines)) == .ready)
    model.putBack(lines[0].key)
    #expect(model.leftOut == .read([lines[1].key]))
    // A key that is not on the list changes nothing, nor does it leave another out.
    model.putBack("never-there", leavingOut: lines[2].key)
    #expect(model.leftOut == .read([lines[1].key]))
  }

  /// The sheet shows only the lines there are, so its `Done` never drops one that has gone.
  @Test func doneKeepsALineThatHasGone() async throws {
    let lines = try await Self.lines()
    let model = await Self.ready(leavingOut: [lines[0].key, "gone-a"])
    model.leaveOut([lines[1].key], shown: Self.keys(lines))
    #expect(model.leftOut == .read([lines[1].key, "gone-a"]))
  }

  /// An import brings the line back while the sheet is open: it was not shown, so an unticked box
  /// says nothing of it (PR #142 round 1).
  @Test func aLineThatReturnsWhileTheSheetIsOpenStaysLeftOut() async throws {
    let lines = try await Self.lines()
    let back = lines[0].key
    let model = await Self.ready(leavingOut: [back])
    let shown = Self.keys(Array(lines.dropFirst()))
    model.leaveOut([lines[1].key], shown: shown)
    #expect(model.leftOut == .read([back, lines[1].key]))
    #expect(Self.answer(model, .read(lines)) == .ready)
  }

  // MARK: A list that does not read

  @Test func anUnreadableListStopsTheReadUntilDone() async throws {
    let lines = try await Self.lines()
    let storage = RecordingStorage()
    storage.set("not a list", forKey: Self.stored)
    let model = Helpers.model(.init(), storage)
    model.setConsent(true)
    await model.saveKey(Helpers.key)
    #expect(Self.answer(model, .read(lines)) == .stopped([.leftOutUnreadable]))
    #expect(model.rowsNeedingALook(lines: .read(lines)) == [.assistantLines])
    #expect(
      model.parts(lines: .read(lines))?.last
        == .init(row: .assistantLines, mark: .needsYou, word: .unreadable))
    model.putBack(lines[0].key, leavingOut: lines[1].key)
    #expect(model.leftOut == .unreadable)
    #expect(storage.string(forKey: Self.stored) == "not a list")
    model.leaveOut([], shown: Self.keys(lines))
    #expect(model.leftOut == .read([]))
    #expect(Self.answer(model, .read(lines)) == .ready)
  }

  // MARK: What it needs

  @Test func thePartsFollowTheState() async {
    let model = Helpers.model()
    #expect(model.parts(lines: .read([])) == nil)
    await model.lookAtKey()
    #expect(
      model.parts(lines: .read([])) == [
        .init(row: .assistantConsent, mark: .notSetUp, word: .off),
        .init(row: .assistantKey, mark: .notSetUp, word: AssistantModel.Part.Word.none),
        .init(row: .assistantModel, mark: .set),
      ])
    model.setConsent(true)
    await model.saveKey(Helpers.key)
    #expect(model.parts(lines: .read([]))?.map(\.mark) == [.set, .set, .set])
    await model.record(.unauthorized, of: await Self.read(model))
    await model.record(.modelNotFound, of: await Self.read(model))
    #expect(
      model.parts(lines: .read([])) == [
        .init(row: .assistantConsent, mark: .set),
        .init(row: .assistantKey, mark: .needsYou, word: .refused),
        .init(row: .assistantModel, mark: .needsYou, word: .notOffered),
      ])
  }

  private static func read(_ model: AssistantModel) async -> AssistantReading {
    let reading = model.reading(isDemo: false)
    _ = await reading.makeProvider()
    return reading
  }

  // MARK: The sheet's groups

  static func groups(_ sizes: [Int], of lines: [Line]) -> [LineBlock] {
    sizes.enumerated().map { index, size in
      LineBlock(block: "Group \(index)", lines: Array(repeating: lines[0], count: size))
    }
  }

  @Test func theGroupsHoldEveryLineOnceInTheirOrder() async throws {
    let lines = try await Self.lines()
    let groups = LineBlock.groups(lines)
    #expect(Set(groups.map(\.block)).count == groups.count)
    #expect(groups.flatMap(\.lines).count == lines.count)
    #expect(Set(groups.flatMap(\.lines).map(\.key)) == Set(lines.map(\.key)))
    for group in groups {
      #expect(group.lines == lines.filter { $0.block == group.block })
    }
    #expect(LineBlock.groups([]).isEmpty)
  }

  /// 25 lines in 6 groups: no group is cut, and the columns are as even as that allows,
  /// the left one first.
  @Test func theColumnsAreEvenAndCutNoGroup() async throws {
    let lines = try await Self.lines()
    for (sizes, first) in [
      ([6, 5, 4, 4, 3, 3], [6, 5, 4]), ([12, 1, 1], [12]), ([3], [3]), ([], []),
    ] as [([Int], [Int])] {
      let groups = Self.groups(sizes, of: lines)
      let columns = LineBlock.columns(groups)
      #expect(columns.count == 2)
      #expect(columns.flatMap(\.self) == groups)
      #expect(columns[0].map(\.lines.count) == first)
    }
  }

  // MARK: Demo

  /// Demo's tab can be tried: everything is set up, and nothing pressed there reaches Live.
  @Test func demosStateIsItsOwn() async throws {
    let (keys, storage) = (Helpers.FakeKeys(), RecordingStorage())
    let live = Helpers.model(keys, storage)
    let demoEnvironment = try AppEnvironment.demo(
      snapshot: try #require(DemoEnvironment.bundledSnapshot))
    let model = AppModel(
      isTestHost: true, settings: NoSettings(names: .english), assistant: live,
      environments: { $0 == .demo ? demoEnvironment : nil })
    #expect(model.source == .demo)
    await model.load()
    await model.lookAtAssistantKey()
    let demo = model.assistant
    #expect(demo !== live)
    #expect(demo.answer(model.assistantInput(Helpers.english)) == .ready)
    #expect(model.assistantInput(Helpers.english).names == nil)
    let line = try #require(try await Self.lines().first)
    let before = try #require(model.assistantInput(Helpers.english).goes)
    demo.leaveOut([line.key], shown: Self.keys(try await Self.lines()))
    demo.setSendsNames(true)
    let after = try #require(model.assistantInput(Helpers.english).goes)
    #expect(after.lines == before.lines - 1)
    // Demo's hours are the workbook's and name no line, so no name goes until one is typed.
    #expect(model.assistantInput(Helpers.english).names == .names([]))
    await demo.removeKey()
    #expect(demo.key == AssistantModel.KeyState.none)
    await demo.saveKey(Helpers.key)
    demo.setConsent(false)
    _ = demo.commitModel(Helpers.typed)
    #expect(Helpers.failure(await model.assistantReading().makeProvider()) == .notConfigured)
    #expect(keys.calls.isEmpty)
    #expect(storage.writes.isEmpty)
    #expect(live.leftOut == .absent)
    #expect(!live.sendsNames)
    // It starts again with the app.
    #expect(AppModel(isTestHost: true).assistant.leftOut == .absent)
  }
}
