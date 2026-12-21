---
slice: P2-LT2b
kind: product
class: risky
estimate: 555
factor: 0.82
at: 8cfb2da8dacf44e7e44cc7e2e91b5a78fdc17ff9
---

# P2-LT2b — The command bus, the activity log and LogEntries

MoonShine's first native write path (`docs/specs/phase-2-plan.md`, LT2b; ADR-0013). From 2027-02-01 the owner types his evening into MoonShine; this slice stores a confirmed list as one command and undoes it exactly. Nothing in the app calls it yet: the add-time window is the next slice. No view changes.

- **`CommandBus` and `LogEntries`** (Core): a list of typed or dictated entries and dictated day boundaries, 1 to 200 rows. Its id and its rows' ids are made before it is confirmed.
- **`Store.run`, `undo` and `commands(limit:)`**, in both stores: the time rows and the log row in one transaction.
  - The same command again writes nothing (`alreadyDone`, `alreadyUndone`); while it is done, the same ids with other values are refused (`contentDiffers`), as are other rows under a stored id (`idTaken`).
  - A refused or failed command leaves no row at all, the log included.
  - The log is one ordered list; a damaged row keeps its place in it.
- **Migration `v5`**: the table `command` (ids, kinds and times, no text) and the column `time_entry.activity`.
- **`TimeEntry.activity`**: what the owner typed or dictated, required when the entry has no line (`.unmapped`, shown under Not mapped).
- **`DayBoundary.day(for:at:in:)`** (a bed before 06:00 belongs to the day before) and **`DayBoundaries.resolve`** (a day's wake and bed, by one rule), in `Derived/DayBoundaries.swift`, approved by the owner with the edit of `scripts/plain-rules.test.mjs`. Neither has a reader yet.
- **Documents**: the spec (the cutover, the order, `manual`, `Capture` to LT3, what the window must do), ADR-0013, ADR-0016, ADR-0022, ADR-0023, `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, `design/screens/time.md`.

**Decisions** (owner, 2026-12-21; `Claude outputs/next/lt2b-decisions.md`): `Capture` moves to LT3; `manual` for the add-time window only; an activity with no line is stored by name, and before the cutover the same minutes in the workbook would count twice (accepted); no bed from a Sleep entry until P2-R2; no log row for a refused command; no typed wake or bed in the window's first version; a small fix of the workbook row's words in Settings (U-8, not in a spec yet) comes after this slice.

**Size.** The factor at `8cfb2da`, as `node scripts/method/slices.mjs` prints it, is 0.82: the median of R1-Yd 0.59, U-7 0.64, R1-Yc 1.12, R1c 1.11 and R1-Yb 0.82. 555 raw ≈ 455, under the risky limit (~1050).

**Class: risky**: it changes what is stored and adds a command. Reviewed `deep`; the owner merges.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 586 | 613   | 27      |
| round-1           | 609 | 637   | 28      |
| round-1 decisions | 617 | 646   | 29      |

First head, against `main`: 586 net, 1.06 × the raw estimate of 555.

- Core +352 −13: `Domain/Command.swift` 130, `Derived/DayBoundaries.swift` 77, `Services/CommandBus.swift` 65, `TimeEntry` +49 −9, `DayBoundary` +18 −4, `Ports` 12, `WorkbookRows` 1.
- `MoonShineFixtures/InMemoryStore.swift` +65 −3.
- `SQLiteStore` +196 −11: `CommandRecords.swift` 140, `Schema.swift` 22, `TimeRecords.swift` +21 −1, `SQLiteStore.swift` +13 −10.
- Not counted: tests, documents. No String Catalog change.

Round-1 head: 609 net, 1.10 × the estimate. `TimeEntry` +14 −1 (the printed forms, blank names), `CommandBus.swift` +8 (a boundary's day), `Command.swift` +2.

Round-1 decisions head: 617 net, 1.11 × the estimate: the bidi rule in `TimeEntry.validated` and its comments.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 1      | 18  | 4     |

Round 1, headless, on `992bac8`: 24 found, 19 after merging duplicates; 5 sent to verification, all confirmed, 4 of them lowered to Low. The author's 15:

- **Medium, contract:** `LogEntries` never checked a boundary's day against `DayBoundary.day(for:at:in:)`, so a bed at 01:00 could be stored on its own day. Fixed: refused as `boundaryOnOtherDay`.
- **Low, code:** the activity's name was printed by the default description of an entry and of what holds it; `CommandRun` could be made with any kind, origin and rows; a name of blank letters passed as visible. Fixed: a redacted description, an initializer only Core can call, and a stricter check.
- **Low, wording:** an undone command answers `alreadyUndone` whatever its values, which the spec and ADR-0013 did not say; storing the list again takes new row ids too. Fixed in the documents, with a contract test.
- **Low, documents:** Log by text still called the first native capture; P2-R2 without the bed rule left to it; LT2 not ticked; `U-8` unexplained; `docs/ARCHITECTURE.md` on the Sleep source and on dictated activities. Fixed.
- **Low, tests:** the 200-command limit, a problem of another day, `.excel`, and the same command run twice at once. Added.

The owner's 4, all Low (`Claude outputs/next/pr111-round1.md`, 2026-12-21):

- **A nap, or the first part of a split night, taken as the wake:** kept. The rule is settled with its first reader (P2-R2), from real nights.
- **Bidi control characters in an activity's name:** refused for every source, the workbook's item label included. The architect checked the owner's workbook and export: they hold none.
- **"Confirmed most recently" by the clock:** kept.
- **The add-time window without an id or a size:** LT2c; its class and size are set at its planning.

## Method log

| Column          | Value                                                            |
| --------------- | ---------------------------------------------------------------- |
| Date            | 2026-12-21                                                       |
| Agent           | Claude Code (Opus 5.5); one subagent, `plan-critic`, on the plan |
| Prompts         | 3: the start note, the plan's decisions, round 1's decisions     |
| Δ lines         | +646 −29 production (617 net); tests and documents beside them   |
| Accepted as-is  | partly                                                           |
| Review findings | 1 Medium, 18 Low (§ Review); 4 decided by the owner              |
| Owner time      | n/a                                                              |
| Wall time       | n/a                                                              |
| Tokens / cost   | plan-critic 353,571 tokens; session n/a                          |
| Notes           | See below.                                                       |

Notes:

- **The plan critic** ran once on revision 1: "needs the owner", five owner items and eight author findings, all eight taken into revision 2 before code. The two that would have lost data: the same ids with a corrected value answered "already done", and a damaged newest log row would have let ⌘Z undo the list before it.
- **Red first**, on assertions against stubs: 59 issues in the 19 new Core tests, 72 in the 10 command contract tests. The six SQLite-only tests were written after the code and passed on their first run.
- **Green** at the first head: Core 662 tests in 59 suites and 20 in 4; Adapters 559 tests; after round 1's decisions Core 666 and 20, Adapters 562. The app 407 (`xcbuild test`), whose test stores only forward the new methods.
- **One check caught a slip:** `scripts/check-vault-writes.mjs` read a bare `remove(` in the store as the C call; the line went back to `Self.remove(`, as it was on `main`.
- **A process slip:** the first edits of six source files and the test stores went through a script in the session scratchpad, not the Edit tool (P-GQ); the rest used Edit and Write.
