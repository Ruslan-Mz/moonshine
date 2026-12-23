---
slice: P2-LT2c-2
kind: product
class: risky
estimate: 870
factor: 1.11
at: 3358f43b73db93e2f23c1e9d5f93c4439ca34dc4
---

# P2-LT2c-2 — The add-time window

The second of LT2c's PRs (`docs/specs/phase-2-plan.md`, LT2c; plan `Claude outputs/next/lt2c-plan.md` revision 2 and its LT2c-2 delta `lt2c-2-plan-r3.md`; decisions `Claude outputs/next/lt2c-decisions.md`). The window on LT2c-1's rules: the evening's rows typed by keyboard alone in a sheet on Time, stored as one command with ⌘↩, undone with ⌘Z.

- **The wiring**: `AppEnvironment` gets the `CommandBus` on the app's store and a reader of aTimeLogger's mapping file (absent, invalid or read). `SourceFeed` keeps the newest read's time rows and unread days, reads the entries again after a command or an undo, and `reload()` no longer applies an import's entry read when a newer read (a command's) started meanwhile.
- **`AddTimeModel`**: the draft in memory across Esc, the day stepper, ⌘↩ through `AddTimeStoreResult`, ⌘Z on the Time window's undo manager (no Redo), "Undo the earlier list" (owner, 2026-12-22), the footer and the stored notice.
- **The sheet** (`AddTimeView`): the header and ⌘[ ⌘], the day's one-line summary and read note, the rows with their refusal or facts (overlaps included), the Activity field's completion list (the phone app's names, then names typed before) and the Line field's (lines and Life ops categories, prefix before word), and every key of `design/screens/add-time.md` § Keys except ⌘E. ⌘L and the toolbar button on Time.
- **The strings**: `AddTimeWords`, and 55 String Catalog keys in EN and RU, the RU of new ones a draft the owner confirms here.
- **ADR-0011's second writer**: the amendment of 2026-12-22 and `DataFolder.swift`'s comment; a contract test that a command leaves the imports' version alone, on both stores.
- **Moved out** (owner, 2026-12-22, option (b)): the strip, its legend, the tail and ⌘E go to LT2c-4, after LT2c-3 (the night in one list).

**Size.** The factor at `3358f43`, as `node scripts/method/slices.mjs` prints it, is 1.11: the median of P2-LT2c-1 1.42, U-8 0.72, P2-ATb 1.01, BK 1.23 and P2-LT2b 1.11. The estimate was ~870 raw × 1.11 ≈ 966: revision 2's 885 less the 15 of the inspector, which the plan delta `lt2c-2-plan-r3.md` dropped (PR #119 round 1 asked where 870 came from).

**Class: risky**: it adds the app's first command (the bus), a second writer to the store, and a guard on concurrent reads. Reviewed `deep`; the owner merges.

## Heads

| Head    | Net  | Added | Removed |
| ------- | ---- | ----- | ------- |
| first   | 1075 | 1086  | 11      |
| round-1 | 1214 | 1226  | 12      |

The work stopped once, before the first head, at 1124 net (+1135 −11), past the ~1100 stop line. The owner chose (b): the strip, the legend, the tail and ⌘E moved to LT2c-4 (−200), and both gaps found then closed here: the Line field's completion list and the ordering test of `reload()`'s guard.

First head, against `3358f43`: 1075 net, 1.24 × the raw estimate of 870, over the factored ~966 and **over the risky limit (~1050) by about 25**, under the stop line (~1100); the owner was told before the push.

Against revision 2's table (`lt2c-plan.md`: wiring 90 · reload guard 15 · AddTimeScreen 230 · AddTimeView 270 · AddTimeStrip 140 · AddTimeCompletion 60 · Time and View menu 80; the strip's 140 moved out):

- `Week/AddTimeView.swift` 441 (planned 270): the keyboard (↑↓ through the list or the rows, → for the chain, Tab and ↩ adding a row, ⌘⌫) and the second completion list.
- The plan's `AddTimeScreen` became `Week/AddTimeModel.swift` 235 and `Week/AddTimeWords.swift` 202 (planned 230 together): every sentence of the sheet as its own function, in both languages' forms.
- `Week/AddTimeCompletion.swift` 59 (60), `Week/TimeWeekView.swift` +68 and `ViewCommands.swift` +16 (Time and View menu 80), `DemoEnvironment.swift` +29 −5, `SourceFeed.swift` +25 −3, `LiveEnvironment.swift` +4 −1, `RootView.swift` +3 −1, `AppModel.swift` +2, `DataFolder.swift` +2 −1 (comment).
- **String Catalog**, counted apart (owner, 2026-10-20): `Localizable.xcstrings` +1043 −19, written by two scripts in the session scratchpad that insert keys at their sorted places and remove the band's, never touching another key.
- Not counted: tests (`AddTimeModelTests.swift` +242, 8 tests; `CommandStoreContractTests.swift` +17), documents.

The `round-1` head, with round 1's author fixes and the owner's decision, is 1214 net, 1.40 × the estimate; review fixes may take a PR past the limit without a split (CLAUDE.md, Pull requests), and the owner accepted the size (`Claude outputs/next/pr119-round1.md`). Against the reviewed head `6b67d4d`: `AddTimeView.swift` +99 −32 (the list drawn once over the grid, Tab and ⌘⌫, focus after a refusal, the shown reason), `AddTimeModel.swift` +62 −6 (the context built once per change, the day's read state, the re-read after a failed store, when a reason shows), `SourceFeed.swift` +13 −2 (a read that threw, the revision), `AddTimeWords.swift` +7 −2, `AddTimeCompletion.swift` +1 −1. Catalog +1039 −31 (the Line list's own hint key went). Tests: `AddTimeModelTests.swift` +528, 21 tests, on a scripted store.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 11     | 11  | 1     |

Round 1, headless, on `6b67d4d`: 31 found, 22 after merging duplicates; 12 Medium sent to verification, 11 confirmed and 1 plausible, dropped. 2.0 confirmed per 100 production lines at the first head (22 / 1075).

- The ones that mattered most: ⌘⌫ never deleted a row (the Mac's Backspace is U+007F, not `KeyEquivalent.delete`); the completion list drew under the rows after it; and one unreadable row from any day made every day say its count may be short.
- The owner's one: whether a row's refusal shows while it is typed or only after ⌘↩. The owner chose neither as written: no reason in the row that has the keyboard, at once in a row left, and in every refused row after a refused ⌘↩ until fixed. Red first: with the rule forced live, `aReasonWaitsUntilTheRowIsLeftOrConfirmed` failed on the three focused-row expectations only.
- Two slips, accepted by the owner: one test line changed with `sed -i`, and short scratchpad scripts for one slice-file sentence, `design/copy.md` and the catalog.

## Method log

| Column          | Value                                                                   |
| --------------- | ----------------------------------------------------------------------- |
| Date            | 2026-12-22                                                              |
| Agent           | Claude Code (Opus 5.5); no subagent (the plan's critic ran for LT2c)    |
| Prompts         | 4: the start, "115 is merged", the size decision, round 1's decision    |
| Δ lines         | +1086 −11 production (1075 net); catalog, tests and documents beside it |
| Accepted as-is  | n/a                                                                     |
| Review findings | n/a                                                                     |
| Owner time      | n/a                                                                     |
| Wall time       | n/a                                                                     |
| Tokens / cost   | n/a                                                                     |
| Notes           | See below.                                                              |

Notes:

- **Red first** for `reload()`'s guard: with the comparison made always true, `anOlderReloadReadNeverReplacesACommandsNewerRead` failed on its last expectation: after the import's held read ended, Time no longer showed the typed entry. Green with the guard back.
- **The compiler** gave up on `TimeWeekView`'s body ("failed to produce diagnostic") once the sheet, the button and the notice were in it; they moved into one `ViewModifier` with explicit types.
- **A wall-clock bound** missed once in the red run: `BackupTests.aLookThatCopiesNothingIsNotHeld` took 30.005 s against its 30 s (not this slice's code; CLAUDE.md's rule on tight bounds).
- **No nested lines** to leave out of the Line field's list: ADR-0019's nesting is not built yet.
- **CI's vault-write check** read the sheet's own `open()` helper in `TimeWeekView.swift` as the C call `open`. It is renamed `present()`: it only calls `AddTimeModel.open(undoManager:)`, so nothing else changes. The check had not been run locally before the push.
