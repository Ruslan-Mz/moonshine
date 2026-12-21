---
title: Add time (the evening log)
status: draft-1 (revision 2 of the brief)
date: 2026-12-21
slice: the manual entry window over Time; ships for 2027-02-01, when the owner keeps all his time in MoonShine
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

# Add time (draft-1)

The evening log. The day arrives from the phone timer app (an import, one entry per timed activity, with clock times, overlaps included). After about 21:30 the owner types the rest: 3–6 short items with durations he knows, sometimes with clock times, sometimes for yesterday after midnight. This window replaces the spreadsheet he types them into today, so it must be faster than the spreadsheet: keyboard only, no dialogs, no comment fields.

Every name and number on the artboards is invented (`demo-data.md` § Add time): the evening of **Wed 3 Feb 2027 at 22:40**, week 5.

## Opening

- From Time: the toolbar button `Add time` (icon `clock.badge.plus`; icon only in narrow windows, the label in its tooltip) and **View ▸ Add Time… ⌘L** (proposed; ⌘L is unused in the app). Also `Add time` in the ⌘K palette.
- A **sheet** on the Time window, 720 pt wide (700 at 1100 × 700), about 600 pt high; it fits at 1100 × 700 with Time's inspector shown. Time stays visible around it.
- The day: **today**; between 00:00 and 04:00, **yesterday** (open question 2). `‹ Today · Wed 3 Feb ›` in the sheet's header changes it for the whole list (⌘[ ⌘]); it does not go past today.

## Layout

1. **Header** (48): glyph, `Add time`, the day stepper, its keys.
2. **The day's stored time** (read-only, on the `band` fill).
   - One line: `Wed 3 Feb so far · 15 entries · imported from the phone at 21:40 · last entry ends 21:34`. "Last entry ends" is where tracking stopped.
   - **Strip**, 00:00–24:00 on the sheet's width (0.47 pt per minute at 720), two lanes: entries on lane 1, an entry that runs in parallel on lane 2 (09:05–09:35 📐 Math under 🚌 Transport). Fill tells the source: `phone` (`loadSegment`), `typed earlier` (`loadSegmentAlt`), `typed now` (dashed accent outline on `selBg`). A gap is hatched (`hatch`) and labelled nowhere: it is a fact, not a reproach. `now 22:40` rule in accent. Emoji on a block of 20 pt or more; every block has its range in a tooltip.
   - Legend, and `Whole day ⌘E`, a popover listing every entry (range · subject · source).
   - **The tail**: the last three stored items, with gaps among them: `19:20–19:45 Food · phone` · `19:45–20:10 no entry · 25 min` · `20:10–21:34 🎻 Violin · phone · last entry · 1 h 24 min`.
   - Typed rows appear in the strip as soon as their time reads as from–to. A row with minutes only has no place on the clock and is not drawn.
3. **Rows** (Grid): `Activity` · `Line` · `Time` · duration (Time's words, computed, read-only). Under a row, one line of facts when there is one:
   - chained: `↳ from the last entry, 21:34`;
   - Not mapped: `counted as tracked, kept as “Woodwork”`;
   - overlap: `⧉ Overlaps Food 19:20–19:45 by 15 min · both count` (neutral text; the row is stored as typed);
   - refusal: `ⓘ This row has no minutes. Type minutes (25) or a time (22:14–22:40).` in primary text, medium weight; the field gets a 1.5 pt primary-text ring. No red, no amber.
4. **Footer**: the summary (`4 rows · 1 h 50 min · 2 with clock times`), the keys hint, `Cancel Esc`, `Confirm ⌘↩`.

**Room for Log by text** (later): a text field and `Read` between the day's stored time and the rows (one 56 pt band). The rows, their facts and Confirm stay as they are; the sheet grows by that band.

## Fields

- **Activity**: free text, completed from activities used before. **The phone app's activity names first** (they already have lines), then names typed before, most recent first; matching is by prefix, then by word. The list shows each name with its line. `↑↓` choose · `↩` or `Tab` accept · `Esc` keeps what was typed. A name never used before is fine.
- **Line**: filled from the activity's known line (the phone app's mapping, or the line chosen last time for a typed name). Otherwise `Not mapped`, which is allowed: the entry is kept by the activity's name and counted as tracked (Time's `Not mapped` row, its labels in the inspector, as X5). Typing here completes lines (not nested ones, ADR-0019) and Life ops categories, shown as `House · Life ops`.
- **Time**, one of:
  - minutes: `40`, `1:20`, `1h20`, `90m` → no clock times (never parallel, ADR-0016);
  - from–to: `21:40–22:20`, `21:40-22:20`, `2140 2220`;
  - **chained** (proposal): an empty Time field shows a ghost start, `22:14–`: the end of the nearest row above that has clock times, else the end of the day's last stored entry (21:34). A minutes-only row does not move it. Then:
    - `→` accepts the ghost and the owner types the end: `→ 22:14`;
    - `-22:14` = from the ghost start to 22:14;
    - `+40` = from the ghost start, 40 minutes → `21:34–22:14`.
      So a chain of from–to rows costs the end time or the minutes per row, nothing else.
  - a range across midnight (`23:40–00:20`) is split at midnight (ADR-0016): one row, the fact `splits at midnight · 20 min on Wed, 20 min on Thu`.

## Keys

| Key          | Does                                                                 |
| ------------ | -------------------------------------------------------------------- |
| ⌘L           | opens the sheet from Time (View ▸ Add Time…)                         |
| Tab / ⇧Tab   | next / previous field; Tab in the last field goes to a new row       |
| ↩            | in Time: a new row below; in the completion list: accept             |
| ↑ ↓          | the completion list; otherwise the same field in the row above/below |
| →            | in an empty Time field: accept the ghost start                       |
| ⌘⌫           | delete the row                                                       |
| ⌘[ ⌘]        | previous / next day for the whole list                               |
| ⌘E           | the whole day's entries                                              |
| ⌘↩           | Confirm                                                              |
| Esc          | closes the completion list; else closes the sheet, keeping the draft |
| ⌘Z (on Time) | undoes the last confirmation (Edit ▸ Undo Add Time)                  |

## States

1. **Typing** (`AddTime`): the strip ends at 21:34 with a gap 19:45–20:10 before it; five rows: 🧘 Core practice `21:34–22:14` chained, Woodwork `25` Not mapped, Paper reading `19:30–20:00` overlapping Food, Dishes `15` (House · Life ops), and `Ital` being typed with the completion list open (`Italian` from the phone app; `Italian podcast`, `Italian grammar` typed before).
2. **Refused** (`AddTime-Refused`): ⌘↩ with `Italian podcast` and no time. The footer says `Nothing stored — 1 row needs minutes.`, the row says why, focus goes to that field. Nothing is stored.
3. **Stored** (`AddTime-Stored`): after Confirm the sheet closes; Time's Wed 3 column shows the new hours at once (changed cells on `selBg` for 3 s: 🧘 2:10, 🇮🇹 0:25, 🤖 5:40, House 0:15, Not mapped 0:25, Tracked 23:54, By the clock 22:04, In parallel 0:45, Intervals 17), and a status: `✓ Stored 5 entries for Wed 3 Feb · 2 h 15 min  Undo ⌘Z` (8 s, or until the next action; ⌘Z keeps working from Edit ▸ Undo Add Time after it fades).

## Confirm, undo, refusals

- **Confirm (⌘↩)** checks every row first; if any is refused, **nothing** is stored and the sheet stays open with each reason next to its row. Otherwise it stores the whole list as **one** `LogTime` command (source `manual`, ADR-0016), one undo group, and closes.
- **Undo (⌘Z)** removes exactly the entries that confirmation stored; nothing else, and no stored phone entry.
- **Twice:** the list carries a confirmation id; a repeated ⌘↩ on an unchanged list (a double press, or the same draft after a failure that did store) stores nothing twice.
- **A failed store** (the database refused): the sheet stays, the footer says `Couldn’t store the list — nothing was stored. ⌘↩ tries again.`
- **Refusals** (each is a fact about a row):

| Row              | EN                                                                                  | RU                                                                                  |
| ---------------- | ----------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| no time          | `This row has no minutes. Type minutes (25) or a time (22:14–22:40).`               | `В этой строке нет минут. Введите минуты (25) или время (22:14–22:40).`             |
| zero             | `This row has 0 minutes.`                                                           | `В этой строке 0 минут.`                                                            |
| unreadable       | `“22:7” isn’t a time. Type 40, 1:20 or 21:40–22:20.`                                | `«22:7» — не время. Введите 40, 1:20 или 21:40–22:20.`                              |
| end before start | `The end, 21:40, is before the start, 22:30.`                                       | `Конец, 21:40, раньше начала, 22:30.`                                               |
| in the future    | `This row ends after now (22:40).`                                                  | `Эта строка заканчивается позже, чем сейчас (22:40).`                               |
| over a day       | `This row is longer than a day.`                                                    | `Эта строка длиннее суток.`                                                         |
| no activity      | `This row has time but no activity.`                                                | `В этой строке есть время, но нет занятия.`                                         |
| unknown line     | `No line or Life ops category is called “guitar”. Choose one, or leave Not mapped.` | `Нет линии или категории быта «guitar». Выберите или оставьте «Без сопоставления».` |

An empty row (no activity, no time) is ignored, not refused.

- **Overlaps are not refused.** A typed from–to that overlaps a stored entry, or another typed row, is shown as overlapping and both count (ADR-0016: in parallel = timed entries in full − by the clock). This is how the owner sees he is about to type an hour twice.

## Data

- Reads the chosen day's entries (`TimeEntry`, every source) for the strip and the tail; the phone import's activity names and their lines; names typed before with their last line.
- Writes `manual` entries: day, optional start and end with the time zone, minutes, subject (line, Life ops category, or none with the activity's name kept as the label), `source: manual`, the confirmation id.
- The draft (rows not confirmed) is kept per day until Confirm, `⌘⌫` of every row, or the next day's first open.
- Wake and bed times are not typed here yet.

## Tone

Facts only. No scores, streaks, "missed", "forgot", "only". A gap is `no entry · 25 min`. An overlap is `both count`. A refusal says what the row lacks and how to type it. Durations in Time's words (`1 h 24 min`); clock times `21:34`; cells `h:mm`.

## SwiftUI

- `.sheet` on the Time window, `.presentationSizing(.fixed)` 720 × ~600; `@FocusState` over (row, field); Confirm `.keyboardShortcut(.return, modifiers: .command)`; Cancel `.keyboardShortcut(.cancelAction)`.
- Rows: `Grid` with fixed column widths; each field a plain `TextField` with `.onKeyPress` for →, ↑↓, ⌘⌫; the completion list an overlay anchored to the field (`anchorPreference`), opening upward when there is no room below (the RU artboard).
- The strip: a `Canvas` (or shapes in a `ZStack`) over the day's minutes; `TimelineView(.everyMinute)` for the now rule.
- Parsing and validation live in Core (one function from the typed text and the ghost start to minutes or a range, or a refusal), so Log by text can fill the same rows later.
- Confirm sends one `LogTime` batch through the `CommandBus`; Time's week table observes the store and redraws the column.

## Narrow window — `AddTime-RU` (1100 × 700, Time's inspector shown)

- The sheet is 700 wide and ends at 651 of 672; nothing scrolls in it with five rows (with more than six the rows scroll, the strip and footer stay).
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
