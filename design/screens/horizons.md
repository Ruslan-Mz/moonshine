---
title: Horizons
status: draft-1 (accepted; the owner's answers of 2026-12-25 applied)
date: 2026-12-25
slice: "two, after BH and LT4a, before U-11: HZ-1 Core with the key `essence` (PR #135), HZ-2 the screen (§ In this order; `docs/specs/phase-2-plan.md`, HZ)"
artboards:
  [
    mockups/Horizons.dc.html,
    mockups/Horizons-Thread.dc.html,
    mockups/Horizons-Three.dc.html,
    mockups/Horizons-1100-RU.dc.html,
    mockups/Horizons-1512.dc.html,
    mockups/Horizons-1920.dc.html,
    mockups/Horizons-RU.dc.html,
    mockups/Horizons-Empty.dc.html,
    "+ -Dark variants; not taken: mockups/HorizonsDirections.dc.html (+ -Dark)",
  ]
related:
  [
    "[[lines-2]]",
    "[[today-wide]]",
    "[[quarterly-review]]",
    "[[year-review]]",
    "[[vault-contract]]",
  ]
---

# Horizons (draft-1)

**Horizons answers one question: what is all this for?** All lines and all goals on one page, from this quarter to a lifetime, one key away. No task, no hour, no count, no progress.

On top stands a ladder: one phrase for each horizon, a lifetime first, this quarter at its foot. Under it stands a row for each line: its name, why it exists, what will exist at the end of the year and of the quarter.

**A horizon's phrase and a line's reason are the same thing.** Both say what for, both are written with the same key, `essence`. So they stand in one column with one left edge, and that column can be read from top to bottom like a page of a book.

Every name and phrase on the artboards is invented (`demo-data.md` § Horizons).

## The six problems

| Problem                  | Answer                                                                                                                                                                                                            |
| ------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| The form                 | One ladder of phrases over one row for each line (§ The form)                                                                                                                                                     |
| Lines and goals together | A row is a line, and its goals stand in it. Lines that carry a goal are in `text`, the others in `secondary`. A step for another line's goal shows that line's emoji. No arrows (§ The rows)                      |
| Following a thread       | What belongs stays, the rest steps back to 30 %. Nothing moves (§ Following a thread)                                                                                                                             |
| Time ahead               | Each phrase is larger than the one under it by the same ratio and has more air; the distance stands in words. A step is a step, whatever its length: a page without a scale can't have a false one (§ The ladder) |
| Sparse and uneven        | Without a phrase the note's title, quieter. An empty cell is the only "nothing". One line in an empty vault (§ States)                                                                                            |
| Beauty                   | No box, no hairline, no icon, no legend, no colour but the lines' emoji. Two left edges, one for names and one for what they are for; type and air do the rest                                                    |

## The form

|                                              | **The ladder over the rows (taken)** | The far horizons beside the lines                        | The plain ladder, goals under each rung | Near large, far small        | One goal in the middle |
| -------------------------------------------- | ------------------------------------ | -------------------------------------------------------- | --------------------------------------- | ---------------------------- | ---------------------- |
| Where the answer stands                      | the first line of the page, unbroken | the right third, in short lines                          | the first line                          | on top, in the smallest type | around one goal        |
| Whose goal is it                             | the row says it                      | the row says it                                          | emoji, in three places                  | emoji, in three places       | one at a time          |
| Why a line exists                            | beside every line                    | only where a line has no goal                            | no room                                 | no room                      | of one line            |
| From the year to a lifetime                  | up, rung by rung                     | a jump from the head of a column to the foot of the next | up                                      | up                           | up                     |
| Three notes                                  | a short ladder, then the lines       | the right third is empty                                 | a short ladder                          | a short road                 | the same               |
| Lines in sight, 30 with 35 goals, 1512 × 982 | 19                                   | 19                                                       | names in one block                      | names in one block           | goals only             |
| Lines in sight, 22, in Russian, 1100 × 700   | 10                                   | 13                                                       | names in one block                      | names in one block           | goals only             |

`HorizonsDirections` shows the four that were not taken, on the same data. The second is the runner-up: it gives the far horizons more air, and in a small window three lines more are in sight. Taken from the others: size says distance (turned round), and following a thread (in place).

## The ladder

**A rung is a note.** Not a list of scales in code: three notes make three rungs, nine make nine. The rungs are

- the note of the shown quarter (`quarter_focus`) and of its year (`year_artifacts`);
- every `horizon_corridor` and `lifetime` note that is current (`status`), belongs to no single line (`line`), and ends after the shown quarter begins.

**Order:** by the end of the period, the farthest on top; for a target year its end, for several the last one; `lifetime` above all. Of two that end together the longer stands higher, then by path. `parent` says the same where it is written. Nothing on the page tells whether it is.

| The note                                              | Its name on the left, 11.5, `secondary` medium, then `tertiary`                        |
| ----------------------------------------------------- | -------------------------------------------------------------------------------------- |
| a quarter                                             | `Q2 2027` `this quarter`, `next quarter`, `last quarter`; farther away without words   |
| a year                                                | `2027` `this year`, `next year`, `last year`                                           |
| a range of years that holds the shown one             | `2027–2030` `4 years`: its length                                                      |
| a range that has not begun                            | `2031–2035`                                                                            |
| one target year, or a period inside one calendar year | `2037` `in 10 years`, counted from the shown year; the shown year itself without words |
| several target years in one note                      | `2037, 2052, 2077`: one rung, until the note is split                                  |
| a lifetime                                            | `A lifetime`                                                                           |

**The phrase** is the note's `essence`; without it the note's title, 14, `secondary`. A phrase is never cut: it breaks into lines.

**Size.** The highest phrase is as large as the window allows (§ Whole in the window), the lowest 15, or 14 under a highest of 22 and less. Between them each is larger than the one under it by the same ratio: seven rungs under 28 are `28 25 22.5 20.5 18.5 16.5 15`, three under 32 are `32 22 15`. The far ones are light, the year and the quarter regular: what is near has more ink. With a highest of 19 or less all are regular, since a light face that small is hard to read.

**Air.** Between two phrases stands at least half of the upper one's size, and up to eight tenths when there is room; between the ladder and the rows 21 to 65. What is left after that stays at the foot of the page.

## The rows

Under the ladder, with two dates as their only heads: `2027`, `Q2 2027`. From their line to the first row's stands the rows' pitch and 8 more, as the artboards' 27 over 19 (HZ-2).

| Column        | Content                                                                                                 |
| ------------- | ------------------------------------------------------------------------------------------------------- |
| the line      | emoji and name: `text` with a goal in one of the two columns, else `secondary`; paused lines `paused`   |
| why it exists | the line's `essence`, `tertiary`, on the edge of the phrases. Without one the cell is empty             |
| the year      | what will exist at the end of it: the year's artifacts of this line. Starred `text`, others `secondary` |
| the quarter   | the same for the quarter, beside the goal it serves                                                     |

From left to right a row goes as the ladder goes down, from far to near: why, this year, this quarter. The Year review goes the same way, the goal and then its quarter steps.

- **All lines, in the vault's order,** Foundation, Active, Maintenance, Paused, with a little more air between the tiers, 5 more than between two rows, and no names for them. A nested line stands under its parent.
- **A goal stands once.** Dropped ones and those carried on are left out, done ones stay, and nothing tells the state: that is what the reviews are for. Within a line the starred goals come first, then the note's order.
- **Several goals on one line** are rows under each other. A step stands beside the goal it serves; one that serves none takes the first free place beside a goal of its own line, never beside another line's goal or `in focus`, and with none free a place of its own (HZ-1, 2026-12-29). A second step for the same goal stands under the first, its year cell empty.
- **A step for another line's goal** has that line's emoji in the year's column: `🧾 Grant papers · 🪵 · Print grant decided`. Its tooltip names the goal. A goal with several `lines` stands with the first, and the others show the first one's emoji. A line without an emoji shows its name, `tertiary`; a goal without a line shows `•`, `tertiary`, with the same tooltip and VoiceOver's words. The cell is never blank (owner, 2026-12-30, HZ-2).
- **`in focus`,** `tertiary`, stands in the quarter's column beside a year's goal that the quarter's `focus:` names and that has no step of its own.
- **A goal without a line,** or with one that the budget note doesn't have, stands at the end, without a name.
- **A column stands there when its note does.** Without a year's note the quarter's goals follow the reasons.
- Titles and reasons break into up to three lines, names into two; what is longer is cut, with the whole in the tooltip.

## Which quarter

The quarter that holds today; in its last 21 days the next one, once it has a note of its own, or when it begins a new year that has a note (owner, 2026-12-29: in March, June and September a year's note alone does not turn the page, so this quarter's goals stay in sight for its last three weeks). It is the window in which Today offers this quarter's review (`ReviewPeriod.reviewWindowDays`), and so the time in which the next is planned: on 11 December ⌘0 opens on the new year, if that has a note.

`‹ ›` step through the quarters that have a note, and the running one; a year with a note and no quarter yet stands for its first. The far rungs stay, and their distances are counted anew.

## Following a thread

A click or an arrow chooses. The chosen one has the `selection` tint; what belongs to it stays as it is; the rest of the rows steps back to 30 %, as on Today when a goal is chosen, in 0.15 s. **The ladder never steps back:** whatever is chosen, it is what for.

| Chosen                | Stays lit                                                                             |
| --------------------- | ------------------------------------------------------------------------------------- |
| a line                | its reason, and all that stays with each of its goals and steps (`Horizons-RU`)       |
| a goal of the year    | its line, every step that serves it, and the lines of those steps (`Horizons-Thread`) |
| a step of the quarter | its line, the goal it serves and that goal's line                                     |
| the quarter's phrase  | all that stays with its goals and with what is in focus (`Horizons-1512`)             |
| the year's phrase     | all that stays with its goals                                                         |
| a phrase farther away | everything. A far horizon is for every line, with a goal or without one               |

Nothing moves, nothing gets a colour, and no line is drawn. Esc, a second click or a click on empty space lights everything again. The choice lasts while the window is open, over Line detail and back; it is not stored. Which lines carry the quarter is thus one click on its phrase away, and no sentence of the app's says it.

## Whole in the window

The page is worth most when all of it is in view, so its type fits itself to the window: the first of these that has room is taken.

| The highest phrase | The rows                    |
| ------------------ | --------------------------- |
| 36, then 32        | 13 pt, 26 from line to line |
| 32, then 28        | 13 pt, 22.5                 |
| 28, 25, 22, 19     | 12 pt, 19.25                |

Eight pairs, tried in this order. The ladder goes first: it stays at 28 before the rows get their 13 pt.

When none has room, the rows scroll in 12 pt under their two heads and the ladder stays, at the largest of 25, 22, 19, 16 and 14 that takes no more than two fifths of the height. Under 19 the distance is hardly felt in the type any more, only told, by the order and the words; so the page doesn't go there just to save a row. If even at 14 the ladder takes more than half (nine long phrases at 1100 × 700), the whole page scrolls as one.

What this gives, measured on the artboards:

| Window                                                  | On top · rows | In sight                                              |
| ------------------------------------------------------- | ------------- | ----------------------------------------------------- |
| 1440 × 900, the sample                                  | 28 · 12       | everything                                            |
| 1440 × 900, in Russian, phrases of 78 to 104 characters | 19 · 12       | everything                                            |
| 1440 × 900, the same with nine horizons                 | 19 · 12       | the ladder and 20 of 22 lines                         |
| 1512 × 982, the sample                                  | 28 · 12       | everything, with air                                  |
| 1512 × 982, 30 lines, 35 long goals                     | 22 · 12       | the ladder and 19 lines: all of Foundation and Active |
| 1920 × 1080, the sample                                 | 32 · 13       | everything                                            |
| 1100 × 700, in English                                  | 19 · 12       | the ladder and 15 of 22 lines                         |
| 1100 × 700, in Russian                                  | 14 · 12       | the ladder and 10 of 22 lines                         |

## Keys

| Key               | Does                                                                                                                                                                                                                                                                                               |
| ----------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| ⌘0                | Horizons, from any screen; on it: back to the quarter it opens on, with everything lit                                                                                                                                                                                                             |
| ↓ ↑               | the next, the previous one in the same column. On opening nothing is chosen, and the first ↓ takes the first line. Above the first line ↑ climbs the ladder, from this quarter to a lifetime. With nothing further in its column ↓ goes on to the nearest item of the next row that has one (HZ-2) |
| → ←               | along the row: the line, its goal, its step, on through the line's next goals; empty cells are passed over                                                                                                                                                                                         |
| ⇥ ⇧⇥              | sidebar, ladder, rows                                                                                                                                                                                                                                                                              |
| ↵, a double click | a line: Line detail · a goal, a phrase: its note in Obsidian                                                                                                                                                                                                                                       |
| ⌘↵                | the note in Obsidian; for a line the budget note                                                                                                                                                                                                                                                   |
| ⌘← ⌘→             | the quarter before, the quarter after                                                                                                                                                                                                                                                              |
| Esc · ⌘R          | everything lit again · reads again                                                                                                                                                                                                                                                                 |

One new shortcut, a digit; the others are named keys, and none depends on a key's place. ⌘[ comes back from Line detail to the same line.

In the sidebar Horizons stands first, above Today, with `mountain.2`; in the View menu as well.

## Widths

Right of the sidebar, with rows in 12 pt; in 13 pt the first two columns are 213 and 330. Between the stops the columns grow evenly.

| Window, sidebar shown | Edge | Gap | Line | Why | Year | Quarter |
| --------------------- | ---- | --- | ---- | --- | ---- | ------- |
| 1100                  | 24   | 18  | 148  | —   | 341  | 291     |
| 1440                  | 40   | 22  | 197  | 305 | 300  | 256     |
| 1512                  | 42   | 23  | 197  | 305 | 335  | 286     |
| 1728                  | 50   | 27  | 197  | 305 | 410  | 350     |
| 1920 and wider        | 56   | 30  | 197  | 305 | 410  | 350     |

- **From 1,180 pt** right of the sidebar every line has room for its reason. Below that the reasons have no column: a line without a goal shows its reason across the two goal columns, on their left edge; for the others it is in the name's tooltip and is read by VoiceOver.
- The goals grow no wider than 410 and 350, so that a step stays near its goal. What is left is margin on the right.
- The phrases have the width from their edge to the right edge's margin (HZ-2).

## States

- **Three horizons** (`Horizons-Three`): the ladder is three rungs, two of them titles; the rows get 13 pt. A goal without a line and with a long title stands at the end.
- **Nothing to show yet:** `EmptyPage` with the sentence of `first-setup.md` § A page with nothing to show yet. In the sidebar the view is `tertiary`.
- **Only a quarter's note:** its phrase is the highest rung, and the largest.
- **No horizon note at all** (`Horizons-Empty`): the lines, and in the ladder's place one line: ``Put `type: lifetime` and `essence: "…"` at the top of a note, and your phrase stands here.`` It is there as long as the ladder is empty, and it goes with the first note. The quotes are part of it: a phrase often holds a colon.
- **No budget note:** the ladder and the goals, without names.
- **The vault was not read:** what was shown stays, with the status bar's sentence, as on the other screens. With nothing stored yet the ladder's place has the quarterly review's `The vault was not read — the status bar says why`.
- **A phrase that can't be taken** (too long, broken into lines): the title stands. Settings → Data will name the note and the key once it lists problems by note; until then the live check counts them (owner, 2026-12-30, HZ-2).

## Words

All strings, English and Russian: `copy.md` § Horizons. The page has hardly any of its own, and that is the point. What it never says, anywhere: that a line has no goal, that a goal has no step, that a note has no phrase, that something leads nowhere or is not linked. No "vision", "mission", "focus on what matters", no count of goals.

`in focus` is the Year review's word for a step of the running quarter. `A lifetime`, not "life goal": it is a length of time, like the others.

## The key `essence`: passages for the vault contract

For `docs/discovery/vault-contract.md`, as the next free number (BH took v0.9; `v0.9` below stands for that number, v0.10), written there by HZ-1 with the reader, at these places: the head, a paragraph after the last version; § 1, the line below in the `lines:` example after `language`, and at the end of the point `Any missing, invalid or duplicate value skips its item` the sentence `` `essence` is the exception (§ 2.4). ``; § 2, the row below in the table of common keys after `line`; § 2's table of recognised types, `horizon_corridor`: `no scale or period until the Zoom out phase; the years are kept from the Horizons slice (§ 2.4)`, and `lifetime` without _(new)_; § 2.1, on `focus[].artifact`: `The ids are stored from the Horizons slice.`; § 2.4, new, after § 2.3; § 3, `essenceInvalid` among the problems that skip nothing. MoonShine reads the key and never writes it.

**On a line** (§ 1, in the `lines:` example after `language`):

```yaml
essence: "Always something to play with friends." # optional (v0.9): why this line exists, one phrase of at most 120 characters
```

**On a note** (§ 2, a row of the common keys):

| Key       | Type   | Meaning                                                                                                                                                                                             |
| --------- | ------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `essence` | string | Optional (v0.9). What this horizon is about, one phrase in the owner's words. Read on `quarter_focus`, `year_artifacts`, `horizon_corridor` and `lifetime`; Horizons shows it in place of the title |

**§ 2.4 The phrase, and a horizon's place (v0.9; read from the Horizons slice)**

- `essence` is 1–120 characters and at most 1 KiB, on one line; characters, bytes and control characters as in § 1. It shows something: one of its characters is neither white space nor invisible (a default-ignorable code point, such as U+200B); blanks alone break the rule, and the title stands (round 1 of PR #135). `null` or absent means no phrase.
- **A value that breaks this skips nothing:** the note or the line is read without a phrase, and the problem `essenceInvalid` names the key path (`notes.essence`, `lines.essence`). A long phrase is not cut for the owner. This departs from the rule of 2026-12-13 for the review keys, as `quota_emphasis` and the nudge values do: a phrase of 125 characters would otherwise take the whole year's goals off Today.
- **Quotes.** Write the phrase in double quotes. Without them a space and `#` start a comment and cut the phrase there, with no problem reported; a colon and a space, a colon at the end, or a first sign YAML reads (`` [ ] { } , ? " ' * & ! | > % @ - ` ``) can make the whole note unreadable (`malformedYAML`) (round 1 of PR #135).
- **A place on the ladder** is the end of the period: of a quarter, a year, a range. A `horizon_corridor` with `horizons` alone stands at the end of its last target year. Its scale and period stay empty until the Zoom out phase, as decided on 2026-10-05; only the years are kept, as `targetYears`. A corridor whose period lies inside one calendar year stands as that one target year, as `horizons: [2037]` does, and its period orders it (round 1 of PR #135). `lifetime` stands above all.
- **One note for each horizon.** Several target years in one note are one rung with one phrase.
- The ids in a quarter note's `focus[].artifact`, checked since v0.8, are kept from now on.

```yaml
# 2037.md
type: horizon_corridor
horizons: [2037]
essence: "One table for science, print and music."
parent: "[[Lifetime]]" # optional
```

```yaml
# Lifetime.md
type: lifetime
essence: "To make things worth repairing, and to know the names of what grows."
```

## SwiftUI

- `SidebarItem.horizons`, first; `Button("Horizons")` with `.keyboardShortcut("0", modifiers: .command)` in `ViewCommands`; `HorizonsStepper` for `‹ ›` and ⌘← ⌘→, its own steps beside the review's `quarterStepper`. The arrows stand before the title, which names the page and its quarters, as U-13 places a stepper (`components.md` § Stepper `‹ ›`); the artboards draw them after it (HZ-2). On Horizons ⌘↵ reads `Open in Obsidian`.
- `ViewThatFits(in: .vertical)` over the eight pairs of § Whole in the window, and last the one with its rows in a `ScrollView`. The choice depends on the window and the data, never on what is chosen, so following a thread can't change a size. Built otherwise (HZ-2): `ViewThatFits` over the candidates was measured too slow on 30 lines and nine rungs, so the text's heights, measured once for a width, choose the candidate by the same rule, and only that one is built, in a scroll view at least as high as the window (`docs/method/slices/P2-HZ2.md`).
- `HorizonsSheet(page:size:widths:)` is a `VStack(alignment: .leading, spacing: 0)`: rungs, air, rows. A rung is an `HStack(alignment: .firstTextBaseline)`; the air is `Spacer(minLength: size * 0.5).frame(maxHeight: size * 0.8)`; the rows are one `Grid(alignment: .leadingFirstTextBaseline)`, and a reason across two columns is `.gridCellColumns(2)`. Not `Table`, not `List`: one left edge runs through both parts.
- Two pure functions with the tables above as their tests: `HorizonsWidths(available:rowSize:)` and `HorizonsSize.phrases(count:highest:)`.
- `Font.system(size:weight:)` with `.light` for the far rungs when the highest is 22 or more. With Bold Text or Increase Contrast all are regular, and the rest steps back to 50 %.
- **Following:** one environment value with the ids that stay, as Today has; the cells read it. The page is one focusable view with `.onKeyPress`; the next id comes from a pure function over the grid of ids, where an empty cell is nil.
- **VoiceOver:** the ladder is a list, a rung one element: `2077, in 50 years: The seed library is older than any of its keepers.` A line reads its reason; a goal `Two small editions, printed and signed, goal of 2027, Woodcut and small editions`, with its steps as custom content. What steps back is still read.
- Artboards break a long phrase into even lines, and so does the page (HZ-2): `HorizonsEvenLines`, a `Layout` around the phrase, gives a phrase of two lines or more the narrowest width that keeps its number of lines; only the candidate that stands builds it.

## What it needs from Core

1. **The key:** `NoteRef.essence`, `NoteRef.targetYears`, `Line.essence`, the ids of a quarter note's `focus`; the reader's rule and `essenceInvalid`; the four kept in the rows' `attrs`, with no numbered migration (owner, 2026-12-29, as U-5 and R1).
2. **`HorizonsPage`,** one value for a quarter, a moment and the store: the rungs with their labels as parts (a period, a distance, a length), the rows with their cells, the bounds of the stepper. Which note speaks for a quarter or a year is the review's rule.
3. **`HorizonsPage.stays(with:)`:** a chosen id to the ids that stay; the table in § Following a thread is its test.
4. **The default quarter** by the 21 days in which Today offers a quarter's review (`reviewWindowDays`), forward instead of back; not by the review's own default (`defaultQuarter`), which turns on a quarter's 15th day since U-13.
5. **DemoVault:** the notes of the seven horizons and the lines' reasons (`demo-data.md` § Horizons).

## In this order

1. **HZ-1, Core and the contract** (risky: the vault's reader and what is stored): the key, `HorizonsPage`, the demo notes, the passages of § The key `essence` in the vault contract. No screen. He can write his phrases from then on, and the live check counts them.
2. **HZ-2, the screen,** with ⌘0 and the sidebar.

It needs none of the slices of the other rounds. It comes after BH and LT4a, before U-11 (owner, 2026-12-25).

## Acceptance

- [ ] Every current horizon note is one rung, every line one row, and every goal of the shown year and quarter that is neither dropped nor carried on stands once.
- [ ] The number of rungs follows the notes: one, three, seven, nine; no scale is named in the code of the screen.
- [ ] No phrase is larger than one that is farther away. Distances are counted from the shown year.
- [ ] A line without a goal, a goal without a step, a horizon without a phrase, a missing `parent`: no word, sign or colour says so.
- [ ] The app counts nothing on this page but years.
- [ ] Following keeps what the table says, in both directions over a step for another line's goal, and moves nothing; Esc brings everything back.
- [ ] A far phrase dims no line.
- [ ] The sample stands whole at 1440 × 900 in English and in Russian. With 30 lines the rows scroll and the ladder stays.
- [ ] Every line, goal and phrase can be reached with the arrows, the goals without a line too; ↵ opens what is chosen, ⌘[ comes back to it.
- [ ] ⌘0 works from every screen, on Dvorak and with the Russian layout.
- [ ] On 10 December the page opens on Q4, on 11 December on Q1 if that quarter or its year has a note.
- [ ] A wrong `essence` costs its phrase and nothing else.
- [ ] A phrase is in no log, no error text and nothing that is sent to the assistant.
- [ ] Nothing on the page is red or amber.

**Checked on the artboards:** every line, goal and rung counted again from the drawn pages and held against the data; every step against the goal it serves, by its place; the lit and the dimmed against a second reading of the rules; distances and lengths in years; sizes never growing towards the near; one left edge for phrases and reasons; no two texts over each other, no cut one; the choice of sizes by drawing and measuring every candidate, as `ViewThatFits` does. Also one, two, four and nine rungs, 30 lines with 35 long goals, windows of 1728 and 2560, a blurred grey page. Measured in the artboards' Inter: in SF Pro a phrase or a title may break elsewhere, and a row more or less be in sight. Not checked in the real app.

## What the timeline may take from here

Phase 6 puts the same things on an axis with a true scale (`ROADMAP.md`). From this page it can take

- **the data:** `essence`, the target years and the place on the ladder are the far end of its axis;
- **the lanes:** a row is a line, in the same order, with the same keys into Line detail. The two goal columns open into the axis, where time runs to the right and the quarter comes before the year;
- **the thread:** `stays(with:)` knows nothing of the layout;
- **size says distance:** what is far is few words in large type, at any zoom.

Not the ladder's equal steps: on an axis they would be the false scale that this page avoids by having none.

Other room: the chosen thread as text, for a note or an assistant; the page on paper, A4 across; on the iPad the same page, on the iPhone the ladder first and a line's goals one tap away; a line's reason under its name in Line detail. While private mode is on a private line keeps its row: its shown name, no reason, its goals as a number, `1 goal` (`private-mode.md`).

## What changes elsewhere

Little: the sidebar, the View menu, the table of screens. The passages are written into the files they name (2026-12-25). The Year review keeps its rule of showing no horizons, and Today its focus column.

## What the owner loses

- **Any sign of how a goal is going.** A goal done in March stands in December as it stood in January.
- **Lines in sight in a small window.** At 1100 × 700 with long phrases the ladder has nearly half of the page; with the far horizons at the side three lines more would be in view.
- **Rows in 13 pt** on a laptop: to be whole the page takes 12.
- **The links between the far notes:** the page shows their order, not who points to whom.
- **Air between the far phrases,** which the runner-up had more of.

## The owner's answers

Owner, 2026-12-25 (`Claude outputs/next/design-horizons-decisions.md`). Accepted; no second round.

1. **The ladder over the rows:** yes. The far horizons beside the lines (`HorizonsDirections`) stay in the files as the runner-up.
2. **A row from far to near** (why, the year, the quarter): yes.
3. **12 pt rows, so that the page is whole:** yes; a larger window gets 13 by itself.
4. **First in the sidebar, above Today:** yes. The app still opens on Today, as now.
5. **In the last 21 days of a quarter ⌘0 opens on the next one,** when it or its year has a note: yes. Narrowed on 2026-12-29: the year's note counts only for a new year's first quarter (§ Which quarter).

Also:

- **`essence` skips nothing when it is wrong:** accepted as an exception to the rule of 2026-12-13, as § The key `essence` argues. The note or the line is read without its phrase, and `essenceInvalid` names the key.
- **The contract's number:** BH takes v0.9 (`sleep_h_day`), so the key takes the next free one when HZ-1 writes it into `docs/discovery/vault-contract.md`. The `v0.9` in the passages above reads as that number.
- **Choosing the size** may not make a resize slow with 30 lines. If `ViewThatFits` over eight pairs does, a pure function chooses the pair from measured heights; HZ-2's plan says how it is measured.
- **Order:** in the sibling worktree `moonshine-dd`, after BH and LT4a, before U-11. Two slices: HZ-1 the key and Core (risky: the vault's reader and what is stored; no numbered migration, 2026-12-29), HZ-2 the screen (§ In this order).
