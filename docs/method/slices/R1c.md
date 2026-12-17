---
slice: R1c
kind: product
class: plain
estimate: 405
factor: 1.15
at: 08b78bf5031ee682baab4542ff66055b51eefb9d
---

# R1c — Quarterly review: lines over the quarter, with hours

The last of the quarterly review's three PRs (`docs/ROADMAP.md` → R1; plan `Claude outputs/next/r1c-plan.md` revision 2; decisions `Claude outputs/next/r1c-decisions.md`). It builds section 2 of `design/screens/quarterly-review.md`, after R1a (#98), R1b (#103) and R1-Ya (#102).

- **Core** (`Derived/` only):
  - `Stats.counts(_:in:)` over a day range: a session on its first completion, a one-off on its own, as the weeks count them.
  - `PeriodReview.lines`: per line, in the setup's tiers:
    - each ISO week meeting the quarter, counted inside it, partial, known (from the Monday of the store's first known week) or future;
    - the quarter's sessions and tasks;
    - the days its sessions are known on (decision 2);
    - one fact: paused, no activity, quiet, or fewer sessions (decisions 1 and 3).
  - The last-activity and quiet rules are shared with R1a's outcomes.
- **App** (`Week/`):
  - `QuarterLinesSection`, the words: Hours and Avg / week from R1-Ya's `PeriodHours` over the quarter's days, with `—`, `no data` or `not read`; sessions over their own days; Time's budget words.
  - `QuarterLinesCard` and `QuarterSparkline`: the table under tier headers, the fact sub-line, Time's note when stored hours can't be read.
- **Docs:** `quarterly-review.md` § Layout 2 and § Data record the decisions, the widths and the facts. R1b's round-2 deferred Lows are fixed there and in `copy.md`: the plan's `max`, `Q1 2027` across a year, the question letters. `copy.md` has an R1c table.

The size factor at `08b78bf`, as `node scripts/method/slices.mjs` prints it, is 1.15: the median of R1-Ya 1.61, R1b 1.03, U-6 0.97, R1a 1.15 and P2-X5 1.38. Estimate: revision 1, 385 raw (≈ 443); revision 2, with the critic's nine author findings, 405 raw (≈ 466).

The slice is plain: Core only in `Derived/`, app views and their words, the catalog, design notes and tests.

**Plan critic.** One run on revision 1, verdict "needs the owner". All nine author findings and its two questions were taken into revision 2. The owner decided the three questions (2026-12-17):

1. a dip counts sessions only;
2. sessions divide by their own known days, amending Q6 for sessions;
3. the fact reads `fewer sessions …`.

**Demo.** Main's Demo workbook has hours on 28–30 Sep and 1 Oct only, so Demo's Q3 Hours show those days until R1-Yd brings the workbook from May. The tests use invented values; the Demo test derives its rows from the fixtures.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 443 | 453   | 10      |
| round-1           | 445 | 455   | 10      |
| round-1 decisions | 445 | 455   | 10      |
| round-2 decisions | 448 | 458   | 10      |

First head, against `main`: 443 net, 1.09 × the raw estimate of 405 and 0.95 × the 466 planned, under the ~800 limit.

- Core:
  - `Derived/PeriodReview.swift` +160 −8: `QuarterLine`, `quarterLines`, the fact, and the last-activity, bound and quiet helpers taken out of R1a's `activity`.
  - `Derived/Stats.swift` +9: `counts(_:in:)`.
- App:
  - `Week/QuarterLinesSection.swift` +132, new: the words.
  - `Week/QuarterLinesView.swift` +136, new: the card and the sparkline.
  - `Week/QuarterReviewScreen.swift` +13 −1 and `Week/QuarterReviewView.swift` +3 −1: the section, its title, `unreadable` passed in.
- Not counted:
  - tests: Core `QuarterLinesTests` (8, +183); app `QuarterLinesSectionTests` (3, +82).
  - the String Catalog: 10 keys added, EN and RU, +160 lines.
  - the docs: `design/screens/quarterly-review.md` +12 −7, `design/copy.md` +18 −1.

Round-1 head: production +3 −1 since the first head (`Week/QuarterLinesView.swift`: 8 pt between the table's columns), 445 net against `main`. Tests: app `theNumbersComeFromTheLedgerAndTheirOwnDays` (+62).

Round-1 decisions head, after `main` with R1-Yb (#104) was merged in: 445 net against `main`. Production since the round-1 head:

- the owner's decision (`Claude outputs/next/pr105-round1.md`), +8 −10: `QuarterLine.Fact.noActivity` carries no window start; the fact reads `no activity in Q3` (`QuarterLinesSection.fact` takes the quarter's label);
- the merge, +3 −1 in `Week/QuarterLinesSection.swift`: Avg / week through `PeriodHours.perWeek(_:in:)`, the call R1-Yb's spec names for R1c (same number as before: one column, the quarter);
- tests: Core `noActivityIsCountedToTheQuartersEnd` on a line first active on 1 Oct, in Q3 and Q4; app, the same line's words in Q3; the catalog +1 key (+16 lines); one line each in `copy.md` and the spec.

The merge had one conflict, in `quarterly-review.md` § Data's Hours bullet: `main`'s text kept, with R1c's `not read`, Demo's R1-Yd note and the sessions amendment put back, by a scratchpad script.

Round-2 decisions head: 448 net against `main`. Production since the round-1 decisions head, in `Derived/PeriodReview.swift`: the owner's decision (`Claude outputs/next/pr105-round2.md`), no fact when no day of the quarter is known. Tests: Core `noActivityNeedsAKnownDay` (store from 5 Oct: no fact in Q3; from Thu 1 Oct, whose week starts on 28 Sep: `no activity in Q3`); app, the 7 Oct case reads no fact. Docs: the rule in `quarterly-review.md` § Layout 2; round 2's two Lows (the exception named in `copy.md` and `phase-1-see.md`; the round-1 Heads row, 455 and 10, was 456 and 11).

## Review

| Round | Mode     | High | Medium | Low | Owner |
| ----- | -------- | ---- | ------ | --- | ----- |
| 1     | standard | 0    | 3      | 2   | 1     |
| 2     | standard | 0    | 1      | 2   | 1     |

Round 1, headless, on the first head (`f6f438c`): 7 found, 6 after merging one duplicate; the 3 Medium sent to verifiers, all confirmed; the 2 Low not verified.

- **Medium, layout:** the table needed 848 pt where the default window with the inspector leaves 832. Fixed: 8 pt between columns, 824.
- **Medium, tests:** no test read a row's Hours, Avg / week or Sessions, or the whole-column `no data` from `init`. Fixed: a test builds the section from invented completions and workbook entries and checks each from its fixtures, with the count alone and `no data` in both columns.
- **Low, `R1-Yd`:** this PR names R1-Yd, as the owner decided (2026-12-17), where `year-review.md:123` and `demo-data.md:272` on `main` still say R1-Yb. PR #104 (R1-Yb) renames both, so they are left to it; editing them here would conflict.
- **Low, test lines:** this file said +262; the two test files added 265. Fixed above.
- **Owner, Medium:** the no-activity fact is decided up to the quarter's end but worded as Lines' open-ended `no completions since …` / `no activity yet`, false for a line with activity after the quarter. Owner (2026-12-17): fix (a), `no activity in Q3`, with a `copy.md` row and a test for a line first active on 1 Oct reviewed in Q3. Done.

Round 2, headless, on `953bde3` (the changes since `f6f438c`): 6 found, 3 after merging duplicates; the Medium sent to a verifier and confirmed; the 2 Low not verified. Round 1's findings and the owner's `fix:` line confirmed fixed.

- **Owner, Medium:** `no activity in Q3` asserted nothing happened in weeks the store never saw (a store from 5 Oct, Q3 reviewed). Owner (2026-12-17, `Claude outputs/next/pr105-round2.md`): fix (a), no fact when no day of the quarter is known, `no activity in Q3` otherwise. Done.
- **Low, wording rule:** `copy.md:32` and `phase-1-see.md:15`, `:194` still said the review facts use the rail's wording. Fixed: the exception is named.
- **Low, Heads row:** round-1 read 456 / 11; 455 / 10. Fixed.

The owner merges (a round 2 with an owner finding); no round 3 (owner, 2026-12-17).

## Method log

| Column          | Value                                                                                                                                   |
| --------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-17                                                                                                                              |
| Agent           | Claude Code (Opus 5.5); one `plan-critic` run on revision 1                                                                             |
| Prompts         | 2: "start R1c" and the plan's decisions                                                                                                 |
| Δ lines         | +453 −10 production (443 net); tests +265 at the first head, +327 after round 1; String Catalog +10 keys (+160 lines); two design notes |
| Accepted as-is  | no: two rounds, each with an owner finding                                                                                              |
| Review findings | round 1: 3 Medium (1 owner), 2 Low; round 2: 1 Medium (owner), 2 Low; no High                                                           |
| Owner time      | n/a                                                                                                                                     |
| Wall time       | n/a                                                                                                                                     |
| Tokens / cost   | plan-critic 190,625 tokens; session n/a                                                                                                 |
| Notes           | See below.                                                                                                                              |

Notes:

- **Red first, on assertions.** A stub `Stats.counts(_:in:)` and an empty `quarterLines` compiled; 6 of the 7 new Core tests failed on assertions (20 issues), and the seventh expects no fact. Then one failure, in the test: a line whose last session was 14 days before the bound read quiet, as it should; a task on 29 Sep keeps the test on the dip rule alone. Then green: 626 tests in 55 suites.
- **App tests** were written with their code. The first `xcbuild test` ran 397 tests in 32 suites with 1 issue, in the test: Russian writes July in full (`6 июля`), not `6 июл.`. Fixed in the test and in `copy.md`; then green, 397 tests in 32 suites.
- **Classify computed risky on my own token** (before the first push): a second `TestWorld` named `running` made `running.task(` read as the concurrency token `.task`; `plain-rules.mjs` exempts only the receivers `world` and `TestWorld`. Before: one test built two worlds, the second named `running`. After: that case is its own test, `theRunningWeekIsNotPast`, whose world is `world`. Same assertions, no production change.
- **`PeriodHours` over one column**, the quarter's days, as the critic asked: only the row total is shown.
- **The catalog's 10 keys** went in by a scratchpad script that keeps the keys sorted and the final newline; the diff is insertions only. Every other repository edit used the Edit or Write tool.
- **Screenshots.** None: the sandbox cannot open the app. Demo shows section 2 on ⌘7.
