---
slice: TD-1
kind: product
class: risky
estimate: 605
factor: 1.61
at: c40c2ba25e813a4111c58708d09c4c8c77dedb5e
---

# TD-1 — The day's Core and its reading

The first of TD's three PRs (`docs/specs/phase-2-plan.md` § TD), from the architect's brief of 2026-12-31 (`Claude outputs/next/td-start.md`). It follows plan `Claude outputs/next/td-plan.md` revision 3, with the decisions of 2027-01-01 (`Claude outputs/next/td-decisions.md`). TD-1 draws nothing: the page is TD-2's and the inspector TD-3's.

- **`background` in the mapping:**
  - exactly `true` or `false`, as the budget note's `foundation`;
  - refused on `ignore` (`backgroundIgnored`);
  - `TimeLogMapping.backgroundNames` holds the names trimmed and in NFC, as U-10 joins them.
- **Each export's time**, from the `fstat` of the open its records come from (`BoundedFile.readStamped`, `TimeLogFile`, `TimeLogFolder`).
- **`TimeLogExportDays`**, from `TimeLogRows.read`:
  - each day's export;
  - the newest export's time and last day;
  - the days with a record not imported;
  - since round 1's decisions, the days with the phone's records and the newest export's records still running.
  - `ImportService.timeLogDays` is set only by a step that stored a whole read; `HoursState`, `SourceFeed` and `AppModel` carry it.
- **`DayBoundariesRead`** (decisions, addition 2): read, partly, not read, failed. `SourceFeed` reads the boundaries for the days of its entries, on their own.
- **`AppModel.dayCalendar()`**: a calendar feed per window.
- **`TimeDay`:**
  - the night and the pieces before waking;
  - the wake, and the span;
  - `Not tracked`, and the plain gap after the export on its last day (addition 1);
  - the order, the lanes and what lies on top, and the background's open stretches;
  - the bar, the lines list, the facts and the sums;
  - the phone's state, and what the page may show.
- **`CoreLayout`:** the height, the rows placed by pooling adjacent violators, and the layers.
- **The spec:** TD's entry; TM4 and TM5 narrowed. **The contract:** the key and the ignored activity.

**Class: risky:** it parses a file from outside the repository, and changes the exports' port and the import (CLAUDE.md rule 2). Reviewed `deep`; the owner merges. The PR text tells the owner to add `background: true` only after running this build (addition 5).

**One reading of the plan**, said in the PR: a day that is not the phone's shows the subtitle's sums and the lines, but no bar. The bar adds up to the span, and without `Not tracked` it would not.

**Size.** The factor at `c40c2ba`, as `node scripts/method/slices.mjs` printed it, is 1.61: the median of WD-2 2.49, P2-LT4b-1 1.83, WD 1.61, U-17 0.94 and P2-LT3d-2 1.03. The plan sized TD-1 at ~605 raw × 1.49 ≈ 900. At this branch point that is ≈ 974, still under the risky limit of ~1,050, so no split.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 626 | 649   | 23      |
| round-1           | 648 | 672   | 24      |
| round-1 decisions | 731 | 761   | 30      |
| main merged       | 731 | 761   | 30      |

`first`: 626 net, 1.03 × the estimate of 605.

- `TimeDay.swift` +426, new: `TimeDay` and its rules. The plan counted ~360, and the doc comments took about 60 more.
- `CoreLayout.swift` +45, new (plan ~70).
- `TimeLogRows.swift` +42 −3, `TimeLogSource.swift` +18 −3, `Importer.swift` +9 −2: the exports' days and times (plan ~35 and ~35).
- `DayBoundaries.swift` +27: `DayBoundariesRead` (plan: the wake, ~25).
- `TimeLogMapping.swift` +22 −3, `TimeLogMappingFile.swift` +17 −3, `DictationEval.swift` +3 −1: the key (plan ~25).
- `BoundedFile.swift` +10 −1, `TimeLogFolder.swift` +6 −6, `MoonShineImport.swift` +1 −1: the exports' time (plan ~30).
- `SourceFeed.swift` +13, `AppModel.swift` +10: the boundaries, the days and a feed per window (plan ~25 for the feed).
- **Not counted:**
  - tests: Core +916 −72, with `TimeDayTests` 570 and `CoreLayoutTests` 132; Adapters +58 −3; the app +59 −6;
  - `background: false` added to 61 existing calls of `TimeLogRule`;
  - the fixture +1 −1;
  - the spec +20 −2 and the contract +3 −1.

## Tests first

- **Stubs first:**
  - `TimeDay` empty, `CoreLayout` returning its targets;
  - the rule without `background`, the export without a time (`.distantPast`);
  - `TimeLogExportDays` empty, the import never setting it, `DayBoundariesRead.rows(of:)` nil.
- **The red run**, all on assertions:
  - Core: 38 new or changed tests failed with 211 issues, out of 80 in their four suites. They are all 25 of `TimeDayTests`, all 9 of `CoreLayoutTests`, three of `TimeLogRowsTests` (`eachDayKeepsTheTimeOfTheExportThatGivesIt`, `aMappingNamesItsBackgroundActivities`, `aMappingRefusesWhatItCannotUse`) and `onlyAStoredWholeReadSetsTheExportsTimes`.
  - Adapters: four tests, `aRulesBackgroundIsTrueOrFalse`, `theFixtureReads`, `eachExportCarriesItsTime` and `theReadGivesTheOpenFilesTime`.
- **Swift Testing trapped** on some failing expectations before that run could finish ("found nil while implicitly unwrapping"). The traps were an optional chain compared with a product such as `150 * 60`, and a tuple compared with `==`. Those expectations now compare values computed first. The run above is the one that finished.
- **Green on the stub by construction:** `noExportReadHasNoNewest`.
- **Six rules broken by hand, in one run,** failed 13 tests with 27 issues. Each break failed the test that holds its rule:
  - a newest time with no export: `noExportReadHasNoNewest`, 1;
  - the phone's record ranked before the typed one: `theOrderDecidesEveryTie`, 6;
  - the night not joined to the evening before: `theNightIsJoinedOverMidnightAndPinned`, 1;
  - the day window taken as a wake: `theDayWindowNeverWakes`, 1, and the Thursday's and the failed reads' tests;
  - the export's time kept with nothing after it: `afterTheExportOnItsLastDayIsAPlainGap`, 1;
  - the background's names untrimmed: `aMappingNamesItsBackgroundActivities`, 1.
  - The sources were restored from copies in the session scratchpad.
- **The app's two tests were written with the code:** `CalendarFeedTests.eachDayWindowReadsItsOwnDay` and `LoggedTimeFeedTests.theDayBoundariesAreReadOnTheirOwn` (in `LiveSourceTests.swift`). In one `xcbuild test` run with both rules broken, each failed and nothing else did (752 of 754 passed):
  - `dayCalendar()` giving the model's one feed;
  - the boundaries read and never kept.
  - The two sources were restored from copies.
- **Then green:**
  - Core 1,334 of 1,334; Adapters all;
  - the app 754 tests in 843 runs (`xcbuild test`);
  - `swift format lint --strict` clean; every changed Swift file is the formatter's output.

**CI on the merged head** (`cf7ff66`) failed in `docs`, and only there. `scripts/plain-rules.test.mjs` pins the files of `Core/Derived/` (P-GQ item 4): a new file there is the owner's to place, and the approved plan placed `TimeDay.swift` and `CoreLayout.swift` there.

- The next commit adds both to the list, with a dated line as the earlier slices did. This PR is risky, so the owner merges it and sees the list change.
- The script tests were not run locally before the first push; `node --test scripts/plain-rules.test.mjs` now passes, 849 of 849.
- Locally `scripts/check-calendar-isolation.test.mjs` fails in the sandbox, because swiftc can't write its module cache there. CI's `swift` job runs it and passed.

`round-1`: 648 net, +22 for round 1's author fixes, counted against `origin/main` after the merge. `TimeDay.swift` +26 −12 (the night across a stored wake, its start marked unknown, the cutover's precedence) and `SourceFeed.swift` +10 −2 (the days published with their rows). Tests +153 −5; the spec +6 −4, the design +4 −4.

`round-1 decisions`: 731 net, +83 for the owner's two decisions, counted against `origin/main` as above:

- `TimeLogRows.swift` +48 −2: the running records' starts and the days with records;
- `TimeDay.swift` +32 −11: the phone's reach and the plain gaps;
- `DayBoundaries.swift` +22 −6: which Sleep wakes the day.
- Not counted: tests +220 −16; the spec +5 −5, ADR-0022 and ADR-0023 +1 −1 each, the design and the contract +1 −1 each.

`main merged`: 731 net, counted against `origin/main` after #150. The stored-wake fix swaps six lines of `TimeDay.swift` for six (§ Main brought in); tests +17.

## Main brought in

`1159b7a` merges origin/main (#145, U-19a) after the first push. It is not part of this PR's change. The PR had no CI run: it conflicted with `main` in one place, `docs/specs/phase-2-plan.md`'s TM5.

- This PR's title and its sentence on TD are kept, with `main`'s restore by id.
- `main`'s last bullet, "TM5 keeps the Day view", now reads "TM5 keeps editing in the Day view", since the view comes with TD.
- `AppModel.swift` merged without a conflict. No code of `main`'s builds a `TimeLogRule` or a snapshot.
- On the merged head: Core 1,360 of 1,360, Adapters all, and the app 774 tests in 863 runs.

`e61c6a6` merges origin/main (#150, U-19b-1) after the architect read `pr149-fix.diff` (`Claude outputs/next/pr149-merge.md`, 2027-01-02). It is not part of this PR's change. It conflicted where #150 and this PR changed the same rule:

- **`DayBoundaries.swift`:** `main`'s `source(_:)` and this PR's Sleep rule are both kept.
- **The spec's LT2b line, ADR-0022 § The day and ADR-0023 § Adherence:** `main`'s sentence, with this PR's Sleep clause in place of the old one, the same in all three. A script in the session scratchpad resolved all three, refusing unless it found the clause exactly once.
- **What git did not show** (the architect's note): #150 gives a typed waking the source `.manual`, and `TimeDay` took only Health and dictation as a stored waking, so a typed one would not join the night it lies in.
  - The commit after the merge is this PR's own: `TimeDay` takes #150's `DayBoundaries.storedWake`, every stated source.
  - `aTypedWakingJoinsTheNightAsADictatedOne` failed on the merged code, with 3 issues, and was the only test that failed in its two suites.
  - TD's waking bullet names the typed wake.
- **#148** is still open, so it is not in this merge.
- On the head: Core 1,438 of 1,438, Adapters all, and the app 775 tests in 864 runs.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 5      | 12  | 2     |

Round 1 (headless, `deep`, at `db38cd2`): 28 findings reported, 18 after merging; 9 verified, 7 confirmed (2 lowered to Low), 2 refuted. The agents worked on a `git archive` export: `git worktree add` was refused in the headless run. The whole Core suite passed there.

**The author's findings, fixed in the `round-1` head.** Red means the test failed against `db38cd2`'s code. Green there means the shipped code was right, and the test was shown red with its rule broken by hand: six such breaks in one run failed the six tests with 8 issues, and nothing else.

- **Medium:** a night's Sleep that began after midnight, with a stored wake inside it, stood in the column and the bar.
  - Such a Sleep is now the night, pinned, and waking is its end.
  - `aSleepAfterMidnightAcrossTheWakeIsTheNight`, red with 4 issues.
- **Medium:** no test held the slots' order, kinds and targets.
  - `theSlotsGoInOrderAndAimRight`; red with the targets moved to the records' ends.
- **Medium:** no test held a record across the wake starting the span.
  - `aRecordAcrossTheWakeStartsTheSpan`; red without the `min`.
- **Low:** a day before `from` was `unreadable` after a failed step.
  - The cutover is compared first.
  - `thePhonesStates`, red with 3 issues.
- **Low:** no test had a dictated wake.
  - `aDictatedWakeWakesTheDay`; red with dictation left out.
- **Low:** the night's start became 00:00 when the day before did not read.
  - `Pinned.startKnown` is false then.
  - `theNightsStartIsKnownOnlyFromADayRead`, red with 2 issues.
- **Low:** no test freed a lane inside a group.
  - `aFreedLaneIsTakenAgain`; red with lanes never reused.
- **Low:** no test for estimates, nor for a background reaching its floor.
  - `estimatesNeverShow`; red with estimates kept.
  - `aBackgroundKeepsItsFactWhenItReachesAFloor`; red with the floor's fact overwriting.
- **Low:** `timeLogDays` was shown before the rows it describes.
  - It is now published with the rows, or at once when no row changed.
  - `LoggedTimeFeedTests.theExportsDaysReachTheModel`, a new app test of the wiring; red with both publishes removed (774 of 775 passed).
- **Low, the spec:**
  - the bar adds up to the span less the plain gap;
  - a day before `from`, and when it has no span;
  - TD in the build order, and the Day view's place in TM4–TM6.
- **Low, the design:**
  - the bar's four parts (`time.md:75`, `:153`, `copy.md`);
  - `DayBoundaries.resolve`'s reader (`time.md:112`).

At `round-1`: Core 1,368 of 1,368, and the app 775 tests in 864 runs.

**The owner's findings** are in `Claude outputs/next/pr149-owner-findings.md`. Their decisions are in `Claude outputs/next/pr149-round1.md` (the architect for the owner, 2027-01-02), and the `round-1 decisions` head applies them.

- **`TimeDay.swift:159`, which Sleep entry wakes the Day: (b), with a simpler rule.** It lives in `DayBoundaries.resolve`: a Sleep entry wakes the day when no other record of the day starts between 06:00 and it, and of those that do, the latest end is the wake.
  - One reading, said in the PR: another record is one that is no Sleep entry. So Sleep entries with nothing else between them wake the day at the last one's end.
  - Each row of the decision's table is a test in `DayBoundariesTests`: `aNapAfterARecordFromSixIsNoWake`, `aNightSplitInTwoWakesAtTheSecondPiecesEnd`, `aSleepAfterTheAlarmWithNothingBetweenWakesAtItsEnd` and `aSleepAfterRecordsThatBeganBeforeSixWakesAtItsEnd`.
  - The review's two cases run through the Day: `aNapAfterTheDayBeganIsARecord` and `aNightSplitBeforeTheAlarmWakesAtItsLastPiece`.
  - LT2b's line says the rule, and so do ADR-0022 § The day and ADR-0023 § Adherence, which state it in the same words.
  - LT2b's nap test had no record between the night and the nap, so under this rule the nap would wake the day. It gains one, and its name says the rule.
- **`:205`, a record running at the export: (a), with the two refinements.**
  - `TimeLogExportDays.running` holds the newest export's earliest running start, its day in the mapping's zone, and the earliest start of one that is no background. A start in the hour the zone skips counts from its day's start.
  - `TimeLogExportDays.recordDays` holds the days with the phone's records.
  - `TimeDay.Phone.given` carries `Known`. From `plainFrom`, the earlier of the export's time and the running start, a gap is plain. `until`, the time the page names, is the earliest running record that is no background, else the export's time.
  - A day after the running start's day stays given when it has the phone's records, and is not given yet when it has none.
  - Tests: `TimeLogRowsTests.theNewestExportKeepsItsRunningRecordsStarts`, and in `TimeDayTests`: `aRecordRunningAtTheExport`, `aBackgroundRunningIsNoKnownUntil` and `aRecordRunningAtTheExportIsNoGap`, the review's case through the import.
- **Red first:**
  - Against a stub (the new types with the old behaviour), 11 tests failed with 29 issues, all on assertions, out of 91 in their three suites.
  - Two rules passed on the stub, and were shown red with the rule broken by hand, in one run:
    - records before 06:00 counted: `aSleepAfterRecordsThatBeganBeforeSixWakesAtItsEnd`, 1 issue;
    - the oldest export's running records taken: `theNewestExportKeepsItsRunningRecordsStarts`, 5 issues.
  - Nothing else failed, and the sources were restored from copies.
- **#150 (U-19b-1)** changes the same sentence of the spec and both ADRs, and the same function. Whichever merges second resolves the conflict.

At `round-1 decisions`: Core 1,378 of 1,378, Adapters all, and the app 775 tests in 864 runs.

## Method log

| Column          | Value                                                                                                                                                               |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2027-01-01                                                                                                                                                          |
| Agent           | Claude Code (Opus 5.5); TD's plan-critic once, on revision 1 (the plan covers TD-1, TD-2 and TD-3)                                                                  |
| Prompts         | 3 (the message that started TD-1 after #147's merge, a "continue" after the usage limit reset, and round 1's decisions; TD's approval is counted in WD-2's file)    |
| Δ lines         | +649 −23 production (626 net) at `first`; tests +1,033 −81; docs +23 −3 besides this file                                                                           |
| Accepted as-is  | n/a until the review                                                                                                                                                |
| Review findings | Round 1 (`deep`): 0 High, 5 Medium (2 the owner's), 12 Low; each one fixed, the owner's two by his decisions                                                        |
| Owner time      | n/a                                                                                                                                                                 |
| Wall time       | n/a                                                                                                                                                                 |
| Tokens / cost   | TD's plan-critic 300,683 and its code inventory (Explore) 216,768, for the three PRs; the session's cost n/a                                                        |
| Notes           | 2027-01-01. The pictures of the Thursday are drawn before TD-2's review, with TD-2's page; TD-1 has none to draw. Swift Testing's traps are noted in § Tests first. |
