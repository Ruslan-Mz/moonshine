import Foundation
import MoonShineCore
import Synchronization
import Testing

@testable import MoonShineMac

/// U-15: ⇧⌘C's copier. A recorder stands in for the clipboard, so no test writes the Mac's own
/// (CLAUDE.md rule 5); the weeks are `WeekHoursTextTests`' invented ones.
@MainActor @Suite struct WeekCopierTests {
  final class Clipboard: TextClipboard {
    var written: [String] = []
    var accepts = true

    func put(_ text: String) -> Bool {
      written.append(text)
      return accepts
    }
  }

  let clipboard = Clipboard()
  let sleeper = LinkOpenerTests.ManualSleep()

  func copier() -> WeekCopier {
    let sleeper = sleeper
    return WeekCopier(
      clipboard: clipboard, noticeDelay: .seconds(5), sleep: { await sleeper.sleep($0) })
  }

  func action(_ screen: TimeWeekScreen, _ copier: WeekCopier) -> CopyWeek {
    CopyWeek(screen: screen, reads: [], demo: false, locale: WeekHoursTextTests.en, copier: copier)
  }

  @Test func buildingTheActionWritesNothingAndRunningItWritesTheTextOnce() throws {
    let screen = try WeekHoursTextTests.screen(try WeekHoursTextTests.fullEntries())
    let copier = copier()
    let copy = action(screen, copier)
    #expect(clipboard.written.isEmpty)
    #expect(copier.notice == nil)
    copy()
    let text = WeekHoursText.text(screen, reads: [], demo: false, locale: WeekHoursTextTests.en)
    #expect(clipboard.written == [text])
    #expect(copier.notice == "Week 41 copied, 31 lines")
  }

  @Test func aRefusedWriteSaysSo() throws {
    let copier = copier()
    clipboard.accepts = false
    action(try WeekHoursTextTests.screen([]), copier)()
    #expect(clipboard.written.count == 1)
    #expect(copier.notice == "Week 41 was not copied — press ⇧⌘C again")
  }

  /// Plan C1: an action built after a step and a new read copies that week and its numbers.
  @Test func anActionCopiesTheWeekItWasBuiltFrom() throws {
    let copier = copier()
    let violin = WeekHoursTextTests.violin
    let before = try WeekHoursTextTests.screen([
      try WeekHoursTextTests.clocked(.line(violin.id), 10, 5, (7, 0), (8, 10), activity: "Scales")
    ])
    action(before, copier)()
    let after = try WeekHoursTextTests.screen(
      [
        try WeekHoursTextTests.clocked(
          .line(violin.id), 9, 28, (7, 0), (9, 0), activity: "Scales")
      ], week: ISOWeek(year: 2026, week: 40))
    action(after, copier)()
    #expect(clipboard.written.count == 2)
    #expect(clipboard.written[0].hasPrefix("## Week 41 · "))
    #expect(clipboard.written[0].contains("| 🎻 Violin | 1:10 |"))
    #expect(clipboard.written[1].hasPrefix("## Week 40 · "))
    #expect(clipboard.written[1].contains("| 🎻 Violin | 2:00 |"))
    #expect(copier.notice?.hasPrefix("Week 40 copied, ") == true)
  }

  @Test func theNoticeClearsAfterItsDelayAndANewOneCancelsTheOld() async throws {
    let copier = copier()
    let screen = try WeekHoursTextTests.screen([])
    action(screen, copier)()
    #expect(copier.notice == "Week 41 copied, 4 lines")
    let first = copier.clearing
    try #require(await sleeper.waitFor(1))
    clipboard.accepts = false
    action(screen, copier)()
    #expect(copier.notice == "Week 41 was not copied — press ⇧⌘C again")
    let second = copier.clearing
    try #require(await sleeper.waitFor(2))
    sleeper.release(0)
    await first?.value
    #expect(copier.notice == "Week 41 was not copied — press ⇧⌘C again")
    sleeper.release(1)
    await second?.value
    #expect(copier.notice == nil)
    #expect(sleeper.delays.withLock { $0 } == [.seconds(5), .seconds(5)])
  }
}
