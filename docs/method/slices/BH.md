---
slice: BH
kind: product
class: risky
estimate: 402
factor: 1.27
at: f5f4757e9669a476c964dec7c7ae3adabf676d35
---

# BH — What was planned, kept

The record of the plan (`docs/specs/phase-2-plan.md` → BH), from plan `Claude outputs/next/bh-plan.md` revision 2 with the decisions of `Claude outputs/next/bh-decisions.md` (2026-12-25) and items 1 and 2 of `design-lines-decisions.md`. Wanted in `main` before 2027-01-01, when the new year's budgets are written. No view and no new string: L-3 reads it.

- **`sleep_h_day`** in the budget note (vault contract v0.9): above 0 and at most 24; an invalid value is its own `invalidValue` and the lines are read all the same. `VaultSnapshot.sleep` has no default, so no reader can leave it out; Demo's note says 7.5, invented (`design/demo-data.md`). The live check says only present, absent, invalid or not read.
- **The record:** `plan_day` and `plan_line` (`v7`), written in `Store.commit`'s transaction from a clean read, one record a day and only on a change (order included); a change undone on its day leaves none. `PlanHistory.change(for:on:stored:)` decides it and `PlanHistory.plan(on:in:)` answers "the plan on day D", read through `PlanStore`, beside `Store` as `CaptureStore` is.
- **A held removal** (owner, `bh-decisions.md` 1): the record holds the lines as the import stores them, the held lines as stored and in the stored order, so a new budget is dated the day it was written and a broken edit never writes lines as gone.
- **A damaged day** is left out and counted, still counts as the newest day, and is rewritten by the next commit that day; a read never throws for it.
- **Documents:** the vault contract v0.9, the fixture's note, `design/demo-data.md`, ADR-0002's amendment of 2026-12-25, ARCHITECTURE.md's domain table, `docs/setup/backup.md` (a copy holds the record; a restore loses the records after it) and the spec entry, with the known limit of a clock once far ahead (owner, 2026-12-25; no code).

**Size.** The factor at `f5f4757`, as `node scripts/method/slices.mjs` prints it, is 1.27: the median of P2-LT3a 1.10, U-10 1.00, P2-LT2c-3 1.27, P2-LT1b 1.71 and P2-LT2c-2 1.40. The plan was ~402 raw × 1.27 ≈ 511, under the risky limit of ~1050.

**Class: risky**: it parses a new vault key and changes what is stored. Reviewed `deep`; the owner merges.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 370 | 381   | 11      |
| round-1           | 383 | 394   | 11      |
| round-1 decisions | 414 | 425   | 11      |

The first head against `main`: 370 net, 0.92 × the raw estimate of 402.

- Core 190 net (196 before round 1, a sum error), `MoonShineFixtures` included: `Domain/PlanHistory.swift` 137, `Ports/Ports.swift` +19 −4 (`SleepRead`, `VaultSnapshot.sleep`), `Services/Importer.swift` +15 −1, `Domain/Entities.swift` +6 −1 (`Workspace.planRead`), `InMemoryStore.swift` +18 −1, `DemoVault.swift` +3 −1.
- Adapters 180 net: `SQLiteStore/PlanRecords.swift` 119, `Schema.swift` +29 (`v7`), `SQLiteStore.swift` +3, `ObsidianAdapter/ObsidianVault.swift` +20 −3, `BudgetNote.swift` +12.
- Not counted: tests (four new files, `sleep:` added at nine snapshot call sites, the migration lists and the report's golden list) and documents. No String Catalog change.
- Round 1's fixes, `e181242` to `f03163b`: +17 −4 production (`Redacted` on four types, the range guard in `PlanHistory`), 383 net against `main`.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 3      | 8   | 1     |

Round 1 (headless, `deep`, at `e181242`): 14 found across eight lenses, 11 after merging; 4 Mediums to two verifiers, all confirmed, one lowered to Low and made the owner finding. Confirmed author Mediums, all fixed: no store test pinned the line order (the two test ids sorted in plan order); nothing tested the read-back range checks or the 16-byte id; `aPlanPrintsNoValue` could not fail for `PlanContent` or `PlanRead`. The owner finding: a day covered by an unreadable record answers with the earlier record's plan, as valid (`Claude outputs/next/pr128-owner-findings.md`). The author Lows, all taken: the held-removal sentence narrowed to more than three lines; L-3, L-1b and rule 8 named as follow-ups in the spec; the ADR amendment says the plan rows are hard-deleted too; Core's net count corrected; `Redacted` on `PlanChange`, `PlanOnDay`, `StoredPlans` and `SleepRead`; an out-of-range value from any reader writes no record, so both stores keep the import alike; test 16 gained complete lines with no budget note. No High, so no round 2 by the rounds table.

The owner's decision (`Claude outputs/next/pr128-round1.md`, 2026-12-26): (b). `StoredPlans` names the stored days that did not read back (a day whose date does not read is counted only); `plan(on:in:)` takes `StoredPlans` and answers `.unknown(from:)` for a day covered by one, and `.beforeFirst` names the first stored day, read back or not. The architect's own finding, the same fact in `change(for:on:stored:)`: an undo on its day removed today's record even when the stored day before it was damaged, leaving today to the damaged one; it now writes the record. `f982144` to `714401b`: +45 −14 production, 414 net against `main`. No round 2; the architect reads `pr128-fix-2.diff`, then the owner merges.

## Method log

| Column          | Value                                                                                                    |
| --------------- | -------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-25                                                                                               |
| Agent           | Claude Code (Opus 5.5); subagents: plan-critic (196,363 tokens)                                          |
| Prompts         | 2: "Next is BH … Plan now; code once #123 is in main"; "#123 is in main … approved with bh-decisions.md" |
| Δ lines         | +381 −11 production (370 net); tests and documents beside them                                           |
| Accepted as-is  | n/a                                                                                                      |
| Review findings | round 1: 3 Medium, 8 Low (1 owner)                                                                       |
| Owner time      | n/a                                                                                                      |
| Wall time       | n/a                                                                                                      |
| Tokens / cost   | subagents 196,363 tokens; session n/a                                                                    |
| Notes           | See below.                                                                                               |

Notes:

- **The planning session** (2026-12-25, this session): revision 1 went to plan-critic once (verdict "needs the owner": 2 owner findings, 10 author findings, 3 of revision 1's questions answered from the repository). Revision 2 took in all ten. The owner's decisions: a held removal is neither of the plan's options but the lines as the import stores them; the tables outside `changes`; rule 8's list gains `sleep_h_day` in L-1b, not here; one known limit named in the spec.
- **Red first.** Every test came before its code, against stubs that compiled and said nothing (`PlanHistory` returned `.nothing` and `.none`, the Importer no plan, the reader `.kept`, both stores an empty record list and no write). Core: 16 of 20 failed, on assertions. Adapters: 12 of 20 failed. The tests green at the stub pin "nothing happens" (tests 2, 15, 16, 26, the refused and failed commits, sleep kept without a budget note); each was then shown failing with its rule broken (below).
- **Each new rule broken once** (rule 4, before the review), in four batches by a script in the session scratchpad, the sources restored with `git checkout` after each:
  - _Batch 1_: the undo on its day removed → `aChangeUndoneOnItsDayLeavesNoRecordForThatDay`; `beforeFirst` answered as none → `aDayBeforeTheFirstRecordSaysSoAndNamesIt`; `Redacted` off the record → `aPlanPrintsNoValue`; the clean-read rule without `isComplete` → `aReadThatIsNotCleanCarriesNoPlan`; a sleep of 0 accepted → `aBadSleepValueIsItsOwnProblemAndTheLinesAreRead`; no budget note read as none → `sleepIsKeptWithoutABudgetNote`; the state check dropped from `plan_line` → `theSchemaRefusesABadDayStateOrNumber`; the backup emptied of the record → `aBackupCopyHoldsThePlan`.
  - _Batch 2_: "equal writes nothing" removed → `aReadThatChangesNothingWritesNothing`; an absent sleep keeping the last → `anAbsentSleepClearsIt`; an unknown day writing → `aDayWithoutALocalDayWritesNothing`; the Importer's sleep fixed to kept → `aCleanReadCarriesEveryLineInNoteOrderAndTheSleep`; the snapshot's sleep not wired → `theSnapshotCarriesTheSleepAndTheReportSaysOnlyWhetherItIsThere`; the in-memory record written before the version check → `aRefusedCommitWritesNoRecord` (inMemory).
  - _Batch 3_: the day taken from the clock alone → `aClockBehindTheNewestDayWritesIntoIt`; the Importer's plan from the lines read only → `aHeldRemovalCarriesTheLinesAsStored`; an invalid sleep labelled absent → `theSnapshotCarriesTheSleepAndTheReportSaysOnlyWhetherItIsThere`; SQLite writing a day without deleting it first → `aSecondCommitOnTheSameDayReplacesTheRecord` (sqlite) and `aDamagedTodayIsRewrittenAndTheImportCommits`; the in-memory store ignoring an undo on its day → `aSecondCommitOnTheSameDayReplacesTheRecord` (inMemory).
  - _Batch 4_: an invalid sleep recorded as none → `anInvalidSleepKeepsTheNewestRecordsSleepAndOnTheFirstRecordIsNone`; "equal writes nothing" without checking that the newest stored day is the newest readable one → `aDamagedNewestDayIsRewrittenTodayOrFollowedByANewDay`; SQLite writing the record in a transaction of its own before the import's → `aFailedCommitWritesNoRecord`.
  - Not pinned at the store: SQLite's count of a damaged day as the newest day. `PlanHistory`'s tests 7 and 8 pin the rule it feeds; a store test of a damaged day later than today would pin the count too.
- **Edits by script** (CLAUDE.md, File changes): the `VaultSnapshot` change in `Ports.swift` and the rename of `PlanHistory.write` to `change(for:)` (the vault-write check reads `write(` and `remove(` as file calls) were made by scripts in the session scratchpad; one `sed -i` on a test file, against the rule, before I went back to the Edit tool.
- **Round 1's fixes, red first.** The two new Core tests came before the code: `aPlanPrintsNoValue` (every plan type, with a sleep and a day planted where only that type holds them) and `aValueOutOfItsRangeWritesNothing` failed on 8 issues each, on assertions. The tests that pin behaviour the code already had were each shown failing with their rule broken in the sources (a scratchpad script, restored with `git checkout`): the store reading lines by id instead of by position → both contract tests; the read-back range checks removed → `aRowOutOfRangeLeavesItsDayOutAndNamesNoValue` (its six numeric cases); the budget-note condition removed from the Importer's guard → `aReadThatIsNotCleanCarriesNoPlan`. Two of its conditions cannot be shown failing alone: `vault.isRead`, since a snapshot not read always has unavailable lines, and the 16-byte check on `line_id`, since a shorter blob does not read as a UUID either.
- **The decision, red first** (2026-12-26). The tests came first, against the new API with the old behaviour (`unreadableDays` empty in the store, `plan(on:in:)` and the undo looking at readable records only): Core failed on 7 issues (a day on and after a damaged past record, a damaged first record before and inside it, only damaged days, the undo after a damaged day), the store on 13 (the named days in `aRowOutOfRangeLeavesItsDayOutAndNamesNoValue`, and new `aDamagedDayIsNamedUnlessItsDateDoesNotRead`). The code made them green. Green: Core 1062 tests in 80 suites, every Adapters suite; lint and every check clean.
- **Green** at the round-1 head, `main` merged in: Core 1059 tests in 80 suites; every Adapters suite (SQLiteStore 208). Lint and every check clean.
- **Green** at the first head: Core 1042 tests in 80 suites; every Adapters suite (SQLiteStore 206 tests in 15 suites); the app, 473 tests through `xcbuild test`. Lint, the Core import check, the vault-write check, the reference check and Prettier are clean.
