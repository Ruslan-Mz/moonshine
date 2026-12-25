---
title: Line detail
status: draft-1, changed in part by line-activities
date: 2026-10-01
slice: S4
artboards: [mockups/LineDetail.dc.html, mockups/LineDetail-Dark.dc.html]
---

# Line detail (draft-1)

The cards of § Layout, item 2, are rows over a chosen period since [[line-activities]] (2026-12-24); its § Changes to `line-detail.md` lists each passage. What stays here: the header, § Ahead, Projects, Next actions, the inspector, § Data, § Calendar.

Example: 🎻 Violin.

## Layout

Toolbar: breadcrumb `Lines › 🎻 Violin`, subtitle `Line detail · 4 projects · 9 next actions`, button "Open in OmniFocus" (opens the line's folder or tag perspective if possible, else the first project). As built in S4-5 (owner, 2026-11-25): it opens the line's first project in Projects order, `omnifocus:///project/<id>`, and is disabled when the line has none. Its menu command, Open in OmniFocus with ⌘↵ beside Refresh (⌘R), opens the same project and is enabled only here (owner, 2026-11-26; ⌘↵ opens in the other app everywhere, `design/principles.md`). OmniFocus's Copy as Link also has `omnifocus:///folder/<id>` (checked by the owner, 2026-11-25), but opening a folder-mapped line's folder waits for the usage period: it needs folder ids in the store (it keeps only `folderPath`), an ADR-0015 amendment adding `omnifocus:///folder/<id>` to the allowlist, and its tests; a folder often holds several lines (`docs/discovery/snapshot-contract.md:162-164`, rule 4). A tag perspective has no URL on the allowlist.

Main (scroll):

1. Header: emoji 34, name 24 bold, meta line on one line `Creative · active · 6 h / week · last activity today`. A budget with a floor stays on one line, the floor after the budget: `Science · active · 4 h / week · floor 20 min/day · last activity today` (the two-row budget cell is Lines' only). A paused line reads `last activity 14 July`, with "last" once, `—` without one (the last-activity wording, owner 2026-11-16, `docs/specs/phase-1-see.md` → S4-2b; built in S4-3b). The last activity is Lines' value, the later of the last completion and the last day with logged minutes, with the same tooltip and VoiceOver: `task completed 2 December` or `1 h 30 min on 2 December, workbook` (U-3, owner 2026-12-07).
2. Two `MetricCard`s side by side: **Rhythm** (sessions per week, 4-week avg 4.0) and **Progress** (tasks done per week, avg 1.0), W33–W40, current week partial; the big number's context is `this week so far · Mon–Thu`, the days of the current week so far (`Mon` on a Monday; `components.md` § MetricCard).
   - **Hours** (U-4, owner 2026-12-09 and 2026-12-10). A line with a logged minute in the eight weeks gets a second strip in the Progress card, under its tasks chart and on the same week labels: hours per week, from U-3's logged minutes, each week Monday to Sunday through today. Both strips are 64 pt instead of 96.
   - The strip's caption reads `hours per week · 6 h 40 min this week so far`. With `budget_h_week` above 0, a dotted rule marks the budget, labelled `budget 6 h`; the scale's top is the larger of the highest week and the budget, and at least 1. The rule is a fact: no "under" or "missed", and no colour change (rule 8).
   - A week's tooltip reads `6 h 40 min · 5 days · 1 task`, with an empty VoiceOver hint as in U-2. Hours and days appear only for a week with logged minutes; tasks (the card's own count) appear when there are any, and always when nothing else is said.
   - Without logged time, the card is as before, a budgeted line included.
   - The strip's hours are the ledger's figure, native over the workbook on a day with both (U-3's rule): how much time went to the line (owner, PR #92 round 1).
   - **Ahead** (U-5) sits under the cards, before Projects: § Ahead below.
3. **Projects** table: Project (folder symbol + name; no project due badge in phase 1, Q1.4, owner 2026-10-30) · Kind (`plan · 4 steps`, `repeating sessions`, `one-off tasks`) · Next actions · Remaining (`≈ 2 h 15 min est.`). A row counts only this line's own tasks: a task of another line in the same project does not count, nor an open child task of another line under this line's task (S4-2b, owner 2026-11-16).
4. **Next actions** (count): `TaskRow`s; the When column shows a due badge, or `today` / `Fri` / `12 Oct` / `no date`; a date in another year shows its year (`5 Jan 2027`). The due badge follows Today's: `Due 18:00` for a due time today, the date otherwise, a due today at OmniFocus' default time included (owner, 2026-11-16; built in S4-3c-1, 2026-11-24). The rule is in `docs/specs/phase-1-see.md` → S4-2b.

Inspector 360, shown by default; ⌃⌘I and the toolbar button hide and show it (S4-2b):

- **Parent artifact** card: label, title 17 bold, description, Horizon / Target / Note path grid, button "Open in Obsidian". As built in S4-2b (owner, 2026-11-16): label (`Parent artifact`, or `Parent note` when the thread ends at a note), title, and a Horizon / Note grid. **Horizon**, two cases: a parent artifact shows the year of the year note that holds it, `2026 · year` (artifacts come only from year notes, and the vault contract gives an artifact no period of its own, `docs/discovery/vault-contract.md` § 2.1); a parent note shows its own period, `2026 · year` or `Q3 2026 · quarter`, and a note of another scale shows no Horizon row. No Target row (a target year on an artifact may come later, together with milestones) and **no Status row**. "Open in Obsidian" opens the artifact's year note, or the parent note, through the link opener (built in S4-5). The mockup's `2027 · year`, `Target May 2027`, description paragraph and per-artifact Note path are stale (`README.md` § Pending design rounds, Before 3b); this spec wins.
- **Sources** (U-4, owner 2026-12-09 and 2026-12-10): one card in place of the parent card, which it keeps whole. It has three sections, and on Live two more since U-9 (aTimeLogger, Typed entries):
  - **Obsidian:** `Budget note` with the note's title and `Open in Obsidian`, or `Budget note not known yet`; then the parent card's rows and button as above.
  - **OmniFocus:** one row per rule of the line's `omnifocus:` binding, folders, then projects, then tags: `Folder Music`, `Project Etudes` with `Open in OmniFocus` when this line has a stored project of that title, `Tag bow`. A rule another line took reads `also claimed by 🎻 Cello — not used here`. With no rule: `not bound · set in the budget note`.
  - **Hours workbook:** the current month's group and item rules for the line, `Group Music` and `Item Bowing in Drills`; or `not bound · set in excel-mapping.yaml in the data folder`; or the workbook's own words for a missing or unreadable mapping file (`WorkbookWords`). Then `This month 14 h 50 min · 18 days` (`no logged time`), and on Live with no workbook chosen, `Workbook not chosen`. No action: Excel does not open at a row.
  - The row's month is the workbook's own minutes and days as stored, whatever the hours ledger counts on a day another source also holds: it describes the source, to check against the sheet (owner, PR #92 round 1).
  - With `until` in `excel-mapping.yaml`, a secondary line `last day 31 Dec 2031` follows (U-9; owner, 2026-12-22, decision 2).
  - **aTimeLogger** (U-9, Live only; Demo has no exports, so no section):
    - the activities `atimelogger-mapping.yaml` maps to the line, in the file's order, each as `Activity <name>`;
    - or `not bound · set in atimelogger-mapping.yaml in the data folder`, also before the file's first read;
    - or aTimeLogger's own words for a missing or unreadable mapping file (`TimeLogWords`).
    - Then `This month 3 h 20 min · 5 days`: aTimeLogger's own stored minutes and days, as the workbook's row.
    - While the mapping's `from` is later than the first day of this month, a secondary line `from 1 Jan 2032`.
    - With no exports folder chosen, `aTimeLogger folder not chosen`.
    - The dates come from the two mapping files and are written in the app's locale.
  - **Typed entries** (U-9): `This month …` of the typed and dictated entries together (owner, 2026-12-22, decision 1), shown only when the month holds some.
  - Everything in the card is secondary text, with no red and no warning glyph (rule 8). Mapping labels show only here (rule 5).
- **Last 10 completions**: date (`Today`, `Wed 30 Sep`) · title · tag (`session` rhythm colour / `task` progress colour).

## Ahead (U-5)

Owner, 2026-12-09 and 2026-12-10. A section of the main column, between the cards and Projects; for a paused line too, with the same words.

- **Milestones.** A task, action group or project of the line with its own due date and the milestone tag (Settings → Milestones) among its own tags, open: a task available or blocked, a project active or on hold. It shows when its day is within the next 8 weeks (today + 56 days), when it is past, or when one of its open steps falls within the 8 weeks; then all its steps show, and its words stay its own (`in 70 days`). Without the tag nothing is guessed: a dated group without it is an ordinary task.
  - A row: a flag, the title, `1 of 3` when it has steps, the day (`Fri 16 Oct`, with the year when it is not this year's) and the words (`today`, `tomorrow`, `in 9 days`, `was due yesterday`, `was due 3 days ago`). Order: by due date; on a tie, projects first, then source order.
  - **Steps**, indented under it: the line's tasks inside the group (its descendants) or the project, with a due date of their own, by date, then source order; done ones checked and dimmed. An open milestone inside it is its own and is no step, nor is what sits under it; a done one is an ordinary step. Occurrences of a repeating task and dropped tasks are no steps.
  - **Hard date.** A milestone that is a deadline under the active rule (`settings.md` § Deadlines: in "All due dates" every one, in "Due date + tag" one that carries the deadline tag) shows its day in the amber due badge when it is 6 days away or nearer (7: not), and after its day while it is open, as Today's badge does. No red; no "missed" or "overdue" (CLAUDE.md rule 8).
- **Next**: at most 3 of the line's open tasks that are part of no milestone (no milestone, no step's group, no milestone project, a hidden one included) and do not repeat: no repetition rule in the snapshot, on the task or on any parent task, since a repeating action group's children repeat with it (PR #94 round 1, decision 1). A task's date is the earliest of its own planned and due dates from today's start through the 8 weeks; earlier dates are Today's From earlier. Rows: the title and `due Fri 16 Oct` or `planned Fri 16 Oct`. Own dates, not the effective ones the contract's consumers place by: an inherited project due date would bring in every task of a dated project.
- With nothing to show: `Nothing dated in the next 8 weeks`.
- **The header's second line** names the line's first open milestone, past due included (answer 4), whatever its distance: one beyond the 8 weeks that Ahead leaves out too (PR #94 round 1, decision 3): `next milestone Workshop 2026 · Fri 16 Oct · in 15 days`, or `… · was due 3 days ago`, in the badge style when it is amber. A release that slipped is the first thing to see on that line.
- Rows open in OmniFocus on a double-click, as the other rows do. VoiceOver reads a milestone row whole, with `1 of 3 done`.

## Data

Line detail model (moved to S4 in the phase-1 spec): parent artifact (NoteRef), projects, next actions, last 10 completions, weekly rhythm and progress for 8 weeks plus the 4-week means. Since U-4 it also holds:

- the line's logged minutes and days for each of the 8 weeks, and this month's for the workbook, aTimeLogger and typed entries (U-9);
- the budget note, which the workspace names once (`Workspace.budgetNoteID`);
- the line's `omnifocus:` rules, each with its project and the line that took it, if any.

Since U-5 it holds the line's Ahead (`LineAhead`): milestones with their steps and the next dated tasks. A project's own due date and a task's repeat flag are stored for it, in each row's `attrs` (no migration; a row written before U-5 reads neither until the next import). A milestone names its source (a task or a project) and holds no tag: the tag is only the reading rule, so MoonShine's own milestone records, a one-time import of the tag and `confirm` (Act) can come later without changing the type.

The mapping's rules for the line come from `excel-mapping.yaml` and, since U-9, `atimelogger-mapping.yaml`, which the app reads with the store (`docs/specs/phase-1-see.md` → U-4, U-9).

Tasks with the reminder tag (ADR-0017, S4 bridge) are in none of these: not in next actions, completions, rhythm or progress (`today.md` § Reminders).

## Acceptance

- [x] Two separate charts; the average is a dashed rule, not a third series (S4-2b).
- [x] "Open in Obsidian" uses `obsidian://open?vault=…&file=…` (with the link opener, S4-5).
- Rows (S4-5, owner 2026-11-25): a double-click on a Projects, Next actions or Last 10 completions row opens it in OmniFocus. The keyboard path to those rows (selection, ↵) moves to S5 polish. ⌘↵ (Open in OmniFocus) is the keyboard path to the line's project (owner, 2026-11-26).
- [x] The kind "plan · 4 steps" appears only once plans exist (phase 2); in phase 1 show `one-off tasks` / `repeating sessions` (S4-2b).

## Calendar (draft-3)

Artboards: `LineDetail-Cal`, `LineDetail-Cal-Dark`. For a line with a mapped calendar (Settings → Calendars → Line), the inspector shows **Upcoming** between the artifact card and the completions: the next 3 events (`CalendarDot` · `Today 17:00` · title · `in 40 min` on the next one) and the caption `from calendar "Music lessons"`. Absent when no calendar is mapped or there is no access.

## My take (draft-4)

Artboards: `LineDetail-Take`, `LineDetail-Take-Dark`.

### Layout

- **Three metric cards**, side by side and separate: Rhythm, Progress, **My take**. The third card has no bars and no axis: title (spark mark + `My take` + `set by you · not measured`), the current week's state in words (`▷ Rise` + `draft · this week so far`, or the confirmed direction, or nothing), and one row of `TakeMark`s (16 pt, Leap 21 pt) over the same week labels W33–W40 as the other cards. Since `line-activities.md` a fourth row of marks under the weeks' heads, in place of the third card.
- **Take history** in the inspector, between the parent artifact and the last completions: header `My take` + filter `All | ✦ Leaps` + link `Add a note`. Rows are `TakeHistoryRow`s, newest first: `W36 · Leap — Vibrato finally works` + `set Sun 6 Sep`; a draft reads `W40 · Rise — Bars 9–16 clean at ♩ = 60` + `draft · Mon 28 Sep`. Notes wrap. Under the list: `Confirm my take for week 40…` when the week has drafts — it opens the weekly review at step 2 for that week, where takes are confirmed — or `Set my take for this week` when it has none, which opens the `TakeControl` popover and saves a **draft** (outside the weekly review nothing is confirmed).
- **Projects table** gains a column `My take` (112): the project's latest take as a chip (`✦ Leap · W36`), otherwise a quiet `+` button (`Add my take`), which opens the same control for the project.

### Data

The line's takes and draft notes for the visible weeks; project-level takes for the Projects table (`week.md` § My take · Data). The Leaps filter is a view filter, not a count.

### Behaviour

`Add a note` opens a one-line field (optional `1`–`4`), saves a dated draft on the current week and shows it at once in the card and the take history. A past draft's take-history row links to its week in the weekly review, where it can be confirmed. Opening a confirmed row shows the dated notes kept under the take.

**Re-estimate row.** After a Leap on the line, a quiet row under the metric cards: `✦ W36 · my take: Leap │ Re-estimate what is left?` with the line's projects that have plans, each with `Open estimates`, and `Not now` to dismiss (same wording as `forecast.md` § My take). Project takes drawn here are independent of the line take; how a project take is confirmed is drawn in the 3b round. A take changed after its week ended shows `set Tue 29 Sep · changed after the week ended`.

### SwiftUI

Third `MetricCard` variant without `Chart`: `HStack` of marks in the same week columns. Take history: `List` section with a segmented `Picker` for the filter. Popover: `.popover` hosting `TakeControlView`.

### Acceptance

- [ ] Three cards, three things; the take card cannot be mistaken for a chart of measured values.
- [ ] Take history for 🎻 Violin, newest first: W40 draft (Wed, no direction) · W40 draft (Mon, Rise) · W39 Steady, set Tue 29 Sep · W38 Rise · W36 Leap · W35 Rise.
- [ ] `Leaps` filter leaves only W36.
- [ ] No "N takes", no percentages.

Also fixed in this round: the 4-week averages on the Rhythm and Progress cards are `avg 4.0` and `avg 1.0` (they showed 5.5 and 1.3, which did not match `demo-data.md`).

## Draft-5 — the timer and periods

- **Start a timer** (Timer (Mac), phase 2; `timer-mac.md`): a toolbar button `▶ Start timer` next to "Open in OmniFocus"; ⌘T with no row selected starts the line, with a project or next-action row selected starts that row. Project rows and next-action rows get the ▶ `TimerButton` on hover and selection; the running subject shows the running pill.
- **A practice line** (ADR-0019) opens the practice card instead of the metric cards: entries this week and month, progress to each target, the streak of periods, the last entry's date. **Quota tasks** (ADR-0020) show their chip in the Next actions table's When column. Both are phase 2 and not drawn in this round; the Lines artboard `Lines-Periods` fixes their wording.
