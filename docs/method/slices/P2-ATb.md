---
slice: P2-ATb
kind: product
class: risky
estimate: 747
factor: 1.11
at: 1d5ab43c4c90eee82b23938c6e0b933575ed2c4a
---

# P2-ATb — aTimeLogger's exports: the store, the import and Settings

The second of AT's two PRs (`docs/specs/phase-2-plan.md` → AT; contract `docs/discovery/atimelogger-contract.md`; plan `Claude outputs/next/at-plan.md` revisions 3 and 4; decisions `Claude outputs/next/at-decisions.md`). It stores the entries AT-a reads, adds the Settings row and the status bar's note, lists aTimeLogger's activities in the two inspectors, and gives the workbook its last day (`until`, decision 6).

The factor at the branch point, as `node scripts/method/slices.mjs` prints it, is 1.11: the median of BK 1.23, P2-LT2b 1.11, P2-ATa 1.12, R1-Yd 0.59 and U-7 0.64. Revision 3 sized AT-b at ~650 × 0.82 ≈ 533; revision 4 re-estimated it from the code on `main` at 747 raw × 1.11 ≈ 829, under the risky limit (~1050).

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 707 | 776   | 69      |
| round-1           | 735 | 807   | 72      |
| round-1 decisions | 754 | 830   | 76      |
| round-2           | 756 | 832   | 76      |

First head, against `main`: 707 net, 0.95 × the raw estimate.

- Core:
  - `Services/TimeLogStore.swift` +199, new: the counts, the status, the key, the step and the change by day;
  - `Services/Importer.swift` +25 −2: the step after the workbook's;
  - `Services/WorkbookRows.swift` +17 −4, `Services/WorkbookStore.swift` +12 −5, `Domain/WorkbookMapping.swift` +6 −2: `until`;
  - `Derived/TimeWeek.swift` +16 −4: the native side's items.
- Adapters:
  - `SQLiteStore/TimeRecords.swift` +32 −8: aTimeLogger's key text;
  - `ObsidianAdapter/WorkbookMappingFile.swift` +18 −3 and `TimeLogMappingFile.swift` +1 −9: `until`, one day reader for both files;
  - `moonshine-import/MoonShineImport.swift` +70 −13: `timelog` imports twice into the copy and reads the days back; the workbook's month line counts `afterEnd`.
- App: `Settings/TimeLogRow.swift` +184, new (the row, its reasons and words); `Live/TimeLogExports.swift` +94, new (the bookmark and the source); `AppModel.swift` +38 −3; `Week/TimeWeekView.swift` +33 −5; `RootView.swift` +8 −3; `DemoEnvironment.swift` +7 −5; `Live/LiveEnvironment.swift` +7 −2; `SettingsView.swift` +3 −1; `SourceFeed.swift` +3; `project.yml` +3.
- Not counted: tests (four new files, nine changed), the documents, and the String Catalog: +432 lines, 27 keys in EN and RU (owner, 2026-10-20).

The `round-1` head, with round 1's author fixes, is 735 net, 0.98 × the estimate: `TimeLogStore.swift` +15 −4 (a day before `from` with a row that does not read is left alone, and the cutover is then not recorded as cleared) and `WorkbookRows.swift` +20 −3 (`until` for header, unlabelled and line-less item rows).

The `round-1 decisions` head has the owner's three fixes: 754 net, 1.01 × the estimate. They touch `Week/TimeWeekView.swift` +26 −11 and `Week/YearReviewView.swift` +2 −3 (each side's total above its items, and the hint), `Derived/TimeWeek.swift` +5 −1 (`hasTimeLogItems`), and `Settings/TimeLogRow.swift` +3 −2 (the caption). The String Catalog changes one key.

## Review

| Round | Mode     | High | Medium | Low | Owner |
| ----- | -------- | ---- | ------ | --- | ----- |
| 1     | deep     | 1    | 8      | 9   | 4     |
| 2     | standard | 0    | 2      | 3   | 0     |

Round 1 (PR #113, head `0fa6e66`): 18 findings after merging 26; ten High and Medium findings were verified, and all ten were confirmed (one lowered to Low). That is 2.5 confirmed per 100 production lines at the first head (18 / 707).

- The High is rule 4: `until` and the native items were written before their tests. **Exception, owner, 2026-12-22 (`Claude outputs/next/pr113-round1.md`): keep.** The tests exist, and each was proven by a deliberate break that failed it; reverting the code to replay the order adds nothing. The rule stands for the next slice.
- The owner's three other decisions, fixed:
  - the removed count reads "the last read of the exports" and stays until the next read (fix b);
  - each side's total sits directly above its own items in both inspectors;
  - the `atimelogger-mapping.yaml` hint shows only with an aTimeLogger activity in the list.

  `hasTimeLogItems` went red first on an assertion.

Round 2 (head `4e46a8b`, standard): no High and no owner finding, so no round 3. Six findings after merging nine; three Mediums were verified, two confirmed and one refuted. Both confirmed Mediums came from round 1's `until` fix:

- a regression: with any `until`, a line-less item row holding no value no longer raised `unknownLine`, so its month could read clean and lose stored entries;
- an untested boundary: no value on or before `until` in a header, an unlabelled row or a line-less item.

Both are fixed after the round (`WorkbookRows.swift` +4 −2, 756 net). One new test went red first, and the reviewer's break of the boundary fails it. The three Lows were wording: `copy.md`, the spec's `until` exception and the PR description.

- Two Mediums were contract gaps, both now red-first fixed:
  - `from`'s clear-out removed entries from a day whose stored row did not read;
  - `until` still counted header and unlabelled cells after it as problems.
- Five Mediums were untested branches or wiring. Their new tests were proven by six deliberate breaks; five failed their own test. The sixth (the incomplete read's record) could not change behaviour, so the expression was simplified, and the reviewer's own break (recording `from` after every read) fails the extended test.

## Method log

| Column          | Value                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-22                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| Agent           | Claude Code (Opus 5.5); no subagent                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| Prompts         | 2 to the first head (the start; "continue" after an interruption)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| Δ lines         | +776 −69 production (707 net); tests, docs and the String Catalog apart                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Accepted as-is  | no: round 1 fixes in two production files                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| Review findings | round 1 deep: 1 High, 8 Medium, 9 Low (4 owner)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| Owner time      | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| Wall time       | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| Tokens / cost   | no subagent; session n/a                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| Notes           | No critic run: it ran on the whole plan for AT-a, and the owner asked for revision 4's changes only. Red first on assertions for the store change: 14 of 15 tests failed against a stub, then green. `until` (rows and store change) and the native items were written before their tests; three deliberate breaks, one per piece, each failed its own test, then were reverted. The key text and the live check's import were written with their tests. The String Catalog keys were placed by a script in the scratchpad (the file's key order matched no plain comparator, so the new keys sit by code-point order); its RU follows `design/copy.md`'s terms. The first app build failed on a test call that `AppEnvironment.live`'s new parameter missed. |
