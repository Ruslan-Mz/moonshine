import AppKit
import MoonShineCore
import SwiftUI
import Testing

@testable import MoonShineMac

/// The read rows, hosted offscreen and driven by key events (LT4b-2; `log-by-text.md` § Keys).
@MainActor @Suite(.serialized) struct LogTextReadViewTests {
  let nights = LogTextNights()

  /// A window offscreen with the rows in it, which takes the keys it is sent.
  @MainActor final class Hosted {
    final class Window: NSWindow {
      override var canBecomeKey: Bool { true }
    }
    let window: Window
    var (closed, stored) = (0, 0)

    init(_ text: LogTextModel, locale: Locale = AssistantModelTests.english) {
      window = Window(
        contentRect: CGRect(x: -3_000, y: -3_000, width: 720, height: 520),
        styleMask: [.borderless], backing: .buffered, defer: false)
      window.isReleasedWhenClosed = false
      window.contentView = NSHostingView(
        rootView: LogTextReadView(
          model: text, undoManager: nil, close: { self.closed += 1 },
          stored: { self.stored += 1 }
        )
        .frame(width: 720, height: 520).environment(\.locale, locale))
      window.makeKeyAndOrderFront(nil)
      window.contentView?.layoutSubtreeIfNeeded()
    }

    /// Until the main thread has nothing left to do: a fixed wait is too short on a slow runner.
    func settle() async {
      let clock = ContinuousClock()
      let end = clock.now + .seconds(10)
      try? await Task.sleep(for: .milliseconds(100))
      var idle = 0
      while idle < 5, clock.now < end {
        window.contentView?.layoutSubtreeIfNeeded()
        let start = clock.now
        try? await Task.sleep(for: .milliseconds(5))
        idle = clock.now - start < .milliseconds(25) ? idle + 1 : 0
      }
    }

    /// Until the rows have the keyboard, which they take after they appear: a field's own editor, or
    /// for the open answers the view that holds them all.
    func ready(_ part: LogTextFocus.Part) async {
      let clock = ContinuousClock()
      let start = clock.now
      var isThere: Bool {
        part == .answers ? window.firstResponder === window.contentView : field != nil
      }
      while !isThere, clock.now < start + .seconds(10) {
        try? await Task.sleep(for: .milliseconds(10))
      }
      print("the keyboard came after \(clock.now - start)")
      if !isThere { Issue.record("no row took the keyboard in ten seconds") }
      await settle()
    }

    /// A key by its code on any layout, as the keyboard sends it.
    func press(_ key: Key, _ flags: NSEvent.ModifierFlags = []) async {
      let isArrow = [.up, .down, .left, .right].contains(key)
      let typed = key == .tab && flags.contains(.shift) ? "\u{19}" : key.characters
      let event = NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: isArrow ? flags.union(.function) : flags,
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
        context: nil, characters: typed, charactersIgnoringModifiers: typed,
        isARepeat: false, keyCode: key.rawValue)
      guard let event else { return }
      // As the app does: a key with ⌘ that is nobody's shortcut is typed.
      if !flags.contains(.command) || !window.performKeyEquivalent(with: event) {
        window.sendEvent(event)
      }
      await settle()
    }

    func type(_ text: String) async {
      (window.firstResponder as? NSTextView)?.insertText(
        text, replacementRange: NSRange(location: NSNotFound, length: 0))
      await settle()
    }

    /// The text of the field that has the keyboard; nil when none has.
    var field: String? { (window.firstResponder as? NSTextView)?.string }
  }

  enum Key: UInt16 {
    case letterE = 14
    case `return` = 36
    case tab = 48
    case delete = 51
    case left = 123
    case right = 124
    case down = 125
    case up = 126

    var characters: String {
      switch self {
      case .letterE: "e"
      case .return: "\r"
      case .tab: "\t"
      case .delete: "\u{7F}"
      case .left: "\u{F702}"
      case .right: "\u{F703}"
      case .down: "\u{F701}"
      case .up: "\u{F700}"
      }
    }
  }

  /// The drawn night from Read to its end: ↩ picks the answer, ⌘↩ stores.
  @Test func returnThenCommandReturnStoresTheDrawnNight() async throws {
    let (_, text) = try await nights.read(.rows)
    let hosted = Hosted(text)
    await hosted.ready(.answers)
    await hosted.press(.return)
    #expect(text.page()?.rows[1].line == "Food · Life ops")
    #expect(text.page()?.toAnswer == 0)
    await hosted.press(.return, .command)
    await nights.world.waitFor { hosted.stored == 1 }
    #expect(await nights.world.dictated().count == 7)
  }

  @Test func arrowsChooseAnAnswer() async throws {
    let (_, text) = try await nights.read(.rows)
    let hosted = Hosted(text)
    await hosted.ready(.answers)
    await hosted.press(.right)
    await hosted.press(.right)
    await hosted.press(.right)
    await hosted.press(.left)
    await hosted.press(.return)
    #expect(text.page()?.rows[1].line == "👨‍👩‍👧 Family")
  }

  /// ⌘↩ with a row to answer stores nothing and says so.
  @Test func commandReturnWithAnAnswerLeftStoresNothing() async throws {
    let (_, text) = try await nights.read(.rows)
    let hosted = Hosted(text)
    await hosted.ready(.answers)
    await hosted.press(.return, .command)
    await nights.world.waitFor { text.footer != nil }
    #expect(text.footer == .toAnswer(1))
    #expect(hosted.stored == 0)
    await hosted.press(.return)
    #expect(text.page()?.toAnswer == 0)
  }

  /// ⌥⌘↓ goes to the next marked row, whose time then is a field; a time typed there is his.
  @Test func theFieldsTakeWhatIsTyped() async throws {
    let (_, text) = try await nights.read(.rows)
    let hosted = Hosted(text)
    await hosted.ready(.answers)
    await hosted.press(.up, [.command, .option])
    #expect(hosted.field == "19:20–20:10")
    // Coming to a field changes nothing.
    #expect(text.page()?.rows[0].mark == .toLookAt)
    (hosted.window.firstResponder as? NSTextView)?.selectAll(nil)
    await hosted.type("19:30-20:10")
    #expect(text.page()?.rows[0].time == "19:30–20:10")
    #expect(text.page()?.rows[0].mark == nil)
    #expect(text.page()?.rows[0].notes == ["changed by you"])
    // ↓ keeps to the field, in a row that asks too.
    await hosted.press(.down)
    #expect(hosted.field == "20:10–20:45")
    await hosted.press(.down)
    #expect(hosted.field == "20:45–22:00")
  }

  /// A line typed: its completion is taken with ↩, and the time is next.
  @Test func aLineIsTypedAndCompleted() async throws {
    let (_, text) = try await nights.read(.night)
    let hosted = Hosted(text)
    await hosted.ready(.line)
    #expect(hosted.field == "")
    await hosted.type("Vio")
    #expect(text.page()?.rows[8].mark == .toAnswer)
    await hosted.press(.return)
    #expect(text.page()?.rows[8].line == "🎻 Violin")
    #expect(hosted.field == "06:55–07:15")
  }

  /// ⌘⌫ deletes the row and the keyboard goes to the next one.
  @Test func commandDeleteDeletesTheRow() async throws {
    let (_, text) = try await nights.read(.night)
    let hosted = Hosted(text)
    await hosted.ready(.line)
    await hosted.press(.delete, .command)
    #expect(text.page()?.rows.count == 8)
    #expect(text.page()?.rows.last?.name == "Woke up")
    #expect(text.kept.isEmpty)
    #expect(hosted.field == "06:55")
  }

  /// The strip's keys: ⌥⌘E opens the field, ⇧⌘⌫ discards the text, both from a row's field.
  @Test func theStripsKeysWorkFromARow() async throws {
    let (_, text) = try await nights.read(.night)
    let hosted = Hosted(text)
    await hosted.ready(.line)
    await hosted.press(.letterE, [.command, .option])
    #expect(!text.current.showsRows)
    text.showRows()
    await hosted.ready(.line)
    // Back at the rows, the keyboard is where it was after Read.
    #expect(hosted.field == "")
    await hosted.press(.delete, [.command, .shift])
    #expect(text.page() == nil)
    #expect(text.kept.map(\.isDiscarded) == [true])
  }

  /// Sleep's time is not typed: a key there changes nothing, and ⌘⌫ deletes the row.
  @Test func aSleepRowTakesNoTime() async throws {
    let (_, text) = try await nights.read(.night)
    let hosted = Hosted(text)
    await hosted.ready(.line)
    for _ in 0..<6 { await hosted.press(.up) }
    #expect(hosted.field == nil)
    await hosted.press(.letterE)
    #expect(text.page()?.rows[2].time == "22:50–02:40")
    await hosted.press(.delete, .command)
    #expect(text.page()?.rows.count == 8)
    #expect(text.page()?.rows[2].name == "Woke up")
  }

  /// Tab goes from a row's line to its time, and on to the next row.
  @Test func tabGoesFromFieldToField() async throws {
    let (_, text) = try await nights.read(.night)
    let hosted = Hosted(text)
    await hosted.ready(.line)
    await hosted.press(.up)
    #expect(hosted.field == "06:55")
    await hosted.press(.tab)
    #expect(hosted.field == "")
    await hosted.press(.tab)
    #expect(hosted.field == "06:55–07:15")
    await hosted.press(.tab, .shift)
    await hosted.press(.tab, .shift)
    #expect(hosted.field == "06:55")
  }
}
