---
slice: R1-Yd
kind: product
class: risky
estimate: 155
factor: 1.11
at: 7bef696846dae1bfa0bd58cfdd13c3ec3f3fa7bd
---

# R1-Yd — Demo's year

The last of the year review's four PRs (`design/screens/year-review.md` § Decisions while building; plan `Claude outputs/next/r1-yd-plan.md` revision 2; decisions `Claude outputs/next/r1yd-decisions.md`). It brings Demo's year, which the owner moved out of R1-Yb (2026-12-16, Q1 (b)). R1-Ya, R1-Yb, R1-Yc and R1c are merged.

- **Demo's workbook** (`MoonShineFixtures/DemoWorkbook.swift`): a sheet for each month of May–December 2026, with the 21 items of `design/demo-data.md` § Year review (Violin lesson, Piano, Calligraphy, Italian and Kana added), mapped from May.
  - Each row carries its eight month totals as the table writes them and its four days of week 40. Week 40's days are unchanged.
  - A month's total is spread evenly over the item's other days: from 4 May to 27 Dec, Kana to 30 Jun, Calligraphy to 14 Jul, and Italian's and Piano's September on 1–2 Sep, so the 2 Sep completion stays their last activity.
  - Days after 1 Oct are stored and never read while Demo's clock is on 1 Oct.
- **Demo's notes** (`DemoVault.swift` and `fixtures/vault/00_Strategy/Years/`): `Год_2026` reshaped to § Year review's five artifacts, and every quarter item's `serves` as the R1-Y plan's A5 listed it. Only the year view's quarter steps serve a year artifact: Q3's Harness skeleton and Recital programme chosen, and Q4's first four items. No `serves` dangles.
- **What Demo shows now**:
  - 🇯🇵 Japanese is `quiet for 93 days` (its last Kana hours, 30 Jun), and ✒️ Calligraphy, paused, reads `14 July` (C2's fallback (a)).
  - 🧘, 👨‍👩‍👧, 🎹, 🇮🇹 and 🇯🇵 have no year artifact, so they trace to the year note.
  - The year view's hours start on 4 May; the quarterly review's Q3 has all 92 data days and asks (e) for 🇯🇵.
  - Line detail's hours strip fills its weeks.
- **Docs**: `demo-data.md` (the Lines table and its note on the golden test, decision (c); the Q3/Q4 `serves`; Week's 🇯🇵 fact; the workbook's sheets; Lines-Periods; § Year review's Demo line and Demo's Q4 step), `year-review.md` (R1-Yd and the gate lifted), `quarterly-review.md` (Demo's Q3 hours and (e)).

The size factor at `7bef696`, as `node scripts/method/slices.mjs` prints it, is 1.11: the median of R1-Yc 1.12, R1c 1.11, R1-Yb 0.82, R1-Ya 1.61 and R1b 1.03. At the plan (`6068018`) it was 1.03. The plan's 155 raw ≈ 172, under the plain limit (~800) and the risky one (~1050).

**Class: risky** (owner, 2026-12-18), planned plain. Nothing in the change parses outside data, stores, deletes, adds a command, starts a process or touches concurrency; the edits keep their context off `DemoWorkbook.swift:11,16` and `DemoVault.swift:12` (`async`), and the code uses no `typealias`. But `plain-rules.mjs` computes risky: the existing line `Apps/Mac/Tests/YearReviewScreenTests.swift:346`, `$0.link == "Open Artifacts 2026"`, sits in the context of section 3's changed assertion and matches the URL pattern `\.link\s*=` (`plain-rules.mjs:122`). It compares a button's label and opens nothing: a false positive, not rewritten (the owner's option 1). Being risky anyway, the PR also corrects the store contract's comment (`StoreContractTests.swift:294-297`) to today's counts. The rule's gap goes to the architect's queue for the next guard PR. Reviewed `deep`; the owner merges.

## Heads

| Head    | Net | Added | Removed |
| ------- | --- | ----- | ------- |
| first   | 91  | 150   | 59      |
| round-1 | 91  | 150   | 59      |

First head, against `main`: 91 net, 0.59 × the raw estimate of 155.

- `MoonShineFixtures/DemoWorkbook.swift` +126 −33: the rows with their months, the month sheets and the spread.
- `MoonShineFixtures/DemoVault.swift` +24 −26: the five year artifacts and the `serves`.
- Not counted: tests, the fixture notes (+28 −60), the docs.

The estimate ran high: the 16 old rows were replaced line for line, so most of the rows' 55 raw lines are changed lines counted once as net.

Round-1 head: no production change since the first head (91 net against `main`). Tests: Core `theDaysKeepTheDemoFacts` bounds each day's total across items; app `demoShowsQ3sLinesByTier` pins 🤖's Q3 hours (`340 h 20 min`) and 🇯🇵 as the only `—`; five `demo-data.md:NNN` references moved by 2. Docs: the year view's months, Calligraphy's `14 July` and the screenshot decision's date.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 0      | 7   | 1     |

Round 1, headless, on `f734e4b`: 15 found, 7 after merging duplicates; all Low, none verified.

- **Owner, Low, decision not recorded:** the README screenshots moved out of R1-Yd to a follow-up after 2026-12-28 with no dated owner decision in the docs. The decision is the owner's of 2026-12-17 (`Claude outputs/next/r1yd-decisions.md`); `year-review.md` and `demo-data.md` now name it. The owner decides the finding.
- **Low, stale doc:** `year-review.md:122` said Demo's year view shows September and October. Fixed: May to October, hours from 4 May.
- **Low, stale doc:** `phase-1-see.md:194` said Demo shows `—` for Calligraphy. Fixed: `14 July` since R1-Yd.
- **Low, doc and code:** `14 Jul` where the app prints `14 July`. Fixed in `demo-data.md:21` and this file.
- **Low, references:** five `demo-data.md:NNN` references in tests were 2 lines off after this PR's two added lines. Fixed.
- **Low, stale test comment:** `QuarterLinesSectionTests.swift:15` still said Demo has hours only on 28–30 Sep, and no Demo test pinned Q3's hours. Fixed: the comment, 🤖's Q3 hours and the `—` row pinned.
- **Low, test:** "no day over 1440 minutes" was checked per item. Fixed: per day, across items.

## Method log

| Column          | Value                                                                                    |
| --------------- | ---------------------------------------------------------------------------------------- |
| Date            | 2026-12-18                                                                               |
| Agent           | Claude Code (Opus 5.5); one subagent, `plan-critic`, on the plan                         |
| Prompts         | 4: the start note, the plan's decisions, "done" (#105 and #106 merged), option 1 (risky) |
| Δ lines         | +150 −59 production (91 net); tests and docs below; fixtures +28 −60                     |
| Accepted as-is  | n/a (before review)                                                                      |
| Review findings | n/a (before review)                                                                      |
| Owner time      | n/a                                                                                      |
| Wall time       | n/a                                                                                      |
| Tokens / cost   | plan-critic 196,416 tokens; session n/a                                                  |
| Notes           | See below.                                                                               |

Notes:

- **The plan critic** ran once on revision 1: "needs the owner", one owner item and eight author findings, all taken into revision 2. The largest: the five lines without an artifact trace to the year note, not `—`; Demo's quarterly review now asks (e); the date gate and R1c's order. The owner chose (c) for the stale Adapters texts and lifted the 25 Dec gate (2026-12-17).
- **Red first.** The new `DemoWorkbookTests` and the Core test of Demo's own workbook at 27 Dec ran against the old two-sheet workbook and failed on assertions (13 and 19 issues), not on compilation. Then the workbook; two test fixes followed (the week's tests read all eight months and all seven days of W40). Then green: Core 643 tests in 57 suites and 20 in 4; Adapters unchanged and green (543 tests).
- **App tests.** The first `xcbuild test` ran 405 tests with 41 issues in 10 tests, every one a Demo value this slice moves: the year view's months, band, caption, footnote, arrows and inspector; section 1's five artifacts and section 3's four questions; Q3's `↳` and its (e) row; 🇯🇵 on Today's rail, Week and the logged-time strip; a Time week that was empty in Demo (W38 → W17, before 4 May). Each was updated to the figure `demo-data.md` gives. Then green: 406 tests in 32 suites, with R1-Yb's deferred Low taken (`aMonthWithBothSidesNamesMoonShineFirst`: an invented MoonShine entry on 10 Sep beside Demo's workbook).
- **The store contract's counts** (`StoreContractTests.swift:294-298`, R1-Yc's comment, decision (c)): Demo now gives 11 lines, 9 notes, 24 artifacts (23 after the test removes one), 22 projects, 567 tasks and at most 17 tags, so the six still differ. Read from `DemoVault` and the comment; the test prints none. The comment's "29 artifacts" and "28 here" were R1-Yc's figures; with the PR risky (owner, 2026-12-18) it now reads 24 and 23, and the store contract tests stay green (38 tests in 2 suites).
- **Not taken from R1-Yb's deferred list:** the `perWeek` clipping at a quarter's edge. R1c (#105, merged) sums one column of the quarter's own days, wholly inside the range, so the case does not arise.
