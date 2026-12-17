---
slice: R1-Yc
kind: product
class: risky
estimate: 345
factor: 1.15
at: 08b78bf5031ee682baab4542ff66055b51eefb9d
---

# R1-Yc — Year review: the next year's setup

The second of three PRs for the year review (`design/screens/year-review.md` § 3; plan `Claude outputs/next/r1y-plan.md` revision 2, R1-Yc; decisions `Claude outputs/next/r1y-decisions.md`). The order is R1-Ya → R1-Yc → R1-Yb (owner, 2026-12-14). R1-Yb runs at the same time in `moonshine-fx`. Both touch `DemoVault.swift` and `fixtures/vault/`, so `main` is brought in before each push (owner, 2026-12-17).

- **Core** (`Derived/PeriodReview.swift`, no new file): `Overview.yearSetup(of:)` with `YearSetup`, `YearQuestion` and `NoteProblem`.
  - Tiers, active lines and no-hours come from the quarterly review of the year's Q4 (R1b), so both screens ask alike. A2 holds through R1b's rule: the workbook's first day and the read must lie on or before 1 October.
  - Question 1: year artifacts neither done, dropped nor carried (`carried_to`, or the same id in the next year note).
  - Question 4: the next year note's and its Q1 note's problems, attributed by path, and an unknown line by its artifact's key in that note (A8). Duplicate ids give one row per note, by line. A dangling `serves` shows its value, from the stored artifact. A focus link is reported by its line.
  - C3: with no next year note, the paths of the notes the last read rejected whole.
- **App** (`Week/`):
  - section 3: tiers, the next year note's artifacts or why there are none, and the questions, each with its link;
  - (2) hidden while the stored hours can't be read (A2);
  - the tier chips shared with the quarterly setup (`QuarterReviewScreen.tiers`, `SetupTierChips`).
- **Demo** (risky by path): `Artifacts_2027` and `Q1_2027_focus`, clean (O5), in `fixtures/vault/` and `DemoVault.swift` in the reader's path order. Five tests pinned the fixture vault's note count or report: `VaultScanTests`, `ObsidianVaultTests`, `VaultNotesTests` (Adapters) and `FixturesTests` (Core), plus the golden `ObsidianProviderTests`, which holds with both sides changed together. `StoreContractTests`' six counts still differ: 28 artifacts now and 23 after R1-Yb's reshape, against 11 lines, 9 notes, 22 projects, 567 tasks and at most 17 tags.
- **Docs:**
  - `year-review.md` records the section 3 decisions as dated deviations and ticks one acceptance item;
  - `copy.md` adds the built problem rows and the C3 row;
  - `demo-data.md` names Demo's 2027 notes.

The size factor at `08b78bf`, as `node scripts/method/slices.mjs` prints it, is 1.15: the median of R1-Ya 1.61, R1b 1.03, U-6 0.97, R1a 1.15 and P2-X5 1.38. The plan's 345 raw ≈ 397, under the risky limit (~1050).

**Class: risky by path.** It changes `MoonShineFixtures` and Adapters tests (`Adapters/Tests/**`), which `scripts/guard/plain-rules.mjs` does not count as plain.

## Heads

| Head  | Net | Added | Removed |
| ----- | --- | ----- | ------- |
| first | 359 | 382   | 23      |

## Method log

| Column          | Value                                                                                                  |
| --------------- | ------------------------------------------------------------------------------------------------------ |
| Date            | 2026-12-17                                                                                             |
| Agent           | Claude Code (Opus 5.5); no subagent                                                                    |
| Prompts         | 3: the start note, the four section 3 answers, the C3 answer                                           |
| Δ lines         | +382 −23 production (359 net); tests +258 −5; String Catalog +240 (15 keys); fixtures +73; docs +11 −2 |
| Accepted as-is  | n/a (before review)                                                                                    |
| Review findings | n/a (before review)                                                                                    |
| Owner time      | n/a                                                                                                    |
| Wall time       | n/a                                                                                                    |
| Tokens / cost   | session n/a                                                                                            |
| Notes           | See below.                                                                                             |

Notes:

- **No new critic run.** R1-Yc was in the R1-Y plan, which the critic read and the owner approved ("as planned", 2026-12-17). Five points the plan did not settle went to the owner before code (2026-12-17):
  - a duplicate id by line, one row per note: the stored problem never holds the id;
  - dropped artifacts left out of question 1;
  - focus links included, by line;
  - R1b's active-lines words;
  - C3 by path, since the app has no Problems list yet.
- **Red first.** The four Core tests ran against a stub returning an empty setup and failed on 8 assertions, not on compilation. Then green: Core 623 tests in 55 suites, Adapters all suites, app 396 tests (456 runs).
- **The catalog keys** were added by a script in the session scratchpad. It first checked that the file round-trips byte for byte and that its keys are sorted.
