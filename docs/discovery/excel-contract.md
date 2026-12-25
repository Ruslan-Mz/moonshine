# Excel hours tracker — import contract (draft)

> Structure only, generalised from a structure analysis: no labels, values, names, sheet dates or exact counts from the real workbook. The workbook lives in `data/` (git-ignored); fixtures are invented. Phase 2 builds the import (slices X1–X4 of `docs/specs/phase-2-plan.md`).

## Workbook shape

- One sheet per month, named `YYYY-MM`. Summary sheets are formulas only — ignore them.
- **Wide grid:** rows = activities, columns = days, values = **minutes** (int).
- Row 1 = day-of-month number (int, or a formula with a cached int — read cached values). Row 2 = weekday abbreviation, or a total marker for a weekly-total column.
- Column A = label, column B = monthly sum (formula). Skip total columns. Formula cells: the amendments of 2026-11-29 and 2026-11-30 under "Import semantics" (was: skip all formula cells).
- **Two layouts, detected by structure** (never by sheet name), then checked against the sheet's month (§ Reader limits):
  - **Layout A:** one column per calendar day, no weekly totals.
  - **Layout B:** a Monday-first grid of whole weeks with a total column after each week; cells outside the month have an empty day number → skip them.

## Row kinds (detect by label, not by position — positions shift between sheets)

| Kind               | How to detect (example markers)                                  | Import as                                                                                     |
| ------------------ | ---------------------------------------------------------------- | --------------------------------------------------------------------------------------------- |
| Totals             | non-indented label starts with a totals marker (e.g. `ИТОГО`)    | ignored, not a skipped row                                                                    |
| Context            | non-indented label starts with a context marker (e.g. `📝`)      | ignored in phase 2, not a skipped row; was: calendar context → capacity exceptions (ADR-0006) |
| Section            | a non-indented label the mapping lists as a section (X3)         | hierarchy level 1; was: all caps after an emoji, no values (layout B sheets)                  |
| Group              | any other non-indented label                                     | hierarchy level 2                                                                             |
| Item               | label indented with spaces, whatever it holds (X3)               | **TimeEntry**(date, minutes, itemLabel, groupLabel, sectionLabel)                             |
| Indicators         | the first non-indented indicator label, and every row below (X3) | ignored in phase 2, not a skipped row; was: **Measurement** (times as `time`, counts as int)  |
| Unlabelled         | no label above the indicators, only text, zeros or no cell (X3)  | ignored, not a skipped row (e.g. the weekday row); any other cell is a problem                |
| Derived indicators | formula rows (daily sums, "unknown = 24 h − logged")             | ignored, not a skipped row: their cells are derived (X1b), whatever the row's kind            |

The markers above are examples. The importer reads markers, section labels and indicator labels from the mapping file, never from code (§ Mapping file). Weekday abbreviations would come from it too, but the reader finds the layout without row 2 and does not read it (X1b). Text cells inside the minute grid (e.g. `-`) are "no data", not zero.

## Taxonomy drift (the main difficulty)

- Item labels change between sheets: renames, new and disappearing items, regrouping into sections.
- Therefore **mapping item label → MoonShine line is data, not code.** A mapping file, which the owner keeps outside the repository (X3 takes its path; X4 reads it from the data folder), holds the markers and the label mappings, versioned by the first sheet each applies to; unmapped labels are reported, never guessed silently (§ Mapping file).
- The assistant (phase 4) can propose mappings for new labels; until then the importer lists unmapped labels for manual mapping.

## Mapping file

X3 (`docs/specs/phase-2-plan.md`; the owner's decisions of 2026-12-02). Shape only; the owner's own file never enters the repository, and `fixtures/workbook/mapping.yaml` is an invented one. It is bounded YAML read with the vault's guards (64 KiB, no anchor with an alias, no directive; `Adapters/Sources/ObsidianAdapter/WorkbookMappingFile.swift`). The whole file is valid or none of it is used, and a missing file leaves the import unavailable. From X4 the app and `moonshine-import workbook-import` read it as `excel-mapping.yaml` in the data folder (`DataFolder.workbookMapping`), a fixed name; a missing file is `mappingMissing`, any other problem `mappingInvalid`, and either keeps every stored entry.

- **Labels**, markers included, follow the line `name` rule (vault contract §1): text of 1–120 characters, no control character.
- **`markers`**: `context` and `totals` (prefixes), `indicators` (1–50 labels) and `sections` (up to 100 labels, optional). The context and totals markers may not prefix each other, and no label is both an indicator and a section. A listed section, and a rule's `section` or `group`, may not be read as another row kind: none is an indicator label or starts with the context or the totals marker (`markersOverlap`), since such a header would never match; nor is a group rule's label, or an item rule's `group`, a listed section (`markersOverlap`). A rule's `section` must be a listed section (`sectionNotListed`). Sections are one list for every version (owner, 2026-12-03, PR #87 round 1).
- **`versions`**: 1–50, each with a `from` month (`YYYY-MM`, the year 2000–2099, strictly ascending) and up to 500 rules, as `groups` (`group`, optional `section`, `to`) and `items` (`item`, optional `group` and `section`, `to`). No other key is allowed anywhere.
- **`until`** (optional; owner, 2026-12-21, spec AT): `YYYY-MM-DD`, the year 2000–2099, the last day the import reads. A cell of a later day is not imported and not a problem, so its month stays clean; the live check's month line counts it (`afterEnd`). The next import that reads a month removes its stored entries after `until`, whether the month is clean or not; a month left alone (a stored entry that does not read) stays as stored, and a month the workbook no longer has is not read and keeps its entries. Without `until` nothing changes. The owner sets it to the day before aTimeLogger's `from` (`docs/discovery/atimelogger-contract.md`), so one source gives each day.
- **Targets (`to`)**: a line id of the budget note; `lifeops` (uncategorised) or `lifeops/<category>`, one of the nine default categories (`leaks` the ninth since LT2c-5; an app before it refuses the file); or `ignore`. `ignore` and `lifeops` are reserved, so a line with one of those ids cannot be a target.
- **Versions inherit without a key.** A month takes the latest version whose `from` is at or before it: that version is the one before it plus its own rules, and its rule replaces an inherited one with the same scope and label. A later version cannot turn an inherited rule back into unmapped, only point it elsewhere, `ignore` included. A month before the first version is not imported and keeps what is stored.
- **Lookup**, most specific first: the item within its section and group; within its group; within its section; alone; then its group within its section; alone. A rule with a section matches only rows in that section. No rule: an unmapped entry (question 15). The live check counts unmapped labels as distinct (section, group, item) triples over the whole workbook, whatever the number of cells and months (owner, 2026-12-02).
- **Matching**: labels, markers and rules compare with whitespace trimmed, in NFC, and without the variation selectors U+FE0E and U+FE0F; case is kept, and a prefix compares whole characters (grapheme clusters). So a marker does not match a longer character it only begins: `🧑` does not start `🧑‍🍳 Cooking` nor `🧑🏽 Coach`, and a skin-tone variant needs its own marker (owner, 2026-12-03, PR #87 round 1).

**Row kinds, in order:** the first non-indented row with an indicator label starts the indicators (every row from it down, rows without a label and indented rows included, with or without a section label above); a row with no label is unlabelled; an indented label is an item, whatever it holds, so a stray indented note is an unmapped entry, never dropped; a non-indented label starting with the totals marker is totals, with the context marker context; any other label is a header, a section when the mapping lists it and a group otherwise. A month with no listed section has groups only.

**What is not imported, and what it means for retention** (the spec's § Rules this phase adds). Ignored rows (indicators, totals, context, unlabelled rows of text or zeros, items mapped to `ignore`), zero and text cells, and derived cells are not skipped rows. A problem leaves the month not clean, so a later import removes nothing of it but its stored entries after `until` (§ Mapping file): in a header row, or in a row with no label above the indicators, any cell but text and zero (minutes other than zero, a number that is not whole, no cached value, another value: `headerValue`, `unlabelledCells`); a count of derived cells outside 0–31; an item whose target line the budget note lacks (none of its cells imported); two cells that give one key (only cells that would give an entry or a problem collide; neither is imported); a day the month lacks; a cell that is not a whole number, has no cached value or holds another value; minutes outside 1–1440; an item label with a bidi control character (`entryRefused`; ADR-0016, amendment 2026-12-21; owner, PR #111 round 1). A month listed twice fails the whole read.

## Volume and quality

- Orders of magnitude: ~100 item rows and a few hundred non-empty minute cells per sheet, thousands of time entries in total. Trivial for the store.
- Coverage is high: most days of a month are logged.
- An activity may be logged both as minutes (item) and as times (indicators) → minutes feed the budget, times feed rhythm.

## Import semantics

- Idempotent by (sheet, row label, date): re-importing a sheet replaces that sheet's entries for that source.
- The import is one-way. The workbook and MoonShine's own entries (timer, quick log, a confirmed calendar event) both stay sources of hours (ADR-0016, owner decision 2026-10-07); imported entries have source `excel`, a day and minutes, and no clock times.
- Two sources are compared by **(day, line)**, never summed. When a (day, line) has both native and `excel` entries and their totals differ by more than the tolerance (10 minutes), the pair goes to a **reconcile list**; within the tolerance the pair is resolved automatically as "the same session" (the native entries stand) and is not listed, but it can be reopened from the day view, where all four choices are offered (owner, 2026-10-09). Until the owner decides, the native entries are counted and the cell is marked "two sources".
- A row mapped to a nested line (a line with `within`, vault contract §1) is recorded on its parent, with the info problem `excelRowMovedToParent`, before the comparison (ADR-0019).
- Choices: keep MoonShine · keep the workbook · keep both (different sessions) · the workbook's total is right (the difference becomes one manual entry without clock times). Keeping the workbook marks that day's native entries for the line as not counted. "The workbook's total is right" is offered only when the workbook's total is larger; when it is smaller, the choices are keep MoonShine or keep the workbook. No entry is ever negative, and no measured entry is deleted (owner, 2026-10-09). The choice is stored for that (day, line); a re-import does not reopen it unless the workbook's value changed.
- **Amendment (2026-11-04, owner; `docs/specs/phase-2-plan.md`, X3 and question 29).** Context and indicator rows are recognised and ignored in phase 2. Ignoring them does not make the month partial, and a recognised row that is not imported does not count as skipped under the retention rule. Steps come from Health, wake and bed from Health and dictation. Was: context rows feed `Capacity` exceptions; indicator rows feed `Measurement`.
- **Amendment (2026-11-29, owner; `docs/specs/phase-2-plan.md`, X1).** Some day cells of item rows hold minutes typed as arithmetic (in the owner's workbook, hundreds of them), for example `=20+25` or `=2*60`. In a day column of an item row:
  - A formula whose text, as stored in the cell's `<f>` element (without the leading `=`), holds only ASCII digits, `.`, `+ - * / ( )` and spaces is an entered value: its cached value is read and passes the minute cell's checks. A decimal or negative result fails them and is a problem, never a silent value.
  - Every other formula is derived and skipped on purpose (owner, 2026-11-29, PR #81 round 1): one that references a cell, and every one that is not arithmetic-only, such as `=SUM(20,25)`, `=2^5` or a named range. Skipping it does not make the month partial, and a derived cell does not count as a skipped row under the retention rule. The reader counts these cells (`derivedCells`), and the live check prints the count, so a copied reference that holds real minutes stays visible.
  - A shared (filled) formula stores its text only in its master cell; a follower's `<f>` is empty and names the master by its share id (owner, 2026-11-29, PR #81 round 1). A follower is classed by its master's formula text: arithmetic-only is an entered value (its own cached value is read), anything else is derived. A follower whose master cannot be found is derived, skipped and counted as a fallback. X1b reads the formula's type and share id itself, since CoreXLSX 0.14.2 does not decode them, and the live check counts resolved followers and fallbacks apart.
  - An arithmetic-only formula with no cached value is a problem kind, never zero. The rule applies to arithmetic-only formulas only, so a derived cell never makes the month partial (owner, 2026-11-29, PR #81 round 1).
  - X1b implements and tests this on invented fixtures: an entered value, a derived reference, a formula that is not arithmetic-only, an arithmetic formula with no cached value, a filled arithmetic row (entered values), a filled reference row (derived cells), and a follower whose master is missing (derived, counted as a fallback). Was: skip all formula cells.
- **Amendment (2026-11-30, owner; X1b's plan).** Array formulas follow their text:
  - a one-cell array formula (its `ref` is its own cell; a legacy `{=20+25}`) is classed by its text like any formula: arithmetic-only is an entered value, anything else derived;
  - an array formula over several cells is derived, and so are the other cells of its range, which hold only a cached value;
  - an array formula without a `ref`, a data table and any other formula type are derived.

  Implemented by X1b, with the amendment of 2026-11-29.

## Reader limits

The reader's bounds (X1a and X1b; `Adapters/Sources/ExcelAdapter/WorkbookLimits.swift`). Orders of magnitude, far above a real workbook; tests pass small ones.

- **The file and the archive:** the file 32 MiB; 1,000 entries; an entry's real decompressed bytes 64 MiB, all entries 256 MiB, counted as they are inflated, whatever a header declares; an entry's path 255 bytes, relative, without `.` or `..` parts.
- **A part a parser reads** (the package and workbook relationships, the workbook, the shared strings, a worksheet): plain UTF-8 XML without a DTD or an entity declaration, 8 MiB, nesting 64, 100,000 elements, 10,000 children of one element.
- **Sheets:** 500. Only month sheets (`YYYY-MM`) are opened; two month sheets on one part fail the read.
- **Cells:** a reference within Excel's bounds (columns `A` to `XFD`, rows 1 to 1,048,576), each once per sheet; one `<v>`, `<f>` and `<is>` per cell; a share id and a shared-string index as a decimal integer of at most 9 digits without a leading zero.
- **Numbers:** plain decimal notation (`-?digits(.digits)?`, an optional exponent), at most 32 bytes and 15 significant digits (Excel's precision), and a mantissa that is not zero must not read as zero (PR #85 round 1); a whole number within ±1,000,000 is minutes, anything else not a whole number (a problem for X3, never a silent value). No rounding: decided after the owner's live run (owner, 2026-11-30).
- **Formulas, as the reader applies the amendments:** an arithmetic-only text holds at least one digit; a share id that two masters claim leaves its followers fallbacks (derived and counted); a master is classed once, however many followers it has; the other cells of a data table's range are derived, like an array's (PR #85 round 1).
- **Array formulas and data tables over several cells:** 256 per sheet; past that the sheet is not read.
- **The layout,** checked against the sheet's month: the grid starts at column C. Row 1's day numbers (1–31, a formula's cached value read) must sit exactly in layout A's columns (one per day, from C) or layout B's (Monday-first weeks of seven day columns and a total column, day 1 at its weekday). Layout A must hold the month's length, layout B its length and first weekday by the Gregorian rule; otherwise the sheet is a mismatch, or no layout. Row 2 is not read.
- **Errors** are kinds only: the workbook's (`WorkbookReadError`), which keep everything stored from the workbook, and one sheet's (`SheetProblem`), which keep that month's.
