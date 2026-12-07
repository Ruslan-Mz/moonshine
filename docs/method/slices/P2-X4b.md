---
slice: P2-X4b
kind: product
class: risky
estimate: 266
factor: 1.37
at: 99923a9a95385d36dc3c74f39580ad95ebb608f6
---

# P2-X4b — the hours workbook in Settings → Data and the status bar

The second half of X4 (plan revision 2, § 4; split under the owner's rule of 2026-12-05, `Claude outputs/next/x4-decisions.md`: split only when the estimate × the factor exceeds ~1050, stop at ~1100 while building; it replaces rule 2's "above ~1000, split in the plan" and the ~1050 stop until the next `CLAUDE.md` PR writes it there). The plan sized X4b at ~266 × 1.45 ≈ 386 at X4a's branch point. The factor at this branch point (`99923a9`, X4a merged), as `node scripts/method/slices.mjs` prints it, is 1.37: P2-X4a 1.04, P2-X3 1.37, P2-X1b 1.46, U-1 1.15, P2-LT2a 1.45; so ~266 × 1.37 ≈ 364. Risky: the app now reads an outside file, the workbook, through a bookmark it stores. `main` had changed nothing the plan relied on since its approval, so no new plan or critic run (owner, 2026-12-07).

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 311 | 334   | 23      |
| round-1           | 321 | 344   | 23      |
| round-1 decisions | 325 | 348   | 23      |

First head, against `main`: 311 net, 1.17 × the estimate, under the ~364 planned. The `round-1` head, with round 1's author fixes, is 321 net, 1.21 × the estimate: `WorkbookFile.swift` +12 −4 (a stale bookmark that cannot be made again still reads the file; a bookmark that does not resolve reads the mapping file first), `SourceFeed.swift` +3 −1 (the step's status is read before `reload()` moves `lastImport`).

- `Live/WorkbookFile.swift` +108, new: the bookmark (`WorkbookFile`, as `VaultFolder` keeps the vault's) and the source (`BookmarkedWorkbook`: the bookmark resolved for each `stamps()` and `read()`, its scope started, then `ExcelTimeSource` with the data folder's `excel-mapping.yaml`; a bookmark that does not resolve reads as the file not found);
- `Settings/SettingsView.swift` +115 −6: the Hours workbook row, one file picker for both rows, `WorkbookLine` and `WorkbookReason`;
- `AppModel.swift` +45 −6: `workbookBookmark` in `AppSettings` and `StandardSettings`, the model's `workbookFile`, `workbookStatus` and `chooseWorkbook`;
- `RootView.swift` +43 −2: the status bar's note after the vault's, and `WorkbookWords`, the sentences;
- `Live/LiveEnvironment.swift` +10 −3: Live passes the workbook; `DemoEnvironment.swift` +6 −6: `make` takes it with no default, Demo passes `nil`;
- `SourceFeed.swift` +4: the step's status, read after each committed import;
- `project.yml` +3: the app links `ExcelAdapter`.
- Not counted:
  - tests: +268 in `WorkbookFileTests` (new), +34 −4 in `LiveSourceTests` and `StatusBarTests`;
  - the String Catalog: 18 keys, EN and RU, +288 lines;
  - the docs: `design/screens/settings.md`, `design/copy.md` and the spec.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 3      | 12  | 1     |

Round 1 (PR #89, head `7870408`): 15 distinct findings after merging 20. All 7 Mediums went to the verifiers and all 7 were confirmed; 4 were lowered to Low. The 8 Lows were not verified.

- **Medium, author, all three about tests:**
  - a choice in Live did not provably import;
  - the stale refresh's compare-and-set had no test;
  - the stale step's test could not fail.

  All three fixed: four tests added, one rewritten.

- **Low, author:** eight fixed:
  - the mapping file first;
  - a stale bookmark that cannot be made again still reads;
  - the status read before `reload()`;
  - the phase-1 lines;
  - the platform claim marked "not seen live yet";
  - the drafted sentences marked;
  - the parent X4 ticked;
  - the main-actor test.

  Three deferred, with reasons in the answer:
  - `live` itself cannot be built in a test host;
  - `WorkbookWords` returns `Text`;
  - the two resolves heal on the next import.

- **Low, owner:** `notStored`'s "— press ⌘R to try again" repeats when a damaged stored row's key collides. It waits for the owner.

No High, so no round 2 (risky; owner, 2026-12-07). The owner's decisions (`Claude outputs/next/pr89-round1.md`): `notStored`'s next step reworded so it holds when the refusal repeats (`… — ⌘R tries again; if it repeats, a stored entry may be damaged`), with no kind of its own; the left-alone tail reworded (`… — one of their stored entries can't be read`); the other drafted words and the RU confirmed. The `round-1 decisions` head is these two strings: `RootView.swift` +6 −2, 325 net, 1.22 × the estimate; the String Catalog's two keys renamed, +5 −5.

## Method log

| Column          | Value                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Date            | 2026-12-07                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| Agent           | Claude Code (Opus 5.5); no subagents                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| Prompts         | 1 to the first head (the brief)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| Δ lines         | +334 −23 production (311 net); tests +302 −4; String Catalog +288; docs                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| Accepted as-is  | n/a (not reviewed yet)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Review findings | n/a (not reviewed yet)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Owner time      | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| Wall time       | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| Tokens / cost   | no subagents; session n/a                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| Notes           | Red first on assertions against stubs: the first `xcbuild test` stopped on three compile errors in the new test file (a helper name another test file already has, an actor property read without `await`, a parameter order); the second ran red, 15 of the 16 new tests failing and every existing test passing (the sixteenth asserts that the status bar says nothing, as the stub did); then green, 305 tests in 22 suites. Two sentences the plan did not word are drafted for the owner: months left alone (X4a's `leftAlone`; plan § 2 says the owner is told, § 4's table had no row) and a file whose bookmark cannot be made. A scratchpad script added the 18 catalog keys in the file's code-point order, since Edit cannot insert them sorted. |
