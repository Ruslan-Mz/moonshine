import Foundation

/// Why nothing of the text is stored, whatever its rows say: a kind, never a word of the text or
/// the reply (spec LT1; plan revision 2 §4.5).
public enum TextReadingProblem: Hashable, Sendable {
  case extraction(ExtractionProblem)
  /// aTimeLogger's mapping file is there and does not read: fail closed (spec § Precedence, "Mapping").
  case mappingUnreadable
  /// The lines could not be read: never "no lines" (A4).
  case linesUnreadable
  /// The text names a day code cannot read (owner, 2026-12-22).
  case dayUnread
  /// Every row deleted, or none with time: nothing is stored and nothing is wrong.
  case nothingToStore
  /// A rule of `LogEntries` the reading does not check itself (more than its 200 entries and
  /// boundaries, which split rows and Sleep can reach); nothing is stored.
  case list(LogEntriesProblem)
}

/// Why one row blocks the list until the owner corrects it.
public enum TextRowProblem: Hashable, Sendable {
  /// A span that is not the owner's words, or only inside a word (ADR-0013).
  case spanNotInText
  /// Nothing read the value, or the model's was out of range (A9).
  case valueUnread
  /// Code and the model read the span differently: the owner picks one of the two (Q20), with
  /// `TextReading.settle`. Code's clock is offered as its half nearest the model's (LT4a, C1).
  case valuesDisagree(field: TextValueField, code: TextValueChoice, model: TextValueChoice)
  /// A clock time the zone's clock skips, or none near the chain.
  case clockNotOnDay
  case boundaryWithoutTime
  /// A wake or bed word outside code's table (owner, PR #117 round 1).
  case boundaryWordUnread
  /// The word says the other boundary: a bed at «проснулся».
  case boundaryWordMismatch
  case noTime
  case zero
  case endBeforeStart
  case overADay
  case endsAfterNextMorning
  /// An end or a boundary after now, or a row on a day after today.
  case endsAfterNow
  /// Two or three candidates: the owner picks one, or Not mapped (owner, 2026-12-22).
  case subjectAmbiguous
  /// A line the workspace no longer lists.
  case unknownLine
  case nameNotStorable
  /// Any other way `TimeEntry` refuses the row: a kind, one to one.
  case entry(TimeEntryProblem)
  case boundary(DayBoundaryProblem)

  static func of(_ refusal: TypedTime.Refusal) -> TextRowProblem {
    switch refusal {
    case .incomplete: .noTime
    case .zero: .zero
    case .unreadable: .valueUnread
    case .endBeforeStart: .endBeforeStart
    case .overADay: .overADay
    }
  }

  static func of(_ problem: TypedTime.SpanProblem) -> TextRowProblem {
    switch problem {
    case .unreadable: .clockNotOnDay
    case .endsAfterNextMorning: .endsAfterNextMorning
    // A start after the day with an end before it: a chained row after midnight (LT2c-3).
    case .endBeforeStart: .endBeforeStart
    }
  }

  static func of(_ problem: TimeEntryProblem) -> TextRowProblem {
    problem == .activityInvalid ? .nameNotStorable : .entry(problem)
  }
}

/// Which value of a row was read two ways (LT4a).
public enum TextValueField: Hashable, Sendable {
  case start, end, duration, at
}

/// One reading of a value: an exact clock time, or minutes.
public enum TextValueChoice: Hashable, Sendable, Redacted {
  case clock(ClockTime)
  case minutes(Int)
}

/// What is said under a row that is stored as read: an assumption made visible (plan revision 2
/// §4.5).
public enum TextRowFact: Hashable, Sendable, Redacted {
  case spansOutOfOrder
  /// A value only the model read (Q19; spec § Rules, "The model never supplies a time").
  case modelRead
  /// The start is the previous row's end.
  case chained
  /// Minutes with no clock time before them: no clock times.
  case noAnchor
  /// The first clock time's half of the day was assumed (owner, PR #117 round 1).
  case halfAssumed
  /// The night of the named day, one before today, runs into the next morning: the first clock,
  /// before 06:00, is on the day after it (owner, PR #143 round 1).
  case nightAfterDay(LocalDay)
  case derivedSleep
  /// On the wake: no evening end and no bed, so no Sleep row.
  case sleepGapUnknown
  /// On the wake: more than 14 hours, so no Sleep row (owner, 2026-12-22).
  case sleepGapTooLong(minutes: Int)
  /// On the wake: the evening ends at or after it, so no Sleep row.
  case endAfterWake
  /// On a bed said before the evening's end: Sleep starts at the end; the bed is stored as said.
  case bedBeforeEnd
  /// On the wake: a «встал» beside it is no second boundary (owner, PR #117 round 1).
  case riseNotBoundary
  /// On a wake before the night's last, and the bed after it: no boundary (PR #120 round 1). A
  /// night is the stretches with one bed day: of S, else of the wake before, else the day before
  /// a wake before 18:00 and the wake's own day from 18:00 (round 2).
  case nightWaking
  /// On the bed and wake of a sleep that starts from 06:00 to before 18:00 and ends on that
  /// calendar day, said bed or not, one wake in the text or several: no boundaries (PR #120
  /// round 2).
  case daytimeSleep
  /// On a bed after the first with its bed day: no boundary; Sleep starts at the last bed (PR #120
  /// round 2).
  case laterBed
  case gap(minutes: Int)
  case overlap(minutes: Int)
  /// The largest overlap with a stored entry of the days in the context, by Add time's rule (LT4a).
  case overlapsStored(AddTimeOverlap)
  case splitsAtMidnight(before: Int, after: Int)
  case notMapped
  case ignoredByMapping
  case mappingLineMissing
  /// The line of the newest stored entry with that name (owner, 2026-12-22).
  case fromHistory
  /// The model's one candidate: stored on ⌘↩, marked (owner, 2026-12-22).
  case proposed
  /// A candidate that names no line or category.
  case proposalUnknown
  /// The model chose one of the owner's names for his words: its line, and `TextRow.activity` is
  /// that name until he keeps his words (question 40).
  case proposedName
  /// The model gave a name it was not sent, or one that gives no line any more: not used.
  case knownNameUnknown
  /// The owner corrected the value; `TimeEntry.edited` stays unset (decisions).
  case edited
}
