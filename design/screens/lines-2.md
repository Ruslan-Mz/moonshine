---
title: Lines, with the hours in it
status: draft-2
date: 2026-12-25
slice: "L-1 the account above today's table, then L-2 the rows, then L-3 the rail and the quarter; BH keeps the budgets of the past; L-1b, the small slice after L-1 and BH, shows `sleep_h_day` and adds it to rule 8's lists (owner, 2026-12-25)"
replaces: "[[lines]]: § Layout, § SwiftUI, § Acceptance and § Draft-5's columns (§ What happens to `lines.md` below)"
artboards:
  [
    mockups/Lines2.dc.html,
    mockups/Lines2-1100.dc.html,
    mockups/Lines2-1100-RU.dc.html,
    mockups/Lines2-1920.dc.html,
    mockups/Lines2-January.dc.html,
    mockups/Lines2-FirstDays.dc.html,
    mockups/Lines2-Quarter.dc.html,
    mockups/Lines2-Scales.dc.html,
    "+ -Dark variants",
  ]
related:
  [
    "[[lines]]",
    "[[line-activities]]",
    "[[week-2]]",
    "[[time]]",
    "[[year-review]]",
  ]
---

# Lines, with the hours in it (draft-2)

Draft-2 (2026-12-25) carries the owner's answers to draft-1's five questions (§ Decisions).

**Lines answers: is my time going where I decided it should go, and is the plan itself possible?** Time answers where the hours of one week went. Line detail answers what one line is made of.

Two questions, so two scales. In the table every line is measured by its own number: the budget is one plumb line through all the rows, and the average week hangs left of it or right. Above the table the week is measured in hours, 168 of them, with the plan laid over it like a ruler over a piece of cloth.

**What he decided is a mark on a ruler. What happened is a body.** Budgets are ticks and thin lines, hours are filled. Nothing fills up towards a budget, so nothing can look unfinished.

Every name and number on the artboards is invented (`demo-data.md` § Lines, with the hours in it).

## The seven problems

| Problem                      | Answer                                                                                                                                                                                                                                                                                   |
| ---------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Budget beside fact           | The average week on the line's own ruler, both numbers, then eight weeks as marks. The budgets stand under each other, so a line far from its own falls out of one straight line, whether it has half an hour a week or most of a working week. The running week is a mark, not a number |
| The sum                      | One band above the table, `The week`: the plan (sleep, budgets, what is left) over the average week (sleep, lines, everything else), one scale in hours. A plan for more than 168 h runs past the end of the week                                                                        |
| Lines without hours or tasks | A line is drawn by what it lives by: hours, else sessions and tasks, else the date it was last seen (§ Rows without hours, or without a budget)                                                                                                                                          |
| What leaves                  | State, Last activity, Next actions, Estimated this week, the block under the name, and sessions and tasks where a line has hours (§ What leaves)                                                                                                                                         |
| Period                       | `8 weeks` and `Quarter`. No month                                                                                                                                                                                                                                                        |
| Sorting                      | None: the vault's order, always                                                                                                                                                                                                                                                          |
| Later                        | A place for each, none drawn (§ Room for what comes)                                                                                                                                                                                                                                     |

## One scale, or several

`Lines2-Scales` shows four ways for the same fifteen lines.

|                                         | One scale in hours              | One scale in octaves                          | The difference in numbers | **A ruler for every line (taken)**                   |
| --------------------------------------- | ------------------------------- | --------------------------------------------- | ------------------------- | ---------------------------------------------------- |
| half an hour and 28 h on one page       | half an hour is four points     | both fit                                      | both fit                  | both fit                                             |
| what is far from its budget is found by | comparing two ends in every row | the length of a gap, somewhere in the row     | reading fifteen numbers   | what falls out of one straight line                  |
| to learn first                          | nothing                         | an axis on which each step is twice the hours | nothing                   | nothing: `0` and `budget` stand over it              |
| reads as a verdict                      | a bar that is not full          | no                                            | a column of minus signs   | no: a mark to the left or to the right, both alike   |
| what it hides                           | the small lines                 | hours                                         | how large a share it is   | hours: 🤖 AI/ML hangs near its line, 5 h 50 min away |

The eye is far better at finding a break in a straight line than at comparing lengths in twenty rows; that is all a plumb line is for. A length on this ruler is a share, and the ruler never says so: there is no per cent, no end to reach, and it runs on past the budget. What it hides, the numbers beside it and the band above say in hours.

Time and the two reviews keep their rule: Hours and Budget side by side, and nothing joins them. Lines is the one screen that asks how they stand to each other, so here a drawing may set one against the other.

## Layout

Toolbar: `Lines`, subtitle `8 March – 2 May 2027 · so far`, `8 weeks | Quarter`, `‹ ›`, Refresh, Settings, and the button that hides Outside the lines (⌃⌘I). The counts of the old subtitle go: the tiers show them.

Under it, as in Week: a band over the full width, then a list with a rail beside it.

### 1. The week

96 pt high, 110 where the rail is not shown; on `band`. It never scrolls.

- **`Plan`,** a line with ticks: `Sleep 52 h · as slept`, `Budgets 90 h 45 min`, and dotted to the end of the week `Left for everything else 25 h 15 min`. Under the line hang its graduations, a short one for every budget, a longer one at the end of a tier. Under the word `Plan`: `Budget note`, which opens it in Obsidian.
- **`Average`,** the body of the week under it: `Sleep 52 h`, `Lines 73 h 25 min` with a piece for every line, `Everything else 42 h 35 min`. Sleep and everything else in `loadSegment`, the lines in `hoursMark`, a wider gap between tiers, paused lines last, what was not logged hatched. Under the word `Average`: the weeks it is made of.
- **`168 h`:** the end of the week is a wall through both. A plan that asks for more goes through it, and the words at its end change to `More than a week has 9 h 45 min` (`Lines2-January`).
- The two right-hand numbers stand over each other. They are the answer: the plan leaves 25 h 15 min for what takes 42 h 35 min. A plan can be under 168 h and still not be possible, and no word on the page says so.
- **The chosen line** shows its piece in `accent` in both. This is where every line stands on one scale, and where 🤖 AI/ML's distance is the longest.
- Where the rail is not shown, a second line names the parts of everything else: `Life ops 29 h 55 min · Drift 4 h 50 min · not mapped 45 min · not tracked 7 h 5 min`. In the app that part is `Leaks` (§ Outside the lines).

**Sleep in the plan** is his own number: `sleep_h_day` in the budget note's front matter, beside `active_lines`, seven of them a week. Until the note has it, it is what he slept in the same weeks, and the page says so (`as slept`; owner, 2026-12-25). It is a number of hours the owner set himself, so rule 8's lists (`CLAUDE.md` rule 8, `principles.md` rule 6, the vault contract's § 1 Rules) gain it with L-1b, the slice that shows it (owner, 2026-12-25); until then they do not name it.

### 2. The lines

Rows 28 high, heads 24, a hairline under each. The sample's 22 lines fit 1440 × 900 without scrolling, with `Not in focus` folded.

| Column       | Content                                                                                                                                                                                                                        |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| the line     | emoji and name; after it, 11 `tertiary`, the floor as he wrote it: `floor 20 min/day`                                                                                                                                          |
| its ruler    | `0` at the left end, the budget in the middle, twice the budget at the right end. The budget is a tick 2 × 12, the average a mark of 8, a thin line between them. Beyond twice: the mark at the end and a gap in the thin line |
| `Avg / week` | `h:mm`, `text`                                                                                                                                                                                                                 |
| `Budget`     | `h:mm` a week, `secondary`                                                                                                                                                                                                     |
| the weeks    | eight marks on the row's hairline, 20 wide, measured by the budget: its height is 12.5 in every row, marked by the short tick of Line detail at the start. 24 at most; above that a cut under the top                          |

- **Tiers** as group rows with their sums in the same two columns: `Foundation 16:20 20:00`. `Not in focus — on purpose (2)` is folded and shows its hours when it has any.
- **The plumb line** runs through all the rows in `separator`, so the ticks read as one line.
- **The running week** stands on `track` through all the rows. It has a mark and no number: Week has the number. It never enters an average.
- No swatch and no legend in the rows; one line of legend at the foot of the rail, or under the list where there is no rail.

### 3. Outside the lines

What the 168 h are besides lines, on `rail`: `Sleep`, the Life ops categories in Time's order, among them `Leaks` / «Утечки» (`lifeops/leaks`), time he did not mean to spend, one of the defaults in both mapping files since LT2c-5 (#126); `Drift` on the artboards is an invented name for that row (owner, 2026-12-25); then his own ones in his words, `Uncategorised`, `Not mapped`, `Not tracked`. The head carries the sum: 94:35 here and 73:25 there make 168:00. A category without time in the period has no row.

- **1440:** 300 wide, names and averages.
- **From 1560 pt of detail (1920):** 640 wide, with the same eight weeks beside it. This is what the width is for: what grew in the weeks in which the lines got less. The table itself gains nothing past 1160.
- **In a narrower window,** and when it is hidden: one more folded group at the end of the list, with the same rows.
- **`Not mapped since 1 Jan`** with up to five names and their hours, and `Show in Time` (from FS-5 on `Ask About Them`: the question of `first-setup.md` § Names in a time log): names first seen in the last 14 days that stand on no line and in no category. A line can look emptier than it was only because the phone calls something by a new name. It goes when they are mapped.

At its foot: the legend, `Avg / week: W10–W16, the whole weeks`, the sources by the year review's rule (`hours from the workbook and aTimeLogger`), `Hours by day: Time ⌘6`.

## The two numbers of a line

**The budget as a week:**

| In the budget note                    | `Budget` | After the name     |
| ------------------------------------- | -------- | ------------------ |
| `budget_h_week`                       | `8:00`   |                    |
| `budget_h_week` and a floor, any tier | `5:00`   | `floor 20 min/day` |
| a floor alone, any tier               | `14:00`  | `floor 2 h/day`    |
| `budget_h_week: 0`                    | `0:00`   |                    |
| neither                               | empty    |                    |

`budget_h_week` stands wherever the note gives one, also on a foundation line; seven floors only where there is none. The floor's words stand after the name in both cases (owner, 2026-12-25). A nested line has no budget of its own in the plan: its time is its parent's. A floor is a day's number and stands here as seven of them, because this page counts in weeks. Whether each day holds it is a question for Today and Time. The plan is the sum of this column; a paused line is never in it.

**The average week** is the hours of the shown whole weeks, minutes × 7 ÷ their days, as in the reviews (`PeriodHours.perWeek`). Every line is divided by the same days, also one that began in the middle: only then does the column add up to the band. Why 🌱 hangs far to the left its own weeks say: `from 5 Apr`, and the last two are above its budget.

## Rows without hours, or without a budget

| The line has                              | Ruler         | `Avg / week`   | `Budget`  | The weeks                                                    | Drawn |
| ----------------------------------------- | ------------- | -------------- | --------- | ------------------------------------------------------------ | ----- |
| hours and a budget                        | tick and mark | `4:15`         | `5:00`    | hours, by the budget                                         | 🎻    |
| hours, no budget, or a budget of 0        | —             | `0:35`         | —, `0:00` | hours; the highest week is 18 pt, no tick                    | 🧾    |
| a budget, no hours, but sessions or tasks | tick          | `0.9 sessions` | `1:00`    | sessions left in `rhythm`, tasks right in `progress`, as now | 🏛️    |
| neither, but sessions or tasks            | —             | `5.0 sessions` | —         | the same                                                     | 🇯🇵 🐝 |
| hours, and never a task                   | as the first  | `0:20`         | `0:30`    | hours. Nothing points at the lack                            | 🎹    |
| nothing in the period                     | tick, if any  | —              | `0:30`    | `last activity 14 Feb`                                       | 🌿    |

- `—` in this table is an empty cell. On the page an empty cell is the only "nothing".
- **A paused line** is greyed as now, with its hours and weeks if it has any, and has no ruler: its number rests too.
- **Dates,** as in Line detail: `last 17 Mar` after the last mark when nothing happened on the line for 14 days, neither hours nor a task; `from 5 Apr` before the first one when the line's hours begin two weeks or more after the period does and it had none in the eight weeks before. Not on foundation lines, and not in a past window. No moon, no count of days.
- Sessions and tasks are never added to each other or to hours. When a line has both and no hours, both are drawn and the number is that of its sessions.
- `not in the budget note` stands where the floor's words stand.

## What leaves

| Now                              | What it was for            | From now on                                                                                                                                                 |
| -------------------------------- | -------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| State                            | which tier                 | the group's head says it once                                                                                                                               |
| Last 8 weeks, sessions and tasks | does the line move         | hours are drawn instead. Sessions and tasks stay where a line has no hours; for all lines at once they stand in Week's By line, week by week in Line detail |
| Last activity                    | how long has it been quiet | the empty weeks show it; a date only after 14 days                                                                                                          |
| Next actions                     | is there something to do   | Week's `No plan`, Line detail                                                                                                                               |
| Estimated this week              | does the week hold it      | Week, on its days                                                                                                                                           |
| the block under the name         | what kind of line          | Line detail's header; it made every row 18 pt higher                                                                                                        |
| the legend row                   | which colour is what       | one line at the foot of the rail                                                                                                                            |

None of them answers one of the two questions.

**Why the weeks stay, though Line detail has them too.** An average can't say that 📐 went from 5:00 down to 1:15, or that 🌱 came from nothing to 2:20 and is above its budget now. They also say when a line was last seen and how the running week goes, so they do the work of three columns that leave. In Line detail the same marks stand taller and with their numbers: ↵ opens the row and does not change the subject.

## Period

`8 weeks | Quarter`, the control, the keys and the steps of Line detail.

- **Eight weeks** say how it goes now.
- **A quarter** is what a budget is set for. Two unusual weeks, such as the last ones of December, are a quarter of eight weeks and about a sixth of thirteen. It opens on the running quarter, and while that has no whole week yet on the one that has just ended: in the first days of January that is the one he sets the budgets by. The rows are the same with fourteen columns, headed `Jan` `Feb` `Mar`, the first and the last holding only the quarter's days (`Lines2-Quarter`); the averages equal the quarterly review's.
- **No month:** four weeks are half of what stands there already, and days belong to Line detail.
- The period goes along with ↵ into Line detail. `Month`, chosen there, stays there.
- ⌘← ⌘→ step by four weeks, or by a quarter, as far back as the app reads. A past window has no running week: no `track`, no `so far`, no dates in the rows. Its ticks and its plan are the budgets of its time, kept from now on (slice BH: each line's budget, floor and state, and `sleep_h_day`, a new record with its day when a read finds a change). A window before the first record shows today's numbers and says so (owner, 2026-12-25).

## No sorting

Recommended: none, not even as an option. A line's place is how he finds it, and it was decided in the vault. Sorted by distance the page would be a table of places, with a last one; and it would shuffle every Monday. What sorting is for, finding what is far, the plumb line does without moving anything.

## Keys

| Key               | Does                                                                                              |
| ----------------- | ------------------------------------------------------------------------------------------------- |
| ⌘4                | Lines, as now                                                                                     |
| ↑ ↓               | the lines and the folded groups. On opening the rows have the focus and nothing is chosen         |
| ↵, a double click | Line detail, on the same period; ⌘[ comes back to the line. On a folded group: opens or closes it |
| ⌘↵                | the budget note in Obsidian                                                                       |
| ⌥→ ⌥←             | open and close a group, as in Time and Line detail                                                |
| ⌘+ ⌘−             | `8 weeks`, `Quarter`; ⌘= works too                                                                |
| ⌘← ⌘→             | earlier, later                                                                                    |
| ⇥                 | from the lines to Outside the lines and back; ↵ there opens the row in Time                       |
| ⌃⌘I               | hides and shows Outside the lines                                                                 |
| ⌘R · Esc          | reads again · lets go                                                                             |

All are characters or named keys, none a position. A click on a piece of the band chooses its line.

## Widths

Of the list without its padding; the least is 780.

| List | For example                           | Names | Ruler | `Avg / week` | `Budget` | A week |
| ---- | ------------------------------------- | ----- | ----- | ------------ | -------- | ------ |
| 832  | window 1100                           | 218   | 164   | 64           | 58       | 34     |
| 856  | window 1440, Outside the lines shown  | 226   | 162   | 66           | 58       | 36     |
| 996  | window 1920, Outside the lines at 640 | 270   | 196   | 72           | 62       | 42     |
| 1160 | window 1440, Outside the lines hidden | 340   | 240   | 72           | 62       | 48     |

- Outside the lines shows from 1180 pt of detail, 300 wide, and from 1560 640 wide.
- What gives way first: the floor's words, then the end of a long name. `as slept` goes when Sleep is too short for it; its tooltip says it.
- The heads and the band stay while the list scrolls. At 1100 × 700 the whole band and fifteen lines show.

## States

- **The first week of January** (`Lines2-January`, Tue 5 January): the workbook ended on 31 December, the phone has five days. The week of 28 December holds both, each day from one of them. The averages still stand on W47–W53; the new budgets are already the ticks. This plan asks for 177 h 45 min.
- **No whole week yet** (`Lines2-FirstDays`): the same five days with nothing before them, as a new user has. No average and no mark on a ruler; the column is headed `1–5 Jan` and the band says `So far`, a body that ends where the hours end. The columns before the first day say `no data before 1 January`, once. The plan needs no past, so it is there from the first minute, only without sleep: `Left for sleep and everything else`. From seven days with data on, up to the last whole week, the average stands on those days. `So far` holds at most seven days, up to the last day with hours, so it never passes the wall by days alone and never shows days without hours at its end (owner, 2026-12-27, PR #129 rounds 1 and 2).
- **No hours at all** (`Setup-Halfway-Lines`): the plan and the ticks stay; the lines are drawn by sessions and tasks, as today. In the place of the average stands the plan's second reading, for a day. `Outside the lines` has nothing to show, so there is no rail. At the foot, beside the legend: `The hours you really give will stand beside these numbers.` with `Where hours come from`.
- **Two things at once:** when more was logged than the clock ran, the body passes the wall by that much, and `in parallel 1 h 20 min` stands after `168 h`.
- **Not tracked** is, day by day, the day less By the clock, and for days without clock times less what was logged; in `So far`, the days so far. A clock past a day's minutes (the autumn hour) is in parallel, not taken from other days (owner, 2026-12-25; PR #129 round 1).
- **Hours can't be read:** the ticks, the budgets and the plan stay; `Stored hours can't be read — totals may be short` stands under the band.
- **No budget note, or no lines in it:** as now.
- **The note has changed:** with the next read the ticks and the plan move, and nothing else does.
- **Sums** are rounded from the minutes, not added from rounded rows; they may differ from the column by a minute.

## What the owner loses

- The sessions and tasks of all lines over eight weeks on one page. Week's By line has them for this week with an average; the weeks themselves are one ↵ away.
- The number of next actions and this week's estimates on this page.
- The words `active`, `quiet for 29 days`, `no activity yet`, and the block.
- Rows of 46 pt, which are easier to hit than 28.

What he gets for it: every line and the whole week on one page at 1440 × 900.

## Room for what comes

- **A practice line** (ADR-0019): a row under its parent with the tree tick, `by entries` where the floor's words stand, its entries in the weeks, its target as the tick at their start. No ruler and no hours: they are its parent's.
- **A quota** (ADR-0020): a block of its own in the rail, `This period`, a row for each with its line's emoji and its chip; a group at the end of the list where there is no rail. The table keeps its columns.
- **A soft goal:** its words after the name, its number in `Budget` with `≈`, a ruler like any other. It is not in the plan: the plan adds up decisions.
- **`My take`:** this week's mark at the end of the row, beside the running week, where the chosen row has its chevron. Its eight weeks are Line detail's fourth row.
- **▶** (the timer): at the end of the name, on the chosen row, in place of the floor's words.
- **Private mode** (`private-mode.md`, `Private-Lines2`): the account, the rail, the ruler and the words of a floor leave, since they are nothing but hours; the table takes the width; weeks with hours are marks of one size.

## SwiftUI

- `VStack(spacing: 0) { WeekAccount; Divider(); HStack(spacing: 0) { LinesList; if showsOutside { Divider(); OutsideLines } } }`, as Week.
- **Not `Table`.** The plumb line and the running week pass through all the rows, and the tiers' sums stand in the columns. `LinesList` is a `ScrollView` with a pinned head over one focusable stack of rows, moved through as `TimeTableRow` is; `LinesWidths(available:)` is a pure function whose test is the table of § Widths.
- `LineRuler` and `WeekMarks` are shapes in the row. `WeekMarks` is Line detail's (`line-activities.md`), with the budget as its unit instead of the highest week.
- `WeekAccount` draws in a `Canvas` from a value `WeekAccount.Parts`, with one accessibility element for the plan and one for the average.
- A row is one accessibility element: name, average, budget, floor, the running week; its weeks as an audio graph, as in Line detail.
- `LinesTableRow.paused` becomes a group like Outside the lines. `LineCell`, `StateLabel`, `LastActivityText` and `Swatch` go from this screen; `Sparkline` stays for lines without hours, half a mark wide each.
- **In this order** (owner, 2026-12-25): the account first, above today's table, since the budgets of the new year are set with it (L-1); then the rows (L-2); then the rail and the quarter (L-3).

## What it needs from Core

1. `PeriodHours` over the period's weeks, as the year review has it over months: rows, tiers, Life ops, Not mapped, `perWeek`, `dataDays`, `sources`. Nothing new.
2. Sessions and tasks of a line over the same weeks: the first need of `line-activities.md`.
3. The budget as a week, and the plan: a pure function of the lines (§ The two numbers of a line).
4. The account of the average week: sleep, each line, Life ops, Not mapped, Not tracked, in parallel, always 168 h together.
5. Names first seen in the last 14 days that stand on no line, with their minutes.
6. A line's first hours in the period and whether it had any in the eight weeks before.
7. `sleep_h_day` from the budget note, optional, beside `active_lines`.
8. The budgets of the past (slice BH): each line's budget, floor and state, and `sleep_h_day`, a record with its day whenever a read finds a change.

## Acceptance

- [ ] `Avg / week` of the lines, Not in focus included, adds up to `Lines` in the band; `Budget` to `Budgets`; lines and Outside the lines to 168:00, a minute of rounding aside.
- [ ] The budget's tick stands at one x and at one height in every row, for 30 min and for 40 h.
- [ ] A line above its budget and one below it differ only in the side: no colour, word, sign, per cent or icon.
- [ ] The app never writes a budget, never suggests one, and never says that a plan is possible or not.
- [ ] A plan over 168 h passes the wall, at the band's scale, and the words name the hours.
- [ ] The running week is on `track`, has no number, and changes no average, no mark on a ruler and nothing in the band.
- [ ] A line without hours and a line without tasks have no `—`, no `0.0` and no hint that something is missing.
- [ ] Before the first day with hours: `no data`, never 0. Two sources of one day are never added.
- [ ] The same line's weeks are the same here and in Line detail, and ↵ keeps the period.
- [ ] The order is the vault's at any time and in any period.
- [ ] All lines of the sample at 1440 × 900 without scrolling; at 1100 × 700 no cut number, in English and in Russian.
- [ ] Everything works without the pointer, on Dvorak and with the Russian layout on; VoiceOver reads the plan and the average as two sentences.

**Checked on the artboards:** every sum counted again from what is written in the pages, not from the data that drew them; every mark's place on its ruler against the two numbers beside it (within a thousandth); greyscale and colour blindness; forty lines, a budget of 100 h and one of 0, a plan of 218 h, long names, all in Russian too. The hours' colour (`#7F93B9`, the owner's decision of 24 December) is 3.1:1 on the window, 2.9:1 on the rail and 2.8:1 over `track`; there the numbers and the hairlines carry it. Not checked in the real app.

## What happens to `lines.md`

It describes what is built until this one is, then its status becomes `replaced by lines-2`. Artboards `Lines*` stay as history.

| In `lines.md`                                  | From now on                                                                              |
| ---------------------------------------------- | ---------------------------------------------------------------------------------------- |
| § Layout, § SwiftUI, § Acceptance              | this note                                                                                |
| § Draft-5, What S4-2 builds: tiers and order   | stay                                                                                     |
| — Budget cell and floor format                 | the format stays; the cell is a week's number, the floor's words stand after the name    |
| — Last activity, Next actions, Estimated       | leave this screen; their rules stay for Today, Week and Line detail                      |
| § Draft-5, Practice lines, Quota chip          | the rules stay; the `This period` column goes, their places are in § Room for what comes |
| § My take                                      | the rules stay; no third track under the weeks                                           |
| "The word 'hours' … only in the Budget column" | goes: hours are what the page shows                                                      |

## Decisions (owner, 2026-12-25)

Draft-1's five questions, answered; accepted, no second round.

1. **Sleep in the plan: the owner's own number,** an optional key `sleep_h_day` in the budget note's front matter, beside `active_lines`. Until it is there, as slept, and the page says so.
2. **Budgets of the past: kept from now on** (slice BH): each line's budget, floor and state, and `sleep_h_day`, a new record when a read finds a change, with its day. A window before the first record shows the numbers of today and says so.
3. **The ninth category exists already:** `lifeops/leaks`, `Leaks` / «Утечки», in both mapping files, with LT2c-5 (#126). It is one of the defaults, not a category of the owner's own. `Drift` on the artboards stays as an invented name; in the app that row is Leaks.
4. **Sessions and tasks leave the rows of lines that have hours:** yes.
5. **One average for a line:** yes, Line detail's follows the whole weeks of its period (`line-activities.md`). Week keeps its four weeks.

Also: a line's budget as a week (§ The two numbers of a line); `hoursMark` is a token of its own and `workSegment` stays as it is (`tokens.md`); the account comes first (§ SwiftUI).
