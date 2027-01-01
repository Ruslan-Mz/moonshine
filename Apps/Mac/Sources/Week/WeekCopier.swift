import AppKit
import SwiftUI

/// Where the copied week goes: this Mac's clipboard in the app, a recorder in tests (U-15).
protocol TextClipboard {
  /// False when the clipboard did not take the text. Not named `write`: the write check reads
  /// that as a file write (`scripts/check-vault-writes.mjs`).
  @MainActor func put(_ text: String) -> Bool
}

/// The general clipboard, for this Mac only: `.currentHostOnly` keeps the owner's hours off
/// Universal Clipboard and Handoff; `prepareForNewContents` drops what it held before.
struct SystemClipboard: TextClipboard {
  func put(_ text: String) -> Bool {
    let clipboard = NSPasteboard.general
    clipboard.prepareForNewContents(with: .currentHostOnly)
    return clipboard.setString(text, forType: .string)
  }
}

/// ⇧⌘C (U-15): builds the week's text when the command runs, writes it, and says what came of
/// it in the status bar's freshness place for `noticeDelay`, as the opener's notice does: a new
/// notice cancels the old one's clearing, and VoiceOver hears it (`LinkOpener.show`).
@MainActor @Observable
final class WeekCopier {
  /// `Week 1 copied, 34 lines`, or that it was not: counts only.
  private(set) var notice: String?
  @ObservationIgnored private(set) var clearing: Task<Void, Never>?
  @ObservationIgnored private let clipboard: any TextClipboard
  @ObservationIgnored private let noticeDelay: Duration
  @ObservationIgnored private let sleep: @Sendable (Duration) async -> Void

  static func production() -> WeekCopier {
    WeekCopier(
      clipboard: SystemClipboard(), noticeDelay: LinkOpener.noticeDelay,
      sleep: { try? await Task.sleep(for: $0) })
  }

  init(
    clipboard: any TextClipboard, noticeDelay: Duration,
    sleep: @escaping @Sendable (Duration) async -> Void
  ) {
    self.clipboard = clipboard
    self.noticeDelay = noticeDelay
    self.sleep = sleep
  }

  func copy(_ week: CopyWeek) {
    let text = WeekHoursText.text(
      week.screen, reads: week.reads, demo: week.demo, locale: week.locale)
    let number = week.screen.week.week
    show(
      clipboard.put(text)
        ? WeekHoursText.copied(number, lines: WeekHoursText.lineCount(text), week.locale)
        : WeekHoursText.notCopied(number, week.locale))
  }

  private func show(_ text: String) {
    clearing?.cancel()
    notice = text
    AccessibilityNotification.Announcement(text).post()
    let delay = noticeDelay
    let sleep = sleep
    clearing = Task { [weak self] in
      await sleep(delay)
      guard !Task.isCancelled else { return }
      self?.notice = nil
    }
  }
}

/// What ⇧⌘C copies: Time's shown week, built from the body's own screen on every update. Not
/// `Equatable`, unlike `HorizonsHome`: SwiftUI never takes a new week or a new import for the old
/// one, so the menu never runs an older week's action (plan C1).
struct CopyWeek {
  let screen: TimeWeekScreen
  let reads: [WeekHoursText.Read]
  let demo: Bool
  let locale: Locale
  let copier: WeekCopier

  @MainActor func callAsFunction() { copier.copy(self) }
}

extension FocusedValues {
  /// Set by Time only, so Edit ▸ Copy Week as Markdown is off on every other screen.
  @Entry var copyWeek: CopyWeek?
}

/// Edit ▸ Copy Week as Markdown, ⇧⌘C, after the clipboard's own items (U-15). WR-3 takes the key
/// over with its sheet, and the item then gets its ellipsis (decision 4).
struct CopyWeekCommands: Commands {
  @FocusedValue(\.copyWeek) private var copyWeek

  var body: some Commands {
    CommandGroup(after: .pasteboard) {
      Button("Copy Week as Markdown") { copyWeek?() }
        .keyboardShortcut("c", modifiers: [.shift, .command])
        .disabled(copyWeek == nil)
    }
  }
}
