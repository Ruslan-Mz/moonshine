---
title: Time — the day by the clock and the week table
status: draft-5
date: 2026-10-28
slice: Time view, phase 2 slices P2-RV, X5 and TM5 (docs/specs/phase-2-plan.md; ADR-0016)
artboards:
  [
    mockups/TimeDay2.dc.html,
    mockups/TimeDay2-1100-RU.dc.html,
    mockups/TimeDay2-Ways.dc.html,
    mockups/TimeWeek.dc.html,
    "+ -Dark variants",
  ]
related:
  - "[[0016-time-tracking-interval-entries-one-timer-sources-reconciled]]"
  - "[[timer-mac]]"
  - "[[today]]"
---

# Time (draft-5)

The evening and week view of ADR-0016 § The day by the clock: what the day actually was, interval by interval, next to the calendar and the planned tasks, with editing; and the week as a table of lines by days, which reads like the workbook's grid. A sidebar view **Time** (⌘6; ⌘5 stays reserved for Plan; owner, 2026-10-28) with two modes, `Day | Week`.

Week answers what each day holds and what could still go there (`week-2.md`); Time answers where the hours went, line by day. Week's caption Hours by day opens this view on the week shown there.

Both modes count by ADR-0016: a line's time is the full duration of its own entries; the day's clock time is the union of all intervals; **in parallel** = timed entries in full − by the clock (entries without clock times, such as the workbook's, are never parallel; ADR-0016's note of 2026-12-12). Every place a day total appears names which one it is.

## Day (`TimeDay2`, Thu 4 March)

Drawn again 2026-12-31, draft-2. `TimeDay` is history (`overlay.md` § October). The lanes' open question is answered: the axis here is true, not compressed, and its height is the rows'.

### On its own (before there is a timer on this Mac)

Time's Day needs no timer here. It is of use from the first day whose export is there, and it is built before TM1.

|                                  | Before TM1                                                                                                                                                                     | With TM1                                                            |
| -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------- |
| The records                      | the phone's and the typed ones (Add time, Log by text)                                                                                                                         | this Mac's too                                                      |
| Changing one                     | nothing here in the first version, which is read only, the typed ones too (owner, 2027-01-01): a typed one is changed in Add time's day list (U-19a), a phone's in aTimeLogger | this Mac's and the typed ones, with TM5                             |
| `Not tracked`                    | a gap between two records                                                                                                                                                      | also what a start on one device ended on the other, with `Count it` |
| The background                   | by its mark in the mapping file (`background: true`)                                                                                                                           | the same                                                            |
| Two at once                      | when the phone ran two, or a typed one lies over another                                                                                                                       | the same                                                            |
| At the foot of the inspector     | `The phone’s export of Thu 21:41`                                                                                                                                              | `The phone’s export of Thu 21:41, and this Mac`                     |
| A day the phone hasn't given yet | the typed records alone, `On this Mac · 2 records`                                                                                                                             | this Mac's and the typed ones                                       |

Which lines are work is asked here, where the bar of the day first shows it.

### Layout (`TimeDay2`)

**Every record has its name, without zooming.** A day of forty records has eighteen shorter than a quarter of an hour. To scale they are slivers. So the names leave the blocks: the layers stand to scale in a narrow column, and beside it the records are rows, evenly spaced, each led to its layer. It is how a geologist writes a drill core: thin strata keep their thickness, and their names their size.

| `TimeDay2-Ways`, the same forty   | Named                    |                                                           |
| --------------------------------- | ------------------------ | --------------------------------------------------------- |
| October: to scale, 42 pt an hour  | 8, and 12 more by a sign | clusters and a zoom had to make up for it                 |
| a page of music, two hours a line | 18 in full               | the best to drag in; a record breaks at the end of a line |
| **a core (taken)**                | **40, with both times**  | the shape of the day in the column, its text beside it    |

- **Toolbar:** `Time`, subtitle `Thursday, 4 March · 40 records · 14 h 35 min by the clock · 2 h 3 min in parallel` (the last one from 1200 pt on); `Day | Week`; `‹ Thu 4 Mar ›` (⌘← ⌘→); `Add Time` (⌘L).
- **From the left:** hours 44 · **Plan** 190 (170 in a narrow window), events and timed tasks at their height, planned in outline · the background's line 8 · **Tracked**, the column, 84 · the leaders 40 · the rows, all the rest.
- **The scale is what the rows need:** the height of the window over the time from waking to the last record, and never less than 18 pt for a row. At 1440 × 900 forty-two rows stand without scrolling; with more, or in a small window, the page scrolls and the scale grows.
- **A row stands as near to its layer as its neighbours let it:** the sum of the squared distances is the smallest, the order is kept.
- **Names from half an hour on are semibold,** so the eye finds in the list what is big in the column.
- **Beside the name, one fact:** the task (`Second revision` _Answer reviewer two_), `in the background`, or a floor that was reached here, `20 min are in · 16:12`. A floor not reached says nothing.
- **The background** has one row, at its start, and its line along the others; where nothing lies on it the line is as wide as the column.
- **Two at once** share the column's width for as long as they do; each has its row.
- **Not tracked** is a hatched layer with a row. If a start on one device ended what ran on the other (`overlay.md` § One hour on two devices), the row says what that was, `Not tracked · on the phone: Tea`, and `Count it` gives it back. Both records stay stored as they came; a row shows what counts.
- **Hours without clock times** (typed as minutes) stand under the last row, `Without a time`, with no layer.
- **Sleep** before waking is one pinned row on top.
- **Today** has the accent line of now through Plan and the column.

**A day the phone hasn't given yet** has what this Mac holds, its own records and the typed ones, and the page says it: `On this Mac · 4 records`, and under the rows `The phone’s records come with its next export. The last one: Wed 3 Mar, 21:52`. No `Not tracked` and no sums of the day then: what isn't known isn't missing.

### Inspector (320)

- **The day,** always: from waking to the last record, the bar of four parts, `Lines` · `Life ops` · `Not mapped` (only with some) · `Not tracked` (owner, 2027-01-01, TD: `Work` and `Everything else` wait for a setting of which lines are work), then the lines with most time first, nine and `12 more`. The bar gives each minute to what lay on top; a line has all its hours, and a background says how much of them was under others.
- **The chosen record** on top of it: its times, its name and line, the fields of § Editing, and where it comes from, in one or two sentences: `From this Mac. The timer ran until 17:20. On the phone 💪 Stretching began at 17:01, so it counts until then.` On top stand the times that count, in the fields the times that are stored: here 16:06–17:01 over an end of 17:20.
- **A record of the phone's is read, not edited:** the next export would bring it back. It has its times, its line, where it comes from, and in place of the fields `Change it in aTimeLogger, then export again` (`TimerStates2`). No `Split…`, no `Delete`, no handles in the column; ↩ and ⌫ do nothing, and the status bar doesn't name them. Those are for records from this Mac and typed ones, and come with TM5; until then every record here is read.

### Editing

- Commands of ADR-0016, each undoable with ⌘Z: `EditTimeEntry` (fields, edge drag), `SplitTimeEntry`, `DeleteTimeEntry` (TM5); `LogTime` (`Fill…`) with its own slice, after phase 2.
- The chosen layer has handles, unless it is the phone's; a drag snaps to 5 minutes, ⌥ goes by the minute, and the fields take any time. There is no zoom: the names don't need it, and a time is typed faster than aimed at.
- **An edit never overlaps silently** (ADR-0016): `New end 15:30 overlaps 🎻 Violin 15:20–15:40 by 10 min.` · `Trim 🎻 Violin to 15:30–15:40` · `Cancel` (`TimerStates`).
- Deleting leaves a gap; from the slice that builds it, `Fill…` gives it to a neighbour or a new subject.

## Week (`TimeWeek`, week 40 so far)

### Layout

- **Toolbar:** subtitle `Week 40 · 28 Sep – 4 Oct · so far · Tracked 90 h 45 min · by the clock 90 h · in parallel 45 min`; `Day | Week`; `‹ This week ›`.
- **Table** (`TimeCell`): Line 184 · one column per day 64 · Week 92 · Budget 140. Rows 22, grouped by tier (Foundation · Active this season · Maintenance), then **Life ops** with one row per category that has time this week. Cells are `h:mm`, tabular, right-aligned; empty when zero. Today's column is on the `track` fill (a running period, `principles.md` § Charts), headed `Thu 1` on every day and at every width; `so far` is in its tooltip and VoiceOver label (owner, 2026-12-14, PR #100 round 1: a header that read `so far` on one weekday and not another, by fractions of a point, would read as a bug). Future days are empty.
- **Week** column: the line's total, `21 h 40 min`. **Budget** column: only numbers the owner set (CLAUDE.md rule 8): `6 h / week`, `floor 3 h/day`, `4 h / week · floor 20 min/day`. The two columns are never joined by a word, a colour or a bar; the owner compares them. Lines sets them on one ruler, for all lines at once (`lines-2.md`).
- **Work row** (after the groups): the work lines' sum per day with the `workSegment` swatch, `Work 🤖 🔬`.
- **Totals:** Tracked · By the clock · In parallel · Not tracked (the day so far minus by the clock) · Intervals; and under them one line of definitions.
- Nested lines have no row: their time is on the parent (ADR-0019). A paused line appears only when it has time that week.

### Two sources (ADR-0016)

- A cell whose (day, line) has native and workbook entries that differ by more than the tolerance carries a small `square.on.square` glyph. MoonShine's total is the one counted until the owner chooses; the two are never added.
- **Selecting the cell** shows, in the inspector: the totals of both (`MoonShine (timer) 5 h 40 min` · `Workbook 6 h`), the sentence `They differ by 20 min, more than the 10-min tolerance. MoonShine’s 5 h 40 min is counted until you choose; the two are never added.`, and the choices: `Keep MoonShine` · `Keep the workbook` · `Keep both — different sessions` · `The workbook’s total is right (+20 min)` (offered only when the workbook's total is larger).
- The toolbar shows `Two sources · N` while any pair is open; it steps through them (the reconcile list of ADR-0016).
- This choice ships in its own slice, **Time reconcile**, right after Timer (Mac) (owner, 2026-10-28; `docs/ROADMAP.md`, ADR-0016 amendment 2026-10-28). Until then the cell mark shows and MoonShine's total counts; the choices are not offered.

### Inspector (300)

The selected cell: `🤖 AI/ML · Mon 28 Sep`, `5 h 40 min · 9 intervals · timer`, then by project and task (`Eval toolkit 3 h 10 min`, under it `Eval harness — deterministic seeds 2 h 25 min`; `Paper reading 1 h`; `the line only 1 h 30 min`), then Two sources when the cell has them. Keys: `↑↓←→ cell · ↩ open the day · ⌘← ⌘→ week · ⌘Z undo`.

### Decided for X5 (owner, 2026-12-12)

X5 builds the Week mode alone, over the stored entries; the rest of this section is still the target.

1. **Absence.** Core computes By the clock (the union of a day's intervals), In parallel (the clock entries' minutes less that union) and Intervals from any entry with clock times. While no entry of the shown week has them, all three and Not tracked are absent, not zero: the totals show the Tracked row only, and, when the week has entries, one line: `By the clock, in parallel, not tracked and intervals need start and end times; these hours have none.` With clock entries the three rows show; Not tracked stays absent until a slice shows it from the day's wake (`DayBoundaries.resolve`, in Core since LT2b, had no reader until TD-1's `TimeDay`), with `Not tracked needs the day's wake time.` The definitions line names only the rows shown.
2. **Day | Week** is hidden until Time's Day, which comes before TM1 (§ On its own; until 2026-12-31: TM5), or P2-RV adds Day or Routine; the slice that comes first also builds Time's half of the keys below. ⌃⌘1 / ⌃⌘2 are registered by the review's `Quarter` and `Year` (PR #102 round 1); since U-8 they open the review from any screen, Time included (owner, 2026-12-22). Once Time's modes exist, the pair switches them on Time and opens the review from every other screen; TM5 builds Time's half (owner, 2026-12-22, PR #116 round 1).
3. **The inspector** lists a workbook cell's entries by workbook group, items most minutes first (`Group › Item` with its section only when the cell spans several sections); the Week column's cell does the same for the week. MoonShine's side lists its named items, most minutes first: aTimeLogger's activities and typed or dictated names (AT-b), each spelling as it is written, untrimmed, since this list is where the owner sees what a mapping rule must name (owner, PR #124 round 1); each side's total line sits directly above its own items, MoonShine's first (owner, PR #113 round 1); the Not mapped list, which has no totals, names each side above its items when both have some. Projects and tasks of native entries come with LT4. The Not mapped hint names the mapping file its items come from: `excel-mapping.yaml` for workbook labels, `atimelogger-mapping.yaml` only when an aTimeLogger activity is among them; typed or dictated names get no hint, since their line comes from the add-time window (LT2c; owner, PR #113 round 1). The two-sources block shows both totals and the sentence, without the choices. Keys shown: `↑↓←→ cell · ⌥→ ⌥← activities · ⌘← ⌘→ week` (⌥→ ⌥← since U-10, item 11; ↩ and ⌘Z come with Day and editing).
4. **Edges.** Entries are per day, so a week across two month sheets needs nothing. Today's column is on `track`, headed `Thu 1`, with `so far` in its tooltip and VoiceOver label; the subtitle says `so far` (amended by the owner, 2026-12-14, U-6 and PR #100 round 1: the full form fits the 64 pt column on some days and not others). A week with no entry keeps its rows with empty cells and says `No hours stored for this week.` ‹ stops at the first whole ISO week inside the days the app reads (365 days back and at least to 1 January of last year, R1-Y C1, owner 2026-12-14; or further to the store's first completion), › at this week. When stored hours can't be read, `Stored hours can't be read — totals may be short` replaces the empty-week line, and stands under a week with entries.
5. **Not mapped:** one row after Life ops, both sides added, counted in Tracked, only when the week has some. Its labels are in the inspector; with nothing selected the inspector shows the week's unmapped list and the hint of each side that has items in it (item 3), else `Select a cell to see its entries.`
6. **Life ops rows:** the nine defaults (Leaks last, LT2c-5) in their order with `copy.md`'s names, then other keys the mapping names, as written, then `Uncategorised`; only categories with time that week. No emoji before TM6.
7. **Budget:** only the vault numbers, rounded to whole minutes first, worded as logged durations (`4 h / week · floor 20 min/day`); a value that rounds to none shows nothing. The Week column reads `21 h 40 min`.
8. **Tiers** as drawn: Foundation, Active this season, Maintenance with every line, then `Not in focus — on purpose` only for paused lines with time. No Work row before TM3. Entries on a line the workspace no longer lists go to `Lines no longer listed`, only with time.
9. **Widths** as § Narrow windows; the pinned Line column and the scrolling days sit in one vertical scroll.
10. **Demo** carries an invented workbook (`design/demo-data.md` § Draft-5, "Demo's workbook"): lines, Life ops, Not mapped and Tracked, with the absence line. Its timer entries, clock totals and two-sources cell come with TM1.
11. **A row's activities** (U-10; owner, 2026-12-24, `u10-decisions.md`). A line's, a Life ops category's and Not mapped's row opens into one row per activity: an aTimeLogger activity, a workbook item or a typed or dictated name, one name whatever its source, trimmed (a trailing space is the same activity). The joining is for reading only: `atimelogger-mapping.yaml` matches names exactly (the workbook mapping compares trimmed labels, `docs/discovery/excel-contract.md`), and the row's own inspector shows each spelling as it is written (owner, PR #124 round 1). Each day counts the side the row counts that day (native over the workbook), so an activity's cells always add up to the row's and the 1 January change from the workbook to aTimeLogger counts nothing twice; Not mapped adds both sides, as its row does. A native entry with no name goes to `Unnamed`, always last; the others go most minutes in the week first, then by name, with no cut. A name with no counted minute that week draws no row. Only a row with two or more activities that week opens; `Lines no longer listed` never does. The chevron (`chevron.right` / `chevron.down`, 10 pt) starts the Line column, and every other data row keeps its room; an activity's name sits under its row's, indented 16 pt, its figures in the secondary colour at the same 22 pt height, with no two-sources mark and no budget. Open rows are one set for the app (`@AppStorage`), kept across weeks and restarts, changed only by opening or closing a row; in Demo a line's open row does not outlive a relaunch, since Demo makes its lines anew, and Live keeps it (owner, PR #124 round 1). ↑↓ move over activities too; ⌥→ opens the chosen row, ⌥← closes it, and on an activity closes its row and chooses it; ⌥ with an arrow never moves a cell. A chosen activity whose row closes, or that an import takes away, leaves the choice on its row. The inspector names it `🤖 AI/ML › Paper reading · Mon 28 Sep` and lists only that activity's entries on the counted side, so it equals the cell, with no two-sources block. VoiceOver: the chevron is `Show activities` / `Hide activities`, an activity row reads `Paper reading, in 🤖 AI/ML`. On Demo, 🤖 AI/ML opens into Eval toolkit and Paper reading; Not mapped has only Woodwork and does not open.

12. **Copy** (U-15): `Copy` (`doc.on.doc`) in the toolbar and Edit ▸ `Copy Week as Markdown`, ⇧⌘C, copy the shown week's hours as Markdown for the planning chat, at once, to this Mac's clipboard only; the status bar says `Week 41 copied, 31 lines` in its freshness place for 5 s. Both are off on every other screen. The text and what it leaves to the weekly review: `weekly-review.md` § The copied text, "Its hours part first".

**From Line detail** (`line-activities.md`, 2026-12-24): ↵ on Hours or on an activity opens this view on that week, the line's row open and the same cell chosen. It adds the row to the open ones, as ⌥→ does.

- **Nothing to show yet:** `EmptyPage` with the sentence of `first-setup.md` § A page with nothing to show yet. In the sidebar the view is `tertiary`.

## Narrow windows

`principles.md`: the window must work at 1100 × 700; the inspector stays shown and hides with ⌃⌘I (owner, 2026-10-27), and columns truncate.

- **Week:** the day columns shrink from 64 to 52, Week from 92 to 80, Budget from 140 to 90 (tail truncation, the full text in a tooltip), Line from 184 to 140: 674 in all. In the narrow widths today's header reads `Thu 1` with its track fill, and `so far` moves to its tooltip and VoiceOver label (owner, 2026-12-12, PR #97 round 1); since U-6 it does at every width (§ Layout). At 1100 × 700 with the inspector hidden (864 for the table) every column shows; with it shown (564) the Line column stays pinned and the day columns scroll sideways.
- **Day:** at 1100 × 700 with the inspector hidden the rows have 380 pt and the page scrolls (`TimeDay2-1100-RU`). With the inspector the Plan leaves first, then the leaders shrink to 24.
- Nothing is dropped and no other text changes; cells keep `h:mm`.

## Data

- Entries of the shown day or week (`TimeEntry`), sessions still running, events and timed tasks of the day (as the Day rail), floors and day portions (ADR-0016 § Nudges).
- Day boundaries: local days; an interval across midnight is split at stop (ADR-0016), so the night's Sleep is two entries.
- Tracked, by the clock, in parallel and not tracked are computed in Core; the view only displays them.

## SwiftUI

Day: a `ScrollView` with a fixed-height `ZStack` timeline, blocks placed with top padding from minutes (as `DayRail` since U-2: an offset moves the drawing but not the frame, so a tooltip would stay at the old place), `TimelineView(.everyMinute)` for "now" and the running block; the inspector is `.inspector`. Week: `Grid` (not `Table`: the cells are uniform and the column count is fixed), `.monospacedDigit()`.

## Acceptance

- [ ] Every number on `TimeDay2` derives from `design/demo-data.md` § A timer at the desk (Thursday 4 March: 40 records, `14 h 35 min by the clock · 2 h 3 min in parallel`), and every number on `TimeWeek` from its § Draft-5 (`90 h 45 min · 90 h · 45 min` for the week so far). X5 (2026-12-12): the Week artboard's line, Life ops and per-day Tracked figures come from Demo's workbook (Tuesday and the week add Woodwork's 30 min); the clock totals and the two-sources cell wait for TM1's Demo timer entries.
- [ ] On `demo-data.md`'s Thursday every one of the forty records shows its name and both times at 1440 × 900 without scrolling.
- [ ] Rows keep the order of their beginnings, never touch, and none is farther from its layer than its neighbours force it to be.
- [ ] The bar's parts add up to the time from waking to the last record, with a background and with two at once, less the plain gaps from the phone's export, or from a record still running in it (TD).
- [ ] A day without the phone's export shows no `Not tracked`.
- [ ] Without a timer on this Mac the Thursday of `demo-data.md` has the phone's sums, and no `Count it`.
- [ ] In the first version no record can be changed here, a typed one either: no fields, no `Split…`, no `Delete`, no handles.
- [ ] A record of the phone's can't be changed here by a key, a drag or a menu. An export read again changes nothing on the page.
- [ ] An edit that would overlap a neighbour offers trim or cancel and changes nothing until chosen; every edit undoes with ⌘Z.
- [ ] A day mark that was not reached draws nothing; no red, no "missed", no score for switching.
- [x] The week table puts no word, colour or bar between the Week and Budget columns.
- [ ] A two-sources cell counts MoonShine's total until a choice; "The workbook’s total is right" appears only when the workbook's total is larger.
- [ ] Nested lines have no row; their time is in the parent's row.
- [ ] Checked in Russian at 1440 × 900 and 1100 × 700 (`h:mm` cells do not change length): at 1100 × 700 with the inspector hidden every week column shows; with it shown, the Line column stays pinned while the days scroll.
