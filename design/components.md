---
title: Components
status: draft-2
date: 2026-10-01
artboard: mockups/Components.dc.html
---

# Components (draft-2)

Each entry gives the anatomy, its states and a SwiftUI suggestion. Sizes are in points.

## TaskRow

One line, 28 high, in a 5-column layout:

| Col | Width (Today)                                              | Content                                                                                           |
| --- | ---------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| 1   | 34                                                         | checkbox: 16 circle, 1.5 stroke `checkboxStroke`; done = filled accent + white check              |
| 2   | flex                                                       | title 13.5, truncates at the tail; repeat glyph (`arrow.2.squarepath`, 11, tertiary) if repeating |
| 3   | 290                                                        | `TraceChip`                                                                                       |
| 4   | 100                                                        | estimate `≈ 45 min`, 12 secondary, monospaced digits                                              |
| 5   | minimum 118, ideal measured (`screens/today.md` § SwiftUI) | `DueBadge`, or `planned 3 days ago` (11.5 tertiary), or empty                                     |

States: open · selected (`selection` background) · done (title `doneText` + strikethrough) · repeating · with due · from earlier. Hairline `rowSeparator` between rows.

SwiftUI: a `Table` row, or a `Grid`/`HStack` row reused in List-based screens (Line detail, Month day list). Implement once as `TaskRowView(task:, columns:)`.

## TraceChip

`Bach Partita No. 2 → 🎻 Violin → Spring recital 2027`. Text 11 `chipText` on `chipFill`, padding 1×7, radius 5, single line, truncates at the tail. Comes from the Trace service (project → line → artifact). If there is no artifact, end at the line. Life ops: `Household → 🧺 Life ops`.

SwiftUI: `Text` + `.background(.quaternary, in: .rect(cornerRadius: 5))`, `.lineLimit(1)`.

## LineGroupHeader

30 high, with a hairline below. Emoji 15 · name 14 semibold · artifact 12 tertiary · right-aligned summary `4 open · ≈ 1 h 35 min est.` 12 tertiary (as built in Today, U-2: the table's header font, regular, secondary, as Top 3's caption). Variant with an SF Symbol instead of emoji for "From earlier" (`arrow.uturn.backward`). Variant for Life ops: a disclosure chevron and 🧺, collapsed by default.

SwiftUI: `Section(header:)` content, or a `DisclosureGroup` label for Life ops.

## DueBadge

`clock` symbol 10 + `Due 18:00`, 11 semibold `dueText` on `dueFill`, radius 4, padding 1×6. **Only** for a **deadline** — a due date that counts under the deadline rule (`screens/settings.md` § Deadlines: all due dates by default, or only those whose task or one of its ancestors (action group, project) carries the deadline tag) — in the shown period, local time zone: **Week** — `effectiveDueDate` inside the displayed ISO week (Monday 00:00 ≤ due < next Monday 00:00), so a task due before that week gets no badge there; **Today** — `effectiveDueDate` before the start of tomorrow (earlier due dates included). An inherited project due date is a real due date (phase-1 spec S3) and follows the same deadline rule.

**Plain due text.** A due date in the shown period that is not a deadline: `due 20:35` / `due Fri 12:00`, 11.5 `secondary`, no symbol, no fill, in the same column. Never amber.

## Sparkline (rhythm / progress)

8 weekly pairs, 28 high, a baseline hairline. Each week: rhythm bar (5 wide, `rhythm`) and progress bar (5 wide, `progress`), 1 apart, 6 between weeks. Both series share one scale per line: max of either series = 24. Non-zero values get at least 3 high. The current week has a `track` backdrop, a dashed outline and opacity 0.6. A legend sits once per screen, never per row.

When `lines-2.md` is built it has one place left, a line without hours; `WeekMarks` draws it, and this entry goes.

SwiftUI (S4-2a): drawn with shapes, not Swift Charts, so the 5 · 1 · 5 · 6 geometry is exact: an `HStack` of week pairs of 5 pt `Rectangle`s on a hairline baseline overlay; the current week has a rounded `chipFill` backdrop with a dashed border and its bars at 0.6 opacity (`Apps/Mac/Sources/Lines/Sparkline.swift`).

## LineRuler (Lines)

A line's average week on a ruler of its own. Width 110–240 for all rows alike; 0 at the left end, the budget in the middle, twice the budget at the right end.

- **The budget:** a tick 2 × 12, `secondary`, corner radius 1. Through all the rows runs one line, 1 pt, `separator`.
- **The average:** a circle of 8, `hoursMark`, on the row's middle; from the tick to it a line of 1 pt, `hoursMark`. Equal to the budget, the circle stands on the tick.
- **More than twice the budget:** the circle at the right end, a gap of 4 in the line 5 pt before it.
- **No budget, or 0:** nothing. **A budget and no hours:** the tick alone.
- Heads: `0` and `budget`, 11 `tertiary`.

No number, no per cent, no colour for a side.

## WeekMarks (Lines, Line detail, the weekly review)

The weeks of a line on its row's hairline, one unit a row. In Line detail the unit is the scale's top; on Lines it is the budget, always 12.5 high. On the weekly review the unit is the highest of the eight weeks, without a tick (`ReviewRow`).

- **Mark:** a rectangle, at most 20 wide on Lines (28 in Line detail), at least 2 high, `hoursMark`. On Lines at most 24 high; above that a gap of 1.5 under its top 3 pt.
- **No budget:** the highest week 18.
- **A line without hours:** two halves of a mark, sessions left in `rhythm`, tasks right in `progress`; 6 pt each, or less so that the highest is 18.
- **The budget's tick,** the running week on `track` and the dates in a row: as `LineWeeks` (Line detail's round).

## WeekAccount (Lines)

The plan over the average week, one scale in hours over the full width. On `band`, 96 high, 110 with its second line.

- **Plan:** a line of 1 pt, `secondary`, with ticks 2 × 11 at 0, after sleep and after the budgets; dotted from there to the week's end. Under it graduations of 1 pt, `tertiary`: 4 high after each budget, 6 after a tier.
- **The week:** 18 high; sleep and everything else in `loadSegment`, a piece for each line in `hoursMark`, 1 pt between pieces, 3 between tiers; not tracked `hatch` with an outline. A week in progress ends where its hours end, the rest is `track`.
- **The end of the week:** 2 pt, `secondary`, through both; `168 h` after it. A plan beyond it goes on, and the scale shrinks until the plan fits the width.
- **Labels** over the plan and under the week, 13: the word in `secondary`, the hours semibold.
- **The chosen line:** its piece in `accent`, and 3 pt of `accent` on the plan.

**Without hours** the plan stands twice, for a week and for a day: the same ticks at the same places, `168 h` and `24 h` after the wall, the lines' emojis between the two. 118 high.

## LineWeeks (Line detail)

The rows of a line over a period, on one axis: heads 21, then Rhythm, Progress, Hours and Hours' activities, a hairline (`separator`) under each, no card. Columns: names 142–204 · eight times 30–62 for the period · sums 86–96, 804 in all at most (`screens/line-activities.md` § Widths).

- **Name:** 13 semibold, an activity 13 regular and 14 further in; a second line 11.5 `secondary`. The chevron of Hours 10 `tertiary`, in the 14 pt before the names.
- **Mark:** a rectangle on the hairline, at most 28 wide, 2 high at least; `rhythm`, `progress`, or `hoursMark` for hours. No rounded ends: the lowest ones would be dots.
- **Number:** 11 (10.5 under 40 pt a column), `secondary`, tabular, 2 above the mark; the chosen one `text` semibold.
- **Row heights:** Rhythm and Progress the highest mark + 18, at least 38 · Hours 78 · an activity its highest mark + 16, at least 21, or 36 with a second line.
- **The running column:** `track` through all the rows, corner radius 4.
- **A number the owner set** (budget, a soft goal): a mark 10 × 2, `secondary`, corner radius 1, ending 4 pt before the first column, at its height.
- **Dates in a row** (`from …`, `last …`): 11 `tertiary`, on the hairline, beside the first or the last mark.
- **Chosen:** the row on `selection`; a cell's mark with a 1.5 pt `accent` ring, 1.5 pt off the mark; in Hours the chosen part from the ground in `hoursMark`, the rest in `loadSegment`, 1 pt between.
- **The period's line** above: a segmented control 24 high, the period 12 `secondary`, `‹ ›` at the end.

## MetricCard (Line detail)

Title (colour square + "Rhythm" + subtitle), big number (30 bold) + context ("this week so far · Mon–Thu"), a bar chart of 8 weeks with a dashed 4-week average rule labelled "avg 4.0", week labels W33…W40. The current bar is at 50 % opacity, has a dashed outline and the label "4 so far". Two separate cards for rhythm and progress.

**Hours strip** (U-4, owner 2026-12-10): the progress card of a line with a logged minute in the eight weeks gets a second strip under its bars, on the same week labels. Each strip is 64 pt instead of 96.

- The strip has a caption, `hours per week · 6 h 40 min this week so far`, then bars in the progress colour at 55 %. The current bar is drawn like the tasks chart's.
- With `budget_h_week` above 0, a dotted rule marks the budget, labelled `budget 6 h`. The scale's top is the larger of the highest week and the budget, at least 1.
- A transparent column over each week carries its tooltip, `6 h 40 min · 5 days · 1 task`, with an empty VoiceOver hint. The chart's VoiceOver value lists the weeks in those words.
- No colour changes with the budget (CLAUDE.md rule 8).

**Rule labels** (U-6, owner 2026-12-14): one placement for `avg` and `budget` in all three charts. A rule's label sits over the last column only when it clears what that column holds: the current bar (at least its 2 pt outline) and, on Rhythm and Progress, its `n so far` label. Otherwise it moves left on its own rule, past the last column and a gap, and past the `so far` label where that is wider than its column. Every rule label, moved or not, sits on a patch of the card's colour (corner radius 2, 2 pt padding to each side), so a moved one reads over a bar. Over the last column the label clears the current bar and its `so far` label by the rule above, but one wider than that column reaches over the column before it, where the patch covers that bar's top (owner, 2026-12-14, PR #100 round 1). The rule is `ChartRuleLabel`; the owner checks it live on Demo violin W39–W40, and if it looks wrong there, raising the label above `so far` is the follow-up.

## QuietLineCard

Card (radius 10, `card` + `cardBorder`, padding 14): emoji + name, and on the right a moon symbol + `quiet for 29 days` (secondary). Below: "Last: Lesson 14 review, 2 September" (or, when the last activity is logged time, "Last: 1 h 30 min on 20 November, workbook"; U-3, owner 2026-12-07), a divider, "Suggested next step" (11 tertiary), the action (13), then `≈ 10 min est.` and the link "Open in OmniFocus".

Rule: active lines with no completion and no logged minute for ≥ 14 days (the logged minutes since U-3). Never maintenance, never paused, never foundation. The suggested next step is the line's first available next action in source order (an available task that is not the parent of another available task; owner, 2026-10-24); a line with none shows `no next action` in its place. The link "Open in OmniFocus" opens the next step's task through the link opener (built in S4-5).

## NoActivityCard

Dashed border, no fill: emoji + name + `no completions since 6 July`, the first day of OmniFocus' completed-task window, or `no activity yet` while that day is not known (S4-4c-3, owner 2026-11-09); "First step: …", the same next-action rule as the QuietLineCard, with the same "Open in OmniFocus" link (S4-5, owner 2026-11-25), or `no next action`. An active line with no completions in the store and no logged minute in the days the app reads, foundation lines included (owner, 2026-10-28; the logged minutes since U-3, owner 2026-12-07).

## LineRemovalNotice

Above the Today table, outside it, plain card background, an info glyph, no red, no dismiss (S4-4e, owner 2026-11-09): the held lines by emoji and name (the first three, then `…`) and that they stay until removed; the button `Remove N lines`, or, once pressed, `They will be removed at the next import` in secondary text (`…, once OmniFocus is open` while OmniFocus is not running). Strings in `design/copy.md` § Held line removal.

## LineStateLabel

No longer on Lines once `lines-2.md` is built; Line detail's header keeps the words.

| State                  | Text                                                                                                | Style                                        |
| ---------------------- | --------------------------------------------------------------------------------------------------- | -------------------------------------------- |
| active                 | `active`                                                                                            | primary                                      |
| maintenance            | `maintenance`                                                                                       | secondary                                    |
| paused                 | `paused on purpose` + pause symbol                                                                  | whole row in `paused`, emoji at 50 % opacity |
| active, no completions | `active` + last activity `no completions since 6 July` (`no activity yet` without the window start) | secondary                                    |
| active, quiet          | `active` + last activity: moon + `quiet for 29 days`                                                | secondary                                    |

## StatusBar

28 high, sidebar-coloured background, hairline above. A "Demo data" capsule (stroke `badgeBorder`, dot + text), `Updated 3 min ago` (the ladder of `design/screens/settings.md` § Status bar), shortcut hints on the right. In Live mode the badge disappears; freshness stays.

## DayStrip (Week)

Seven equal cells over the window's width, 83 high (120 with events), `band` fill, hairlines between. A cell: day 12 · number 15 semibold with its words in 11.5 `secondary` · bar 9 · rings 6. One scale for the seven bars, a cell = 14 h, or the longest day if it is longer. No track, no limit mark. Marks by how sure the figure is: logged hours solid `loadSegment` · events solid `hatch` · estimates `loadSegment` at 55 % in a 1 pt `workSegment` outline · repeating tasks' estimates the outline at 60 % alone · a task without an estimate a ring, 1 pt `tertiary`. A cell is a button; VoiceOver reads it as one sentence.

## WeekRow and WeekFold

24 high, no checkbox. When 84 (planned time 12 semibold, `DueBadge`, or the day an older task was planned for in `secondary`) · mark 20 (flag, calendar bar) · title 13 · line 144, or its emoji in 26 · project 190 from a width of 900 · estimate 84. A fold is one row for several tasks: its glyph, `Repeating · 7`, the titles in `tertiary` as far as they fit, the sum at the end, a chevron in the margin. Selected: `selection`.

## ByLine

The week by line on the `rail` fill, 332, 480 or 660 wide. Row 22. Column widths are constants per size; numbers right-aligned, tabular. This week's numbers in `text`, sessions in `rhythm`, tasks in `progress`, averages 12 `tertiary`. An empty cell is the only sign for nothing. `No plan` carries a chevron; an opened line lists tasks in 36 (title and estimate over project and `added …`), at 660 in one row of 24.

## Segmented control, slider (forecast / board)

Native `Picker(.segmented)` and `Slider`. Drawn segmented: track `ctrl`, the selected segment raised.

## Stepper `‹ ›`

A stepper's arrows never move while it steps (owner, 2026-12-26, U-13): the pointer stays on the arrow it clicked. Text between the arrows, or before them on the same line, is fixed (`Today`, `This week`), or stands in a slot as wide as the widest text it can show, measured from the strings of each language, never a number typed in (Add time's day, `screens/add-time.md` § Layout 1). The period's name sits in the window's title, after the arrows. Week, Time and the reviews keep fixed text or none between their arrows, so nothing moves there.

## AnchorStrip (draft-2)

40 high. Label `Anchors` 12 semibold + `3 of 5 done` 12 tertiary, then up to 5 chips — the count covers all anchors, further anchors stay in their line sections (radius 6, `chipFill`, padding 3×8): checkbox 14 + title 12.5 (one line, ≤ 22 characters, tail truncation) + line emoji. Done = checked, title in `doneText`. Read-only in phase 1 (click opens in OmniFocus; built in S4-5).

## QuarterFocusCard (draft-2)

Right-rail card (radius 10, `card`): title `Q4 focus` 13 semibold + `2 of 5 done` 12 tertiary; rows: status glyph (`circle` / `checkmark.circle`, neutral colours) · line emoji · artifact title 12.5 (2 lines max). Footer link `Open quarter note`, which opens the quarter note in Obsidian through the link opener (built in S4-5); from R1 a second link `Open quarter review`. No progress bars, no percentages.

## GoalRow (Today, focus column)

A goal of the month or the quarter; no card. Mark column 20 (state: `circle` · `circle.lefthalf.filled` · `checkmark.circle`, 12, `secondary`; empty for a month's item) · emoji 24 · title 13, two lines at most, a starred artifact with `star.fill` 10 in `secondary` before it · one fact 12 `secondary` at the end, tabular. Under it, when the goal has a step: `arrow.turn.down.right` 11 `tertiary`, the task's title 12.5 on one line, its estimate 12. An artifact without a star: title `secondary`, fact `tertiary`, no step. Selected: `selection`. The header: 13 semibold, `2 of 10 done` 12 `secondary`, the links 12 `tertiary` at the end. On the weekly review a ReviewRow: no mark column, and the fact counts the tasks of the week to come.

## LineWeekTable (Today, focus column)

Name · Hours 54 · Sessions 62 · Tasks 54 (44 · 56 · 42 under 380), row 22, numbers in `text`, right-aligned, tabular; an empty cell is the only "nothing". Caption 11 `tertiary`: `Hours up to 2 March`.

## QuietRow

Three lines of text without a card: `moon` 12 in the mark column, emoji, name, `quiet for 16 days` at the end; `Last: …` 12 `secondary`; the step as in GoalRow. A line with no completions: `no completions since 6 July` in place of the last line, without the moon.

## ReviewRow (weekly review)

One row for a task, a project, a line, a date and a goal; no card, no hairline. Emoji 18 · title 13 on one line, cut at the tail, `star.fill` or the milestone's flag before it · one fact 12 `secondary` at the end, tabular, or a `DueBadge`. 24 high; with a next step 17 more: `arrow.turn.down.right` 11 `tertiary`, its title and its estimate 12 `secondary`. No fact: an empty end, never `0` or `—`. A foundation line has the owner's own number after its name, 11 `tertiary`, and the week's at the end; the first gives way before the name does. Selected, and the same line's rows in the other columns: `selection`, corner radius 6, 8 pt past the row on both sides.

**A row of change:** name 13 · the week's hours 13 semibold · under them the reason 12 `secondary` and the line's `WeekMarks`: eight marks 9 × 20 at most, 4 apart (7 × 18, 3 apart under 1080), by the highest of them, the week itself in `hoursMark`, those before in `loadSegment`. No swatch, no legend, no sign.

**The head of a block:** 12 semibold `secondary`, its count 12 `secondary`; at the end what the facts are, 11 `tertiary`, or the screen that has the whole of it, 12 `secondary` with `chevron.right` 9.

## FoundationRow / floor (draft-2)

Foundation lines carry `floor_h_day` instead of a weekly budget. Phase 1 shows `floor 3 h/day` as text; once hours exist (phase 2, Excel import) it shows `today 2.1 of 3 h` in plain text — never coloured, never a warning.

## Calendar components (draft-3)

Events are not tasks: no checkbox, no estimate, no trace chip, never amber or red. Artboard: `mockups/CalendarStates.dc.html` (states + components).

### CalendarDot

An 8 pt dot, or a 3 pt leading bar, in the calendar's colour — the only places a calendar colour may appear. Take `EKCalendar.color` and desaturate it toward the tokens (saturation ≤ 35 %, lightness 50–60 % in light mode, 65–75 % in dark). No filled coloured blocks. Demo values (light / dark): Work `#6C84AE` / `#8FA6CE` · Family `#6E9A80` / `#8FBDA0` · Music lessons `#9282B4` / `#B3A3D4` · Personal `#B0946A` / `#D0B78C`. A tentative event has a dashed, unfilled dot.

### EventRow

Same grid and height (28) as `TaskRow`: `CalendarDot` in the checkbox column · time range `09:30–10:00` (12.5, secondary, tabular digits) + title (13.5) · calendar name (11.5, tertiary; line emoji first when the calendar is mapped) · empty estimate column · When column: `in 40 min` (next event, semibold primary), `tentative`, `overlap`, or empty. Past = 50 % opacity. Private or empty title → `Busy`. Compact variant (Week columns): 3 pt bar, time above title, no calendar name; a tentative event gets a dashed, hatched outline. Touch variant: ≥ 44 pt.

### Day rail (Today on the Mac)

The compressed timeline of `screens/day-rail-dense.md` (direction 1, for every day; owner, 2026-11-17; built in S4-3b-3, 2026-11-21). The rules are in `screens/today.md` § Calendar. The proportional marks of S4-3b and S4-3b-2 (`EventBlock`, `TimedTaskBlock` at 26 pt per hour, marks side by side by `railReadableWidth`, `ClusterBlock` with its `+N` popover) are gone.

- **DayRailRow** — one event, timed task or due task, the whole width right of the gutter, at least 22 pt. Event: `chipFill` + 3 pt calendar bar, the title; past = 50 % opacity over an opaque base; tentative hatched; no checkbox. Timed task: 1 pt outline (`checkboxStroke`), 10 pt checkbox (read-only in phase 1), title 11.5, line emoji at the trailing edge; done = `doneText` + strike-through; open after its time: unchanged. A block (a span with no row inside) is its duration at 30 pt/h. The time never truncates, the title does.
- **DueMark** — a 22 pt row: 3 pt bar (`dueText` for a deadline, `checkboxStroke` otherwise) · checkbox · `Due 18:00` 11.5 semibold `dueText`, or `due 20:35` tertiary · title · line emoji. The only amber on the rail. Its gutter stays empty. One line in Today; two lines only under a 175-pt row.
- **PinnedRow** — any of the three outside the day window: a 22 pt row above or below the timeline, its time in the gutter; one from an earlier day keeps `Wed 23:00–07:00` in the row and leaves the gutter empty.
- **RailTimeGutter** — 40 pt at both widths: a row's start `HH:mm` 11 secondary, tabular; an end time 10 tertiary (under a block of 34 pt or more; at a duration line's end unless it ends at a gap or the window's end); `08:00` and `22:00` at the window's lines. A time the now label covers gives way. With checkpoints a set time is a ring of 7 (1.5, `secondary`) at the gutter's edge, full once it has been sent, its hour 10 `tertiary` beside it where nothing else stands.
- **RailGap** — 18 pt, a dotted 1.5 pt `checkboxStroke` stub and the range `11:55–14:15` 10.5 tertiary, 6 pt below the row above (its 2-pt spacing and 4) and 4 pt above the next; 40 pt with now inside.
- **DurationLine** — 2 pt at the gutter's edge, calendar colour (event) or secondary (task), 70 %; outer span only, down to the latest end of every span that starts inside it.
- **Nested span range** — `17:45–18:15`, 10.5 secondary, before the emoji.
- **NowMarker** — label `now` 9.5 over the time 10.5 semibold, accent, in the gutter; a 1.5 pt accent line across the rows in a gap or a 24 pt slot; a 7 pt accent dot on a duration line or a block's edge.
- **Selected** — a task selected in the list: its rows take the `selection` fill and a 1.5 pt accent ring.

### AllDayBar

20 pt (Week), 14 pt (Month), 28 pt (iPad): neutral fill, 3 pt calendar bar at the start, title, `all day · Family` in tertiary. Spans its days; in Month it continues across cells and shows the title once.

### FreeTimeFact

Plain text. Today: `4 events · 4 h in calendar · 1 h 15 min planned · ≈ 2 h 25 min free until 22:00` — `in calendar` and `planned` are whole-day totals, the free term is what remains of the day window from now (`screens/today.md` § Calendar). A future day (Week, iPad drag): the whole window, `2 events · 2 h in calendar · ≈ 12 h free`. The `planned` term appears only when tasks with a planned time and an estimate fall inside the day window. The `in calendar` term is left out at 0 min, when every event is tentative, free or all-day (owner, 2026-11-16). Compact form (iPhone Today): `4 h in calendar · ≈ 2 h 25 min free until 22:00`. Secondary colour, placed next to the task fact after a hairline. Never a comparison, a colour or a judgement word. Per-day form: `2 h 30 min in calendar`. Drag form (iPad): `≈ 11 h 30 min free`.

### NextEventRow

iPhone Today and widgets: 3 pt calendar bar · `Next · 17:00–18:00` (13, tertiary) · title 17 semibold (+ line emoji) · `in 40 min` 15 semibold. Followed by `+ 1 more today`.

## Take components (draft-4)

The owner's weekly take is a judgement, not a measurement. It must never look like one: no bars, no axis, no number. Artboard: `mockups/TakeStates.dc.html` (components + states). Paths for the four marks are in the mockup sources (`TKP` in the script block, 16 × 16 box).

### TakeMark

| Direction | Shape                                                              | SF Symbol (closest)           |
| --------- | ------------------------------------------------------------------ | ----------------------------- |
| Leap      | four-point spark, drawn 1.3× the nominal size, primary text colour | `sparkle`                     |
| Rise      | triangle pointing in the reading direction                         | `arrowtriangle.forward.fill`  |
| Steady    | dot                                                                | `circle.fill`                 |
| Dip       | triangle pointing against the reading direction                    | `arrowtriangle.backward.fill` |
| note only | three small dots — a draft with a note and no direction            | `ellipsis`                    |
| blank     | nothing is drawn                                                   | —                             |

**Rise and Dip marks are interim.** They will be redrawn in the next design round as terrain shapes that are not arrows (a rising slope, a falling slope). Until then the specs and mockups keep the current triangles.

- **One ink.** Rise, Steady and Dip use `secondary`; Leap uses `text`. No colour per direction, no red, no amber, no green. No new colour token.
- **Set vs draft.** Set (confirmed) = filled. Draft = outline only, dashed (`2.3 1.7` on the 16 pt box, stroke 1.5). Below 12 pt the dashes merge into a thin outline; filled vs hollow still separates the two.
- **Sizes** (nominal; Leap is 1.3×): Mac sparklines 9 · quarter strip 8 · Mac control and take history 11–12 · Mac metric card 16 · iPad control 13–15 · iPhone strip 14, direction buttons 15.
- Take marks mirror with the layout direction (right-to-left layouts mirror them).
- Accessibility: a mark never stands alone for VoiceOver. Strips are one element with a text value (`My take: W35 Rise, W36 Leap, …`); controls and chips carry the word.

### TakeChip

18 pt high, radius 5, mark 9 + word 11: `▶ Rise`. Confirmed = `chipFill`, no border. Draft = dashed 1 pt border, no fill, the word `draft`: `▷ Rise · draft`. On a project row it includes the week: `✦ Leap · W36`. Inline text form: `my take: Leap`. iPhone: 24 pt high, text 13.

### TakeControl

Four segments (mark + word) + a one-line note + `Confirm`.

|         | Mac                                    | iPad                                                                       | iPhone (capture sheet)                                    |
| ------- | -------------------------------------- | -------------------------------------------------------------------------- | --------------------------------------------------------- |
| Segment | 72 × 24, text 12                       | 78 × 44, text 13 (portrait: icon-only 46 × 44; expanded 142 × 44, text 15) | 4 buttons in a row, 56 high, mark above the word, text 13 |
| Note    | 26 high, grows when focused, text 12.5 | 44 high, text 15                                                           | 56 high, text 17                                          |
| Confirm | 24 high, accent fill                   | 44 high pill                                                               | — (drafts only)                                           |

States: empty (nothing selected) · prefilled from drafts (selected segment has a dashed outline, `Confirm` visible) · confirmed (selected segment raised, `✓ set Sun 4 Oct`) · focused (accent ring on the note, selection tint on the row). Segments are equal width, sized to the longest word of the UI language. Keys on Mac: `1`–`4`, `↩`, `⌘↩`.

### TakeHistoryRow

Grid 18 · 34 · flex: mark 12 · `W36` (11.5, tertiary, tabular) · direction (semibold) `— note` (wraps, never truncated), then a meta line (11, tertiary): `set Sun 6 Sep`, `set Tue 29 Sep · changed after the week ended`, or `draft · Mon 28 Sep`. Newest first.

### TakeDraftSheet

The capture sheet (`screens/iphone-quick-log.md` § My take): line chips (recent first) · one text field · four optional direction buttons · caption · `Save draft to <line>`. iPhone: bottom sheet ≈ 610 pt; iPad: popover 420 wide; Mac: the ⌘K command and `Add a note` in Line detail use a one-line field with `1`–`4`.

## Time components (draft-5)

ADR-0016's surfaces. Artboards: `mockups/TimerStates.dc.html` (start points, notices, marks), `MenuBarTimer`, `Today-Time`, `TimeDay`, `TimeWeek`. One new colour token, `workSegment` (`tokens.md`): the darkest step of the load hue, so work and everything else are two steps of one hue, never two meanings.

### ActivityTile

**Changed 2026-12-31** (`screens/overlay.md`, `screens/time.md` § Day): from now on the iPhone's alone.

The palette's unit: a line (neither nested nor paused), a pinned project or task, or a Life ops category. Mac 82 × 56, radius 9, `chipFill`: emoji 18 · name 11 (one line, tail truncation) · today's tracked time 10 (`—` when none). iPhone 72 high, four per row, radius 14, `cell` fill: emoji 24 · name 11.5 · time 10.5; a lock glyph 10 when it is one of the four Lock Screen places. Running: 1.5 pt (iPhone 2 pt) accent outline, `selection` fill, a 6 pt accent dot. VoiceOver: "Research, 1 hour 59 minutes today, start timer".

### TimerButton and RunningPill

**Changed 2026-12-31** (`screens/overlay.md`, `screens/time.md` § Day): on the wide Today the pill stands under `When`; ▶ stays at the end of the name.

- **TimerButton:** an 18 pt circle, `field` fill, 1 pt `fieldBorder`, `play.fill` 8 in accent. At the trailing edge of a row's name or title cell, on hover and on the selected row. Click = start (switch); ⌥-click = start alongside. Label "Start timer (⌘T)".
- **RunningPill:** replaces the button on the running subject: 18 high, radius 9, `selection` fill, a 6 pt accent dot and the elapsed `0:22` (11 semibold, tabular, accent). Paused: `chipFill`, `secondary` text and the pause glyph. A click pauses or resumes.

### RunningTimerRow

**Changed 2026-12-31** (`screens/overlay.md`, `screens/time.md` § Day): the iPhone's; on the Mac `CurrentBlock`.

Popover and iPhone Now: emoji badge (32 Mac, 40 iPhone) on the selection tint · title 13 semibold · subtitle 11 tertiary (`Workshop 2026 · since 14:38`, `· alongside`) · elapsed (20 Mac, 24 iPhone, semibold, tabular, accent) · pause and stop buttons (26 Mac, 36 iPhone). Up to three rows, earliest first. A marked session adds `clock.badge.questionmark` before the elapsed time.

### MenuBarTimerItem

**Changed 2026-12-31** (`screens/overlay.md`, `screens/time.md` § Day): while the overlay is on the screen, the mark alone. A question about a long record: `?` after the time.

MoonShine's mark (`screens/app-icon.md` § The menu bar mark), a template image of 18 × 18, stands first in every state: empty while nothing is counted, full with its light on the water while a timer runs. After it, 5 pt apart: emoji + `h:mm` (tabular) while one runs; + `+1` / `+2` with more; `clock.badge.questionmark` when marked. Paused: the empty mark, a pause glyph, emoji and time, all dimmed. The mark is one colour, never tinted, and never moves. Built with TM3, after a look on a real menu bar: on a notched screen, `emoji and time` without the mark is the way back (owner, 2026-12-25).

### SwitchNotice

**Changed 2026-12-31** (`screens/overlay.md`, `screens/time.md` § Day): in the overlay it is the pill's second row, with `Undo`; in MoonShine's own window the capsule in the status bar, as below.

Non-modal, about 8 s, never takes focus. Mac: a 22 pt capsule in the centre of the status bar, `band` fill, 1 pt `cardBorder`: `🤖 stopped` · a `Keep running` button · `⌘Z` hint; variants `🤖 🔬 stopped` (two stopped), `🤖 stopped (three at most)` (three ran and the start was alongside: the oldest stopped) and `🤖 🔬 🎻 stopped (three at most)` (three ran and the start was plain: all three stopped). Both "three at most" variants have no button: Keep running would need a fourth session (ADR-0016). iPhone: the Live Activity's bottom row, `🤖 stopped at 15:00 · 22 min` over `Keep running` and `Undo` (accent), Undo on the side away from the changing slot; taps ignored for its first 0.5 s; in the "three at most" cases only `Undo`. ⌘Z (Mac) and Undo (iPhone) undo the start in every variant.

### DayBalance

**Changed 2026-12-31** (`screens/overlay.md`, `screens/time.md` § Day): on the Mac it comes to Today with the phone's records in 3b; until then its bar stands in Time's inspector.

"Where did today go, so far." Rail card on Today (260 inner width, `card`, radius 10), compact in the menu bar popover (`band` fill, no card), and the summary strip of the Time view.

- Header `Today so far` (13 semibold) · `since 06:40 · 8 h 20 min` (11.5 tertiary). "Since" = the end of today's Sleep interval; without one, the day window's start (owner, 2026-10-28).
- **Bar**, 8 high, radius 4, 1 pt gaps: work (`workSegment`) · everything else (`loadSegment`) · not tracked (hatched with `hatch`), widths in proportion to "since … to now". No percentages.
- Legend: three rows with 8 pt swatches: `Work 5 h 24 min` · `Everything else 2 h 36 min` · `Not tracked 20 min`. With no work lines chosen, the work term and its segment are absent.
- **Day marks:** one row per line with a floor or a day portion today, **paused lines excluded** (a paused line is never shown as missing activity): emoji · name · today's time (tabular), under it `floor 3 h/day · 2 h 10 min to the floor` or `today’s 1 h is in` (11, tertiary) · a TimerButton.
- **Other time today:** the remaining lines and Life ops with time today (11.5, secondary).
- **Next free stretch** (from the calendar facts, `today.md` § Calendar) and at most one suggested start, an accent capsule `▶ 🧘 Core practice`: among the open marks (never a paused line), foundation lines first, then the line with the most left to its mark. Absent when no mark is open or no free stretch is left.
- Footer: `Tracked 8 h 15 min · by the clock 8 h · in parallel 15 min` (11, tertiary), over the same "since".

### TrackedBlock and SwitchCluster

**Changed 2026-12-31** (`screens/overlay.md`, `screens/time.md` § Day): replaced on the Mac by `CoreColumn and RecordRow`.

- **TrackedBlock:** on the Day rail (26 pt per hour, 100 wide) and in the Time view (42 pt per hour at 1×, 360 wide). Radius 3–4; fill `workSegment` or `loadSegment`; label text `segText`, on a work block `workSegmentText` (`tokens.json`). Label: emoji + name + duration from 24 pt, emoji + duration from 11 pt, nothing below. Parallel sessions split the lane in two or three. Running: 1.5 pt accent outline. Selected: 2 pt accent outline + edge handles. Edited: pencil glyph; from a calendar event: calendar glyph; marked: dashed outline + `clock.badge.questionmark`.
- **SwitchCluster:** a run of 3 or more consecutive intervals, each under 20 min, gaps under 5 min, no parallel session: one block, one slice per interval with 1 pt between, one label on a `card` chip: the subjects' emoji by share and `15 intervals`. Selecting it lists the intervals; at 4× in the Time view it dissolves into blocks once every member is at least 11 pt.
- **Gap:** hatched (`hatch`) between intervals after the day so far began.

### IntervalRow

**Changed 2026-12-31** (`screens/overlay.md`, `screens/time.md` § Day): replaced on the Mac by `CoreColumn and RecordRow`.

Time view inspector and iPhone Day. Mac 23 high: time range 12 tabular · emoji · subject · minutes (right). iPhone 56 high: start over end · emoji 20 · title over line · duration 14 semibold; swipe `Change` (accent) · `Split` · `Delete` (neutral fills, never red). Cluster row: `15 intervals` + the shares, a chevron. Gap row: hatched, `Not tracked · 20 min`, `Fill…`.

### TimeCell (week table)

22 high, `h:mm` 12 tabular, right-aligned, empty at zero. Today's column on `track` (a running period). Selected: `selection` fill + 1.5 pt accent outline. Two sources: `square.on.square` 10 in `secondary` at the cell's leading top corner, with the tooltip "Two sources: MoonShine and the workbook".

## Reminders strip (draft-5)

### ReminderStrip and ReminderChip

Today, above the Anchors strip (`screens/today.md` § Reminders). Strip: one row, 36 pt, `band` fill, hairline below; `bell` 12 + `Reminders` 12 semibold in `secondary`. Chip: `card` fill, 1 pt `cardBorder`, radius 6, 24 high, padding 0 × 9, line emoji 12 + text 12.5, max 240 wide. A chip never shrinks to fit: those that do not fit whole go behind `+N more` (accent text); only one reminder wider than 240 truncates. Opened: chips wrap; the last chip is `Show less`. `+N more` and `Show less` are ordinary focusable chips: ↵ or a click opens or closes; ←/→ only move between chips; Space does nothing. No checkbox, count, estimate, due styling or amber.

## Period components (draft-5)

ADR-0019 practice targets and ADR-0020 quotas share one period engine; they share their look too. Artboard: `Lines-Periods`.

### PracticeTarget

Text, not a chip: `diary 4 of 5 · this week` (11.5), one line per target; under them the streak `4 weeks in a row` (11, tertiary) from 2 periods. Partly read: `at least 4 of 5 · this week`; unavailable: `4 of 5 · as of Tue`. Entries sparkline: one neutral series (`chipText` at 55 %), 11 wide bars, a dashed `secondary` rule at the weekly target, the current week partial.

### QuotaChip

18 high, radius 5, padding 1 × 7, text 11: met `2 of 2 ✓` (`chipFill`, `secondary`); open `0 of 1 · this week` (`chipFill`, `chipText`); time `time · 1 of 4 · by Sun` (neutral: `chipFill`, `chipText`; strong: `dueFill`, `dueText`, semibold); short last period `last week: 1 of 2` (neutral or strong as time); carried `2 of 2 ✓ (carried)`. On a Lines row the task title sits above it (11, tertiary).

### BudgetCell (draft-5)

On Lines, from `lines-2.md`, the cell is a week's number, `h:mm`, and the floor's words follow the name. The forms with words below stay for Line detail, Time and the reviews.

`6 h / week`; `floor 3 h/day` for a foundation line; a weekly budget with a floor on a line that is not foundation: `4 h / week` over `floor 20 min/day` (11, `secondary`); a floor and no weekly budget on a line that is not foundation: `floor 30 min/day` alone; `by entries` (tertiary) for a practice line; `—` when unset. Floor format: `screens/lines.md` § Draft-5.

## HorizonRung (Horizons)

A note on the ladder: its name 11.5 (`horizonDate`) in the column of the lines' names, its phrase (`horizonPhrase`) on the edge of the lines' reasons, on one baseline. Without a phrase the note's title, 14 `secondary`. Never cut. Line height 1.26 from 24 up, 1.32 below. Chosen: `selection` 4 pt around the phrase, corner radius 3. Above the lowest rung half to eight tenths of the upper phrase's size as air.

## HorizonRow (Horizons)

A line across four columns on one baseline: emoji and name · its reason `tertiary` · the year's goals · the quarter's. 12 or 13 pt, 19.25, 22.5 or 26 from line to line, no hairline, 5 pt more between tiers (HZ-2). Name `text` with a goal, `secondary` without, `paused`. Goals: starred `text`, others `secondary`, up to three lines each. In the place of a goal that stands in another row: that line's emoji, `text`; without one the line's name, `tertiary`; for a goal without a line `•`, `tertiary` (owner, 2026-12-30). `in focus` `tertiary`. An empty cell is the only "nothing". Chosen: `selection` around the text of the cell, as on a rung.

## Private mode

`screens/private-mode.md`. The views draw what they are given: the names and numbers are masked in Core.

### HiddenName

A dot of 8, `checkboxStroke`, in the emoji's place · the shown name, regular, `secondary` (a name of his own: `text`). In Top 3 15 regular, without a second line. Struck through like any task when done.

### HiddenNumber

`•••` in `tertiary`, at the edge where the number stood; its column keeps its width. Tooltip `Hidden in private mode · ⇧⌘H`; a click opens the eye's question.

### RhythmMarks

In place of the bars of hours: a mark of the bars' width, 5 high, radius 1.5, `hoursMark`, centred in the row, for each week with something in it. Counts (sessions, tasks) keep their bars.

### VeilBar

9 high (7 on the timeline, 11 in Top 3), radius of half its height, `veil`. Its width comes from the place of the row on the page, six widths in turn, never from the text.

### EyeButton

A capsule of 28 like the toolbar's other groups, one glyph of 15 (SF Symbol `eye.slash`). Off: `secondary`. On: pressed, `control` with the glyph in accent. Beside a meeting: glyph in `text` and the word `Hide ⇧⌘H`.

### PrivateBadge (status bar)

The outline badge of "Demo data" with the glyph at 11 and `Private` 12 medium.

### SwitchFact (Settings → Assistant)

A fact under `What goes` with its switch at the end of its row, 26 high. Off, or while access is off, the sentence is `secondary`; the switch keeps its state at 45 % while access is off.

## Coach components

`screens/coach.md`, `screens/checkpoints.md`.

### AgreedTime

`16:10–17:00`, 12 medium `text`, tabular. Under it one state, 12: `● 0:12` semibold accent with a dot of 6 · the `DueBadge` · `overlaps 14:00` · `was 10:10` in `secondary`; the first that applies.

### TopPlaceRow (Today's three places)

TaskRow's _top three_ with an agreement: AgreedTime in `When`; the main thing 17 semibold, up to two lines, emoji 15; the others 15 medium. Padding 6 or 5 above and below, a second line 12 `secondary`, `from the chat` at its end.

### AgreementBlock (day timeline)

A `DayRailRow` with an outline of 1.5 `text`, radius 3, on `window`: checkbox 10 when it has a task · title 11.5 semibold · line emoji. Over like every row that has passed. Its height and its place are those of a timed task of the same length; the task's planned time is not drawn.

### AgreeLine

A row of the list. At rest 28 high: `plus` 13 · `Agree on a time…` in `tertiary` · `⌥⌘A` 11 under `When`. Open: a field of 26 in the Task column, the reading in the row's own columns (emoji, length, AgreedTime), facts 12 `secondary` under the field, a refusal in `text` medium with a ring of 1.5, as in Add time. A proposed time is `tertiary` until → takes it.

### CoachQuestionView

308 wide and up. Emoji and numbers in a column of 24, all text on the edge after it. The thing: title 13 semibold, up to two lines; AgreedTime and one fact 12; `next: …` 12. The question 17 or 15 semibold. Answers: rows of 28 (46 with a second line), number 12 `tertiary`, a fact at the end 12 `secondary`; the chosen one on `selection`, radius 6, 8 pt wider on both sides. A field: 26 high, label 62 wide. Foot: a hairline, `0 Not today` 12 `secondary`, `esc later` 11 `tertiary`.

### CoachPanel

CoachQuestionView in a panel: 340 wide, 400 with the month's numbers, padding 16, radius 14, `sheet`, the overlay's shadow; 12 from the right edge and the menu bar, where banners come.

### HoursRow

The hours from the day window's start to the quiet hour in one row of 21, over a hairline with every second hour 10 `tertiary`: events as `chipFill` with their calendar's bar, anchors in pencil, agreements in ink with their emoji from 40 minutes on, now in accent. Not compressed.

### StillOpenBlock

The first block of the day's column: header 13 semibold with the next hour 12 `secondary` at the end; up to four rows of 24: emoji 24 · name · one fact 12 `secondary` or a `DueBadge`. No frame.

### MonthNumbers

The facts of a month's last day, in the window of 400: a grid of emoji 24 · name · budget 52 · three months of 48, all numbers at the trailing edge and tabular. Header: title 13 semibold, `hours a week` under it, budget and months 11.5 `tertiary`, this month `text` semibold. A line: 13, its numbers 12.5 `secondary`, this month `text` medium; under it `days with 2 h` and its numbers 11.5. His own numbers under a hairline from the text's edge on. In private mode every number, the budget and the floor's length are `•••`.

## The panel

`screens/overlay.md`, `screens/focus.md`. One panel for the overlay, the menu bar and the coach's question; the coach's view in it is `CoachQuestionView`.

### Pill

36 high, radius 18, `sheet`, as wide as its words, 240 at most. Emoji 15 · name 12.5 medium, truncated · time 12.5 semibold, tabular, `text`. At its end one sign: a dot of 7 in accent · a background's emoji after a hairline · `+1` · `?` in accent. Grey and regular when nothing runs. A second row of 32 for eight seconds: 12 `secondary` and up to two `PillButton`s (22 high, `chipFill`, 12 medium). Its shadow is the window's own.

### CurrentBlock

Emoji in a column of 24 · title 14 semibold, up to two lines · time 17 semibold, tabular. Under the title, over the whole width: line · since · estimate 12 `secondary`; `next: …` 12. Buttons: `Focus` with its key, pause and stop as circles of 24. A second session or the background: a row of 30 on `band`.

### PlaceRow

28 high, radius 6: number 12 `tertiary` in 17 · emoji 13.5 in 23 · name 13. Two columns of five. Chosen: `selection`. A background activity has a thin line as its sign at the end. In the typed list the line's name stands at the end, 12 `secondary`.

### FocusPanel

340 wide, padding 14 × 16: title 14 semibold · time 17 semibold with `until 13:55` 11.5 `secondary` under it · `next:` and `then:` 12.5, their labels `secondary`. A deadline: a row of 36 under a hairline with the `DueBadge`.

### CoreColumn and RecordRow (Time, Day)

A column of 84 to scale: a layer for each record, `workSegment` or `loadSegment`, radius 2, 1 pt apart, at least 1.5 high. A background is a line of 5 at its leading side that takes the whole width where nothing lies on it. A gap is hatched. Beside it rows of 18: times 12.5 `secondary`, tabular · emoji · name 12.5, semibold from 30 minutes on · one fact in `secondary` · minutes. A leader of 1 pt in `checkboxStroke` from the middle of the layer to its row.

## First steps

`screens/first-setup.md`.

### SortedTwice (the first window)

700 wide: on the left eight tasks, rows of 29; at 400 the same under four names, rows of 25, heads 13 semibold. A thin line, `checkboxStroke`, joins each to itself, from the end of its title. Under it a week as a strip of 20: `loadSegment` for sleep and everything else, `hoursMark` for lines. One accessibility element.

### FirstStepsList

At the foot of the sidebar. Head 11.5 semibold `secondary`. A step 12.5; its answer under it 11.5 `secondary`, one line. The one he is at: 600, on the views' selection. The later ones `tertiary`, under a hairline with `when you like` 11. Folded: `First steps` 12.5, the next one 11.5 `secondary`, a chevron.

### SetupPage

The head of 56 with `Not Now` and the accent button; the question 21 regular in `text`, a sentence under it 13 `secondary`; answers under it; a rail of 320–420 for what they change.

### FoundRow and Shelf

FoundRow, 34: folder or project sign 14 `tertiary` · name 13 · open tasks 12 `secondary` · eight marks of 6 in `progress` · at the end the emoji of its line, or `Take` in accent on the chosen row. A taken name is `secondary`. Shelf: four groups, name 12.5 semibold with its meaning 12 `tertiary`; places of 34, name 13.5, the folder's name at the end 12 `tertiary`. The place a name would take: a dashed line in accent. A free place: a dashed line in `checkboxStroke`.

### NameQuestion

`What is it part of?` 21 · the name 30 semibold · its facts 13 `secondary`, the hours in `text` · ten places in two columns, rows of 38: the digit in a square of 20, emoji, name 13.5 · the field and `Not now` · what comes then, what was said, 12.5. Used for folders, for names in a time log and behind `Not mapped`.

### MendRow

The number 13 semibold `tertiary` in 26 · the title 13.5 semibold, file and line at its end 12 `secondary` · the sentence 12.5 `secondary` · on `field`, radius 7, two lines of SF Mono 12: as it stands `secondary`, as it has to be `text` after an arrow; at the end `Copy`. No colour says that something is wrong.

### EmptyPage

In the middle of the page, 420 wide: the view's sign 28 `tertiary`, one sentence 13 `secondary`, at most one button.

## EveryDayTable (Add time)

Heading 20: the name 12.5 semibold, the days 11 `tertiary`, the head's day semibold in `text`. Rows 25: names in 136 (a time has its sign: `sunrise`, `figure.stand`, `bed.double`; an activity its line's emoji), then three days of 184 each. A cell is a field of 92 × 21, radius 5; 6 pt beside it what follows, 11.5 `tertiary`, tabular, with a sign of 11 (`moon`, `bed.double`, `iphone`). Empty `field`, no outline · keyboard 2 pt accent ring on `window` · typed `selection` with 1 pt dashed accent · stored no box · refused 1.5 pt ring in `text` · the value that goes, struck. One line of 20 under the rows, 11.5 `secondary`, always there.

## AddTimeStrip

33 high: a lane of 13, radius 2.5, 1 pt between blocks; 2 pt under it a lane of 5 for what runs in parallel; the hours every three, 10 `tertiary`; now, a rule of 1.5 in accent with its time among the hours. The entry chosen in the list: 1.5 pt accent ring.

## Changed by the design rounds of 2026-12-24

- **DueBadge:** in Week's strip the badge says `Due` (`2 due`), 10.5, without a time, on the day of the deadline (`week-2.md`).
- **EventRow:** the compact variant (Week columns) goes. In Week an event is a `WeekRow`: start time, calendar bar, title, the calendar's name, its length without `≈`.
- **AllDayBar:** `20 pt (Week)` becomes `16 pt (Week's strip)`.
- **TaskRow, on Today** (`today-wide.md`): the columns are checkbox 30 · emoji 24 (in the Task cell) · title · project 120–270 (absent when there is no room) · estimate 84 · When 96. New states: _top three_ (46 high, title 15 semibold, a second line 12 `secondary` with the line and its starred goal); _dimmed_ (30 %, while a goal that it doesn't serve is chosen; a `DueBadge` never dims); done = check on `doneText`.
- **TraceChip:** on Today plain text without a chip, as built; the header holds the line and the artifact, the row the project.
- **LineGroupHeader:** the artifact is the line's starred goal of the quarter, `★ Second revision sent` 12 `secondary`, else the trace's artifact 12 `tertiary`. Only for lines with two tasks or more.
- **AnchorStrip:** no chip fill: check 14, title 12.5, emoji, 13 pt apart. When they don't fit whole: the done ones without their title, then the open ones without their emoji, then titles cut at the tail.
- **QuarterFocusCard, QuietLineCard, NoActivityCard:** on Today replaced by GoalRow and QuietRow. The rules of what they show stay.
- **MetricCard,** its **Hours strip** and its **Rule labels:** gone with the card (`line-activities.md`); LineWeeks takes their place. Its marks of the hours take `#7F93B9` in light (3.1:1; owner, 2026-12-24).
