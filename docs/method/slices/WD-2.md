---
slice: WD-2
kind: product
class: risky
estimate: 45
factor: 1.49
at: 732af17f9243412ac011bf739f7981d18e94aac3
---

# WD-2 — The night's edges

What round 2 of #143 left (`docs/method/slices/WD.md` § Review), from the architect's brief of 2027-01-01 (`Claude outputs/next/wd2-start.md`). It follows plan `Claude outputs/next/wd2-plan.md` revision 2, with the decisions of the same day (`Claude outputs/next/wd2-decisions.md`).

The rule, from the brief: where the text stands in time comes from what the text says, and a row that is corrected or deleted changes itself alone.

- **The night holds** (`TextReading.Walk.night`) when the first item that says a clock, deleted or not, is an activity whose part (its own or the text's) is the night, on a named day before today.
  - The hour is judged on the start the owner typed, else on the clock the part settled, or on the half it offers while he has not picked.
  - Before 06:00 the row stands on the next day. D stays the named day. The chain's first `segmentDay` is the day the row stands on, so the 04:00 limit counts from there.
- **A corrected time** of that row follows the same rule: a typed start before 06:00 is on the next day with `nightAfterDay`, and a later one on the named day without it.
- **The row deleted, or with no span of its own** (minutes, empty, a refused time):
  - the rows after it stay where they stood, from its spoken end, else its start (`anchor`);
  - it is still `first`, so no later row is resolved afresh;
  - a row with no span keeps `nightAfterDay`, and when it is deleted, the first row after it on the morning takes it (decisions 1).
- **While its start waits for a pick,** the night is judged on the half the part offers, and the row says nothing until it is picked. Picking the other half ends the night (decisions 2).
- **Outside the night** the chain is as before, and `first` is today's.
- **The spec:**
  - LT1b's "One text spans two days" gets the night's exception, and D is the day of the first clock said, its row deleted or not;
  - LT4a's offered half applies to the first clock only;
  - #144's "no entry here yet" points to WD;
  - the WD-2 entry.

**Class: risky:** the assistant's reading (CLAUDE.md rule 2). Reviewed `deep` (decisions 3: the brief's `standard` was a slip); the owner merges. **This is the last slice about the night** (decisions 4): a Medium or Low the review still finds at its edges is fixed here if it is a few lines, else written down for LT4b-2's live check; only a High opens more.

**Size.** The factor at `732af17`, as `node scripts/method/slices.mjs` printed it, is 1.49: the median of WD 1.61, U-17 0.94, P2-LT3d-2 1.03, P2-HZ2 1.49 and P2-LT3d-1 1.49. The plan was ~45 raw, ≈ 67 factored.

## Heads

| Head  | Net | Added | Removed |
| ----- | --- | ----- | ------- |
| first | 91  | 115   | 24      |

`first`: 91 net, 2.02 × the estimate of 45, well under the risky limit.

- `TextReading.swift` +80 −22: `Night` and `night(…)`, `firstSaid` out of `textPart`, `first` and D from the night, the offered half in `Values`, and the doc comments.
- `TextReadingChain.swift` +35 −2: the first segment's day, `anchor`, the fact on the moved row or the first after it, and the offered half recorded.
- **Why it grew:** the plan counted ~20 and ~25. The judged clock (typed, settled or offered), the anchor through `placeSpoken`, and the fact's two places each took about twice what was guessed, and the doc comments about 20.
- **Not counted:** `TextReadingTests` +206, the spec +9 −3.

## Tests first

- **The red run:** the new tests against `main`'s two files (`732af17`), kept in the session scratchpad. 10 tests failed with 26 issues, all on assertions:
  - `correctingTheMovedRowKeepsTheNight` 3;
  - `correctingARowSpokenBeforeMidnightIntoTheNight` 2;
  - `aMovedNightMayEndAfterFour` 2;
  - `aWholeDayToldFromItsSmallHours` 4;
  - `deletingTheMovedRowLeavesTheRest` 4 (two cases);
  - `aMovedRowWithoutASpanLeavesTheRest` 6 (three cases);
  - `aMovedRowWithNoEndAnchorsAtItsStart` 1;
  - `whileTheStartWaitsTheRowsStayOnTheMorning` 2;
  - `theNightIsJudgedOnTheClockThePartSettled` 1;
  - `theNightEndsAtSix` 1 (its 05:30 half, by the 04:00 limit).
- **Green on `main`, as the plan marked them:** the `23:40-00:20` half of `correctingTheMovedRowKeepsTheNight`, the 06:00 half of `theNightEndsAtSix`, `deletingARowThatWaitsForAPickKeepsTheHalfAssumed` and `anEveningWithNoNightKeepsItsChain`. In one run with four rules broken by hand they failed with 8 issues:
  - a typed day taken as the morning for every hour: 3;
  - `< 6` as `<= 6`: 2;
  - `said` made `first` with no night: 1;
  - the anchor applied outside the night: 2.
  - `deletingTheFirstRowGivesThePartToNoOther` also failed, 1 issue, under the last break.
- **Then green:** 1,284 of 1,284 Core tests. `swift format lint --strict` is clean, and the three Swift files are the formatter's output.

## Method log

| Column          | Value                                                                                                                                                                                             |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2027-01-01                                                                                                                                                                                        |
| Agent           | Claude Code (Opus 5.5); plan-critic once                                                                                                                                                          |
| Prompts         | 2 (the message that gave WD-2 and TD's decisions; the plan's approval)                                                                                                                            |
| Δ lines         | +115 −24 production (91 net); tests +206; docs +9 −3 besides this file                                                                                                                            |
| Accepted as-is  | n/a                                                                                                                                                                                               |
| Review findings | n/a                                                                                                                                                                                               |
| Owner time      | n/a                                                                                                                                                                                               |
| Wall time       | n/a                                                                                                                                                                                               |
| Tokens / cost   | the plan's critic 143,861; the session's cost n/a                                                                                                                                                 |
| Notes           | 2027-01-01. TD's plan (`Claude outputs/next/td-plan.md` revision 3, with `td-decisions.md`) waits for this merge. TD's critic (300,683) and its code inventory (216,768) go in TD-1's slice file. |
