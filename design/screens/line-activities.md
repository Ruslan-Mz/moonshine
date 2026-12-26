---
title: A line's time by activity
status: draft-2 (accepted; the owner's answers of 2026-12-24 applied)
date: 2026-12-24
slice: U-11, at least two PRs (Core with `names:`, then the block), in `moonshine-dd` after LT4; after U-10, whose Core rule it reuses
changes: "[[line-detail]]: § Layout, item 2 (the two cards and the hours strip) and the card in § My take; the rest stays (§ Changes to `line-detail.md` below)"
artboards:
  [
    mockups/LineDetail-Activities.dc.html,
    mockups/LineDetail-Activities-Chosen.dc.html,
    mockups/LineDetail-Activities-Month.dc.html,
    mockups/LineDetail-Activities-Two.dc.html,
    mockups/LineDetail-Activities-Goal.dc.html,
    mockups/LineDetail-Activities-1920.dc.html,
    mockups/LineDetail-Activities-RU.dc.html,
    mockups/LineDetail-Activities-Stacked.dc.html,
    "+ -Dark variants",
  ]
related: ["[[line-detail]]", "[[time]]", "[[week-2]]", "[[today-wide]]"]
---

# A line's time by activity (draft-2)

**The week's bar, pulled apart.** Every part of it stands on its own line, at one scale with the whole. Read down, a week shows what it was made of. Read across, an activity shows how it moves.

An orchestra's sheet music is written this way: the harmony down, one instrument across, its name at the start of its line. A rest needs no explanation, and neither does an instrument that comes in late.

For that the page gets one axis. Rhythm, Progress and Hours become three rows over the same eight weeks, and Hours opens into its activities, as a line does in Time.

Every name and number on the artboards is invented (`demo-data.md` § A line's time by activity). `-Two` and `-Goal` show Demo's own 🤖 AI/ML: the hours and tasks the app will show in Demo; the goal is the artboard's own.

## The five problems

| Problem                     | Answer                                                                                                                                                 |
| --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Composition and movement    | One row an activity, one scale for all of them and the total. No legend: the name stands in the row                                                    |
| Small parts                 | They are small: a low mark on a low row, the name and the sum in `secondary`. Nothing is hidden up to eight activities; choosing one shows its numbers |
| A part that begins or stops | Its row has no marks there, and one quiet date says it: `from 2 Apr`, `last 31 Mar`                                                                    |
| Where it stands             | In place of the two cards. The block is 227 pt high where the cards are 281; eight activities add 246, two add 88. ⌥← closes them                      |
| The keyboard                | A cell moves with the arrows, as in Time; ⌘+ and ⌘− change the period; ↵ opens the cell's week in Time                                                 |

## Rows, not a stack

`LineDetail-Activities-Stacked` shows both for the same hours, in the same height.

|                              | Stacked                                                                 | Rows, each at its own scale                   | **Rows, one scale (taken)**                        |
| ---------------------------- | ----------------------------------------------------------------------- | --------------------------------------------- | -------------------------------------------------- |
| what a week was made of      | thickness of layers                                                     | not shown: every row is as tall as the others | heights that compare and add up                    |
| how one part moves           | only the lowest layer; the others ride on it                            | shown                                         | shown                                              |
| whose it is                  | a legend: a part that came or went has no place for its name at one end | the name in the row                           | the name in the row                                |
| fills for eight parts        | eight                                                                   | one                                           | one                                                |
| five parts with 10 % of time | slivers between the big ones                                            | as loud as the main ones                      | five low rows                                      |
| a part begins or stops       | everything above it moves                                               | its row begins or stops                       | its row begins or stops                            |
| height, eight activities     | one chart                                                               | eight equal rows                              | 246 pt: a row is as tall as its highest week needs |

What the choice costs: a part of ten minutes a week is a mark of 2 pt, and its ups and downs don't show. Choosing it puts its numbers over its marks.

## Layout

The main column, top to bottom: the header as now, **the weeks**, Ahead, Projects, Next actions. The inspector stays as it is.

**The period's line:** `Month | 8 weeks | Quarter` · `8 Mar – 2 May · so far` · `‹ ›` at the end. It rules the rows below it and nothing else on the page, so it stands with them and not in the toolbar.

**The rows,** on one table: heads 21 (`W10` … `W17`, and `8 weeks` over the sums), a hairline under every row, marks standing on it.

| Row             | Name, and its second line           | Marks                                 | Numbers over the marks | Sum           |
| --------------- | ----------------------------------- | ------------------------------------- | ---------------------- | ------------- |
| **Rhythm**      | `Rhythm` · `sessions · avg 1.9`     | `rhythm`, 12 pt a session, 34 at most | always                 | `14`          |
| **Progress**    | `Progress` · `tasks done · avg 2.0` | `progress`, 12 pt a task, 34 at most  | always                 | `16`          |
| **Hours**       | `Hours` · `budget 8 h`, or `logged` | `hoursMark`, 56 for the scale's top   | always, `7:50`         | `62 h 5 min`  |
| **an activity** | the name, 14 pt further in          | `hoursMark`, on Hours' scale          | when chosen            | `21 h 30 min` |

- **One scale** for Hours and its activities, from zero. Its top is the larger of the highest column and the budget. A mark is never lower than 2 pt.
- **A row is as tall as it needs:** an activity takes its highest mark + 16, at least 21. Together they are about as tall as the stack they come from.
- **Names, sums and marks stand on one hairline.** Marks are at most 28 wide.
- **The running week** stands on `track` through all the rows, once. No dashed outlines, no paler marks: on eleven rows they would be the loudest thing. `so far` is in the period's line.
- **A row appears when the line has something for it:** Rhythm with a repeating task or a session in the period, Progress with a one-off task, open or done in the period, Hours with a logged minute. 🤖 AI/ML has no repeating tasks and so no Rhythm row.

### Activities

- **What a part is,** and that the parts add up to the line's hours, is U-10's rule (`time.md` § Decided for X5, item 11): one name whatever its source, the counted side of each day, `Unnamed` last. The order is the period's own: most minutes first, then by name.
- **The chevron** before `Hours` shows from two activities on and works as in Time. Open at first; the app remembers one state for all lines.
- **The first nine tenths of the time** stand in `text`, the rest in `secondary`.
- **A part that begins** in the period says `from 2 Apr` before its first mark, when that is its first day ever, 14 days or more after the period's start, and the line had hours before. **A part last seen** 14 days ago or more says `last 31 Mar` after its last mark. The 14 days are the quiet line's. Both only where there is room, never for `Unnamed`. They are dates, not states: no "new", no "stopped".
- **More than eight:** the seven largest and one row, `6 more`, with their sum and their marks, so the rows still add up. It opens in place.

### The owner's own numbers

The budget is a short mark at the start of its row, at its height, like a mark on a ruler; its words stand under the name. It is not a line across the marks: a line makes every week stand above or below it. It is at the start, not at the end: at the end it would stand beside the running week, which is always unfinished.

A soft goal of an activity uses the same mark and the same place (§ Room for what comes).

## Choosing

A cell is chosen, as in Time: a row, and a week, a day or the sum.

- **An activity:** its row takes `selection`, its numbers stand over its marks, and in Hours each week's bar shows its share from the ground up. The rest of the week steps back to `loadSegment`, with a 1 pt gap between them. This is where the two questions meet: how much of the week it was, and how that moved.
- **A week or a day:** its head and its number are semibold, its mark gets the 1.5 pt accent ring of a chosen row in the day rail.
- A click chooses the cell under it, whether it holds a mark or not; on a name or a sum, the sum. Esc or a click beside the rows lets go. The choice stays when the period changes; an activity without time in the new period leaves it on Hours.

No colour tells one part from another, chosen or not.

## Periods

|                    | Month                                                     | **8 weeks** (at first)                                                                  | Quarter                                                         |
| ------------------ | --------------------------------------------------------- | --------------------------------------------------------------------------------------- | --------------------------------------------------------------- |
| a column           | a day; the weeks stand 6 pt apart (4 in a narrow window)  | a week                                                                                  | a week; the first and the last hold only the quarter's days     |
| heads              | the days of each week, `5–11`; a chosen day, `Thu 22 Apr` | `W10`                                                                                   | `Apr` `May` `Jun` over their first week; a chosen week, `W16`   |
| numbers            | one a week, in one line at the top of the row             | one a week, over the mark                                                               | over the mark from 30 pt a column on, else the chosen one alone |
| the running column | today                                                     | this week                                                                               | this week                                                       |
| over the sums      | `April`                                                   | `8 weeks`                                                                               | `Q2`                                                            |
| `avg`              | —                                                         | the whole weeks of the period, as Lines' `Avg / week` (owner, 2026-12-25; `lines-2.md`) | —                                                               |
| the budget's mark  | — (it is a week's)                                        | yes                                                                                     | yes                                                             |
| ⌘← ⌘→              | a month                                                   | four weeks, so half of the window stays                                                 | a quarter                                                       |

- The columns share one width in all three, so names and sums don't move when the period changes.
- The scale is the period's own: a day's marks are read against the highest day.
- Back as far as the app reads (`time.md`, item 4), forward to now. The period is kept for the window, so the next line opens on the same one; the place in time goes back to now.

## Keys

| Key               | Does                                                                                                                                                      |
| ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| ⌘+ ⌘−             | a shorter, a longer period: Quarter, 8 weeks, Month. The same keys as the scale of Time's Day; ⌘= works too                                               |
| ⌘← ⌘→             | earlier, later                                                                                                                                            |
| ↑ ↓               | rows, activities included; the first arrow chooses the sum of Hours                                                                                       |
| ← →               | ← from the sum to the newest week and on into the past, → the other way                                                                                   |
| ⌥→ ⌥←             | open and close the activities, as in Time; ⌥← on an activity closes them and chooses Hours; ⌥→ on `6 more` opens the rest                                 |
| ↵, a double click | Hours or an activity: its week in Time, the line's row open and the same cell chosen; from the sum, the newest week. Rhythm or Progress: the week in Week |
| Esc               | lets go                                                                                                                                                   |
| ⌘↵ · ⌘[ · ⌃⌘I     | as now                                                                                                                                                    |

- On opening, the rows have the focus and nothing is chosen.
- ⌘+ and ⌘− are chosen by their characters, whatever key gives them.
- ⌘4 comes back from Time to the line, with its period and its choice.

## Widths

Of the main column without its padding. The narrowest page needs 512, as now.

| Content | For example (sidebar 200, inspector 360) | Names | A week | Sum |
| ------- | ---------------------------------------- | ----- | ------ | --- |
| 472     | the least                                | 142   | 30     | 86  |
| 500     | window 1100                              | 146   | 33     | 86  |
| 640     | window 1240                              | 144   | 49     | 96  |
| 804     | window 1404 and wider                    | 204   | 62     | 96  |

- **Past 804 the rows gain nothing,** and Projects and Next actions are no wider than they are.
- **From 1216 Ahead stands beside the rows** instead of under them: a full-screen window of 1920, or 1512 with the inspector hidden. The whole page of the sample line then fits 1920 × 1080.
- Under 34 pt a column, a row that holds a week of ten hours or more writes whole hours, `18 h`; the chosen cell and the tooltip say `18:12`.

## States

- **Fewer than two activities in the period:** no chevron, no rows; Hours alone.
- **No logged minute in this period, some in others:** Hours stays and says `no logged time` in place of its marks, so the page doesn't jump while stepping.
- **Never a logged minute:** no Hours row, as now.
- **Before the first day with hours:** those columns say `no data` on `track`, as in the year review. Never an empty week that looks like a zero.
- **Hours can't be read:** the other rows stay; the status bar says why, as now.
- **A paused line** has the same rows.
- **An activity with a long name:** cut at the tail, whole in its tooltip.
- **January, after the change of source:** a workbook label that `excel-mapping.yaml`'s `names:` maps to the phone's name joins that name's row; one it does not map stays a row of its own, `last 31 Dec`, beside the phone's `from 1 Jan` (the owner's answer 1).

## What the owner loses

- **The two big numbers** of the running week, the largest text on the page after the name. They are the smallest on a Monday.
- **The dashed average line and the dotted budget line.** The average is a number under the name, the budget a mark at the start of its row.
- **Tall bars:** sessions and tasks go from 64–96 pt to 34 at most, with their numbers always over them.
- **`Mon–Thu`,** the days of the running week; `so far` says enough.
- The cards' frames, and the colour squares that served as their legend.

What he gets for it: sessions, tasks and hours of one week under each other, a month and a quarter of all three, and a page that is 54 pt shorter for a line without activities.

## Room for what comes

- **A soft goal** (`LineDetail-Activities-Goal`): a second line under the activity's name with the owner's words, `about 45 min a day`, and the mark at the start of its row. Beside `-Two` nothing else moves: the row grows from 29 to 36 and no mark changes. A daily goal stands at its day's height in Month and at seven of them in the weeks. It has no colour, no "reached", and nothing in VoiceOver but its words. Where it is written is not decided here.
- **My take** (draft-4): a fourth row of marks under the same heads, in place of the third card.
- **A practice line** keeps its own card in place of Rhythm and Progress (`line-detail.md` § Draft-5).

## Copy

All strings, English and Russian: `copy.md` § A line's time by activity. Chosen on purpose:

- **`from 2 Apr`** and **`last 31 Mar`,** not "new" and "stopped": the app knows dates, not intentions.
- **`6 more`,** not "other": they are activities as the others are.
- No share in per cent. The heights show it, and a number would read as a mark for the week.

## SwiftUI

- **Plain shapes, not Swift Charts,** as `MetricCard` and `Sparkline` are now. The geometry is the message here: one scale through all the rows, marks on the table's hairlines, rows as tall as they need. Charts would be eleven plots with their axes switched off, to be kept in line by hand.
- One `Shape` draws all the marks of a row (`WeekMarks(values:scale:columns:)`), so a month is ten shapes and not three hundred views. The tooltips stay on transparent columns, as `weekHints` does.
- `LineWeeks` (the block) takes `LineWeeksScreen` (values only) and `LineWeeksWidths(available:)`, a pure function whose test is the table of § Widths.
- The rows are one focusable view with a chosen `LineWeeksCell(row:column:)`, with the moves of `TimeTableRow`; its last column is the sum, as Time's is the week.
- The period steps through the View menu's `Previous` and `Next`, with a stepper of its own beside `weekStepper`; `Shorter Period` ⌘+ and `Longer Period` ⌘− are new there.
- ↵ into Time sets the week, adds the line to `time.openRows` and chooses the cell. The path to the line has to outlive the switch, so it moves from `LinesView` up to the window's state.
- `MetricCard` and `ChartRuleLabel` have no other user and go.

## What it needs from Core

1. **A line over any columns of days:** sessions, tasks done, minutes and days with minutes, for a month's days, eight weeks or a quarter's weeks. Today `lineDetail` gives eight weeks.
2. **Its parts over the same columns:** `TimeWeek.parts(columns:entries:ledger:matching:)` of U-10 as it is, with one ledger over the period.
3. **For each part** its first and last day among the entries the app reads, on the counted side; and the line's first day with hours.
4. The first day with any hours, for `no data`.
5. `excel-mapping.yaml`'s optional `names:` (the owner's answer 1): a workbook label read under another name, so its parts join that name's, in Time and here.

Two sources stay as they are: each day counts one side, for the line and for its parts alike.

## Acceptance

- [ ] In every column and in the sum, the activities add up to Hours, to the minute, over 1 January too.
- [ ] One scale: marks of the same minutes are equally high in every row of Hours. A mark is never lower than 2 pt.
- [ ] The names, the sums and the columns stand still when the period changes and when a cell is chosen; no row changes its height by being chosen.
- [ ] A chosen activity shows its numbers in its row and its share in Hours; the two always agree.
- [ ] A line with one activity, or none, has no chevron. With nine activities there are eight rows, the last `2 more`.
- [ ] No part has a colour, a legend, a per cent, an arrow, "new" or "stopped"; the budget and a soft goal change no mark.
- [ ] In greyscale, in Dark and in the three kinds of colour blindness, everything on the page still reads (checked on the artboards, below).
- [ ] The running week has `track` through all the rows and `so far` once.
- [ ] Everything works without the pointer, on Dvorak and with the Russian layout on. ↵ on an activity's week opens Time on that week, that row and that cell; ⌘4 comes back to it.
- [ ] VoiceOver reads a row as one sentence with its name, its sum and the running week, and steps through its weeks; a row offers its weeks as an audio graph.
- [ ] No title and no number is cut at 1100 × 700 in Russian; the sample line's eight activities are seen there without scrolling.

**Checked on the artboards:** the sums counted again from the drawn marks and from the written numbers, not from the data that drew them; greyscale and three simulated kinds of colour blindness; 472 to 1284 pt of content; sixteen activities, a quarter of fourteen weeks, a line with two hours in eight weeks. `workSegment` on the white window is 2.7:1, less than the 3:1 asked of a graphic that stands alone. **The marks of the hours take `#7F93B9` in light** (3.1:1; owner, 2026-12-24), a token of their own, `hoursMark` (owner, 2026-12-25), so `workSegment` and its label text stay as they are, which the slice checks. The artboards still paint the hours in `workSegment`; `hoursMark` is what gets built, and they are not repainted.

## Changes to `line-detail.md`

| There                                                      | Now                                                                            |
| ---------------------------------------------------------- | ------------------------------------------------------------------------------ |
| two `MetricCard`s side by side, W33–W40                    | the rows of § Layout, over a month, eight weeks or a quarter                   |
| "the big number's context is `this week so far · Mon–Thu`" | goes; the running week's number stands over its mark                           |
| the hours strip in the Progress card, with its caption     | the row Hours                                                                  |
| "a dotted rule marks the budget, labelled `budget 6 h`"    | a mark at the start of the row, the words under the name                       |
| a week's tooltip `6 h 40 min · 5 days · 1 task`            | each row's own: `W16 · 6 h 25 min · 5 days`; tasks have their row              |
| "Two separate charts; the average is a dashed rule"        | two separate rows; the average is a number under the name                      |
| the current week paler, with a dashed outline              | `track` behind its column                                                      |
| § My take, "Three metric cards"                            | its marks are a fourth row under the same heads                                |
| "The keyboard path to those rows … moves to S5 polish"     | stays so for Projects, Next actions and the completions; the weeks have theirs |

§ Ahead, the inspector, § Calendar and § Data's other parts stay as they are.

## The owner's answers (2026-12-24)

1. **One activity, two names: yes, but on the workbook's side,** not `as:` in `atimelogger-mapping.yaml`. The phone's names live on, in the phone, in what is typed and in completion; the workbook ends on 31 December. One phone name also stands for several workbook rows, which one `as:` could not join. So `excel-mapping.yaml` gets an optional top-level `names:`, a workbook item's label to the name it is shown under, for example `names: { "Reading, papers": "Paper reading", "Reading, notes": "Paper reading" }` (invented). It changes only how parts are named and joined, in Time and in Line detail: nothing stored, no line, no import. It comes with U-11's Core; until then nothing is lost, since the stored rows keep their labels.
2. **The two cards become rows:** yes.
3. **The budget as a mark at the start of its row:** yes.
4. **Quarter from the start:** yes.
5. **Activities open at first, one state for all lines:** yes.

Also: the marks of the hours are at least 3:1 on the window in light, with `#7F93B9` (§ Acceptance), the token `hoursMark` (owner, 2026-12-25: a token of its own; `workSegment` stays as it is), and `copy.md`'s passage on Time cells takes this round's wording over Week's.
