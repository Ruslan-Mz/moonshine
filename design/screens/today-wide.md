---
title: Today on a wide window
status: draft-2 (accepted; the owner's answers of 2026-12-24 applied)
date: 2026-12-24
slice: T-1 (the list), T-2 (the month's focus in the vault contract and Core), T-3 (the day and the focus as two columns); not planned yet
changes: "[[today]]: § Layout (the list and the rail), § Behaviour, § SwiftUI; its § Data, counts, § Calendar and § Reminders stay (§ Changes to `today.md` below)"
artboards:
  [
    mockups/TodayWide.dc.html,
    mockups/TodayWide-Sunday.dc.html,
    mockups/TodayWide-NoFocus.dc.html,
    mockups/TodayWide-Goal.dc.html,
    mockups/TodayWide-1512.dc.html,
    mockups/TodayWide-1440.dc.html,
    mockups/TodayWide-1100.dc.html,
    mockups/TodayWide-RU.dc.html,
    "+ -Dark variants",
  ]
related: ["[[today]]", "[[day-rail-dense]]", "[[week-2]]", "[[line-detail]]"]
---

# Today on a wide window (draft-2)

**The list says what, the day says when, the focus says what for.** In a wide window they stand side by side, in that order.

**The focus never repeats the list.** A goal that today's list already serves is one line with the number of its tasks. A goal it doesn't serve shows when it last moved and its next step. So the column says something else every day, by itself, and with facts only.

Every name and number on the artboards is invented (`demo-data.md` § Today on a wide window).

## The five problems

| Problem              | Answer                                                                                                                                                                                              |
| -------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| At what width        | 1270 pt right of the sidebar: the first width at which a second column costs no title. Below it the rail stays one, as now (§ Widths)                                                               |
| Hierarchy            | The top three first: the only large type. Then now: the only accent. Then the list, and the focus last. A box means time, so the day's blocks keep theirs and every card and chip loses it          |
| Focus stays alive    | It shows what the list doesn't: the number of tasks where there are some, else the last movement and the next step                                                                                  |
| From focus to action | A chosen goal dims everything in the list and the day that doesn't serve it. A star, not a colour, marks the lines and tasks of the quarter's starred goals                                         |
| Crowded and empty    | 27 open tasks fit 1920 × 1080 without scrolling: a line with one task has no header of its own. On an empty day the list stays empty, and the focus, having less to leave out, shows the next steps |

## What the eye meets

In the morning: the top three, now, the list, and the focus when he looks up. The anchors stand first on the page and are not met first: they are routine, so they are one quiet line, and those that are done fade.

Four means, one meaning each. Nothing else on the screen uses them:

| Means  | Says                 | Where                                                                                                                                                             |
| ------ | -------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| size   | priority             | the main thing he has agreed on, 17 semibold, then one or two at 15 medium (`coach.md`); without one the three titles, 15 semibold; everything else is 13 or less |
| accent | now, and a selection | the now label and its line or dot; the selected task and its goals                                                                                                |
| amber  | a deadline           | the `Due` badge in the list and the due row in the day                                                                                                            |
| a box  | time                 | the day's blocks. No card, chip or frame anywhere else; the badge is amber's                                                                                      |

The focus column fades with distance, as a landscape does: the month and the starred goals in `text`, the quarter's other artifacts in `secondary`, what is paused in `paused`.

Checked by blurring the artboard until nothing can be read (7 pt): under the toolbar the three titles are the darkest text, and apart from the emoji only the deadline and now have colour. In the shipped build the white Quarter focus card and the blue checks of what is done stand out, and Top 3 looks like any other section.

## Widths

Measured right of the sidebar, whatever its width; hiding it (⌃⌘S) counts.

| Right of the sidebar | For example (sidebar 200)                    | List | `Project` column | Day | Focus |
| -------------------- | -------------------------------------------- | ---- | ---------------- | --- | ----- |
| 900                  | window 1100                                  | 600  | no               | 300 | —     |
| 1034                 | window 1234                                  | 734  | from here        | 300 | —     |
| 1240                 | window 1440                                  | 900  | yes              | 340 | —     |
| **1270**             | 1470, full screen on a 13.6-inch MacBook Air | 614  | no               | 320 | 336   |
| 1312                 | 1512, full screen on a 14-inch MacBook Pro   | 614  | no               | 339 | 359   |
| 1454                 | window 1654                                  | 734  | again            | 340 | 380   |
| 1528                 | 1728, full screen on a 16-inch MacBook Pro   | 808  | yes              | 340 | 380   |
| 1720                 | 1920, full screen                            | 884  | yes              | 416 | 420   |

- **The list needs 614** for every title of the sample day: margins 40, checkbox 30, emoji 24, title 340, `Estimate` 84, `When` 96. The `Project` column adds 120 to 270. Past 884 the list gains nothing.
- **Between 1100 and the second column:** first the titles get whole, then `Project` comes (list 734), then the day grows from 300 to 340, where its titles get whole too. What is left over is the list's right margin.
- **The second column** comes at 614 + 320 + 336 = 1270. The `Project` column makes room for it, and comes back at 1454, when there is room for all three. That is the trade this layout is: `Project → Line → Artifact` on each of thirty rows, or what for, said once, in a column.
- **Growing on:** the focus to 420, then the day to 440 (it was the Tracked lane's place, which goes: § Room for what comes). Past 1744 the surplus is the list's right margin.
- The artboards draw the sidebar at the 236 pt of `principles.md`, so everything right of it has 36 pt less than in the app.

## The list

Top to bottom as in `today.md`: Anchors, the column header, Top 3, the lines, From earlier, Life ops, Done today. What changes:

1. **One emoji column.** 24 pt between the checkbox and the title. In a line's section the emoji stands in the header and the name over the titles; elsewhere it stands before its task. All titles start at one edge.
2. **Top 3:** rows of 46. The title 15 semibold; under it, 12 `secondary`, what it is for: the line, and the line's starred goal if it has one, `Research · ★ Second revision sent`. The caption `5 flagged — 3 shown` and `Show all` stay in its header; the rows `Show all` adds are ordinary ones. While the coach is on, agreements take the places first: the main thing, the others by their time, then flagged tasks as here. Their time stands in ink under `When`; the field `Agree on a time…` follows the third (`coach.md` § On Today).
3. **A line's name and artifact stand once,** in its header, not on every row under it: `🔬 Research ★ Second revision sent · 3 open · ≈ 35 min est.`. A line without a starred goal shows the artifact its trace ends at, in `tertiary`. Its rows show the project alone (`Second revision › Figures` inside a group). Rows outside the sections show `Line · Project`. The whole trace stays the tooltip of the title and what VoiceOver reads.
4. **A line with one task has no header of its own.** It would say the row again: one task, its estimate. Those lines share the section `One task each`, in the lines' order. It is U-1's rule for action groups, applied to lines. On the sample day five headers stand where ten would.
5. **Order of the lines:** foundation, then lines with a starred goal of this quarter, then the others; the vault's order inside each. A starred goal that is done moves no line and marks no task. A starred goal is an artifact of the quarter note with `priority: true` (vault contract § 2.1); `serves` makes no star, so a step towards a priority artifact of the year is starred only when the quarter note says so itself.
6. **`When` is 96 wide** (it was 118 to 184): a row from earlier reads `5 days ago`, since the group's name already says it was planned before. The tooltip and VoiceOver keep `planned 5 days ago`.
7. **Anchors** have no chips: a check, the title, the emoji. When they don't fit whole, first the done ones give up their titles, then the open ones their emoji.
8. **A done task's check is `doneText`, not accent.** What is finished recedes.

The star `★` (10 pt, `secondary`) stands after the title of a task outside the sections whose line has a starred goal (`Index cards 240–280 ★`).

Rows are 24, section headers 34, hairlines as now. The keyboard, the selection, the folds and `Show all` stay.

## The day

As built (`today.md` § Calendar), 320 to 440 wide. Under its two lines of facts stand the calendar's access row and **Touched today**, which is about the day: one row a line, `🧘 Core practice · 1 session`, without column heads and without the series' colours.

With the day on the screen the toolbar's subtitle ends at the estimate: the day's facts (`4 events · 3 h 15 min in calendar …`) stand in the day and nowhere twice. With the right rail hidden the subtitle has them back.

## The focus

Blocks, not cards, from near to far: the month, the quarter, the lines this week, the quiet lines, what is paused. Emoji and titles share one edge through all five; marks hang left of it.

### Goals

- **Month:** `March focus`, the items of the month note's `focus:` in its order. No items: no block.
- **Quarter:** `Q1 focus · 2 of 10 done`. Starred artifacts first, then the others, each in the note's order; dropped ones left out, as now. The mark is the state in the note: `circle` planned, `circle.lefthalf.filled` in progress, `checkmark.circle` done.
- **Titles** run to two lines at most.
- **Links** stand in the header: `Note` opens the note in Obsidian, `Review` the quarterly review (⌘7).

At the end of a goal's row stands one fact. The first that applies:

| On the goal's lines                           | Fact                                                           | Under it                                              |
| --------------------------------------------- | -------------------------------------------------------------- | ----------------------------------------------------- |
| the note says it is done                      | `done 1 Mar`                                                   | —                                                     |
| one-off tasks on Today, From earlier included | `4 today` · `1 of 4 done` · `done today`                       | —                                                     |
| none today, one with a date on a coming day   | that day: `tomorrow` · `Sat 6, 10:00` · `12 Mar`               | the task and its estimate                             |
| neither                                       | the last activity: `yesterday` · `last Fri 26` · `last 15 Feb` | the first available one-off task, or `no next action` |

- **Repeating sessions don't count,** unless the line has nothing else (`Evening session before ten`: `1 of 2 done`). A line practised every day would otherwise say `1 today` for ever and never show its next step.
- **A step stands once,** at the nearest goal of its line: the month before the quarter, the quarter before Quiet lines. The farther one keeps its fact. A quiet line whose step stands on Today shows none.
- **Steps** stand under the month's items and the starred artifacts. The other artifacts have their fact alone.
- The last activity is U-3's, the same as on Lines, so the two never disagree.

### Lines this week

The foundation lines and the lines of the starred goals, vault order: hours, sessions, tasks. The first block of the column when the notes hold no focus.

- **Hours are those of whole days,** and the caption says how far they go: `Hours up to 2 March`. Today's are incomplete until the evening, so they are not here. Sessions and tasks count today too.
- **On Monday the table is `Lines last week`:** this week has no whole day yet, and an empty table would read as too little.
- An empty cell is the only "nothing". No average, budget or floor, no colour: Lines, Week and Time have them. The average is in the cell's tooltip.

### Quiet lines, paused

- A quiet line is three lines of text without a card: `🇬🇪 Georgian · quiet for 16 days`, `Last: Unit 5 review, 15 February`, the next step. A line with no completions the same way. Three at most, then `+ 2 more`. The sentence that explains the rule moves to the header's tooltip: read once, it is wallpaper.
- `Paused on purpose` is one line of names, the last.

## From focus to action

- **Choosing a goal** (a click, ↑↓) dims to 30 % what doesn't serve it: in the list, in the anchors and in the day, events included. Nothing gets a colour and nothing moves. **A deadline's amber does not dim.** Esc, a second click or a click in the list lets go; the choice is not stored.
- **A click on the number** (`4 today`) selects the first of these tasks in the list, as a click on a rail row does.
- **Choosing a task** in the list tints its goals, as it tints its row in the day.
- **A goal leads to** its line (↵, a double click), its note (⌘↵, `Note`) and its step (the step is a row of its own: ↵ opens it in OmniFocus). Its context menu names all four.

"Serves" means: on the goal's line (question 1).

## Keys

One with the coach: ⌥⌘A.

| Key               | Does                                                                                 |
| ----------------- | ------------------------------------------------------------------------------------ |
| ⌃⌘I               | hides and shows the right side, both columns together                                |
| Tab, ⇧Tab         | sidebar, list, day, focus                                                            |
| ↑ ↓               | rows; in the focus: goals, steps, lines                                              |
| ↵, a double click | a task or a step: OmniFocus, as now · a goal or a line: its Line detail              |
| ⌘↵                | a goal: its note in Obsidian · a task or a step: OmniFocus                           |
| Esc               | lets go of the chosen goal                                                           |
| ⌥⌘F               | `Show all` of Top 3, as now                                                          |
| ⌥⌘A               | with the coach on: the line; on a task or an agreement, its time (`coach.md` § Keys) |

## States

- **A full day** (`TodayWide`): nothing is hidden that `today.md` shows. The day and the focus scroll on their own; the day opens at now.
- **A quiet Sunday** (`TodayWide-Sunday`): no Top 3, two tasks, one call. The list is short and stays short: no hint to fill it. The focus shows five steps.
- **No month focus and no quarter note** (`TodayWide-NoFocus`): no block and no placeholder. The column starts with the lines this week, only the foundation ones; there is no star anywhere, and the lines stand in the vault's order after the foundation. The column keeps its place, so the page doesn't jump on the day a note gets its focus.
- **Many goals:** the month's items and the starred artifacts always all; of the others six, then `+ 3 more`, which opens in place.
- **A goal** without a line has its title and state alone; with several lines, the facts of all of them and the first one's emoji; on a paused line `paused`, without a step.
- **No stored hours this week,** or they can't be read: no `Hours` column and no caption. When they can't be read the status bar says so, as now.
- **The first 14 and the last 21 days of a quarter:** `Open Q1 2027 review` stands under the quarter's header; in one rail at the top, as now.
- **No Day section** (no calendar access and no task with a time): the day column holds Touched today; with nothing touched it is not drawn, and the focus stands alone. With nothing for either column, `Nothing on the rail today` stands in one rail, as now.
- **The right rail hidden:** the list keeps its 884, the subtitle gets the day's facts back.
- **No line yet:** no groups and no `One task each`; all open tasks in one list, in the task app's order, with their project. With the first line the others stand under `No line yet`, open, and stay there as long as step 4 has no answer or a line of the note isn't read. Then they are `Life ops`, folded as now. Otherwise a new person's whole day would be folded away.
- **No anchors, no flagged task, no quarter's note:** nothing stands in their place (`Setup-Halfway-Today`).

## One rail: what changes under 1270

The arrangement stays as built: the review link, Day, Quarter focus, Touched today, Quiet lines, Paused on purpose. The day keeps its place above Quarter focus, since the rail opens at now. No month focus and no lines this week.

With it come the changes of § The list and the rows in place of cards. At 1100 × 700 a title has 326 pt where it has 122 to 188 now: the trace column leaves (120), `When` gives 22 to 88 and `Estimate` 16, the emoji takes 20. The project is in the tooltip there.

## Room for what comes

Nothing of it is drawn.

- **A running timer** (`Today-Running`): the pill under `When`; ▶ at the end of the chosen row's name. In the day's column what happened takes the place of what was planned: a session is a filled row at its real time with its minutes (`loadSegment` at 72 %, the past steps back), a session on a task stands instead of the task's outline, one without a task is a row of its own. What runs has the ring of a chosen row and its time in accent. One lane, so the day keeps its width.
- **The checkpoints and the coach** (ADR-0022 and the coach's, not written yet): drawn, `checkpoints.md` and `coach.md`. One block without a frame, the first of the day's column, under `Today so far` once there is one; the set times as rings in the gutter.
- **The Reminders strip** stays above the anchors on its band, as drawn.
- **Private mode** (`private-mode.md`, `Private-Today`): the day's sums leave the subtitle and the headers, the estimates are `•••`; a line's private tasks are one row with their number.

## Copy

All strings, English and Russian: `copy.md` § Today on a wide window. The words chosen on purpose:

- **`4 today`,** not "4 left" or "0 of 4": it is what stands there, not what is owed.
- **`last Fri 26`,** not "5 days without": the date is a fact.
- **`Hours up to 2 March`,** not "incomplete".
- **`One task each`** says why these lines stand together.
- No "goal reached", no "keep going", no percentage.

## SwiftUI

- `TodayWidths(available:)` in the app: a pure function of the width right of the sidebar, giving list, `showsProject`, day and focus. The table of § Widths is its test.
- The width is read with `onGeometryChange` on the detail, outside the inspector, so the width it sets can't feed back into it.
- `.inspector` stays, `inspectorColumnWidth(day + focus)`, inside it an `HStack(spacing: 0)` of two `ScrollView`s and a `Divider`. If a probe shows that the inspector doesn't follow a changing width, use a plain `HStack`, as `week-2.md` does.
- `Table`: the emoji inside the Task cell (24 fixed), the trace column under `if widths.showsProject`, every column with a `max`, so the surplus stays at the right. Top 3's cell is a `VStack` of two texts.
- Dimming: one environment value with the ids of the tasks that stay lit; cells, anchors and rail rows read it.
- `FocusColumn`: a `List(selection:)` with one enum for its rows: goal, step, line. The week table is a `Grid`.
- `QuarterFocusCard`, `QuietLineCard` and `NoActivityCard` become rows (`components.md` § GoalRow, § QuietRow).

## What it needs from Core

1. **The month's focus.** `focus:` on a `month_plan` note, `title` and `line`, read as the quarter's list is; T-2 writes its passage for `docs/discovery/vault-contract.md` (a new § 2.5, since HZ-1 took § 2.4: at most 10 items, `title` required and 1–200 characters, `line` optional; an item with a missing title or an invalid value is skipped with its problem, more than 10 is `invalidValue` on `notes.focus` and none is read). The month whose period holds now; the first by path.
2. **A goal's fact** for a set of lines: its one-off tasks on Today, open and done; its next dated task after today; the last activity (`latest`); the first next action.
3. **A line's week:** sessions and tasks so far, hours by day, the last day before today that holds an entry. Week needs the same (`week-2.md` § What it needs from Core, 3).
4. **"It or a parent repeats"** as one walk, as in `week-2.md`.
5. **The lines' order in Today:** starred lines after the foundation.

## Acceptance

- [ ] At 900, 1033, 1034, 1269, 1270, 1453, 1454 and 1720 pt right of the sidebar the parts have the widths of § Widths; no title of the sample day is cut in the list from 900 up.
- [ ] The three titles of Top 3, the main thing at 17 and a question while it waits are the only text larger than 13 in the content; only now and a selection are in accent; only deadlines are amber; only the day's rows have a frame or a fill, but for the `Due` badge and a selection.
- [ ] Every open task stands in the list or the strip once; the subtitle, the headers and the folds add up to the same number as before.
- [ ] A line with one task has no header; with two or more it has one, with its number and its sum.
- [ ] No step in the focus is a task that stands on Today, and no step stands twice.
- [ ] A goal with a one-off task today shows a number and no step. When the task is done, `1 of 4 done`; when all are, `done today`.
- [ ] A line with a session every day and no one-off task today still shows its goal's next step.
- [ ] A chosen goal dims the rest of the list, the strip and the day; the amber of a deadline stays; Esc brings everything back.
- [ ] Hours never hold today's entries, and the caption names the last day they hold. On Monday the table is last week's.
- [ ] No average, budget, floor, percentage, arrow or colour in the focus; no word about too little.
- [ ] Without a month focus and a quarter note there is no empty block, no star, and the column keeps its place.
- [ ] VoiceOver reads a goal as one sentence with its state, line, fact and step, and a task on a starred goal's line names the goal.
- [ ] Everything works without the pointer, on Dvorak and with the Russian layout on.
- [ ] Checked in Russian at 1920 × 1080 and 1100 × 700, light and dark.

## Changes to `today.md`

| There                                                       | Now                                                                         |
| ----------------------------------------------------------- | --------------------------------------------------------------------------- |
| "right rail 300"                                            | § Widths: one rail of 300 to 340, or the day and the focus                  |
| the toolbar's day facts after the hairline                  | only while the right rail is hidden                                         |
| Anchors: chips on `chipFill`                                | a check, the title, the emoji                                               |
| Top 3 "as normal `TaskRow`s"                                | rows of 46 with what they are for                                           |
| column header `Project → Line → Artifact`, on every row     | `Project`; the line and its artifact or starred goal once, in the header    |
| "One section per line touched by today's tasks"             | per line with two tasks or more; the others share `One task each`           |
| "foundation lines first, then the vault order"              | foundation, lines with a starred goal, the others                           |
| `planned 3 days ago` in When, its ideal up to 184           | `3 days ago`, 96                                                            |
| the minimum width 532                                       | 394: margins 40, checkbox 30, emoji 24, title 120, `Estimate` 84, `When` 96 |
| a done check in accent                                      | in `doneText`                                                               |
| Quarter focus: a card with two links under it               | rows, starred first, with state and fact; `Note` and `Review` in the header |
| Touched today: a grid with heads and the series' colours    | rows; under the day in a wide window                                        |
| Quiet lines and No activity: cards, and the rule under them | rows; the rule in the header's tooltip                                      |

`today.md` § Data, § Calendar, § Reminders and § Time stay as they are.

## The owner's answers (2026-12-24)

1. **What serves a goal: its line.** `projects:` on an artifact waits until the star proves to light too much.
2. **Lines with one task share `One task each`:** yes.
3. **Lines with a starred goal right after the foundation:** yes.
4. **The `Project` column leaves where it costs titles:** yes.
5. **On Monday, last week's numbers, headed `Lines last week`:** yes.

Also: the day keeps its place above Quarter focus in one rail, as built (§ One rail).

## Order of building

Three slices, the first on its own because it helps every window size and the owner uses Today daily:

- **T-1, the list:** one emoji column, Top 3, the line's name once in its header, `One task each`, the order of the lines, `When` at 96, `Project` by width, the anchors, the done check. Titles at 1100 × 700 go from 122–188 pt to 326.
- **T-2, the month's focus in the vault contract and Core,** with a goal's fact and a line's week (shared with Week's Core slice: whichever comes second reuses it).
- **T-3, the day and the focus as two columns,** and choosing a goal.

In `moonshine-fx`: LT2c-5, LT2c-4, U-12, T-1, Week, T-2, T-3. For T-1's plan: the counts in the subtitle, the headers and the folds do not change; every place that builds a trace is listed; the selection and the U-1 groups keep their state keys.
