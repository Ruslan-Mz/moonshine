---
slice: R1-Yb
kind: product
class: plain
estimate: 470
factor: 1.15
at: 08b78bf5031ee682baab4542ff66055b51eefb9d
---

# R1-Yb — Year review: the inspector, cell selection, Avg / week · Q<n>, paused rows

The last of R1-Y's three PRs that the owner uses on his own vault at the end of December (`design/screens/year-review.md` draft-1; move note `Claude outputs/next/r1yb-move.md`; plan `Claude outputs/next/r1yb-plan.md` revision 2; decisions `Claude outputs/next/r1yb-decisions.md`). Built in `moonshine-fx` while `moonshine-dd` builds R1-Yc.

- **Core** (`Derived/` only, no new file):
  - `PeriodHours.detail(_:column:)`: a month cell's sides and workbook items, through Time's week detail over the month's days (A4, A7). `PeriodHours` now keeps the entries it reads.
  - `PeriodHours.perWeek(_:in:)`: a row's Avg / week over a range of whole columns, ÷ O7's data days. The quarterly hours of R1c are to call it.
  - `ReviewPeriod.lastEndedQuarter(of:today:)`: tied to the year shown (A2).
- **App** (`Week/`):
  - cell selection keyed by the row's kind, ↑↓←→ over the months with hours and Year, Budget and the averages, never into a band; the chosen cell scrolled into view; the accent outline on the selection fill (A1, A5, A9);
  - the inspector, sharing Quarter mode's shown state: a month cell's title, total, sources with the month's data days and Time's item list (now a shared `TimeItemsList`); a Year, Budget or average cell's twelve months with their states; nothing chosen, the year note as read, no body (Q2), through `NoteReadView`, now shared with the quarter inspector;
  - the Avg / week · Q<n> column and its footnote part, absent without an ended quarter with data days (A3);
  - paused rows in `paused` text, the emoji at 50 %;
  - `YearHoursCache.builds`, so the cache test counts builds (PR #102 round 2).
- **Docs**: `year-review.md` records R1-Yb's decisions and R1-Yd, and splits acceptance item 1 (the quarterly-review equality waits for R1c); `demo-data.md` moves Demo's year to R1-Yd; `quarterly-review.md` (⌘7 in Year mode), `time.md` (⌃⌘1 / ⌃⌘2 registered), `copy.md` (the side's Russian name as Time's inspector).

The size factor at `08b78bf`, as `node scripts/method/slices.mjs` prints it, is 1.15: the median of R1-Ya 1.61, R1b 1.03, U-6 0.97, R1a 1.15 and P2-X5 1.38. The plan estimated 470 raw (≈ 540). Demo's year (+165 raw) moved to R1-Yd (owner, 2026-12-16, Q1 (b)).

## Heads

| Head  | Net | Added | Removed |
| ----- | --- | ----- | ------- |
| first | 375 | 448   | 73      |

First head, against `main`: 375 net, 0.80 × the raw estimate of 470.

- Core: `Derived/TimeWeek.swift` +31 −1, `Derived/PeriodReview.swift` +7.
- App: `Week/YearReviewView.swift` +211 −39, `Week/YearReviewScreen.swift` +141 −2, `Week/QuarterReviewView.swift` +38 −20, `Week/QuarterReviewScreen.swift` +11 −8, `Week/TimeWeekView.swift` +9 −3.
- Where it ran under: the month detail reuses `TimeWeek` over the month's days instead of new grouping code, and the year cell's month list reads the row's columns, with no Core addition.
- Not counted:
  - tests: Core `PeriodHoursDetailTests` (6, new; the `demo-data.md` § Year review table on an invented workbook), `YearReviewTests` (+1, the deferred `carried_to` case); app `YearReviewScreenTests` (+4, and the cache test's counter, and Demo's footnote with its Q3 part);
  - the String Catalog: 2 keys added, EN and RU, +32 lines;
  - the docs above.

## Method log

| Column          | Value                                                                           |
| --------------- | ------------------------------------------------------------------------------- |
| Date            | 2026-12-16                                                                      |
| Agent           | Claude Code (Opus 5.5); one subagent, `plan-critic`, on the plan                |
| Prompts         | 3: the move note (it waited for #102), "PR 102 closed", the plan's decisions    |
| Δ lines         | +448 −73 production (375 net); tests +437 −3; String Catalog +32 (2 keys); docs |
| Accepted as-is  | n/a until the review                                                            |
| Review findings | n/a until the review                                                            |
| Owner time      | n/a                                                                             |
| Wall time       | n/a                                                                             |
| Tokens / cost   | plan-critic 210,844 tokens; session n/a                                         |
| Notes           | See below.                                                                      |

Notes:

- **The re-check** after R1-Ya found that Demo's year changes four README screenshots (Today's artifact column, Line detail's parent and hours chart, Week's and Lines' Japanese cell), so C2 (b) could not hold. The owner moved Demo's year to R1-Yd (Q1 (b)).
- **The plan critic** ran once on revision 1: "needs the owner", two owner items and ten author findings. Revision 2 took all ten. The owner decided Q1 (b), Q2 (a) and one shared inspector state.
- **Red first.** The first run against stubs did not compile (a stored `lines` collided with the `Lines` total). The next caught `minutesOutOfRange` in two tests, whose entries held more than a day's 1440 minutes, and the third failed on 12 assertions in 6 tests. Then green: 626 Core tests in 55 suites.
- **CI's first run** failed `swift` and `core-linux`: Swift 6.3, CI's pinned compiler, could not type-check one `#expect` of the new Core test in time, which the newer local toolchain did. The expression was split in two; no production line changed.
- **The String Catalog** keys were added by a script in the session scratchpad, which first checked that the file round-trips byte for byte and that its keys are sorted.
