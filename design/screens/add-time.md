---
title: Add time (the evening log)
status: draft-2 (the architect's answers of 2026-12-21 and the LT2c plan's decisions of 2026-12-22 applied)
date: 2026-12-22
slice: LT2c (`docs/specs/phase-2-plan.md`): LT2c-1 the Core rules, LT2c-2 the sheet, LT2c-3 the night, LT2c-5 the owner's live check; then U-19a the day's list with correcting, U-19b `Every day`, and after them LT2c-4 the strip; wanted before the owner keeps all his time in MoonShine (2027-01-01 or 2027-02-01)
artboards:
  [
    mockups/AddTime.dc.html,
    mockups/AddTime-Dark.dc.html,
    mockups/AddTime-Refused.dc.html,
    mockups/AddTime-Refused-Dark.dc.html,
    mockups/AddTime-Stored.dc.html,
    mockups/AddTime-Stored-Dark.dc.html,
    mockups/AddTime-RU.dc.html,
    mockups/AddTime-RU-Dark.dc.html,
    mockups/AddTime-EveryDay.dc.html,
    mockups/AddTime-EveryDay-Dark.dc.html,
    mockups/AddTime-EveryDay-Evening.dc.html,
    mockups/AddTime-EveryDay-Evening-Dark.dc.html,
    mockups/AddTime-EveryDay-RU.dc.html,
    mockups/AddTime-EveryDay-RU-Dark.dc.html,
    mockups/AddTime-EveryDay-Rows.dc.html,
    mockups/AddTime-EveryDay-Rows-Dark.dc.html,
    mockups/AddTime-EveryDay-List.dc.html,
    mockups/AddTime-EveryDay-List-Dark.dc.html,
    mockups/AddTime-EveryDay-Cells.dc.html,
    mockups/AddTime-EveryDay-Cells-Dark.dc.html,
  ]
related: ["[[time]]", "[[log-by-text]]"]
---

# Add time (draft-2)

The evening log. The day arrives from the phone timer app (an import, one entry per timed activity, with clock times, overlaps included). After about 21:30 the owner types the rest: 3–6 short items with durations he knows, sometimes with clock times, sometimes for yesterday after midnight. This window replaces the spreadsheet he types them into today, so it must be faster than the spreadsheet: keyboard only, no dialogs, no comment fields.

Every name and number on the artboards is invented (`demo-data.md` § Add time): the evening of **Wed 3 Feb 2027 at 22:40**, week 5. The artboards are draft-1: where they differ from this note (the overlap's words, the 3-s highlight on Time, which comes later), this note wins.

**Added 2027-01-01** (draft-1, accepted by the owner): `Every day`, the day's list and the low strip. On their boards the keys' line under the table says `⌘L the text, then the rows`; it is `⌘L the rows` (§ Every day, The keyboard).

## Opening

- From Time: the toolbar button `Add time` (icon `plus.circle`, architect 2026-12-24, LT2c-5: `clock.badge.plus` drew nothing on the owner's Mac, and a calendar with a plus is Apple's sign for a new event; icon only in narrow windows, the label in its tooltip) and **View ▸ Add Time… ⌘L** (accepted, architect 2026-12-21; ⌘L is unused in the app, and the later Log by text opens the same window, so the key stays). `Add time` in the ⌘K palette comes with the palette (S5-3, the usage period).
- **⌘L works on every screen** (U-19a, architect 2027-01-01): it goes to Time and opens the window there, and he stays on Time afterwards; from Settings it brings the main window forward, and with none open it opens one, as ⌃⌘1 and ⌃⌘2 reach the review; with the window open it changes nothing until U-19b, whose ⌘L goes to the window's next part (below, and § Keys), and it is off only while no source is loaded.
- A **sheet** (accepted, architect 2026-12-21: the evening is one batch of 3–6 rows; a panel is a later option if use shows a need) on the Time window, 720 pt wide (700 at 1100 × 700), about 600 pt high; it fits at 1100 × 700 with Time's inspector shown. LT2c-2 builds it 720 × 600 at every window size, with no `presentationSizing`: 720 fits a window of 1100 (PR #119 round 1). Time stays visible around it.
- The day: **today**; between 00:00 and 04:00, **yesterday** (accepted as the default, architect 2026-12-21; when wake times exist, P2-R2, the boundary may follow them). `‹ Today · Wed 3 Feb ›` in the sheet's header changes it for the whole list (⌘[ ⌘]); it does not go past today.
- **With `Every day` on** (§ Every day; owner, 2026-12-24 and 2027-01-01): once Log by text is set up, ⌘L starts in the text as before; ⌘L again goes to the table, then to the rows, and round again. Until Log by text is there, and for whoever hasn't set it up, ⌘L starts in the table and goes on to the rows. Without rows chosen it is as before.
- **⌥⌘L** (View ▸ Every Day Rows…) opens the window choosing the rows.

## Layout

1. **Header** (48): glyph, `Add time`, the day stepper, its keys. The day stands centred in a slot as wide as the widest day this language can show (`Today · …` or `Yesterday · …` with every weekday in every month and a two-digit day), measured from the strings themselves, so the arrows and `⌘[ ⌘]` never move while it steps (U-13; `components.md` § Stepper).
2. **The day's stored time** (read-only, on the `band` fill). LT2c-2 builds the one line and the read note; the strip comes with its slice, LT2c-4, and ⌘E with U-19a, and until then the band holds the line alone, with no empty space kept for them (owner, 2026-12-22).
   - One line: `Wed 3 Feb so far · 15 entries · imported from the phone at 21:40 · last entry ends 21:34`; "so far" only for today, a past day has the date alone (LT2c-5). "Last entry ends" is where tracking stopped. `imported from the phone at …` comes with AT-b, which stores the import's time; until then the line has no such part. The day's entries without clock times (the workbook's) count in the line and are listed in ⌘E without times; the strip draws only clock times (LT2c plan, 2026-12-22). When some of the day's stored entries cannot be read, the line says so, so a day that did not read never looks empty.
   - **Strip**, 00:00–24:00 on the sheet's width, low: one lane of 13 pt, a second of 5 under it for what runs in parallel, the hours below, 33 in all. Fill tells the source: `loadSegment` for the phone, `loadSegmentAlt` for what was typed earlier, a dashed accent outline on `selection` for what is being typed. A gap is hatched. `now` is a rule in accent with its time among the hours. Names and ranges stand in tooltips.
   - **No legend and no tail:** the day's list names every source, the line says where the last entry ends, and the ghost start in the rows begins there.
   - Times typed in `Every day` for this day stand on the strip, the night and the time before getting up too.
   - Typed rows appear in the strip as soon as their time reads as from–to. A row with minutes only has no place on the clock and is not drawn.
3. **Every day** (§ Every day), or one line that offers it.
4. **Rows** (Grid): `Activity` · `Line` · `Time` · duration (Time's words, computed, read-only). Under a row, one line of facts when there is one:
   - chained: `↳ from the last entry, 21:34`;
   - Not mapped: `counted as tracked, kept as “Woodwork”`;
   - overlap, in two wordings (architect 2026-12-21), neutral text, the row stored as typed:
     - the same line, overlapping by at least half of the shorter entry: `⧉ looks like the same entry · both will count`;
     - otherwise: `⧉ Overlaps Food 19:20–19:45 by 15 min · both will count`;
   - an activity the phone app's mapping ignores: `ignored in the phone app’s mapping · kept as “Woodwork”` (stored as Not mapped; the Line field can still choose a line; owner, 2026-12-22);
   - a phone app rule whose line the budget note does not list: `the phone app’s mapping names a line the budget note doesn’t list`;
   - refusal: `ⓘ This row has no minutes. Type minutes (25) or a time (22:14–22:40).` in primary text, medium weight; the field gets a 1.5 pt primary-text ring. No red, no amber. When it shows: § Confirm, undo, refusals.
5. **Footer**: the summary (`4 rows · 1 h 50 min · 2 with clock times`), the keys hint, `Cancel Esc`, `Confirm ⌘↩`.

**What gives way,** in this order, at 720 × 600: the text field, one line until it has the keyboard; then the rows scroll. The head, the day's line, the table and the footer never give way; under a text that was read the table folds to its name (`log-by-text.md` § Layout).

|                                       | Two activities    | Six, the most |
| ------------------------------------- | ----------------- | ------------- |
| head · line and strip · text · footer | 48 · 72 · 45 · 58 | the same      |
| `Every day`                           | 179               | 279           |
| left for the rows                     | 198, 5 rows       | 98, 2 rows    |

Until the strip is built (LT2c-4) the line stands alone, 36, and until Log by text (LT4b) there is no text: their heights are the rows'. At 1100 × 700 the sheet is the same and ends at 656 of 672.

**Log by text** is drawn in `log-by-text.md` (2026-12-24), which replaces the earlier room for it here: the text and its rows share this sheet at the same size.

## Every day (`AddTime-EveryDay`)

The few things he writes down every day stand in a table over the text and the rows: a row for each, a column for each of the last three days, today last (the window's day before 04:00). He types the time and nothing else.

- **Three times:** `Woke up`, `Got up`, `Went to bed`, one clock time each, as typed in a row: `0655`, `6:55`.
- **Up to six activities** between them, in his order. A cell takes what the Time field takes, minutes or from–to. `+40` and `-22:14` need a start from a row above, and a cell has none.
- **What follows from two times stands beside, in grey:** the night beside `Woke up`, from going to bed the evening before; the time before getting up beside `Got up`.
- **What the phone has** of an activity that day stands beside its cell in grey, with the phone's sign. Never in the cell, never added to it. It is matched by its name, as Time's open rows join them (`time.md` § Decided for X5, 11). A Sleep that came without the two times, the phone's or one typed as a row, stands the same way: its end beside an empty `Woke up`, its start beside an empty `Went to bed`.
- **An empty cell is a field and nothing else.** No colour, no count, no word. No checkpoint, no question of the coach, no badge and no notification reads the empty ones either.
- **In private mode** lengths are `•••` and a row on a private line has the line's other name; clock times stay, and a field shows what is typed in it.
- **A column is the day as it was lived, from waking to the next waking.** A bed before 06:00 stays under the evening before (the boundary-day function). So does an activity that begins before that day's waking, or before 04:00 where no waking is known: `0020 0040` under Wed is stored on Thu, and the line says `after midnight · on Thu`.

### What a cell stores

| Typed                             | Stored with ⌘↩                                                                                                                                                                                  |
| --------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Went to bed`, `Woke up`          | the day's two boundaries                                                                                                                                                                        |
| both of one night                 | and the night, Sleep · Life ops, split at midnight, as Log by text makes it. None when they are more than 14 hours apart, or when the phone has Sleep over half of it or more; the line says so |
| `Woke up` and `Got up` of one day | and one entry from the one to the other, under the name and the line he chose with the rows. Getting up is no boundary (owner, PR #117 round 1): it is the end of this entry                    |
| an activity                       | one entry under its name and its line; over midnight two                                                                                                                                        |

**Typing over moves what follows.** A new waking moves the end of the night's last stretch and the start of the time before getting up; a new bed moves the start of the first stretch. A night told in a text, with a waking in the middle, keeps its gap; a Sleep typed as a row with a from–to is moved to the two times, never doubled. One typed in minutes alone may be the night or a nap, so both stay and count, and the line says so: `7 h of Sleep typed without a time counts as well` · `7 ч сна, введённые без времени, тоже считаются` (owner, 2027-01-02, PR #150 round 1). Clearing `Woke up` clears `Got up` with it, in sight.

Cells and rows are one list: one ⌘↩, one command, one ⌘Z, and until then they wait in memory by the same rule. A from–to typed for the rows' day moves the rows' ghost start, as a row above does. What Log by text stored stands in the cells like anything typed.

### A cell's looks (`AddTime-EveryDay-Cells`)

Empty: a faint well. With the keyboard: the accent ring. Typed and not stored yet: dashed, as on the strip. Stored: words, no box. Typed over or cleared: the stored value beside it, struck, until ⌘↩, as in a ship's log, where a wrong entry gets one line through it and stays legible. Refused: the ring of a refusal. Two typed entries of one name on one day: their sum and `2 entries`; it is no field then, and ↩ opens the day's list at them.

### The keyboard

- **Where ⌘L goes first** is in § Opening: the text once Log by text is set up, else this table.
- **In the table it lands on the first empty cell after the last filled one, in the order things happened.** In the morning that is yesterday evening's first activity, in the evening today's. After two days away it is where he stopped. An older cell left empty is passed over: he knows why it is empty. With nothing filled on the three days: yesterday, the first cell after `Got up`.
- **Tab, or ↩: the next empty cell in time,** down the day and on to the top of the next one. After the last it goes to the text, then to the rows. ⇧Tab goes back, and from the text it goes up into the table. Filled cells are reached with the arrows or a click, and what stands in them is selected, so typing replaces it.
- **A paste or a dictation that is no time goes to the text field,** so a text can be pasted from here too.

In a hundred invented lives of ninety days, with evenings off and things not done, he pressed 3.0 Tabs for 2.7 values at one opening; starting from the topmost empty cell it would be 4.8. With Log by text set up one ⌘L more brings him to the table.

### The line under the table

One line, always there, so nothing moves. A cell he has left that can't be stored comes first: it has its ring, and the line says its name, its day and the reason, as a row he has left does (§ Confirm, undo, refusals). Else the line speaks of the cell with the keyboard: what it takes, and once its time reads, what comes of it: the night and its length, the day a time after midnight belongs to, an overlap in the rows' words, what the phone has.

### The day in the head

`‹ ›` and ⌘[ ⌘] move the rows' day and its line. **The table stays** while that day is one of its three, and the day in the head is semibold in it. Past its edge the table moves by that one day, so every day within reach can be filled. What was typed in a column that has left stays typed, and the footer counts it.

### Choosing the rows (`AddTime-EveryDay-Rows`)

⌥⌘L, or the sign beside `Every day`. The table becomes the list of its rows, in their place and at their height: the three times with a switch each, the activities with their line, and under them a field that adds one, with Add time's completions. `Got up` names its entry and its line there. ⌥↑ ⌥↓ move an activity, ⌘⌫ takes it off, Esc is done. Every change counts at once; **taking a row off deletes nothing**, and the row shows its entries again when it is back. `Got up` needs `Woke up` and goes off with it. With six activities the field gives way to `up to six`.

The rows are MoonShine's own data, kept with the workspace, so they are in the backup and come along when the Macs sync.

**Before he has chosen,** one line stands in the table's place: `What you write down every day can stand here. You type the time.` with `Choose Rows…` and a way to hide it. Hidden, it comes back from the View menu.

### Three days, not a list of what is empty

| On average       | Three days                                   | What is still empty                                                |
| ---------------- | -------------------------------------------- | ------------------------------------------------------------------ |
| Keys             | one Tab past each thing that did not happen  | one answer, "nothing", for each. Even: 3.0 and 2.8                 |
| What it says     | nothing                                      | it asks: 1.1 of its 3.8 lines are about things that did not happen |
| Where a thing is | `Went to bed` is the last of its day, always | on any line from 1 to 10                                           |
| What is filled   | stays: to compare with, to correct           | is gone                                                            |
| Height           | the same every day                           | shorter in the evening                                             |

In a hospital's drug chart an empty box is a question somebody has to answer. A naturalist's records are presence-only: an empty one says that nothing was noted, not that nothing was there. This table is of the second kind.

## The day's list (⌘E, `AddTime-EveryDay-List`)

⌘E puts the day's entries in the middle of the window, in place of the table, the text and the rows; the head, the line and the strip stay, and what was typed waits. ⌘E or Esc goes back. It opens on the day of the cell or the row that has the keyboard, at its last typed entry; ⌘[ ⌘] step the list, and the rows keep their day.

A row: time · activity · line · length · where it is from (`phone`, `typed`, `workbook`). Typed and dictated are one word, as on the line's page. Entries without clock times stand last, `Without a time`. The chosen entry has its ring on the strip.

- **A typed entry:** ↩ turns its row into fields, in the same columns, with the keyboard in the time. They take what a row takes, with the same refusals and facts; a time is read on the day of the stored start, or for a Sleep, an entry split at midnight and one that starts before 04:00 on the neighbour day when it lies nearer (U-19a, critic F1), and a time left as it opened keeps the stored one. **↩ stores the change, Esc leaves it as it was.** ⌘⌫ deletes a chosen entry; in an open field it clears the field, as everywhere on the Mac. Each is stored at once, as one command, and the footer says it with `Undo ⌘Z`; ⌘Z also works there. No question is asked first.
- **One of the phone's** is read: `Change it in aTimeLogger, then export again`. ↩ and ⌘⌫ do nothing, and the keys don't name them. The workbook's the same way.
- **What the table made,** the night and the time before getting up, is changed in the table: `It follows Went to bed and Woke up`, and ↩ goes to that cell.
- **Two entries split at midnight are one:** whichever is open shows `23:40–00:20`, and the change goes to both.
- **An overlap is shown and kept,** both count, as for a new row (the architect, 2026-12-21). ADR-0016's offer to trim the neighbour stays with the timer's sessions: the phone's entries can't be trimmed here.

⌘↩ is not taken in the list: nothing waits there, and the rows underneath are out of sight.

## Fields

- **Activity**: free text, completed from activities used before. **The phone app's activity names first** (they already have lines), then names typed before, most recent first. A name is found by the first of these that finds it (LT2c-5): it starts with the text; a later word of it does; a word of its rule's `also` in the phone app's mapping does (`atimelogger-contract.md` § Mapping file); a word of it is in a group of common words the text means (a built-in RU and EN table: reading, a walk, sport, food, work, music practice, news, rest, sleep, hygiene, house, transport, study, a language, family, planning; the table's entries are stems of 4 letters or more, which match a word's start, and whole words, which match only themselves and list their forms: every English entry, every entry of 3 letters or fewer, and some Russian ones; a typed text needs 3 letters; a stem it starts with or a whole word it equals decides; while a word is still being typed, every group with an entry that starts with it); its line's name or its Life ops category's name starts with the text or has a word that does. At most eight, the earlier ways first, the phone app's first on a tie; within each section, the same order. The list shows each name with its line; for a name found by its line's name that is the reason it is there. Chosen before `↑↓`: the first name found by its own name; with none, the first found by a word of its `also`, which the owner wrote himself to mean that activity; with neither, nothing, and `↩` keeps what was typed and goes to the next row. A word group and a line's name are guesses, so `↩` never takes one unasked (owner, PR #126 round 1). `↑↓` choose · `↩` or `Tab` accept · `Esc` keeps what was typed. Accepting writes the exact name; after a name that brings its line (a line the budget note lists, or a Life ops category) the keyboard goes to Time, else to Line. A name never used before is fine.
- **Line**: filled from the activity's known line (the phone app's mapping, or the line chosen last time for a typed or dictated name: the one stored most recently, whatever its day; owner, 2026-12-22; dictated since LT1b). LT2c-2 looks for it among the entries Time reads (`LoggedTime.readDays`: at least 365 days back, and from 1 January of last year); a name last typed or dictated before then has no line from history (PR #119 round 1). The mapping is matched by the name exactly as written, as the import matches it; choosing a completion writes the phone app's exact name. When the mapping file is there but cannot be read, the footer says `The phone app’s mapping can’t be read — lines come from what you typed before`; when there is no file, nothing is said. Otherwise `Not mapped`, which is allowed: the entry is kept by the activity's name and counted as tracked (Time's `Not mapped` row, its labels in the inspector, as X5). Typing here completes lines (not nested ones, ADR-0019) and Life ops categories, shown as `House · Life ops`.
- **Time**, one of:
  - minutes: `40`, `1:20`, `1h20`, `90m` → no clock times (never parallel, ADR-0016);
  - from–to: `21:40–22:20`, `21:40-22:20`, `2140 2220`;
  - **chained** (in the LT2c plan, 2026-12-22): an empty Time field shows a ghost start, `22:14–`: the latest end among the day's stored entries with clock times and the rows above whose time reads, so a row typed out of order (a back-filled `19:30–20:00` after `22:14`) never pulls it back (owner, PR #115 round 1). A minutes-only row does not move it, nor do the next morning's stored entries; after midnight with no Sleep row above, it is stored on the chosen day. After a row past midnight the chain goes on into the next morning, up to 04:00 (12:00 below a night, below): after `-00:20`, `+30` is `00:20–00:50`, stored on the next day, with the fact `after midnight · on Thu`. A plain `00:20–00:50` typed without the chain is the chosen day's own early morning, except below a night. Then:
    - `→` accepts the ghost and the owner types the end: `→ 22:14`;
    - `-22:14` = from the ghost start to 22:14;
    - `+40` = from the ghost start, 40 minutes → `21:34–22:14`.
      So a chain of from–to rows costs the end time or the minutes per row, nothing else.
    - The ghost is the moment the entry above ended, not the clock time read back, and `+40` counts 40 elapsed minutes from it, so a daylight-saving change between them changes neither (PR #115 round 1). A chained end after 04:00 the next morning is refused (`past the morning`, below); after 12:00 for a Sleep row and the rows below a night (`past noon`).
    - **The night** (LT2c-3; owner, 2026-12-23): a row whose subject is Life ops Sleep may end the next day up to 12:00, its end before its start crossing midnight up to the same bound, so the evening, the sleep and the first of the morning are one list. The subject decides, never the name: choosing Sleep after the time is typed checks the row again. Below a Sleep row that ends after the chosen day, every row may end up to 12:00, the chain goes on from the sleep's end on the next day, and a plain from–to whose start is before 12:00 is that next morning (`07:05–07:20` is stored on Thu, with `on Thu`); a start at 12:00 or later is the chosen day, so a back-filled evening row still works. A minutes-only row below the night is stored on the next day too, with `on Thu`; it still has no clock times, moves no ghost, overlaps nothing, and a next day after today is `in the future` (PR #121 round 1). A bed after midnight starts a night as well: once the ghost is at 18:00 or later on the chosen day, or past its midnight, a Sleep row's plain from–to starting before 06:00 is the next morning (`00:45–07:30` after an evening, stored on Thu with `on Thu`), as a bed before 06:00 belongs to the day before; the ghost counts the stored evening, so a list of that row alone works. A start at 06:00 or later, or a ghost before 18:00, is the chosen day (PR #121 round 1). Above that Sleep row, after a nap that ends the same day, and in a list with no Sleep row, nothing changes. On the next morning an end before the start is `end before start`.
  - a range across midnight (`23:40–00:20`) is split at midnight (ADR-0016): one row, the fact `splits at midnight · 20 min on Wed, 20 min on Thu`, stored as two entries of one confirmation. An end before the start crosses midnight only when the end is at or before 04:00; otherwise the row is refused, `end before start` (owner, 2026-12-22). For a Sleep row and the rows below a night the bound is 12:00, and a start at 12:00 or later with an end past it is `past noon` (LT2c-3).
  - Clock times are read in the workspace's time zone, the one Time's days are read in, never the Mac's current zone (owner, 2026-12-22). A time the clock skips (a daylight-saving change) is unreadable; a time it shows twice takes the first.
  - The coach's line on Today reads times with the same function (`coach.md` § The line), for what lies ahead. One thing differs there: the first time is a start, so `1:20` alone is twenty past one and not a length.

## Keys

| Key               | Does                                                                                                                                                                             |
| ----------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| ⌘L                | opens the sheet on Time, from every screen (View ▸ Add Time…; U-19a)                                                                                                             |
| ⌘L, in the window | the next part, and round again: the text, `Every day`, the rows; without Log by text set up `Every day`, the rows                                                                |
| ⌥⌘L               | choose the rows of `Every day`                                                                                                                                                   |
| in the table      | Tab or ↩ next empty cell, ⇧Tab back · ↑ ↓ ← → the cell beside, filled or not (← → from the ends of the text) · ⌘⌫ clear · Esc brings a stored value back, else closes the window |
| in the day's list | ↑ ↓ entry · ↩ change, then store · Esc leave it, then back · ⌘⌫ delete · ⌘Z undo · ⌘[ ⌘] day                                                                                     |
| choosing the rows | ↑ ↓ row · Space on, off · ⌥↑ ⌥↓ move · ⌘⌫ take off · Esc done                                                                                                                    |
| Tab / ⇧Tab        | next / previous field; Tab in the last field goes to a new row; with the completion list open, Tab accepts the chosen item                                                       |
| ↩                 | with the completion list open and an item chosen: accept; otherwise, in any field, the next row's Activity, a new row after the last, nothing after an empty last row (LT2c-5)   |
| ⇧↩                | insert an empty row below and go to its Activity; the text stays as typed, the list open or not (LT2c-5)                                                                         |
| ↑ ↓               | the completion list; otherwise the same field in the row above/below                                                                                                             |
| →                 | in an empty Time field: accept the ghost start                                                                                                                                   |
| ⌘⌫                | delete the row                                                                                                                                                                   |
| ⌘[ ⌘]             | previous / next day for the whole list                                                                                                                                           |
| ⌘E                | the day's list, and back                                                                                                                                                         |
| ⌘↩                | Confirm                                                                                                                                                                          |
| Esc               | closes the completion list; else closes the sheet, keeping the draft                                                                                                             |
| ⌘Z (on Time)      | undoes the last confirmation (Edit ▸ Undo Add Time); no Redo                                                                                                                     |

⌘L and ⌥⌘L are chosen by their letter and hold on Dvorak and with the Russian layout on.

## States

1. **Typing** (`AddTime`): the strip ends at 21:34 with a gap 19:45–20:10 before it; five rows: 🧘 Core practice `21:34–22:14` chained, Woodwork `25` Not mapped, Paper reading `19:30–20:00` overlapping Food, Dishes `15` (House · Life ops), and `Ital` being typed with the completion list open (`Italian` from the phone app; `Italian podcast`, `Italian grammar` typed before).
2. **Refused** (`AddTime-Refused`): ⌘↩ with `Italian podcast` and no time. The footer says `Nothing stored — 1 row needs minutes.`, the row says why, focus goes to that field. Nothing is stored.
3. **Stored** (`AddTime-Stored`): after Confirm the sheet closes; Time's Wed 3 column shows the new hours at once (🧘 2:10, 🇮🇹 0:25, 🤖 5:40, House 0:15, Not mapped 0:25, Tracked 23:54, By the clock 22:04, In parallel 0:45, Intervals 17; the changed cells on `selBg` for 3 s come later, owner 2026-12-22), and a status: `✓ Stored 5 entries for Wed 3 Feb · 2 h 15 min  Undo ⌘Z` (8 s, or until the next action; ⌘Z keeps working from Edit ▸ Undo Add Time after it fades).
4. **Every day, a morning** (`AddTime-EveryDay`): Thu 11 Feb at 07:25, yesterday evening and the night still to type; the keyboard on Wednesday's `Stretching`.
5. **The evening** (`AddTime-EveryDay-Evening`): 22:20, `Stretching` typed, `Violin` being typed beside 45 min on the phone, one row under the table.
6. **Typed, not stored** (`AddTime-EveryDay-RU`): the same morning with its five values, in Russian, at 1100 × 700.
7. **Offered, and choosing** (`AddTime-EveryDay-Rows`).
8. **The day's list** (`AddTime-EveryDay-List`): a typed entry open, and one of the phone's.
9. **Stored:** the status names both days and the boundaries, in Log by text's words: `Stored 4 entries for Wed 10 and Thu 11 Feb · 7 h 50 min · bed 00:10, wake 06:55 · Undo ⌘Z`.

## Confirm, undo, refusals

- **Confirm (⌘↩)** checks every row first; if any is refused, **nothing** is stored and the sheet stays open with each reason next to its row. Otherwise it stores the whole list as **one** `LogEntries` command (source `manual`, ADR-0016; LT2b), one undo group, and closes.
- **With `Every day`** ⌘↩ checks the cells with the rows, and one that can't be stored holds all of it back. A stored value that was typed over or cleared is replaced in the same command, and ⌘Z brings the old one back.
- **Undo (⌘Z)** removes exactly the entries that confirmation stored; nothing else, and no stored phone entry. An undo that does not go through changes nothing, and the status says `Couldn’t undo Add Time — nothing changed.` There is no Redo: storing the list again would take new ids (LT2b; owner, 2026-12-22).
- **Twice:** the list carries a confirmation id; a repeated ⌘↩ on an unchanged list (a double press, or the same draft after a failure that did store) stores nothing twice.
- **A failed store** (the database refused): the sheet stays, the footer says `Couldn’t store the list — nothing was stored. ⌘↩ tries again.`
- **An earlier list stored after all** (a ⌘↩ that reported a failure but stored, then the list changed; owner, 2026-12-22): ⌘↩ is refused while the earlier list is stored, and the footer says `An earlier ⌘↩ stored this list with other values — nothing was stored now.` with one action, `Undo the earlier list`. After it, ⌘↩ stores the current list under a new confirmation id. If that undo does not go through, nothing is stored and the footer says `Couldn’t undo the earlier list — nothing changed.`
- **When a reason shows** (owner, PR #119 round 1): the row that has the keyboard (any of its fields, its completion list included) shows no reason and no ring, so nothing nags while it is typed; a row the owner has left shows its own at once, so a wrong time three rows up is seen before ⌘↩. After a refused ⌘↩ every refused row shows its reason, the focused one too, live until that row is fixed; a row added later, or one fixed and refused again, follows the first rule. Facts (`Not mapped`, an overlap, the chain) are not reasons: they show in every row from the start, a row still refused (a name with no time yet) included, so `Not mapped` shows while the row is typed. The name's facts (`Not mapped`, ignored in the mapping, a line the budget note doesn't list) wait while the row's completion list is open, so they do not change with every letter: they show once nothing matches, Esc closed the list, or the keyboard is in another field (owner, 2026-12-24, LT2c-5).
- **Refusals** (each is a fact about a row):

| Row              | EN                                                                                                                        | RU                                                                                                                  |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| no time          | `This row has no minutes. Type minutes (25) or a time (22:14–22:40).`                                                     | `В этой строке нет минут. Введите минуты (25) или время (22:14–22:40).`                                             |
| zero             | `This row has 0 minutes.`                                                                                                 | `В этой строке 0 минут.`                                                                                            |
| unreadable       | `“22:7” isn’t a time. Type 40, 1:20 or 21:40–22:20.`                                                                      | `«22:7» — не время. Введите 40, 1:20 или 21:40–22:20.`                                                              |
| end before start | `The end, 21:40, is before the start, 22:30.`                                                                             | `Конец, 21:40, раньше начала, 22:30.`                                                                               |
| in the future    | `This row ends after now (22:40).`                                                                                        | `Эта строка заканчивается позже, чем сейчас (22:40).`                                                               |
| over a day       | `This row is longer than a day.`                                                                                          | `Эта строка длиннее суток.`                                                                                         |
| no activity      | `This row has time but no activity.`                                                                                      | `В этой строке есть время, но нет активности.`                                                                      |
| unknown line     | `No line or Life ops category is called “guitar”. Choose one, or leave Not mapped.`                                       | `Нет линии или категории быта «guitar». Выберите или оставьте «Без сопоставления».`                                 |
| name not stored  | `This name can’t be stored: it has a line break or a hidden control character, or is over 200 characters.`                | `Это название нельзя сохранить: в нём перенос строки или скрытый управляющий символ, или оно длиннее 200 символов.` |
| too many entries | `More than 200 entries — store them as two lists.` (footer; a row across midnight is two entries)                         | `Больше 200 записей — сохраните их двумя списками.`                                                                 |
| past the morning | `This row ends after 04:00 the next morning.` (a chained end, `+8h` at 22:00)                                             | `Эта строка заканчивается позже 04:00 следующего утра.`                                                             |
| past noon        | a Sleep row: `This sleep ends after 12:00 the next day.` · a row below a night: `This row ends after 12:00 the next day.` | `Этот сон заканчивается позже 12:00 следующего дня.` · `Эта строка заканчивается позже 12:00 следующего дня.`       |

A cell of `Every day` has its own reasons; minutes and from–to have the rows':

| A cell                          | EN                                                                                                | RU                                                                                   |
| ------------------------------- | ------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------ |
| no time of day                  | `“7” isn’t a time of day. Type 0655 or 6:55.`                                                     | `«7» — не время суток. Введите 0655 или 6:55.`                                       |
| after now                       | `This time is after now (07:25).`                                                                 | `Это время позже, чем сейчас (07:25).`                                               |
| `Got up` without waking         | `This needs the waking too. One time alone goes to Woke up.`                                      | `Нужно ещё время пробуждения. Если время одно, впишите его в «Пробуждение».`         |
| `Got up` not after waking       | `Got up, 06:20, isn’t after Woke up, 06:55.`                                                      | `Подъём, 06:20, не позже пробуждения, 06:55.`                                        |
| waking not after the bed before | `Woke up, 00:05, isn’t after Went to bed, 00:10.`                                                 | `Пробуждение, 00:05, не позже отбоя, 00:10.`                                         |
| a bed in the morning            | `Went to bed, 06:30, is before Got up, 07:05. A sleep in the morning is a row: Sleep, 0630 0900.` | `Отбой, 06:30, раньше подъёма, 07:05. Утренний сон введите строкой: Сон, 0630 0900.` |

`unknown line` also covers a line chosen earlier that the budget note no longer lists: the newest choice for a name stands, never an older one (PR #115 round 1). A row refused for any reason whose time reads is still drawn on the strip and still checked for overlaps; the after-midnight part of a row, and the morning below a night, are checked against the next morning's entries up to 12:00 (LT2c-3). Only that morning's entries that read are: when the next day's file cannot be read, its overlaps are missing and nothing says so; LT2c-4's strip shows that read state (PR #121 round 1). On a day after today every row is `in the future`. `too many entries` and `past the morning` are the LT2c plan's (2026-12-22), the RU a draft the owner confirms in the PR; `past noon` is LT2c-3's, approved with its RU (owner, 2026-12-23).

An empty row (no activity text and no time text; a chosen line alone does not count) is ignored, not refused. A list with only empty rows stores nothing and says nothing.

- **Overlaps are not refused.** A typed from–to that overlaps a stored entry, or another typed row, is shown as overlapping and both count (ADR-0016: in parallel = timed entries in full − by the clock). This is how the owner sees he is about to type an hour twice.

## Data

- Reads the chosen day's entries (`TimeEntry`, every source) for the strip and the day's list; the phone import's activity names and their lines; names typed before with their last line.
- Writes `manual` entries: day, optional start and end with the time zone, minutes, subject (line, Life ops category, or none with the activity's name kept as the label), `source: manual`, the confirmation id.
- The draft (rows not confirmed) is kept **in memory only** until Confirm, `⌘⌫` of every row, or the first opening on a later day, a day by the 04:00 rule above (so a draft typed at 23:50 is still there at 00:30). It does not survive a restart: typed text is stored nowhere before Confirm (architect, 2026-12-21). So ⌘Q is held once while typed rows wait: the window stands open on them, also when it was closed, and the footer says `2 typed, not stored yet · ⌘↩ stores them, ⌘Q again quits`. The next ⌘Q quits. With no window open one opens on them. Rows typed in Demo hold nothing; rows typed in Live while Demo is shown are asked about in a dialog, and Demo stays (`log-by-text.md` § Several kept texts; owner, 2027-01-01). In a closed window, rows of an earlier day hold nothing: the next opening would drop them.
- `Went to bed` and `Woke up` are day boundaries, typed. Of what he said himself, typed or dictated, the one confirmed last counts; Health's stays before both.
- **What `Every day` and the list need from Core,** all of it pure and read from the store: what a cell shows, with the entries it stands for · where the keyboard starts and goes next · the three days for a chosen one · a command that takes typed rows away and puts new ones in, undone as one · the same command for one entry (`EditTimeEntry`, `DeleteTimeEntry`, for `manual` and `dictation`) · the chosen rows, on the workspace.
- **In this order:** the list first, since a cell typed over needs its command; then the table. Each works without the strip and without the text.

## Tone

Facts only. No scores, streaks, "missed", "forgot", "only". A gap is `no entry · 25 min`. An overlap is `both will count`. A refusal says what the row lacks and how to type it. Durations in Time's words (`1 h 24 min`); clock times `21:34`; cells `h:mm`.

## SwiftUI

- `.sheet` on the Time window, `.presentationSizing(.form)` with `.frame(width: 720, height: 600)` (`PresentationSizing` has no `.fixed`; PR #115 round 1; LT2c-2 sets the frame only); `@FocusState` over (row, field); Confirm `.keyboardShortcut(.return, modifiers: .command)`; Cancel `.keyboardShortcut(.cancelAction)`.
- Rows: `Grid` with fixed column widths; each field a plain `TextField` with `.onKeyPress` for →, ↑↓, ⌘⌫; the completion list an overlay anchored to the field (`anchorPreference`), opening upward when there is no room below (the RU artboard). LT2c-2 draws it once over the rows' grid and opens it upward from the fourth row on, a rule of thumb, not a measure of the room.
- The strip: a `Canvas` (or shapes in a `ZStack`) over the day's minutes; `TimelineView(.everyMinute)` for the now rule.
- Parsing and validation live in Core (one function from the typed text and the ghost start to minutes or a range, or a refusal), so Log by text can fill the same rows later.
- Confirm sends one `LogEntries` command through the `CommandBus`; the undo is registered on the Time window's undo manager, taken when the sheet opens, not the sheet's own; Time's week table observes the store and redraws the column.
- The table: a `Grid` with `@FocusState` over (day, row). A stored cell is a `Text` until it has the keyboard, in the width of its field, so nothing moves. Tab, ↩ and the arrows through `onKeyPress(phases: .down)`, as in the rows; Tab is always handled, so the system's key loop never stops at a filled cell.
- Paste and dictation: when more than one character arrives in a cell at once and it begins no time, the binding hands it to the text field.
- The list: rows in a `ScrollViewReader`, opened at the last typed entry; the open row's fields are the rows' own (`AddTimeRowView`) in the list's order.
- ⌘L while the sheet is open: the menu's command goes to the sheet, not to Time.
- VoiceOver: a cell is `Went to bed, Wednesday 10 February`, then its value and `stored` or `typed, not stored yet`. An empty one is its name and day alone.

## Narrow window — `AddTime-RU` (1100 × 700, Time's inspector shown)

- The sheet is 700 wide (LT2c-2: 720) and ends at 651 of 672; nothing scrolls in it with five rows (with more than six the rows scroll, the strip and footer stay).
- The completion list opens upward.
- Truncates at the tail: only the footer's keys hint (`…+40 = 4…`, full text in its tooltip). Line names are user data and stay as typed.

## Acceptance

- [ ] Opens with ⌘L and the toolbar button; usable at 1100 × 700 with the inspector shown; every action has a key; no dialog appears.
- [ ] The strip shows every stored entry of the day with its source, the gaps hatched, and typed from–to rows dashed as they are filled.
- [ ] A chain of from–to rows takes the end time (or `+minutes`) per row; a minutes row does not break the chain.
- [ ] A typed from–to that overlaps a stored entry is shown as overlapping and stored; both count.
- [ ] Not mapped is allowed, kept by the activity's name, counted in Tracked.
- [ ] ⌘↩ stores the whole list or nothing; a refused row says why next to it; a repeated ⌘↩ stores nothing twice; ⌘Z removes exactly that confirmation.
- [ ] After Confirm, Time's column for the day shows the new hours at once.
- [ ] Every figure on the artboards derives from `demo-data.md` § Add time.
- [ ] Checked in Russian at 1100 × 700.
- [ ] ⌘L, the five values of `demo-data.md`'s Thursday morning, four Tabs and ⌘↩ store yesterday evening, the night and the time before getting up. No other key is needed. With Log by text set up, one more ⌘L before them.
- [ ] The keyboard starts after the last filled cell: in the morning, in the evening, after two days away.
- [ ] After ⌘↩ each cell shows what was typed in it. ⌘Z brings back the same rows, also after typing over and clearing.
- [ ] A night is Sleep once, as long as from bed to waking, split at midnight, also where a Sleep row with a from–to was typed before; beside one typed in minutes alone, which stays, the line says so; there is none over the phone's own, and none over 14 hours.
- [ ] A new waking moves the end of the last stretch and the start of the time before getting up, and nothing else.
- [ ] `0010` under Wed is Wednesday's bed on Thu.
- [ ] No key in the table or the list changes an entry of the phone's.
- [ ] Nothing in the app counts, names or asks about an empty cell.
- [ ] ⌘[ twice leaves the table where it is, the third time it moves by a day. Typed cells stay typed.
- [ ] With six activities, the strip and the text two rows stand in sight at 720 × 600 while the text has one line; with the keyboard in the text, three lines of it and no row.
- [ ] Rows are chosen, moved and taken off by the keyboard alone, and nothing stored changes.
- [ ] In the list a typed entry is changed, deleted and brought back by the keyboard alone; Sleep made by the table leads to its cell.
- [ ] Without rows chosen, and with the offer hidden, the window is as before.
- [ ] In Russian at 1100 × 700 no name of a time is cut.
