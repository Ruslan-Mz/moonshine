---
title: Week, drawn again
status: draft-2 (accepted; the owner's answers of 2026-12-24 applied)
date: 2026-12-24
slice: not planned yet (at least two PRs, Core then the screen, in `moonshine-fx` after U-12); the calendar part waits for events in Week (usage period)
replaces: "[[week]]: § Layout, § SwiftUI, § Acceptance and the layout of § Calendar; its § Data rules stay (§ Data below)"
artboards:
  [
    mockups/Week2.dc.html,
    mockups/Week2-Next.dc.html,
    mockups/Week2-Cal.dc.html,
    mockups/Week2-1100.dc.html,
    mockups/Week2-1920.dc.html,
    mockups/Week2-1100-RU.dc.html,
    mockups/Week2-Columns.dc.html,
    "+ -Dark variants",
  ]
related: ["[[week]]", "[[time]]", "[[today]]", "[[lines]]"]
---

# Week, drawn again (draft-2)

**Week answers: what does each day hold, and what could still go there?** Time answers: where did the hours go, line by day? Week shows hours as one sum per past day and one per line, never line by day.

The screen is one week seen twice, **by day** on the left and **by line** on the right, under one strip of seven days. A task with a date has a day. A task without one has no day, but it has a line: so the 134 stand on the right, inside their lines. There is no tray.

Every name and number on the artboards is invented (`demo-data.md` § Week, drawn again).

## The five problems

| Problem                      | Answer                                                                                                                                                                                                                                                                                |
| ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 24 lines in a crooked strip  | `By line`: one table with fixed columns. In a running week it lists the lines with something in it (16 of 24 on the artboard); the others are one row, `8 more lines`                                                                                                                 |
| Twenty tasks beside none     | Days are rows, so a title has 268 pt at 1100 and more everywhere else. What has a time or a deadline always shows, one-off tasks come next, repeating tasks and Life ops fold into one line each: twenty tasks take 13 rows, an empty day takes its header                            |
| Tasks left open on past days | `From earlier`: one group between the past and today, as on Today                                                                                                                                                                                                                     |
| 134 without a plan           | Three small choices in place of one large one: which line (19 rows), which project's next task (one row each), does it fit                                                                                                                                                            |
| How full is a day            | The count of tasks leads, because few tasks have an estimate (23 % in `docs/discovery/snapshot-contract.md` § Findings, V3). Under it stand a bar for what is known and a ring for each task without an estimate. Past days show the hours they held. No capacity, no colour, no word |

## Two moments

The arrangement follows the shown week, not a mode he has to switch. These are the states on arrival; what he opens or closes stays so until he leaves the week.

| Shown week                    | Past days                | From earlier | By line                                                      |
| ----------------------------- | ------------------------ | ------------ | ------------------------------------------------------------ |
| this week, Monday to Saturday | one line for all of them | one line     | so far, beside the average                                   |
| this week, on Sunday          | one line a day           | open         | so far, beside the average                                   |
| next week                     | —                        | open         | what next week holds, the average, `No plan` with its lenses |
| a later week                  | —                        | one line     | the same                                                     |
| a past week                   | one line a day, seven    | absent       | that week beside the four before it; no `No plan` column     |

- **A glance on a working day** needs the strip and the left column: the numbers `5 · 20 · 3` say which days are full, and the times and deadlines in the left margin say what is fixed.
- **Sunday evening** is two pages, one key apart. This week: what was done, day by day, and each line beside its average; what is still open. ⌘→, next week (`Week2-Next`): the open tasks again on top, what each day holds, and which lines have nothing there yet.

## Layout

Toolbar: `Week 8`, subtitle `22–28 February 2027 · so far`; next week `… · next week`, last week `… · last week`, then `in 2 weeks`, `2 weeks ago`. `‹ Today ›`, Refresh, Settings, and the button that hides By line (⌃⌘I). The words `ISO week` go: they say nothing he acts on. The sidebar is drawn as shipped, four views and no line list, at the 236 pt of `principles.md`; at the shipped 200 everything below has 36 pt more.

### 1. The strip

Seven equal cells over the full width, above both halves. It never scrolls, and hiding By line does not move it: at any size and scroll position the whole week is in view. 83 pt high, 120 with calendar events.

- **Day:** `Fri 26`, 12 pt, the weekday in `secondary`, today's number in the accent capsule. At the end of the line the badge `Due` (`2 due`) when a deadline falls on that day. It stands on the day of the deadline, also when the task itself is planned for another day: its tooltip names the task and the day it stands on, and a click selects its row.
- **Number:** from today on the count of open tasks, 15 semibold, then `open · ≈ 6 h 15 min` in 11.5 `secondary`, the sum of the estimates there are. A past day has its logged hours, `9 h 15 min`; without stored hours, `8 done`. In a cell under 140 pt the word `open` and the dot go, the number stays.
- **Bar,** 9 pt: from the left, on one scale for the seven days, a cell being 14 h wide (more when one day is longer).
- **Rings,** 6 pt, one for each open task without an estimate. They wrap.
- An empty day has an empty cell.

**The surer the knowledge, the more ink**, as on a map where a surveyed coast is a solid line and an assumed one is not:

| What                                    | Mark                                                       |
| --------------------------------------- | ---------------------------------------------------------- |
| hours logged on lines (past days)       | solid, `loadSegment`                                       |
| events (§ Calendar)                     | solid, neutral (`hatch`)                                   |
| estimates of one-off tasks and Life ops | `loadSegment` at 55 % inside a 1 pt outline, `workSegment` |
| estimates of repeating tasks            | the outline alone, at 60 %                                 |
| a task without an estimate              | a ring: it is counted, and never drawn as a length         |

There is no track behind the bar, because an empty track would promise free time the app cannot know. The only measure of "full" on the strip is what the past days of the same week held.

### 2. The week by day

One scrolling list. In time order: the past days, From earlier, today, the coming days, then one line of legend with the marks in use.

**A row** is 24 pt: when 84 · mark 20 · title · line 144 · estimate 84. From a list width of 900 pt the project joins (190); under 640 the line is its emoji alone, its name in the tooltip.

- **When** is empty for most tasks, so what is filled stands out: a planned time (`09:30`, semibold), a deadline of that day (the amber badge `Due 12:00`), in From earlier the day the task was planned for (`Wed 24`, `17 Feb`). A due date that is no deadline reads `due 12:00` in plain `secondary`.
- A deadline without a time reads `Due` and stands last of the day's fixed rows. A deadline on **another** day stands after the title: `Due Fri 15:00`.
- **Mark:** the flag of a flagged task, or an event's calendar bar.
- **No circle.** An open circle offers completing, which MoonShine cannot do yet. It comes with writing (question 5).
- **Tooltip:** the whole title and its trace, `Project → Line → Artifact`.

**Inside a day**, in this order:

1. **What has a time or a deadline**, by time: events, tasks with a planned time, deadlines of that day. Never folded.
2. **One-off tasks:** flagged ones first, then in line order.
3. `+ 2 more`, when 1 and 2 together pass twelve rows. At least three one-off tasks always show.
4. **`Repeating · 7`**, one line: the titles as far as they fit, the sum of their estimates at the end. They are the same every day and say little about this one.
5. **`Life ops · 2`**, one line, as on Today.
6. Today only: **`Done · 4`**, one-off tasks before sessions.

A repeating or Life ops task with a time or a deadline belongs to 1. The header reads `Friday 26` `tomorrow` · `20 open · 11 without an estimate`; an empty day `Sunday 28 · nothing planned`.

**Past days** are one line, `Mon–Wed`, with the titles of what was done, one-off tasks first, and `23 done`. It opens into its days, each with its done tasks, checked and dimmed. On Monday there is no such line. On Sunday and in a past week each day has its own line, so the week reads as seven sentences.

**From earlier** stands between the past and today: a task that stayed open is a fact about now. One line, `From earlier` · titles · `5 open`; opened, one row a task, the oldest first.

### 3. The week by line

`By line`, on the `rail` background, beside the list. Tiers as everywhere (Foundation, Active this season, Maintenance), vault order inside; the first tier's name stands in the head row, over the names. No paused line, no Life ops. Row 22 at every size.

| Column             | This and past weeks                                            | A week to come                                                  |
| ------------------ | -------------------------------------------------------------- | --------------------------------------------------------------- |
| Line               | emoji and name, cut at the tail, the whole name in the tooltip | the same                                                        |
| `Week 9`           | —                                                              | tasks standing on its days, semibold; empty = nothing there yet |
| `Hours` · `avg`    | `1:30` · `4:20`, the same figure as Time's Week column         | the average alone                                               |
| `Sessions` · `avg` | `3` in `rhythm` · `5.5`                                        | the average alone                                               |
| `Tasks` · `avg`    | `1` in `progress` · `1.0`                                      | the average alone                                               |
| `No plan`          | `11 ›` (not in a past week)                                    | `11 ›`, semibold header                                         |

- **Widths are constants** per rail size, never measured per row, and every number is right-aligned with tabular digits. That is what makes it a grid with long names, missing values and Russian.
- **An empty cell is the only "nothing".** No `0`, no `0.0`, no `—`, no last activity standing in for a number. VoiceOver says whether the series is at zero or does not apply. How long a line has been quiet belongs to Lines.
- **Which lines:** in this or a past week, those with logged time, a session or a done task in it. Not "those that moved": on a Thursday nearly every line is under its whole week, and the choice would be a judgement. In a week to come, those with a task on one of its days or a task without a plan. The others are one row, `8 more lines`, with the sum of their `No plan`, so the column always adds up to the number in the title (134).
- **→ opens a line** and shows its tasks without a plan: the first available task of each project, in source order, then `+ 6 more`. A task says its title, its estimate, its project and `added 5 weeks ago`. At the widest rail that is one line with columns.
- **The lenses,** in a week to come only: `All 134` · `New 9` (added in the last 7 days) · `30 min or less 17` · `Flagged 3`. A lens counts and lists only its own tasks; lines without one leave the table; and since a lens finds few, the lines open by themselves at twelve tasks or fewer. They are a segmented control beside the title. Where that does not fit, first the words `No plan` before it go, then it becomes a pop-up button (always at the narrow rail). The weekly review opens the next week with the lens New chosen.
- Last line of a week to come: `⌘↵ opens a task in OmniFocus; a planned date there puts it on its day here`. It says how to plan today, and offers nothing the app cannot do.

**How five are found among 134.** The blank cells under `Week 9` show the lines with nothing there yet (🛰️, 🇬🇪, 🔭 on the artboard). → on one of them shows one task per project. ⌘↵ opens the chosen one in OmniFocus; after the import that follows it stands on its day. Or the lens `New`: what came in this week and has no date.

### Widths

| Window               | Strip cell | List | By line                                                             |
| -------------------- | ---------- | ---- | ------------------------------------------------------------------- |
| 1100 × 700           | 119        | 530  | 332: hours, sessions, tasks, `No plan`; the averages in the tooltip |
| 1100, By line hidden | 119        | 862  | —                                                                   |
| 1440 × 900           | 167        | 722  | 480: with the averages                                              |
| 1920 × 1080          | 235        | 1022 | 660: with the averages; an opened line's tasks on one line each     |

By line is 332 wide while the detail is under 1080, 480 from 1080, 660 from 1560. At 332 the heads `Sessions` and `Tasks` are their glyphs (`arrow.2.squarepath`, `checkmark.circle`) in the series colours, named in the tooltip and for VoiceOver.

## Data

**Unchanged from `week.md` § Data:** effective dates, each task once, open leaf tasks outside on-hold projects; what `No plan` holds, apart from the placement rule below; the averages (known weeks among the previous four; for every week to come the four before the current one); done tasks on their day; no reminder-tagged task anywhere. The day headers' numbers stay, in new places: done counts on the past line and in `Done · 4`, estimates in the strip. Today's `≈` still sums today's own tasks only and may differ from Today's subtitle.

**New or changed:**

- **Placement** is `planned ?? (defer, when it is in the current week or later) ?? due`, effective dates (owner, 2026-12-26, PR #127 round 1). A defer date before the current week counts as absent: it says when the task became available, not that it was planned. One predicate places the columns and From earlier, fills `No plan` and sums Lines' `Estimated this week`. "The current week" is the week today is in, never the shown one, so a task does not move when he looks at another week. This replaces `planned ?? defer ?? due` of `week.md` § Data and the rule of 27 November there.
- **From earlier** is the open tasks that placement puts before today: by a planned or a due date from any week, by a defer date from this week only. It is wider than Today's group, which holds planned dates alone and lifts anchors and flagged tasks out; the two numbers are not made equal.
- **What the placement rule does** (examples, not exceptions; owner, 2026-12-24 and 2026-12-26):
  - A task whose only date is a defer date before the current week has no placement, so it goes to `No plan`: a task on no day and in no list is lost.
  - A task whose only date is a defer date that has passed inside the current week is placed by it: From earlier holds it, and `No plan` does not.
  - A task with a defer date before the current week and a due date stands on its due day, and Lines' `Estimated this week` counts it in its due week.
  - Each open task stands once. `docs/specs/phase-1-see.md` describes the app as built and changes with the Week slice.
- **Logged hours** of a day: the lines' entries of that day as the hours ledger shows them, summed over all lines; no Life ops, nothing unmapped, no estimate from a completed task. Of a line: its week.
- **The hours' average** is the mean per week over the same weeks as the sessions', leaving out a week in which nothing at all is stored. None left: no average.
- **Repeating:** the task, or a parent above it, has a repetition rule (U-5's rule).
- **How long a task has waited** is its `added` date in OmniFocus: `added today`, `yesterday`, `5 days ago` up to 13 days, then weeks up to 8, then months, `over a year ago`.
- **OmniFocus holds only the next time of a repeating task.** So tomorrow carries all of the daily ones and the days after look emptier than they will be. The screen says so (`repeating, the next time only`) and draws their part of the bar apart, so the rest can be compared from day to day. A later slice, right after the screen, has Core read the repetition rule (owner, 2026-12-24): only rules with a fixed schedule are drawn ahead, since one that counts from its completion has no next date to know; expected ones are hollow and never counted as placed. Until then the legend's `the next time only` stays.
- **`added` starts to be stored** with this screen. A task imported before shows no age until the next full import: nothing, never a wrong age.
- **The strip's hours are the ledger's,** as Time's. In the first weeks of January the day the workbook ends and the phone starts is checked there.

## Keys

No new shortcut, and nothing depends on a key's position.

| Key              | Does                                                                        |
| ---------------- | --------------------------------------------------------------------------- |
| ⌘2               | opens Week; on Week, back to this week                                      |
| ⌘← ⌘→            | the previous, the next week; ‹ stops where the data is known from           |
| ↑ ↓              | rows, folds and groups; on opening, the first open row of today is selected |
| → ←              | open and close a fold, a group, a line                                      |
| ⌘↵, double click | the selected task in OmniFocus                                              |
| ↵                | a task: the same · a fold: opens it · a line: its Line detail               |
| Tab, ⇧Tab        | between the list and By line, the lenses on the way                         |
| ⌃⌘I              | hides and shows By line, kept per window                                    |

A click on a cell of the strip scrolls the list to that day and selects its first row. `Hours by day: Time ⌘6` under By line is a link to Time on the shown week.

## States

- **No stored hours:** past cells read `8 done`, no bars; the `Hours` columns are absent when neither the week nor its average has any.
- **Stored hours can't be read:** what was shown stays, with the status bar's sentence as on Lines.
- **No estimates:** numbers and rings, no bars.
- **Nothing planned:** seven headers with `nothing planned`; By line as always.
- **Nothing without a plan:** no `No plan` column, no lenses, no number in the title.
- **Few lines** (Demo: 11 lines, 8 tasks without a plan): the same table, shorter.
- **Midnight** does not move the shown week; today moves inside it.

## Calendar

Not before events come to Week. `Week2-Cal` is the same Thursday with 13 events.

- **Subtitle:** `… · 13 events · 13 h 30 min in calendar`.
- **Strip:** all-day and multi-day events are bars across their days under the day's name, 16 pt, neutral with the 3 pt calendar bar. Each cell gains the glyph `calendar` with `2 h 30 min`. Events are the first, solid part of the bar; today counts them from now on.
- **List:** events stand among the tasks with a time, in one time order. They are lighter: time and title in `secondary`, the calendar bar in the mark column, the calendar's name where a line stands, the length without `≈`. A tentative event has a hollow bar and `tentative`, and is not counted. The next one carries `in 40 min`. Two that cross carry `overlap`.
- Today's events that are over go with the done: `Done · 4 … 1 event ended`. On an opened past day they are dimmed.
- The header adds `2 h 30 min in calendar`. Free time is not shown: it appears during a drag (below).
- The rules of what counts, what is hidden and what collapses are Today's (`today.md` § Calendar). No access: one quiet row above the list, in Today's words.

## When writing comes

The layout does not change; it is already a source beside seven targets.

- **Drag:** any open row (from an opened line, From earlier or another day) onto a day, in the list or in the strip. The strip is why this works at 1100 × 700: its seven cells never scroll away, 119 × 83 pt at the smallest. Over a cell the task's estimate, or its ring, joins the bar as a ghost, the number becomes what it would be, and with a calendar the free time shows. Onto By line: the date is taken away. No limit and no warning, whatever the sum.
- **Keyboard:** ⌥⌘P, `Plan For…` (P by its letter; free today), opens the seven days with their bars at the selected row. A digit 1–7 is a weekday, Monday first; ↑↓ and ↩ choose too; `Next Week` and `No Date` stand below. Then the selection moves to the next row, so five tasks are five chords. ⌘Z takes back.
- **The circle** returns to the mark column's place, and completes.

## Copy

All strings, English and Russian: `copy.md` § Week, drawn again. The words that were chosen on purpose:

- **`By line`**, not `Lines`: Lines is another screen.
- **`added 5 weeks ago`**, not "waiting": the date is a fact, the waiting would be a reproach.
- **`open`, `nothing planned`, `without an estimate`:** counts and facts. No "left", "remaining", "free" or "full" anywhere, and nothing about too much or too little.
- **`logged on lines`:** the bar is not the whole tracked day, which is Time's.
- `From earlier`, `No plan`, `avg`, `so far`, `Life ops` are the app's words already.

## SwiftUI

- `VStack(spacing: 0) { DayStrip; Divider(); HStack(spacing: 0) { DayList; if showsByLine { Divider(); ByLine } } }`. Not `.inspector`: the strip belongs to both halves, and an inspector would push it aside. The toggle stays ⌃⌘I and the toolbar button.
- `DayStrip`: an `HStack` of seven `DayCell`s with `.frame(maxWidth: .infinity)`; the bar and the rings are shapes. Each cell is one accessibility element and a button.
- `DayList`: `List(selection:)`, a `Section` per day; fixed row height 24. A fold is a row with its own chevron and `.onKeyPress(.leftArrow)` / `(.rightArrow)`. A `Table` cannot let the titles of a fold run across columns.
- `ByLine`: `List(selection:)` as well; one enum holds the column widths for the three rail sizes. `.monospacedDigit()`.
- The opener, `opensOnDoubleClick`, `WeekStepper` and `WeekNavigation` stay as they are. `FlowLayout` and the 9-column grid go.

## What it needs from Core

1. **`TaskItem.addedAt`.** The snapshot carries `added` for every task and the mapper drops it. It fits the task row's `attrs`, beside the repetition flag.
2. **`WeekOverview`:** From earlier by the rule above; per day the deadlines that fall on it, and its open tasks split into repeating, Life ops and one-off, with the estimate of each and the count without one.
3. **Hours:** per day the sum over the lines, per line the week and its average (`LoggedTime.total` gives the parts).
4. **By line:** per line the tasks on the shown week's days, and its tasks without a plan by project in source order.
5. The walk "it or a parent repeats" out of `ahead`, so both use one.

## Acceptance

- [ ] At 1100 × 700, 1440 × 900 and 1920 × 1080 the seven days are in view whatever the scroll position, in English and Russian.
- [ ] The day with twenty tasks shows its three fixed tasks and eight one-off tasks without a click; the numbers of its header, its rows and its folds add up to twenty.
- [ ] A deadline shows its amber badge on its row and in the strip on its own day; nothing else is amber, and nothing is red.
- [ ] No open task stands on a past day; each is in From earlier, once.
- [ ] Every number of By line stands under its head, with a 26-letter name, a Russian name, a line without hours and a line without sessions; no `0`, `0.0` or `—` in it.
- [ ] The `No plan` column with its last row adds up to the number in the title.
- [ ] Sessions and tasks are never one number. Averages say `avg`, without arrows or colour.
- [ ] A task without an estimate adds a ring and no length; no bar has a track, a limit or a colour that changes.
- [ ] No control and no text offers planning, moving or completing. ⌘↵ and a double click open the task in OmniFocus from every row.
- [ ] A week to come has no counts of its own past; a past week has no `No plan`.
- [ ] Everything above works without the pointer, on Dvorak and with the Russian layout on.
- [ ] VoiceOver reads a cell of the strip, a fold and a row of By line each as one sentence (`copy.md` § Week, drawn again).

## What no longer holds in `week.md`

| There                                                             | Now                                                                                                           |
| ----------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| § Layout, all of it but the navigation                            | this note. ‹ Today ›, ⌘← ⌘→, ⌘2, the held week and where ‹ stops stay                                         |
| the strip with a cell for every line                              | By line, with the lines that have something                                                                   |
| `—` for a series that does not apply, the last activity in a cell | an empty cell; last activity is on Lines                                                                      |
| seven columns of cards, `+ N more` with its popover               | rows; what is folded opens in place                                                                           |
| the No plan tray and its caption about the Act phase              | tasks without a plan inside their lines                                                                       |
| § Data: past days also show the tasks still open from that day    | From earlier                                                                                                  |
| § Data: the headers' numbers in one place                         | the same numbers, in the strip and on the folds                                                               |
| the empty circle on an open task                                  | none until it can be pressed                                                                                  |
| § Calendar: events in each column, at most four cards beside them | events among what has a time; the rules stay                                                                  |
| `ISO week` in the subtitle                                        | `so far`, `next week`, `2 weeks ago`                                                                          |
| § Data: placement `planned ?? defer ?? due`                       | `planned ?? (defer, when it is in the current week or later) ?? due` (§ Data; PR #127 round 2's deferred Low) |

**The weekly review** is the first mode of the review now (`weekly-review.md`, 2026-12-25). It ends on this screen: ⇧⌘R there opens Week on the next week. On Sunday and Monday this screen's status bar has one more hint at its end, `⇧⌘R Review`. **My take fits here**, better than before: the strip is the row of day pills it asks for, and By line has its rows and its measured facts.

The iPad's Week keeps its drawing until its own round.

## The second direction

`Week2-Columns` draws the same Thursday with days as columns, each as wide as what it holds; past days are narrow, By line stands below with all 24 lines.

|                          | Rows (`Week2`)                           | Columns (`Week2-Columns`)                                   |
| ------------------------ | ---------------------------------------- | ----------------------------------------------------------- |
| A title                  | 268 pt at 1100, 334 at 1440, 378 at 1920 | 160–208 at 1440, two lines                                  |
| The shape of the week    | in the strip                             | the whole window: the full day is the widest                |
| Seven open days (Sunday) | nothing changes                          | 123 pt each at 1100: titles of three and four lines, as now |
| A day's place            | always the same                          | moves when the plan changes                                 |
| 134 without a plan       | beside the days                          | a count; opening a line needs a popover or a third place    |
| All 24 lines at once     | 16 and `8 more lines`                    | yes, from 1440                                              |
| Keyboard                 | one list, ↑↓                             | two dimensions                                              |

**Recommended: rows.** Columns look better on a Thursday and fall apart on Sunday, the moment the screen is most needed for.

## The owner's answers (2026-12-24)

1. **Rows.** `Week2-Columns` stays in the design files as the direction not taken.
2. **The repetition rule in Core: yes, as its own slice after the screen.** Only rules with a fixed schedule are drawn ahead (§ Data).
3. **Logged hours as the measure of past days: yes.**
4. **A task whose defer date has passed and that has no other date goes to `No plan`.** The rule of 27 November is replaced (§ Data; `week.md` § Data). Narrowed 2026-12-26: only a defer date before the current week; one inside it stays in From earlier. Made general the same day (PR #127 round 1): a defer date before the current week counts as absent in placement, so a task that also has a due date stands on its due day (§ Data).
5. **No circle on open tasks in Week** until it can be pressed. Today keeps its own.

For the plan: at least two PRs, Core (`WeekOverview`, `addedAt`, hours, by line) then the screen, and a third if the screen is over the plain limit. The old strip, the cards, the tray and `FlowLayout` go, with their strings and tests.
