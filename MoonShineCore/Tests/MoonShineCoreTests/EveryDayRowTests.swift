import Foundation
import Testing

@testable import MoonShineCore

/// The chosen rows of `Every day` and the one Sleep rule (U-19b). Invented data only.
@Suite struct EveryDayRowTests {
  private func problem(
    _ kind: EveryDayRow.Kind, name: String? = nil, earlier: [String] = [],
    line: TimeSubject? = nil, order: Int = 0
  ) -> EveryDayRowProblem? {
    do throws(EveryDayRowProblem) {
      _ = try EveryDayRow.validated(
        kind: kind, name: name, earlierNames: earlier, line: line, order: order)
      return nil
    } catch {
      return error
    }
  }

  @Test func aTimeHasNoNameAndAnEntrysRowHasBoth() {
    for kind in [EveryDayRow.Kind.wokeUp, .wentToBed] {
      #expect(problem(kind) == nil)
      #expect(problem(kind, name: "Dawn") == .nameOnTime)
      #expect(problem(kind, earlier: ["Dawn"]) == .nameOnTime)
      #expect(problem(kind, line: .unmapped) == .lineOnTime)
    }
    for kind in [EveryDayRow.Kind.gotUp, .activity] {
      #expect(problem(kind, name: "Whittling", line: .unmapped) == nil)
      #expect(problem(kind, line: .unmapped) == .nameInvalid)
      #expect(problem(kind, name: "a\nb", line: .unmapped) == .nameInvalid)
      #expect(problem(kind, name: "Whittling") == .lineInvalid)
      #expect(problem(kind, name: "Whittling", line: .lifeOps(nil)) == .lineInvalid)
    }
    #expect(problem(.gotUp, name: "New", earlier: ["Old"], line: .unmapped) == nil)
    #expect(problem(.gotUp, name: "New", earlier: [" "], line: .unmapped) == .nameInvalid)
    #expect(problem(.activity, name: "New", earlier: ["Old"], line: .unmapped) == .activityRenamed)
    #expect(problem(.wokeUp, order: -1) == .orderOutOfRange)
    #expect(problem(.wokeUp, order: EveryDayRow.maxOrder + 1) == .orderOutOfRange)
  }

  @Test func aRowSwitchedOffAndOnKeepsItsNameAndLine() throws {
    let row = try EveryDayRow.validated(kind: .gotUp, name: " Slow start ", line: .lifeOps(.food))
    #expect(row.name == "Slow start")
    let off = try row.with(isOn: false)
    #expect(!off.isOn && off.name == row.name && off.line == row.line && off.id == row.id)
    #expect(try off.with(isOn: true) == row)
    #expect(try row.with(line: .unmapped, order: 4).order == 4)
    #expect(try row.with(line: .unmapped).line == .unmapped)
  }

  @Test func aNewNameKeepsTheEarlierOnes() throws {
    let first = try EveryDayRow.validated(kind: .gotUp, name: "One", line: .unmapped)
    let third = try first.renamed("Two").renamed("Three")
    #expect(third.name == "Three" && third.earlierNames == ["One", "Two"])
    #expect(third.finds("one") && third.finds("TWO ") && third.finds("three"))
    #expect(!third.finds("Four") && !third.finds(nil))
    // Back to an earlier name, and the same name in another case, leave no name twice.
    #expect(try third.renamed("One").earlierNames == ["Two", "Three"])
    #expect(try first.renamed("ONE").earlierNames.isEmpty)
    let activity = try EveryDayRow.validated(kind: .activity, name: "One", line: .unmapped)
    #expect(throws: EveryDayRowProblem.activityRenamed) { try activity.renamed("Two") }
  }

  @Test func onlyAReadThatFoundNoneOffersToChoose() throws {
    let row = try EveryDayRow.validated(kind: .wokeUp)
    #expect(EveryDayChoice.read(EveryDayRows(rows: [])).offersChoosing)
    #expect(!EveryDayChoice.read(EveryDayRows(rows: [], unreadable: 1)).offersChoosing)
    #expect(!EveryDayChoice.read(EveryDayRows(rows: [row])).offersChoosing)
    // Switched off is chosen too.
    let off = try row.with(isOn: false)
    #expect(!EveryDayChoice.read(EveryDayRows(rows: [off])).offersChoosing)
    #expect(!EveryDayChoice.failed.offersChoosing && !EveryDayChoice.notRead.offersChoosing)
  }

  // MARK: - The Sleep rule

  private let bed = Date(timeIntervalSince1970: 1_930_430_400)
  private func phone(_ from: Int, _ to: Int) -> DateInterval {
    DateInterval(start: bed + Double(from * 60), end: bed + Double(to * 60))
  }

  @Test func aNightIsKeptUpToFourteenHours() {
    let fourteen = bed + 14 * 3_600
    #expect(
      SleepNight.judge(from: bed, to: fourteen, phone: [])
        == .kept(DateInterval(start: bed, end: fourteen)))
    #expect(SleepNight.judge(from: bed, to: fourteen + 60, phone: []) == .tooLong(minutes: 841))
    #expect(SleepNight.judge(from: bed, to: bed, phone: []) == .wakingNotAfterBed)
  }

  @Test func thePhonesSleepOverHalfOfItLeavesNone() {
    let end = bed + 400 * 60
    let kept = SleepNight.Outcome.kept(DateInterval(start: bed, end: end))
    #expect(SleepNight.judge(from: bed, to: end, phone: [phone(0, 199)]) == kept)
    #expect(
      SleepNight.judge(from: bed, to: end, phone: [phone(-30, 200)]) == .phoneHas(phone(-30, 200)))
    #expect(
      SleepNight.judge(from: bed, to: end, phone: [phone(250, 380), phone(10, 110)])
        == .phoneHas(phone(10, 380)))
    // The same minutes twice are counted once, and a nap elsewhere not at all.
    #expect(
      SleepNight.judge(from: bed, to: end, phone: [phone(0, 150), phone(0, 150)]) == kept)
    #expect(SleepNight.judge(from: bed, to: end, phone: [phone(600, 1_000)]) == kept)
  }
}
