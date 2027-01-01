import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import MoonShineMac

/// The tracked fixture, read from the checkout (CLAUDE.md rule 5).
private let trackedSnapshot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")

/// ⌘L from every screen (U-19a), the way ⌃⌘1 / ⌃⌘2 reach the review: the request shows Time,
/// where he stays, and is cleared once; the window opens on its default day, and a window that is
/// open already keeps what is typed. Which main window takes the request, and the window on
/// screen, are the owner's live check: windows on screen are not a test's.
@MainActor @Suite(.serialized) struct AddTimeShortcutTests {
  let store = ScriptedStore()

  func loaded() async throws -> (AppModel, AddTimeModel) {
    let model = AppModel(environment: try .demo(snapshot: trackedSnapshot, store: store))
    await model.load()
    return (model, try #require(model.addTime))
  }

  @Test func fromAnotherScreenTheRequestShowsTimeOnce() async throws {
    let (model, addTime) = try await loaded()
    model.selection = .lines
    #expect(!RootView.applyAddTimeRequest(model))
    #expect(model.selection == .lines)
    model.addTimeRequest = true
    #expect(RootView.applyAddTimeRequest(model))
    #expect(model.selection == .time)
    #expect(!model.addTimeRequest)
    #expect(!RootView.applyAddTimeRequest(model))
    // Time's host then opens the window, on the day it opens on.
    addTime.open(undoManager: nil)
    #expect(addTime.isPresented)
    #expect(addTime.draft?.day == AddTimeDraft.defaultDay(now: addTime.now, zone: addTime.zone))
    // He stays on Time after it closes.
    addTime.close()
    #expect(model.selection == .time)
  }

  @Test func onTimeAlreadyTheRequestKeepsTime() async throws {
    let (model, addTime) = try await loaded()
    model.selection = .time
    model.addTimeRequest = true
    #expect(RootView.applyAddTimeRequest(model))
    #expect(model.selection == .time)
    #expect(!model.addTimeRequest)
    addTime.open(undoManager: nil)
    #expect(addTime.isPresented)
  }

  /// ⌘L again with the window open changes nothing: the rows typed, the day, the day's list.
  @Test func aWindowOpenAlreadyKeepsWhatIsTyped() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    let id = try #require(addTime.draft?.rows.last?.id)
    addTime.edit(id) {
      $0.activity = "Mending"
      $0.line = .chosen(.lifeOps(.house))
      $0.time = "25"
    }
    addTime.step(by: -1)
    addTime.toggleList()
    let draft = addTime.draft
    addTime.open(undoManager: nil)
    #expect(addTime.isPresented)
    #expect(addTime.draft == draft)
    #expect(addTime.list != nil)
  }

  /// Off while there is nothing to open the window on: no source loaded.
  @Test func withNothingLoadedThereIsNothingToOpen() async throws {
    #expect(AppModel().addTime?.overview == nil)
    let (model, _) = try await loaded()
    #expect(model.addTime?.overview != nil)
  }
}
