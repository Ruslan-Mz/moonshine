---
slice: R1-Ya
kind: product
class: risky
estimate: 695
factor: 1.15
at: 760746d31591e5263192b7329cfddbf46a5eb06f
---

# R1-Ya — Year review: the mode, the year's artifacts and its hours

The first of three PRs for the year review, the second mode of the review screen (`design/screens/year-review.md` draft-1; brief `Claude outputs/next/r1y-start.md`; plan `Claude outputs/next/r1y-plan.md` revision 2; decisions `Claude outputs/next/r1y-decisions.md`). The order is R1-Ya → R1-Yc → R1-Yb (owner, 2026-12-14): the parts the owner uses on his own vault at the end of December come first.

- **Core** (`Derived/` only, no new file, so `scripts/plain-rules.test.mjs`' list is unchanged):
  - `PeriodHours` in `Derived/TimeWeek.swift`: Time's rows over any columns of days (months here; R1c's weeks), built from the hours ledger with no clock totals. Each column has a state: not read, no data, data, running, future. Data days and Avg / week come from the first day with hours (O7), bounded by the read and today. Time's Life ops order is now one shared helper.
  - `Derived/PeriodReview.swift`: `defaultYear` (January → last year), `isoWeekCount` (the ISO week of 28 December), `yearReview(of:)` with each year artifact's quarter steps, and `reviewableYears`.
    - A key in several quarters is one carry, with its last appearance's title and outcome (O3).
    - An unfinished step reads `in focus` until its quarter has ended (Q10, C4). The quarterly review keeps `to decide`, through one shared rule.
  - `Derived/LoggedTime.swift`: the read starts no later than 1 January of last year (C1 b).
- **App** (`Week/`):
  - the `Quarter | Year` switch, remembered per window;
  - ‹ year › and ⌘← ⌘→, with only the mode shown setting its stepper (A3); ⌘7 goes back to the mode's default;
  - section 1 with its three empty states (A7);
  - section 2: the Line column pinned, one band each for `no data` and `not read` (C1 c), the running month `so far`, empty months after today (O2), Year and Avg / week in words, Budget beside them;
  - the footnote, and Time's note when stored hours can't be read (A1, passed from `RootView`);
  - the year's hours built once per year and read (A9).
- **Docs:** `design/screens/year-review.md` records the decisions as dated deviations and ticks four acceptance items. `quarterly-review.md` no longer says the switch is hidden.

The size factor at `760746d`, as `node scripts/method/slices.mjs` prints it, is 1.15: the median of U-6 0.97, R1a 1.15, P2-X5 1.38, U-5 1.05 and U-4 1.16. Revision 1 estimated 655 raw (≈ 753); revision 2, with the critic's ten author findings and the owner's decisions, 695 raw (≈ 799). It moved the Avg / week · Q<n> column and the paused-row styling to R1-Yb to fit the ~800 plain limit.

**Class: risky by size (owner, 2026-12-14).** Every path is plain by `scripts/guard/plain-rules.mjs`. But the first head is 1054 net production lines, over the plain stop (~850) and within the risky limit (~1050, stop ~1100). The owner chose to keep it as one PR, reviewed `deep`, and to merge it himself.

## Heads

| Head              | Net  | Added | Removed |
| ----------------- | ---- | ----- | ------- |
| first             | 1054 | 1082  | 28      |
| round-1           | 1102 | 1131  | 29      |
| round-1 decisions | 1118 | 1147  | 29      |

`round-1` is the author fixes (`97a0f3c`); `round-1 decisions` is the owner's two fixes (`13d1212`). The merge of `origin/main` after it (#101, docs only) adds no production line.

First head, against `main`: 1054 net, which is 1.52 × the raw estimate of 695 and 1.32 × the 799 planned.

- Core:
  - `Derived/TimeWeek.swift` +157 −9: `PeriodHours`, and `lifeOpsOrder`, `add` and `sum` shared.
  - `Derived/PeriodReview.swift` +132 −4: the year, the steps, the shared outcome rule.
  - `Derived/LoggedTime.swift` +5 −4.
- App:
  - `Week/YearReviewScreen.swift` +330, new: the words, the table rows, the bands, the captions and the footnote.
  - `Week/YearReviewView.swift` +379, new: the two cards, the column-by-column table, the hours cache and the mode picker.
  - `Week/QuarterNavigation.swift` +32 −1, `Week/QuarterReviewView.swift` +15 −1, `ViewCommands.swift` +30 −8, `RootView.swift` +2 −1.
- Where the estimate ran low: the two new app files are about 700 lines against the 385 planned. The table is laid out column by column so that each band is one background with one label, and every type and function carries its doc comment.
- Not counted:
  - tests: Core `PeriodHoursTests` (4) and `YearReviewTests` (7), new; `LoggedTimeTests` and `PeriodReviewTests` changed for C1 (+9 −4); app `YearReviewScreenTests` (4), new. +464 −4 by `git diff --numstat` (round 1; this file first said +465).
  - the String Catalog: 27 keys added, EN and RU, +468 lines.
  - the docs: `design/screens/year-review.md`, `design/screens/quarterly-review.md`.

## Review

| Round | Mode     | High | Medium | Low | Owner |
| ----- | -------- | ---- | ------ | --- | ----- |
| 1     | deep     | 1    | 10     | 7   | 2     |
| 2     | standard | 0    | 1      | 6   | 0     |

Round 1 (head `4bcf1ae`, headless, 8 reviewers, 4 verifiers): 18 findings after merging duplicates. All 11 High and Medium were verified and confirmed; the Lows were not verified.

The owner's two:

- High, rule 9: Quarter | Year is reachable only by clicking, and once Year is remembered, Quarter is not reachable by keyboard either;
- Medium: a month the read starts inside of is drawn `not read`, but its hours count in Year, the totals and Avg / week.

The owner's decisions are in `Claude outputs/next/pr102-round1.md` (2026-12-14):

- the keyboard path: fix (a): View menu `Quarter` ⌃⌘1 and `Year` ⌃⌘2, enabled only on the review, the pair Time's modes take later; ⌘7 keeps the mode last shown;
- the partly read month: fix (a): it counts as data, and `not read` applies only to a month wholly before the read. A Core test covers a read starting 17 March.

Both are recorded in `year-review.md`, and the shortcuts also in `quarterly-review.md`. The round-1 fixes and decisions took the head from 1054 to 1118 net, past the ~1100 risky stop. The plan let review fixes take a PR over its limit without a split (CLAUDE.md, "Sizing a slice").

The author's 16, all fixed:

- a quarter key reused without `carried_to` was merged into one carry; a chain now continues only where its last appearance's `carried_to` names the quarter;
- `phase-1-see.md` U-3 and `time.md` § Edges now name the read's third start (C1);
- `demo-data.md` now agrees with O1 and O5 and names R1-Yb's part;
- the table's widths: the spec's, each band one 44-pt column, Year and Avg / week wider for their words (recorded in `year-review.md`);
- Budget on two lines when it has a floor, with its tooltip;
- the Avg / week header names the first data day;
- the Russian forms: the caption's date without the abbreviation dot, month headers as `copy.md` writes them (`сен`, `ноя`);
- a year wholly before the read says it was not read;
- `copy.md` gains the new strings, and `in focus` reads "quarter not ended";
- tests:
  - the first data day from a previous year;
  - native over the workbook on one day;
  - the C4 boundary (30 Sep / 1 Oct);
  - `reviewableYears` with `knownSince`;
  - year stepping on an invented workspace;
  - the hours cache;
- this file's test count.

Round 2 (head `2a416e6`, `standard`, headless, 3 reviewers) covered the changes since `4bcf1ae`, the merge of `main` (#101) included. It found no High and no owner finding, and confirmed that round 1's fixes and both owner `fix:` decisions hold. 7 findings, all deferred, as round 2 allows (CLAUDE.md, "Rounds"):

- Medium, confirmed: the hours-cache test passes with no cache at all, and it never changes the lines or the read. A real test needs a build counter on `YearHoursCache`. Deferred to R1-Yb, which adds the inspector on the same cache.
- Low:
  - no test has a `carried_to` naming a quarter other than the one the key reappears in;
  - `quarterly-review.md:14` still says ⌘7 goes back to the default quarter, where Year mode goes to the default year;
  - `time.md:85` still says ⌃⌘1 / ⌃⌘2 are not registered; the review now registers them, disabled on Time;
  - `year-review.md:116` names only one no-hours caption; a year wholly before the read reads `this year's hours were not read`;
  - this file's method-log row and the PR body still had the first head's numbers: fixed here, with the PR body updated after the review.

## Method log

| Column          | Value                                                                                                                                                                      |
| --------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-14                                                                                                                                                                 |
| Agent           | Claude Code (Opus 5.5); one subagent, `plan-critic`, on the plan                                                                                                           |
| Prompts         | 7: the start note, the plan's decisions, the size decision, round 1's decisions, the CI note, the resume after a mistagged message, one message meant for another checkout |
| Δ lines         | +1147 −29 production (1118 net; 1054 at the first head); tests +601 −4; String Catalog +484 (28 keys); docs                                                                |
| Accepted as-is  | No: round 1 had 16 author fixes and 2 owner fixes; round 2's 7 findings deferred                                                                                           |
| Review findings | Round 1 deep: 1 High, 10 Medium, 7 Low, 2 of them the owner's; round 2 standard: 1 Medium, 6 Low, all deferred                                                             |
| Owner time      | n/a                                                                                                                                                                        |
| Wall time       | n/a                                                                                                                                                                        |
| Tokens / cost   | plan-critic 226,552 tokens; session n/a                                                                                                                                    |
| Notes           | See below.                                                                                                                                                                 |

Notes:

- **The plan critic** ran once on revision 1, with the verdict "needs the owner": four owner items and ten author findings. The owner decided O1–O7 and C1–C4 and asked for all ten findings, which revision 2 took in. Revision 2 was not shown again, as the decisions allowed while every PR fit its limit.
- **Red first.** The Core tests ran against stubs with the real signatures and failed on 8 tests' assertions, not on compilation. Then green: 607 tests in 53 suites.
- **The first `xcbuild test`** ran 387 tests in 31 suites and failed with 1 issue: the Russian caption read `до Чт, 1 окт.`, where the design writes `до вс 27 дек`. The date now takes Week's weekday words (`WeekFormat.weekdayInText`), with no comma after the weekday.
- **The second run** failed with 1 issue in the test, not the code: I had added an assertion that the caption holds no comma, but the Russian template itself reads `пока, до`. The exact-equality check already pins the format, so the extra assertion went.
- **The size stop.** The first head came to 1054 net against the ~850 plain stop. I stopped before committing and showed the owner, who kept it as one PR, risky by size.
- **A rule slip.** One test file was edited with an inline Python heredoc instead of the Edit tool (CLAUDE.md, "File changes"). Every later edit went through Edit or Write. The catalog keys were added by a script in the session scratchpad, which first checked that the file round-trips byte for byte and that its keys are sorted.
- **A message for another checkout** (tagged `moonshine-fx`) reached this session mid-turn. It was not acted on; the owner confirmed it was not for this session.
