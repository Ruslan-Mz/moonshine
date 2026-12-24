---
slice: P2-LT1b
kind: product
class: risky
estimate: 590
factor: 1.23
at: 597be31015d12d95ba001946ae37f00efb0cf347
---

# P2-LT1b — Log by text: the chain, subjects and checks

The second of LT1's two PRs (`docs/specs/phase-2-plan.md`, LT1). It follows plan `Claude outputs/next/lt1-plan.md` revision 2 §4, with the changes in `Claude outputs/next/p2-lt1b-plan.md`: PR #117's round-1 decisions and what the branch point showed. It is Core only and builds on LT1a. It reads the model's reply against the owner's text into one or two days of rows, keeps the owner's corrections as state, and gives the `LogEntries` command when nothing blocks. Nothing calls it yet: LT3 adds the model call, LT4 the window.

- **The move, a commit of its own with no change in behaviour.** `AddTimeDraft`'s span resolution becomes `TypedTime.span(_:on:ghost:in:)`, with its own `SpanProblem`. LT2c's tests pass unchanged. `TypedTime.validated(range:…)` and `validated(after:)` are `parse`'s own bounds, and Log by text builds every time through them.
- **The day.** D is the day of the first clock time. An open first clock time, with no marker or part of the day, takes the latest instant not after now among both halves. When the text names a day, it takes the later half on that day not after now. Either way the row says the half was assumed (owner, PR #117 round 1).
- **The chain.** Every start is the instant nearest the chain's end, forward only across a wake. An open end is the first half after the start. Minutes chain after a clock time, and any time is built through `TypedTime`'s rules.
- **Sleep, wake and bed.** A wake or a bed is checked against its word, and «встал» beside «проснулся» is no second boundary (PR #117 round 1). The Sleep row is derived from the later of the evening's end and a spoken bed to the wake, at most 14 hours. A fact on the wake says why there is none.
- **Subjects.** In order: the owner's pick, then `ActivityLines` (the phone app's mapping, then history, which now counts dictated entries while completions stay typed-only), then a line's or category's own name, then the model's candidates (one is stored with a mark, two or three block). Otherwise Not mapped.
- **`recheck`.** Deleted rows, a pinned day, an edited time and a picked subject apply after the reading. Ids are made once and never change.

**Size.** The factor at `597be31`, as `node scripts/method/slices.mjs` prints it, is 1.23: the median of P2-LT1a 1.93, P2-LT2c-1 1.42, U-8 0.72, P2-ATb 1.01 and BK 1.23. The plan was ~535 raw (revision 2); #117's round 1 added the boundary word, the rise rule and the open first clock time, which made it ~590 × 1.23 ≈ 726.

**Class: risky**: the assistant, and it reads the model's reply, data from outside the repository. Reviewed `deep`; the owner merges.

## Heads

| Head              | Net  | Added | Removed |
| ----------------- | ---- | ----- | ------- |
| first             | 882  | 945   | 63      |
| round-1           | 917  | 983   | 66      |
| round-1 decisions | 991  | 1059  | 68      |
| round-2 decisions | 1008 | 1076  | 68      |

First head, against `main`: 882 net, 1.49 × the raw estimate of 590. That is over the factored ~726 and under the risky limit (~1050).

- `Services/TextReadingChain.swift` 413 (planned with the reading at 270): reading the values, the chain, the spoken and edited times, Sleep, the rows and the boundaries.
- `Services/TextReading.swift` 236: the public types, the reading's state and the day, D.
- `Services/TextReadingChecks.swift` 107 (planned 60): every problem and fact, each documented.
- `Services/TextReadingSubjects.swift` 102 (planned 90).
- #115's code: `TypedTime.swift` +69 −7 and `AddTimeDraft.swift` +3 −51 (the move and the factory), `ActivityLines.swift` +8 −5 (history counts dictated entries). LT1a's `SpokenReaders.swift` +7 (`isRise`).
- Not counted: tests (one new file, 30 test functions) and documents. No String Catalog change.

The `round-1` head, with round 1's author fixes, is 917 net, 1.55 × the estimate. `main` was brought in before round 1 (`e91e531`, #118), which did not change the count.

- `TextReading.swift` +24 −9: a «встал» is dropped only beside a kept «проснулся» whose word is in the text and the table; the first clock time is chosen among the rows the owner kept; `Redacted` on the internal types.
- `TextReadingChain.swift` +17 −7: a lone rise word derives Sleep; with no chain end, a clock is placed on D; a pick or a pin is marked `edited`; the Sleep pick is checked against the lines; every row deleted is `nothingToStore`.
- `TextReadingChecks.swift`, `TextReadingSubjects.swift` and `ActivityLines.swift` (docs): +17 −7.

The `round-1 decisions` head, with the owner's decisions of round 1 (`Claude outputs/next/pr120-round1.md`), is 991 net, 1.68 × the estimate, still under the risky limit. The decisions added +133 −59 (`git diff --numstat 28bbc4d 2d79be5 -- MoonShineCore/Sources`; net 74 = 991 − 917):

- O3: the Sleep row's own time is no longer edited (−10).
- O4: a wake's or bed's time is corrected as one exact clock time, before D is chosen (about +15; `TypedTime.clock` became internal).
- O5: each wake ends a stretch with its own Sleep row and ids; boundaries are decided at the end (daytime sleep, one night per bed day, night wakings); a «встал» is dropped only with no bed since the «проснулся» (about +70, under the 80-line stop the decisions set).
- O2 changes tests only: the example text is the architect's invented one.

The `round-2 decisions` head, with the owner's decisions of round 2 (`Claude outputs/next/pr120-round2.md`) and round 2's doc-only Lows, is 1008 net, 1.71 × the estimate, under the risky limit. The round added +52 −35 to `MoonShineCore/Sources` (`git diff --numstat c3804b1 -- MoonShineCore/Sources`; net 17 = 1008 − 991), of which 30 added and 21 removed lines are code and the rest doc comments: at the decisions' stop of about 50, not past it.

- R1 and R2: a daytime sleep is judged with one wake in the text too, and from the stretch's start, else the wake before it, from 06:00 to before 18:00, waking on the same calendar day, whether a bed was said or not.
- A: every stretch has a bed day (of its start, else the wake before, else from its own wake), and stretches are one night only when the bed days are equal.
- B: of the beds left with one bed day only the first is a boundary; the others carry the new fact `laterBed`.
- C: `riseNotBoundary` marks the wake the dropped «встал» follows, with a time or without.
- The Low at `:317`: a later stretch with no start says `sleepGapUnknown`.
- R3: the owner squash-merges the PR, so the branch's commits, four of which hold round 1's old example text, do not reach `main`'s history (PR #120 round 2). This PR was squash-merged for that reason.

## Review

| Round | Mode     | High | Medium | Low | Owner |
| ----- | -------- | ---- | ------ | --- | ----- |
| 1     | deep     | 2    | 9      | 8   | 5     |
| 2     | standard | 0    | 5      | 7   | 3     |

Round 1, headless, on `e91e531`: 33 found, 19 after merging duplicates, with 0 refuted. One High was confirmed and one was plausible but not reproduced; all 9 Medium were confirmed; the 8 Low were unverified. That is 2.2 confirmed per 100 production lines at the first head (19 / 882).

- Mutation probes found three tests that could not fail: the delete guard, the phone mapping before a candidate, and the privacy check. Each now has a test that fails when the code it covers is broken.
- The owner's five are in `Claude outputs/next/pr120-owner-findings.md`: rule 4, whether the brief's text is invented, editing Sleep, correcting a boundary's time, and a night waking.

Round 2, headless, `standard`, on `c3804b1` (the changes since round 1 and the merge's conflict resolution): 20 found, 12 after merging duplicates, with 0 refuted. All 5 Medium were confirmed; the 7 Low were unverified, except one lowered from Medium. Three gaps are in O5's night logic: a stretch with no start merging the next night, two beds before a waking, and `riseNotBoundary` on the wrong wake. The owner's three are in `Claude outputs/next/pr120-owner-findings-2.md`: a nap said alone, daytime judged from S, and the old text in the branch's history.

## Method log

| Column          | Value                                                                                         |
| --------------- | --------------------------------------------------------------------------------------------- |
| Date            | 2026-12-23                                                                                    |
| Agent           | Claude Code (Opus 5.5); no subagent (the plan's critic ran on revision 1, in P2-LT1a's notes) |
| Prompts         | 1: "#117 is merged … start LT1b"                                                              |
| Δ lines         | +945 −63 production (882 net); tests and documents beside them                                |
| Accepted as-is  | n/a                                                                                           |
| Review findings | n/a                                                                                           |
| Owner time      | n/a                                                                                           |
| Wall time       | n/a                                                                                           |
| Tokens / cost   | session n/a                                                                                   |
| Notes           | See below.                                                                                    |

Notes:

- **Not red first.** The reading and its tests were written together: 30 tests, of which 29 were green on the first run. The one red test was wrong, not the code: an open «в 6:30» after 14:00 is 18:30 that evening, and the test now says «в 06:30». This breaks CLAUDE.md rule 4 for this slice, and is recorded as it happened. The owner kept it as a one-time exception (PR #120 round 1, O1); the rule stands for the next slice.
- **Red first for O3, O4 and O5** (2026-12-23), as the decisions asked: 11 new tests, all 11 red on assertions against the code before the change (the two new facts added first as stubs, so nothing failed to compile). The first red run crashed partway: a red test indexed past the rows it got, so the row-shape checks became `#require`. Then all 51 of the suite were green on the first run after the code.
- **Red first for round 2** (2026-12-24): 8 new tests for R1, R2, A, B, C and the Low at `:317` (`laterBed` added first as a stub). 7 were red on assertions (22 issues) against the code before the change. The eighth, A's waking with no evening before it, was green already: it guards the text the proposed fix for A would have broken. Then all 59 of the suite were green on the first run after the code that compiled, and Core 971 tests passed. No round 3: round 2 had no High; the architect reads `Claude outputs/next/pr120-fix-2.diff` instead.
- **Choices the plan did not spell out**, named in the PR:
  - a subject of a line the workspace no longer lists blocks the row (`unknownLine`), as in the add-time window;
  - a pinned day moves only a row without clock times, and a row with clock times moves by its time;
  - a deleted row is skipped by the chain, so a deleted wake no longer starts the morning;
  - gap and overlap compare a row with the row before it as intervals, so «а до этого» is no overlap.
- **Green** at the first head: Core 930 tests in 74 suites. Lint, the Core import check, the vault-write check and the reference check are clean.
