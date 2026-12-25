---
slice: P2-LT2c-5
kind: product
class: risky
estimate: 300
factor: 1.40
at: 2617b28cf251b917a2854fd85997475fa025e484
---

# P2-LT2c-5 — Add time, after the owner's live check

The owner checked the add-time window on 2026-12-24 (#119, #121). His notes come before LT2c-4, the strip, because he types in the window every day from 2027-01-01 (`docs/specs/phase-2-plan.md`, LT2c-5; the architect's brief and the plan's decisions, kept outside the repository with the plans).

- **The icon** is `plus.circle`, in the toolbar and the sheet's header. On the owner's Mac `clock.badge.plus` drew an empty circle and left a gap in the header. `SystemSymbolTests` reads every symbol name in the app's sources and checks that AppKit gives an image for each: the string after `systemImage:` or `systemName:`, both branches of a `? :`, and what the `glyph` functions return. The scan has a floor of 29 names, the number it finds at this head.
- **↩ goes to the next row from any field.** From the last row it makes a new one; from an empty last row it does nothing.
  - With the completion list open, ↩ and Tab accept the chosen item. After an activity that brings its line (a line the workspace lists, or a Life ops category) the keyboard goes to Time, otherwise to Line.
  - Only a name found by its own name is chosen before ↑↓. When every item was found another way, nothing is chosen, and ↩ keeps the typed text and moves on as it does with no list. The critic's owner question 1 was left unanswered by the decisions; this follows its recommendation and is the author's reading, for the owner to reverse.
  - ⇧↩ inserts a row below. It is handled in `onKeyPress` (`.return` with exactly `[.shift]`, returning `.handled`), so `onSubmit` does not run as well.
  - The footer's keys hint follows the new keys.
- **Completion finds a name in this order**: it starts with the text; a later word of it does; a word of its rule's `also` does; a word of it is in a word group the text means; its line's or its Life ops category's shown name matches.
  - At most 8 names, chosen in that order with phone names first on a tie. Core returns phone names first, then typed ones, each in tier order. The view no longer re-sorts.
  - The word groups are a new Core table, `ActivityWordGroups`: 16 groups, RU and EN, generic and invented. A stem of 4 or more letters matches the start of a word. Every English entry, and every entry of 3 letters or fewer, matches only as a whole word, with its forms listed. The longest entry decides, so `workout` is sport and not work, and `run` never matches `Runner`.
  - Category names come in as a required argument, filled by the window in its own language.
  - Only stored or mapped names that a typed entry can store are offered.
- **A refused row keeps its name's facts.** A named row with no time now says `Not mapped` while it is typed. Those facts wait while the row's completion list is open (decision B).
- **"so far" only for today**, in EN and RU.
- **`leaks`** is the ninth default Life ops category, the last: `Leaks` / «Утечки». Both mapping files read `lifeops/leaks`; Time, Review, the CSV and Log by text list it.
- **`also` on a rule** of the phone app's mapping holds 1–20 labels. Core's `TimeLogMapping.validated` holds the bounds: at most 20 words, each 1–120 characters, none repeated (compared folded). The adapter refuses an empty list or a word that is not a label at the key `also`. Only completion reads it.
- **Shortcuts:** `design/principles.md` gains the three rules and the Dvorak and Russian fact the owner checked. `ShortcutDeclarationTests` checks that every shortcut the app declares is a character with ⌘ or a named key, never a key code.
- **Documents:** `add-time.md`, `copy.md`, `principles.md`, `settings.md`, `time.md`, ADR-0016's note, the aTimeLogger and Excel contracts, and the spec (LT2c-5 ticked; LT4's open question on `also`).

**Size.** The factor at `2617b28`, as `node scripts/method/slices.mjs` prints it, is 1.40: the median of P2-LT2c-3 1.27, P2-LT1b 1.71, P2-LT2c-2 1.40, U-9 0.96 and P2-LT1a 1.93. Revision 1's estimate was ~237 raw × 1.40 ≈ 330. Revision 2's is ~300 × 1.40 ≈ 420: the table grew to 16 groups with listed forms, and the `also` checks moved into Core.

**Class: risky.** It changes Core's completion and draft services, parses a new key in the owner's mapping file, and widens what can be stored (`lifeops/leaks`). Reviewed `deep`; the owner merges.

## Heads

| Head  | Net | Added | Removed |
| ----- | --- | ----- | ------- |
| first | 333 | 397   | 64      |

First head, against `2617b28`: 333 net, 1.11 × the raw estimate of 300.

- `Services/ActivityWordGroups.swift` +149 (new; the table is about 95 of it), `Services/ActivityLines.swift` +70 −18, `Domain/TimeLogMapping.swift` +26 −2, `Services/AddTimeDraft.swift` +3, `Domain/TimeEntry.swift` +4 −2, comments in `Derived/TimeWeek.swift` and `Services/TextReadingSubjects.swift`.
- `ObsidianAdapter/TimeLogMappingFile.swift` +15 −3, `WorkbookMappingFile.swift` +1 −1 (comment).
- `Week/AddTimeView.swift` +116 −28, `Week/AddTimeWords.swift` +6 −4, `Week/AddTimeCompletion.swift` +2 −2, `Week/TimeWeekScreen.swift` +1, `Week/TimeWeekView.swift` +1 −1.
- **String Catalog**, counted apart (owner, 2026-10-20): `Localizable.xcstrings` +32 −16. Two keys added (`Leaks`, the new keys hint) and the old hint removed, by hand with the Edit tool at their sorted places.
- Not counted: tests (Core, adapters and app), the fixture `fixtures/timelog/mapping.yaml`, documents.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 5      | 17  | 4     |

Round 1, headless, on `ac1c01d`: 24 found, 22 after merging two duplicates. All 5 Medium were sent to verification and confirmed, three of them by mutation probes. 7 kept per 100 production lines at the first head (22 / 333).

- **The author's:**
  - one ↑↓ choice was shared by every row and field, so a stale index could write a name over a new one when a row was revisited (reset when the focus changes, and on Esc);
  - three ordering and fallback rules had no test (the fallback while a word is typed, the word group before the line name, phone first on a tie at the limit);
  - Lows: Caps Lock in ⇧↩ and Tab, a nameless row's `Not mapped`, folding per keystroke, the contract's trim, docs that still said eight categories, and the dead "longest entry" filter, which the round's probe showed never changes a result and which is removed.
- **The owner's four** (`Claude outputs/next/pr126-owner-findings.md`):
  - O1, ↩ with only word matches listed;
  - O2, й and ё in the `also` repeat check;
  - O3, `Leaks` and the tone rule;
  - O4, an emoji for Leaks.
- **The owner's decisions** (`Claude outputs/next/pr126-round1.md`, architect on the owner's behalf, 2026-12-25):
  - O1, fix: as built, except that a match by the owner's own `also` word is chosen too. `Completion.found` (`byName`, `byAlsoWord`, `byGuess`) replaces `byName`. Before ↑↓ the first name match is chosen, else the first `also` match. A word group or a line's name is never chosen;
  - O2, fix: a repeated `also` word is dropped and the first kept as written. `duplicateAlsoWord` is gone; the other bounds stay strict, and the count of 20 is taken over the words as written;
  - O3, keep: `tone-glossary.md` records `Leaks` beside `Dip`, and Core's comment no longer says "leaked";
  - O4, fix: 📺 in the design documents only (`timer-mac.md`, `demo-data.md`).
- No round 2 (no High; rounds table). The architect reads `Claude outputs/next/pr126-fix-2.diff`.

## Method log

| Column          | Value                                                                     |
| --------------- | ------------------------------------------------------------------------- |
| Date            | 2026-12-24                                                                |
| Agent           | Claude Code (Opus 5.5); plan-critic once on revision 1                    |
| Prompts         | 3: the LT2c-4 start, the LT2c-5 start, the plan's decisions               |
| Δ lines         | +397 −64 production (333 net); catalog, tests and documents beside it     |
| Accepted as-is  | n/a                                                                       |
| Review findings | n/a                                                                       |
| Owner time      | n/a                                                                       |
| Wall time       | n/a                                                                       |
| Tokens / cost   | plan-critic: not recorded (the session's context was compacted); cost n/a |
| Notes           | See below.                                                                |

Notes:

- **Red first (Core).** Stubs first: `also` stored and never checked, the tiers and groups empty, `leaks` outside the defaults, the refused row without facts. Then 13 new Core tests failed on their assertions (29 issues), and nothing else failed. Green with the rules: all 997 Core tests pass.
- **Adapters.** The tests for `also` and `lifeops/leaks` were written before the parser change and pass after it (all adapter suites green). They were not run red first.
- **App, red first.** The symbol test ran once with `clock.badge.plus` back in the toolbar. On the owner's Mac AppKit gives no image for it: `everySymbolNameGivesAnImage` failed on that one name, the only failure among 475 app tests. With `plus.circle` the app tests pass (below). The other new app tests were written before their code and were not run red first.
- **LT2c-4 paused** (owner, 2026-12-24). Its plan is kept outside the repository, never critiqued: its critic run was stopped when LT2c-5's brief came.
- **The decisions, red first** (2026-12-25): `found` was stubbed to the old two values, `validated` kept refusing a repeat, and `preselected` returned nil. Then the Core order test failed on `byAlsoWord`, both `also` repeat tests failed on their assertions (a refusal, `.duplicateAlsoWord`), and the app's pre-selection test failed on its two choosing cases. These were the only failures among 1001 Core and 475 app tests. The adapter's repeat case was changed with the Core rule and not run red on its own.
- **Mechanical edits:** `TimeLogRule(…)` in the tests gained `also: []`, and `completions(for:)` gained `categoryNames:`. A script in the session scratchpad matched the calls' parentheses; Edit could not make 50 such changes uniquely.
