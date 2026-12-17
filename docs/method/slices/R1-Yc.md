---
slice: R1-Yc
kind: product
class: risky
estimate: 345
factor: 1.15
at: 08b78bf5031ee682baab4542ff66055b51eefb9d
---

# R1-Yc — Year review: the next year's setup

One of four PRs for the year review (`design/screens/year-review.md` § 3; plan `Claude outputs/next/r1y-plan.md` revision 2, R1-Yc; decisions `Claude outputs/next/r1y-decisions.md`). R1-Ya and R1-Yb (#104) are merged. R1-Yd, after 24 Dec, brings Demo's May–December workbook and the reshaped year note (owner, 2026-12-16; `year-review.md` § Decisions while building). R1-Yb ran at the same time in `moonshine-fx`, so `main` was brought in before each push (owner, 2026-12-17). It changed neither `DemoVault.swift` nor `fixtures/vault/`.

- **Core** (`Derived/PeriodReview.swift`, no new file): `Overview.yearSetup(of:)` with `YearSetup`, `YearQuestion` and `NoteProblem`. After round 1's owner decisions: an unknown line is named only when no other stored note holds the key, and a stored next note the last read rejected whole gets a first row saying so.
  - Tiers, active lines and no-hours come from the quarterly review of the year's Q4 (R1b), so both screens ask alike. A2 holds through R1b's rule: the workbook's first day and the read must lie on or before 1 October.
  - Question 1: year artifacts neither done, dropped nor carried (`carried_to`, or the same id in the next year note).
  - Question 4: the next year note's and its Q1 note's problems, attributed by path, and an unknown line by its artifact's key in that note (A8). Duplicate ids give one row per note, by line. A dangling `serves` shows its value, from the stored artifact, and only when the reader reported one for that note (round 1). A focus link is reported by its line.
  - C3: with no next year note, the paths of the notes the last read rejected whole.
- **App** (`Week/`):
  - section 3: tiers, the next year note's artifacts or why there are none, and the questions, each with its link;
  - (2) hidden while the stored hours can't be read (A2), and the quarterly review's (e) too (round 1, owner);
  - the tier chips shared with the quarterly setup (`QuarterReviewScreen.tiers`, `SetupTierChips`); only the year's dims Not in focus (round 1).
- **Demo** (risky by path): `Artifacts_2027` and `Q1_2027_focus`, clean (O5), in `fixtures/vault/` and `DemoVault.swift` in the reader's path order. Five tests pinned the fixture vault's note count or report: `VaultScanTests`, `ObsidianVaultTests`, `VaultNotesTests` (Adapters) and `FixturesTests` (Core), plus the golden `ObsidianProviderTests`, which holds with both sides changed together. `StoreContractTests`' six counts still differ: 28 artifacts (29 less the one the test removes), against 11 lines, 9 notes, 22 projects, 567 tasks and at most 17 tags.
- **Docs:**
  - `year-review.md` records the section 3 decisions as dated deviations and ticks one acceptance item;
  - `copy.md` adds the built problem rows, the stored-note-not-read row and the C3 row;
  - `demo-data.md` names Demo's 2027 notes.

The size factor at `08b78bf`, as `node scripts/method/slices.mjs` prints it, is 1.15: the median of R1-Ya 1.61, R1b 1.03, U-6 0.97, R1a 1.15 and P2-X5 1.38. The plan's 345 raw ≈ 397, under the risky limit (~1050).

**Class: risky by path.** It changes `MoonShineFixtures` and Adapters tests (`Adapters/Tests/**`), which `scripts/guard/plain-rules.mjs` does not count as plain.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 359 | 382   | 23      |
| round-1           | 367 | 392   | 25      |
| round-1 decisions | 386 | 414   | 28      |

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 4      | 9   | 5     |

Round 1 (head `7bc9d79`, `deep`, headless, one reviewer per lens) found 14 findings after merging duplicates. 5 of 6 Medium were confirmed, one of them cut down to a Low.

- Author:
  - Medium: dangling `serves` rows were worked out from the store alone, so they showed where the reader reported nothing (no 2027 year note read, or an item skipped). They now show only where the reader reported a `serves` problem in that note.
  - Low:
    - the year's Not in focus tier dimmed;
    - this file's three-PR and reshape claims;
    - the test counts named by commit;
    - `copy.md`'s active-lines row;
    - the store contract comment, which still began with the old "as many artifacts as projects (22)"; on the owner's line of 2026-12-17 it now states what the test checks with today's counts;
    - the view's header comment;
    - a whole question-1 sentence and a problem row built through the screen with its link.
- Owner (decisions in `Claude outputs/next/pr106-round1.md`, 2026-12-17):
  - Medium:
    - an unknown line carried by the same key is given to the 2027 note. Fix: named only when no other stored note holds the key; the residual is in `year-review.md`;
    - a stored 2027 or Q1 note rejected on the latest read shows its old artifacts with no row. Fix: a first row `could not be read on the last import — showing what was read before`, opening the note;
    - a year note skipped for a missing or invalid `year` is not covered by C3. Keep: the first-read residual is in `year-review.md`.
  - Low:
    - C3 calls an unreadable folder a note. Fix: `a note or folder could not be read`;
    - A2 hides (2) in Year mode only. Fix: the quarterly review hides (e) too, recorded in `quarterly-review.md`.
- No round 2: risky with no High (owner, 2026-12-17). The owner merges.

## Method log

| Column          | Value                                                                                                                                      |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| Date            | 2026-12-17                                                                                                                                 |
| Agent           | Claude Code (Opus 5.5); no subagent                                                                                                        |
| Prompts         | 6: the start note, the four section 3 answers, the C3 answer, the findings-file request, the round 1 decisions, the store contract comment |
| Δ lines         | +382 −23 production (359 net); tests +258 −5; String Catalog +240 (15 keys); fixtures +73; docs +11 −2                                     |
| Accepted as-is  | no: of round 1's 13 confirmed findings, 12 fixed (8 author, 4 owner), 1 owner finding kept                                                 |
| Review findings | round 1 deep: 0 High, 4 Medium, 9 Low, 5 owner (4 fix, 1 keep); no round 2                                                                 |
| Owner time      | n/a                                                                                                                                        |
| Wall time       | n/a                                                                                                                                        |
| Tokens / cost   | session n/a                                                                                                                                |
| Notes           | See below.                                                                                                                                 |

Notes:

- **No new critic run.** R1-Yc was in the R1-Y plan, which the critic read and the owner approved ("as planned", 2026-12-17). Five points the plan did not settle went to the owner before code (2026-12-17):
  - a duplicate id by line, one row per note: the stored problem never holds the id;
  - dropped artifacts left out of question 1;
  - focus links included, by line;
  - R1b's active-lines words;
  - C3 by path, since the app has no Problems list yet.
- **Red first.** The four Core tests ran against a stub returning an empty setup and failed on 8 assertions, not on compilation. Then green at `705c005`: Core 623 tests in 55 suites, Adapters all suites, app 396 tests (456 runs). After the merge of `main` (#104) at `7bc9d79`: Core 630 tests in 56 suites, app 400 tests (460 runs).
- **The catalog keys** were added by a script in the session scratchpad. It first checked that the file round-trips byte for byte and that its keys are sorted. The owner fixes of round 1 changed them the same way: one key replaced (C3), one added.
- **Owner fixes, red first.** The two new Core tests ran against a stub `notRead` case that nothing produced and failed on their assertions; then Core 633 tests in 56 suites.
