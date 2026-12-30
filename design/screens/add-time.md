---
title: Add time (the evening log)
status: draft-2 (the architect's answers of 2026-12-21 and the LT2c plan's decisions of 2026-12-22 applied)
date: 2026-12-22
slice: LT2c (`docs/specs/phase-2-plan.md`): LT2c-1 the Core rules, LT2c-2 the sheet, LT2c-3 the night, LT2c-5 the owner's live check, LT2c-4 the strip; wanted before the owner keeps all his time in MoonShine (2027-01-01 or 2027-02-01)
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
  ]
related: ["[[time]]"]
---

# Add time (draft-2)

The evening log. The day arrives from the phone timer app (an import, one entry per timed activity, with clock times, overlaps included). After about 21:30 the owner types the rest: 3–6 short items with durations he knows, sometimes with clock times, sometimes for yesterday after midnight. This window replaces the spreadsheet he types them into today, so it must be faster than the spreadsheet: keyboard only, no dialogs, no comment fields.

Every name and number on the artboards is invented (`demo-data.md` § Add time): the evening of **Wed 3 Feb 2027 at 22:40**, week 5. The artboards are draft-1: where they differ from this note (the overlap's words, the 3-s highlight on Time, which comes later), this note wins.

## Opening

- From Time: the toolbar button `Add time` (icon `plus.circle`, architect 2026-12-24, LT2c-5: `clock.badge.plus` drew nothing on the owner's Mac, and a calendar with a plus is Apple's sign for a new event; icon only in narrow windows, the label in its tooltip) and **View ▸ Add Time… ⌘L** (accepted, architect 2026-12-21; ⌘L is unused in the app, and the later Log by text opens the same window, so the key stays). `Add time` in the ⌘K palette comes with the palette (S5-3, the usage period).
- A **sheet** (accepted, architect 2026-12-21: the evening is one batch of 3–6 rows; a panel is a later option if use shows a need) on the Time window, 720 pt wide (700 at 1100 × 700), about 600 pt high; it fits at 1100 × 700 with Time's inspector shown. LT2c-2 builds it 720 × 600 at every window size, with no `presentationSizing`: 720 fits a window of 1100 (PR #119 round 1). Time stays visible around it.
- The day: **today**; between 00:00 and 04:00, **yesterday** (accepted as the default, architect 2026-12-21; when wake times exist, P2-R2, the boundary may follow them). `‹ Today · Wed 3 Feb ›` in the sheet's header changes it for the whole list (⌘[ ⌘]); it does not go past today.

## Layout

1. **Header** (48): glyph, `Add time`, the day stepper, its keys. The day stands centred in a slot as wide as the widest day this language can show (`Today · …` or `Yesterday · …` with every weekday in every month and a two-digit day), measured from the strings themselves, so the arrows and `⌘[ ⌘]` never move while it steps (U-13; `components.md` § Stepper).
2. **The day's stored time** (read-only, on the `band` fill). LT2c-2 builds the one line and the read note; the strip, its legend, ⌘E and the tail come with their slice, LT2c-4, and until then the band holds the line alone, with no empty space kept for them (owner, 2026-12-22).
   - One line: `Wed 3 Feb so far · 15 entries · imported from the phone at 21:40 · last entry ends 21:34`; "so far" only for today, a past day has the date alone (LT2c-5). "Last entry ends" is where tracking stopped. `imported from the phone at …` comes with AT-b, which stores the import's time; until then the line has no such part. The day's entries without clock times (the workbook's) count in the line and are listed in ⌘E without times; the strip draws only clock times (LT2c plan, 2026-12-22). When some of the day's stored entries cannot be read, the line says so, so a day that did not read never looks empty.
   - **Strip**, 00:00–24:00 on the sheet's width (0.47 pt per minute at 720), two lanes: entries on lane 1, an entry that runs in parallel on lane 2 (09:05–09:35 📐 Math under 🚌 Transport). Fill tells the source: `phone` (`loadSegment`), `typed earlier` (`loadSegmentAlt`), `typed now` (dashed accent outline on `selBg`). A gap is hatched (`hatch`) and labelled nowhere: it is a fact, not a reproach. `now 22:40` rule in accent. Emoji on a block of 20 pt or more; every block has its range in a tooltip.
   - Legend, and `Whole day ⌘E`, a popover listing every entry (range · subject · source).
   - **The tail**: the last three stored items, with gaps among them: `19:20–19:45 Food · phone` · `19:45–20:10 no entry · 25 min` · `20:10–21:34 🎻 Violin · phone · last entry · 1 h 24 min`.
   - Typed rows appear in the strip as soon as their time reads as from–to. A row with minutes only has no place on the clock and is not drawn.
3. **Rows** (Grid): `Activity` · `Line` · `Time` · duration (Time's words, computed, read-only). Under a row, one line of facts when there is one:
   - chained: `↳ from the last entry, 21:34`;
   - Not mapped: `counted as tracked, kept as “Woodwork”`;
   - overlap, in two wordings (architect 2026-12-21), neutral text, the row stored as typed:
     - the same line, overlapping by at least half of the shorter entry: `⧉ looks like the same entry · both will count`;
     - otherwise: `⧉ Overlaps Food 19:20–19:45 by 15 min · both will count`;
   - an activity the phone app's mapping ignores: `ignored in the phone app’s mapping · kept as “Woodwork”` (stored as Not mapped; the Line field can still choose a line; owner, 2026-12-22);
   - a phone app rule whose line the budget note does not list: `the phone app’s mapping names a line the budget note doesn’t list`;
   - refusal: `ⓘ This row has no minutes. Type minutes (25) or a time (22:14–22:40).` in primary text, medium weight; the field gets a 1.5 pt primary-text ring. No red, no amber. When it shows: § Confirm, undo, refusals.
4. **Footer**: the summary (`4 rows · 1 h 50 min · 2 with clock times`), the keys hint, `Cancel Esc`, `Confirm ⌘↩`.

**Log by text** is drawn in `log-by-text.md` (2026-12-24), which replaces the earlier room for it here: the text and its rows share this sheet at the same size.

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

## Keys

| Key          | Does                                                                                                                                                                           |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| ⌘L           | opens the sheet from Time (View ▸ Add Time…)                                                                                                                                   |
| Tab / ⇧Tab   | next / previous field; Tab in the last field goes to a new row; with the completion list open, Tab accepts the chosen item                                                     |
| ↩            | with the completion list open and an item chosen: accept; otherwise, in any field, the next row's Activity, a new row after the last, nothing after an empty last row (LT2c-5) |
| ⇧↩           | insert an empty row below and go to its Activity; the text stays as typed, the list open or not (LT2c-5)                                                                       |
| ↑ ↓          | the completion list; otherwise the same field in the row above/below                                                                                                           |
| →            | in an empty Time field: accept the ghost start                                                                                                                                 |
| ⌘⌫           | delete the row                                                                                                                                                                 |
| ⌘[ ⌘]        | previous / next day for the whole list                                                                                                                                         |
| ⌘E           | the whole day's entries                                                                                                                                                        |
| ⌘↩           | Confirm                                                                                                                                                                        |
| Esc          | closes the completion list; else closes the sheet, keeping the draft                                                                                                           |
| ⌘Z (on Time) | undoes the last confirmation (Edit ▸ Undo Add Time); no Redo                                                                                                                   |

## States

1. **Typing** (`AddTime`): the strip ends at 21:34 with a gap 19:45–20:10 before it; five rows: 🧘 Core practice `21:34–22:14` chained, Woodwork `25` Not mapped, Paper reading `19:30–20:00` overlapping Food, Dishes `15` (House · Life ops), and `Ital` being typed with the completion list open (`Italian` from the phone app; `Italian podcast`, `Italian grammar` typed before).
2. **Refused** (`AddTime-Refused`): ⌘↩ with `Italian podcast` and no time. The footer says `Nothing stored — 1 row needs minutes.`, the row says why, focus goes to that field. Nothing is stored.
3. **Stored** (`AddTime-Stored`): after Confirm the sheet closes; Time's Wed 3 column shows the new hours at once (🧘 2:10, 🇮🇹 0:25, 🤖 5:40, House 0:15, Not mapped 0:25, Tracked 23:54, By the clock 22:04, In parallel 0:45, Intervals 17; the changed cells on `selBg` for 3 s come later, owner 2026-12-22), and a status: `✓ Stored 5 entries for Wed 3 Feb · 2 h 15 min  Undo ⌘Z` (8 s, or until the next action; ⌘Z keeps working from Edit ▸ Undo Add Time after it fades).

## Confirm, undo, refusals

- **Confirm (⌘↩)** checks every row first; if any is refused, **nothing** is stored and the sheet stays open with each reason next to its row. Otherwise it stores the whole list as **one** `LogEntries` command (source `manual`, ADR-0016; LT2b), one undo group, and closes.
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

`unknown line` also covers a line chosen earlier that the budget note no longer lists: the newest choice for a name stands, never an older one (PR #115 round 1). A row refused for any reason whose time reads is still drawn on the strip and still checked for overlaps; the after-midnight part of a row, and the morning below a night, are checked against the next morning's entries up to 12:00 (LT2c-3). Only that morning's entries that read are: when the next day's file cannot be read, its overlaps are missing and nothing says so; LT2c-4's strip shows that read state (PR #121 round 1). On a day after today every row is `in the future`. `too many entries` and `past the morning` are the LT2c plan's (2026-12-22), the RU a draft the owner confirms in the PR; `past noon` is LT2c-3's, approved with its RU (owner, 2026-12-23).

An empty row (no activity text and no time text; a chosen line alone does not count) is ignored, not refused. A list with only empty rows stores nothing and says nothing.

- **Overlaps are not refused.** A typed from–to that overlaps a stored entry, or another typed row, is shown as overlapping and both count (ADR-0016: in parallel = timed entries in full − by the clock). This is how the owner sees he is about to type an hour twice.

## Data

- Reads the chosen day's entries (`TimeEntry`, every source) for the strip and the tail; the phone import's activity names and their lines; names typed before with their last line.
- Writes `manual` entries: day, optional start and end with the time zone, minutes, subject (line, Life ops category, or none with the activity's name kept as the label), `source: manual`, the confirmation id.
- The draft (rows not confirmed) is kept **in memory only** until Confirm, `⌘⌫` of every row, or the first opening on a later day, a day by the 04:00 rule above (so a draft typed at 23:50 is still there at 00:30). It does not survive a restart: typed text is stored nowhere before Confirm (architect, 2026-12-21).
- Wake and bed times are not typed here yet.

## Tone

Facts only. No scores, streaks, "missed", "forgot", "only". A gap is `no entry · 25 min`. An overlap is `both will count`. A refusal says what the row lacks and how to type it. Durations in Time's words (`1 h 24 min`); clock times `21:34`; cells `h:mm`.

## SwiftUI

- `.sheet` on the Time window, `.presentationSizing(.form)` with `.frame(width: 720, height: 600)` (`PresentationSizing` has no `.fixed`; PR #115 round 1; LT2c-2 sets the frame only); `@FocusState` over (row, field); Confirm `.keyboardShortcut(.return, modifiers: .command)`; Cancel `.keyboardShortcut(.cancelAction)`.
- Rows: `Grid` with fixed column widths; each field a plain `TextField` with `.onKeyPress` for →, ↑↓, ⌘⌫; the completion list an overlay anchored to the field (`anchorPreference`), opening upward when there is no room below (the RU artboard). LT2c-2 draws it once over the rows' grid and opens it upward from the fourth row on, a rule of thumb, not a measure of the room.
- The strip: a `Canvas` (or shapes in a `ZStack`) over the day's minutes; `TimelineView(.everyMinute)` for the now rule.
- Parsing and validation live in Core (one function from the typed text and the ghost start to minutes or a range, or a refusal), so Log by text can fill the same rows later.
- Confirm sends one `LogEntries` command through the `CommandBus`; the undo is registered on the Time window's undo manager, taken when the sheet opens, not the sheet's own; Time's week table observes the store and redraws the column.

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
