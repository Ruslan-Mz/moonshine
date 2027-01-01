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
  - LT1b's "One text spans two days" gets the night's exception, and in the night of a named day D is the night row's day, deleted or not (elsewhere the first clock among the rows kept, as before);
  - LT4a's offered half applies to the first clock only;
  - #144's "no entry here yet" points to WD;
  - the WD-2 entry.

**Class: risky:** the assistant's reading (CLAUDE.md rule 2). Reviewed `deep` (decisions 3: the brief's `standard` was a slip); the owner merges. **This is the last slice about the night** (decisions 4): a Medium or Low the review still finds at its edges is fixed here if it is a few lines, else written down for LT4b-2's live check; only a High opens more.

**Size.** The factor at `732af17`, as `node scripts/method/slices.mjs` printed it, is 1.49: the median of WD 1.61, U-17 0.94, P2-LT3d-2 1.03, P2-HZ2 1.49 and P2-LT3d-1 1.49. The plan was ~45 raw, ≈ 67 factored.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 91  | 115   | 24      |
| round-1           | 106 | 130   | 24      |
| round-1 decisions | 112 | 141   | 29      |

`first`: 91 net, 2.02 × the estimate of 45, well under the risky limit.

- `TextReading.swift` +80 −22: `Night` and `night(…)`, `firstSaid` out of `textPart`, `first` and D from the night, the offered half in `Values`, and the doc comments.
- `TextReadingChain.swift` +35 −2: the first segment's day, `anchor`, the fact on the moved row or the first after it, and the offered half recorded.
- **Why it grew:** the plan counted ~20 and ~25. The judged clock (typed, settled or offered), the anchor through `placeSpoken`, and the fact's two places each took about twice what was guessed, and the doc comments about 20.
- **Not counted:** `TextReadingTests` +206, the spec +9 −3.

`round-1`: 106 net, +15 for round 1's author fixes.

- `TextReading.swift` +24 −15: a deleted row's typed time dropped, the typed start read first, `Night.start` optional and `waiting`.
- `TextReadingChain.swift` +14 −8: `segmentDay` switched at the night's row, the fact by the row's day and `waiting`, the anchor optional, and `resolve`'s fallback on the night's day.
- Tests +214; the spec +2 −2; `design/screens/log-by-text.md` +3 −1.

`round-1 decisions`: 112 net, +6 for the owner's decision (`Claude outputs/next/pr147-round1.md`).

- `Night.follows`, the day the text puts the night on.
- `follow(…)`: after the night's row, whatever was done to it, the chain goes on from its spoken span and day.
- The fact after it, on the text's day.
- Tests +36; the spec +1 −2.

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

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 8      | 5   | 1     |

Round 1 (headless, `deep`, at `fc8fa78`): 30 findings were reported, 13 after merging. All 8 Medium were confirmed by running them, and the 5 Low are unverified. Core passed 1,284 of 1,284 in a `git archive` export.

**The author's findings, fixed in the `round-1` head** (decisions 4: each was a few lines). Red means the test failed against `fc8fa78`'s two files; the rest were shown red with their rule broken by hand. Core: 1,293 of 1,293.

- **Medium:** a row corrected, then deleted, moved the rows after it by 24 hours, since its typed time still judged the night.
  - A deleted row's typed time goes with it.
  - `correctedThenDeletedLeavesTheRest`, red with 2 issues.
- **Medium:** a start typed over one code could not read was ignored.
  - The typed start is read first.
  - `aTypedStartOverAnUnreadStartJudgesTheNight`, red with 2 issues.
- **Medium:** in an hour the spring clock change skips, the night was dropped and the row went to the named day, where `main` blocked it.
  - The night holds with no start. The row blocks (`clockNotOnDay`), and `resolve`'s fallback uses the night's day.
  - `aSkippedHourBlocksAndTheNightHolds` (Europe/Berlin, 28 March 2027), red with 2 issues.
- **Medium:** a row said before the night's row moved to the morning.
  - `segmentDay` switches when the loop reaches the night's row.
  - `aRowSaidBeforeTheNightStaysOnTheNamedDay`, red with 2 issues.
- **Medium:** the fact was lost for any time problem, and kept on a row pinned to another day.
  - It now stands when the row stands on the morning, unless the night's own clock waits for a pick.
  - `theFactFollowsTheRowsDay`, red with 3 issues.
- **Medium, the spec `:200`:** "its row deleted or not" now holds only in the night, here and in the WD-2 entry.
- **Medium:** no test held the anchor at the spoken end.
  - `theRowsAfterGoOnFromTheSpokenEnd` is red with 2 issues with the anchor at the start.
- **Low:** only an activity takes the fact after a delete. The spec says so.
- **Low:** the fact after a delete's three conditions.
  - `theFactAfterADeleteGoesOnce` is red with 1 issue with `factDue = false` removed, and with 1 issue with `factDue = true` after any delete, on its own run.
- **Low:** a time typed over a waiting row, and a waiting end.
  - `aWaitingRowTypedOrWithAWaitingEnd` is red with 2 issues with the typed time not ending the wait and the offered end dropped.
- **Low:** the night judged on an end alone.
  - `theNightIsJudgedOnAnEndAlone` is red with 1 issue with end-only rows left out.
- **Low, the design:** `log-by-text.md` keeps `nightAfterDay` through a change, and says where it stands.
- **The PR text's question:** the line on the brief's times is reworded. The tests' times are their own.

**The owner's finding** (`Claude outputs/next/pr147-owner-findings.md`), decided in `Claude outputs/next/pr147-round1.md` (architect for the owner, 2027-01-01) and applied in the `round-1 decisions` head:

- **`docs/specs/phase-2-plan.md:322`, fix: option 1.** The rows after the night's row stay where the text puts them, whatever the owner does to that row.
  - The anchor is always its spoken span, and the limit counts from its spoken day. The cases of a deleted row and a row without a span are now this one rule.
  - When the row does not say the move (typed off the morning, deleted, or waiting), the first activity after it on the morning does.
  - The review's two cases are `correctingTheNightsRowLeavesTheRowsAfter`, red with 5 issues against the `round-1` head (`a823eff`).
- **Core:** 1,294 of 1,294.
- **No round 2:** no High.
- **For the architect:** `Claude outputs/next/pr147-fix.diff`, from the reviewed head `fc8fa78` to `d0117a9`, with no merge in it.

## Main brought in

`60d58af` merges origin/main (#146, P2-LT4b-1) after the fix diff was written. It is not part of this PR's change. Two conflicts, both sides kept:

- `design/screens/log-by-text.md`: `main`'s paragraph, then this PR's;
- `docs/specs/phase-2-plan.md`: `main`'s line, which already has "(WD, below)".

`TextReading.swift` merged without a conflict: #146 added `confirms(_:)`. The resolution is in `Claude outputs/next/pr147-merge.diff`. Core: 1,296 of 1,296.

## Method log

| Column          | Value                                                                                                                                                                                             |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2027-01-01                                                                                                                                                                                        |
| Agent           | Claude Code (Opus 5.5); plan-critic once                                                                                                                                                          |
| Prompts         | 3 (the message that gave WD-2 and TD's decisions; the plan's approval; round 1's decision)                                                                                                        |
| Δ lines         | +141 −29 production (112 net) at `round-1 decisions`; tests +456; docs +11 −4 besides this file                                                                                                   |
| Accepted as-is  | no: round 1's findings, all fixed or decided                                                                                                                                                      |
| Review findings | round 1 deep: 8 Medium, 5 Low (1 owner: fix)                                                                                                                                                      |
| Owner time      | n/a                                                                                                                                                                                               |
| Wall time       | n/a                                                                                                                                                                                               |
| Tokens / cost   | the plan's critic 143,861; the session's cost n/a                                                                                                                                                 |
| Notes           | 2027-01-01. TD's plan (`Claude outputs/next/td-plan.md` revision 3, with `td-decisions.md`) waits for this merge. TD's critic (300,683) and its code inventory (216,768) go in TD-1's slice file. |
