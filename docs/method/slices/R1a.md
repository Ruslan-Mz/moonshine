---
slice: R1a
kind: product
class: risky
estimate: 795
factor: 1.17
at: e866e526289a8c87c04d66928311d4a3bd9ddd59
---

# R1a — Quarterly review: the R1 keys, and what happened to each artifact

The first of three PRs for the quarterly review (`docs/ROADMAP.md` → R1; brief `Claude outputs/next/r1-start.md`; the design round `Claude outputs/next/r1-design.md`; decisions `Claude outputs/next/r1-decisions.md`). It covers the review's first question on its own: what happened to each artifact of the reviewed quarter, with one plain fact and the year artifact it serves.

- **The vault keys:**
  - The reader reads `done`, `carried_to` and the new `serves` on artifact items. A bad value skips its item, as every other bad value does (owner, Q3 (b)).
  - `serves` and a quarter note's `focus[].artifact` are checked against the year note of the same year. One that names nothing is the new problem `unresolvedArtifactLink`, which skips nothing; with no year list read, nothing is checked.
  - The reader also reads the budget note's `active_lines`.
  - All of this is vault contract v0.8.
- **The store:** the three artifact keys and the rule are stored in JSON attributes, with no migration.
- **Core:** `Derived/PeriodReview.swift` holds:
  - the reviewed period with its ISO weeks and the 21-day default;
  - one rule for which note is used;
  - each artifact's outcome and its fact. The facts are bounded by the quarter's end and by the days the app reads.
- **App:** the screen `Quarterly Review` ⌘7, with no sidebar row:
  - ‹ › and ⌘← ⌘→ step quarters;
  - section 1;
  - the vault-not-read state.
- **Demo:**
  - an invented Q3 note with `serves`, and `serves` on Q4;
  - `active_lines: {min: 3, max: 5}`;
  - invented July completions from the snapshot generator.

The plan went through two revisions: after the first critic run, and after the design round. Each revision had one plan-critic run, both with the verdict "needs the owner". The split into three PRs (R1a risky, R1b and R1c plain) is the critic's option (a). The owner approved revision 2 with decisions on Q1–Q10 and asked for every critic author finding to be taken in before coding.

The size factor at `e866e52`, as `node scripts/method/slices.mjs` prints it, is 1.17: the median of P2-X5 1.38, U-5 1.05, U-4 1.16, U-2 1.17 and U-3 1.22. Estimate: 795 raw × 1.17 ≈ 930.

The slice is risky for three reasons:

- it parses vault data (new keys and a new problem kind);
- it changes what is stored;
- it changes Core outside `Derived/`.

The new `Derived/PeriodReview.swift` also changes `scripts/plain-rules.test.mjs`'s list.

## Heads

| Head    | Net | Added | Removed |
| ------- | --- | ----- | ------- |
| first   | 907 | 954   | 47      |
| round-1 | 916 | 963   | 47      |

First head, against `main`: 907 net, which is 1.14 × the raw estimate and 0.98 × the 930 planned, under the ~1050 limit.

- Core:
  - `Derived/PeriodReview.swift` +278, new: `ReviewPeriod` (key, neighbours, days, horizon, ISO weeks, `defaultQuarter`), `ReviewWeek`, `ArtifactOutcome`, `PeriodReview`, `Overview.review(of:)`, `note(for:)` and `reviewableQuarters`.
  - `Domain/Entities.swift` +34 −3: the three `Artifact` fields, `ActiveLines`, `Workspace.activeLines`, `unresolvedArtifactLink`.
  - `Ports/Ports.swift` +28 −5: the `SourceArtifact` fields, and `ActiveLinesRead` on `VaultSnapshot`.
  - `Services/Importer.swift` +14 −2 and `Services/StoredWorkspace.swift` +8 −3: copying the fields and keeping the rule.
  - `MoonShineFixtures/DemoVault.swift` +47 −11: the Q3 note and its artifacts, `serves`, `active_lines`.
- Adapters:
  - `ObsidianAdapter/VaultArtifacts.swift` +99 −7: the three keys, `focus[].artifact`, resolution after the duplicate check.
  - `ObsidianAdapter/BudgetNote.swift` +30 −2: `active_lines`.
  - `ObsidianAdapter/ObsidianVault.swift` +24 −3: wiring, and two report lines with counts only.
  - `SQLiteStore/Records.swift` +52 −3 and `SQLiteStore/SQLiteStore.swift` +8 −1: the attributes, each read back only in the shape the store writes (a day that exists, a period key, an id).
- App:
  - `Week/QuarterReviewScreen.swift` +153, new: the words.
  - `Week/QuarterReviewView.swift` +108, new: the toolbar and section 1.
  - `Week/QuarterNavigation.swift` +41, new: `QuarterStepper` and its focused value.
  - `ViewCommands.swift` +27 −7: ⌘7, and the steps titled by screen.
  - `RootView.swift` +3.
- Not counted:
  - tests: Core `PeriodReviewTests` (10) and `ReviewKeysImportTests` (4); reader `VaultReviewKeysTests` (10 on the keys, 5 on `active_lines`); a store contract test on both stores and a store test of the refused shapes; app `QuarterReviewScreenTests` (4).
  - existing tests changed:
    - the reader's artifact test now expects the `carried_to` and `done` it already wrote;
    - the report's pinned lines gain two;
    - three tests pin the fixture vault's note count (6 → 7);
    - two OmniFocus tests pin the snapshot's counts (tasks 350 → 567, completed 295 → 512, occurrences 217 → 382);
    - the fixtures test pins the Q4 keys and the Q3 note;
    - one store test drops one artifact, since Demo now has as many artifacts as projects (22), which that test needs to differ.
  - the String Catalog: 25 keys added, EN and RU, +436 lines.
  - the guard's test list: `scripts/plain-rules.test.mjs`, with `PeriodReview.swift` added to the files `Derived/` may hold.
  - fixture tooling: `scripts/demo-snapshot.mjs` +29, the July weeks, appended after every other task so no pinned id moves. Not counted, as in U-5.
  - fixtures:
    - `Q3_2026_focus.md`, new;
    - `serves` on Q4;
    - `active_lines`;
    - the regenerated `omnifocus.snapshot.json` (July 171 completions; the August days of W31 (1–2 Aug, 5) and W32 (41) add 46 to August).
  - the docs:
    - vault contract v0.8;
    - `quarterly-review.md` draft-3;
    - Q10's note in `year-review.md`;
    - `copy.md`, `demo-data.md`, `ROADMAP.md`.

Round-1 head: one commit with the round's author fixes and the owner's decision, against `main` 916 net (+963 −47); since the first head, +26 −17 production:

- `Derived/PeriodReview.swift` +16 −11: `note(for:)` takes the first note by path that holds artifacts, else the first by path (the owner's fix (a)); a quarter outside 1…4 has no days.
- `Week/QuarterReviewScreen.swift` +6 −4 and `Week/QuarterReviewView.swift` +1 −1: Gregorian month names in the subtitle; the unused calendar parameter removed.
- `SQLiteStore/Records.swift` +3 −1: a `carriedTo` or `serves` the read refuses is never written.

Tests: Core +5 (the carried copy, the running quarter, quiet only for active lines and from 14 days, completion against logged day, a quarter outside 1…4) and `knownSince` added to the bounds test; reader: `focus` unchecked without a year list, the accepting edges of `active_lines`, no planted value in the report; store: a stored rule outside its range refused, attributes before R1 read as none, a refused value never written; app: Hebrew and Islamic locales. Docs: `year-review.md` and `demo-data.md` (`in focus`), the "Which note" rule, the Q3 example (Japanese), ROADMAP's timebox, the slice file's counts.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 7      | 14  | 1     |

Round 1, headless, on the first head (19 findings after merging one duplicate; 8 High or Medium sent to verifiers, 8 confirmed; one High lowered to Medium, one Medium to Low). Every author finding was fixed. The owner's finding is decided in `Claude outputs/next/pr98-round1.md`: fix (a), with a carried-copy test red first (two assertions failed, then green). No round 2: the PR is risky and round 1 had no High.

**Mutation checks** (the decisions file): each verifier mutation run again against the new test that answers it. Each line was broken once, `PeriodReviewTests` run (15 tests), and the line restored:

| Test                                               | Mutation                                            | Result                 |
| -------------------------------------------------- | --------------------------------------------------- | ---------------------- |
| `aRunningQuartersFactIsCountedToToday`             | `let bound = end`                                   | fails, alone of the 15 |
| `onlyAnActiveLineIsQuietAndOnlyFromFourteenDays`   | `line.state == .active && !line.foundation` removed | fails, alone of the 15 |
| `theLaterOfCompletionAndLoggedDayWithinTheQuarter` | `last = logged`                                     | fails, alone of the 15 |

After the three restorations `git diff` showed only the round's changes in `PeriodReview.swift`, and the full Core suite was green.

## Method log

| Column          | Value                                                                                                                   |
| --------------- | ----------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-13                                                                                                              |
| Agent           | Claude Code (Opus 5.5); two `plan-critic` runs, one per plan revision                                                   |
| Prompts         | 3 to the first head (the start note, the design round, the decisions); 2 for round 1 (the fsck fix, the decisions file) |
| Δ lines         | +954 −47 production (907 net); tests, String Catalog +25 keys (+436 lines), fixtures, docs                              |
| Accepted as-is  | no: 21 findings in round 1, every one fixed                                                                             |
| Review findings | round 1 deep: 0 High, 7 Medium, 14 Low, 1 owner (decided fix (a))                                                       |
| Owner time      | n/a                                                                                                                     |
| Wall time       | n/a                                                                                                                     |
| Tokens / cost   | plan-critic: revision 1, 224,502 tokens; revision 2, 247,159 tokens; session n/a                                        |
| Notes           | See below.                                                                                                              |

Notes:

- **Red first, on assertions.**
  - Core: stub fields and a stub `PeriodReview.swift` compiled. 6 import and 43 review assertions failed; everything else stayed green. Then green.
  - Reader: a stub `activeLines: .kept` and the unread keys failed on assertions. Then green.
  - The store's contract test and the app test were written together with their code, so neither had a red run.
- **The design round's files** are the branch's first commit, unchanged; Prettier was clean on them. `check-refs` failed only while `year-review.md` was untracked.
- **Scripts on repository files.** Scratchpad scripts did several edits:
  - the catalog's 25 keys, after checking that a JSON round trip reproduces the file byte for byte and that its keys are sorted;
  - the Q4 fixture's `serves` and the budget fixture's `active_lines`;
  - the count changes in three reader tests;
  - the reader artifact test's helper.

  The port edit went through a script in `$TMPDIR`. Every other edit used the Edit or Write tool.

- **`VaultSnapshot`'s `activeLines` has a default, `.kept`,** against the plan's "no default". The default is the side that changes nothing; the reader passes the value explicitly, and a test pins `notRead().activeLines == .kept`. Without the default, every test that builds a snapshot would need changing.
- **The first review run was refused** before it started (exit 1): `git fsck` failed on a stale commit-graph chain that named 13 commits whose objects were gone, left by an interrupted maintenance. Every reachable object read fine. The owner rewrote the chain from his own terminal; the second run started and posted.
- **Round 1's scripts:** scratchpad scripts did the doc fixes in five files, two OmniFocus test counts, the slice file's counts, the store test's helpers and the app test's subtitle lines.
- **Live check:** the owner's, after the merge. It reports counts only: `moonshine-import vault`'s two new lines, then Q4 2026's outcomes against the owner's quarter note, yes or no.
- **Screenshots.** None in the PR: the sandbox cannot open the app. Demo shows the review with ⌘7, so the owner can take them in Demo mode.
