---
title: Timer on the Mac — menu bar, activity palette, start points
status: draft-5
date: 2026-10-28
slice: Timer (Mac), phase 2 slices TM1–TM3 (docs/specs/phase-2-plan.md; ADR-0016)
artboards:
  [
    mockups/MenuBarTimer.dc.html,
    mockups/MenuBarTimer-RU.dc.html,
    mockups/TimerStates.dc.html,
    "+ -Dark variants",
  ]
related:
  - "[[0016-time-tracking-interval-entries-one-timer-sources-reconciled]]"
  - "[[time]]"
  - "[[iphone-capture]]"
---

# Timer on the Mac (draft-5)

**Changed 2026-12-31** (`overlay.md`): the popover is the overlay's panel under the menu bar; § Where the palette lives, § Layout and § Check mark are history. § Activities: a place is an activity, and there are ten; pinned projects are gone.
The owner finds out only in the evening that the day went to work. He switches between projects all day, mostly while working in other apps, and logging afterwards from memory is what failed with the workbook. On the Mac the timer therefore has to start, switch and stop **without bringing MoonShine to the front**, and say during the day where the time is going. The iPhone Lock Screen is the first capture surface (`iphone-capture.md`); the Mac menu bar is the second.

Data model, commands and counting rules are ADR-0016's. This spec adds the surfaces.

## Where the palette lives — decided: the menu bar

| Option                                              | Reach from another app                                  | Keyboard            | Running time in view              | Room                     | Verdict                                                                            |
| --------------------------------------------------- | ------------------------------------------------------- | ------------------- | --------------------------------- | ------------------------ | ---------------------------------------------------------------------------------- |
| **Menu bar popover** (`MenuBarExtra`, window style) | one click, or the system-wide shortcut; no app switch   | full in the popover | yes, the item itself (ADR-0016)   | 380 wide, about 820 high | **chosen**                                                                         |
| A section of the main window                        | ⌘-Tab to MoonShine, then the view: two moves per switch | full                | only while the window is in front | plenty                   | rejected: a switch costs an app switch, the cost that made the end-of-day log fail |
| ⌘K only                                             | the window must be in front                             | full                | no                                | a list, not a grid       | kept as the second route inside the window (`command-palette.md` § Timer)          |

## Activities: what can be timed

The palette shows **activities**, the owner's word for the tiles of his phone tracker. An activity is one of:

- **A line** that is neither nested (ADR-0019: time on a nested line is recorded on its parent, and the picker does not offer nested lines) nor paused. Order: tier (foundation, active, maintenance), then the vault order. A paused line has no tile; typing its name in the palette still finds it.
- **A pinned project or task** (up to 8), with its line's emoji: `Pin to Palette` in the Timer menu or a row's context menu, and `Pin to palette: …` in ⌘K. For the projects the owner switches between all day. With eight pinned, `Pin to Palette` is disabled and its help reads `Eight are pinned. Unpin one first.`; nothing is replaced silently.
- **A Life ops category.** Life ops is not a line and has no budget (`principles.md`); its time still needs a name. Default categories: 😴 Sleep · 🍽️ Food · 🍳 Cooking · 🪥 Hygiene · 🏠 House · 🚌 Transport · 🛒 Errands · 📥 Inbox · 📺 Leaks (LT2c-5, owner 2026-12-24; 📺 owner, PR #126 round 1: in the design documents only, as the other emoji, until TM6). The owner renames, reorders, adds and archives them in Settings → Time. **Sleep is built in** (it can be renamed, not removed): the end of the night's Sleep interval is where "today so far" starts (`components.md` § DayBalance). A category is never a line, never budgeted, never quiet; its time shows under Life ops (`time.md` § Week). Each entry of a category carries it as `lifeCategory`, stored at capture like the line (ADR-0016, amendment 2026-10-28).

Sections in the palette: Lines · Projects · Life ops (the order is a setting).

## Work lines

"Work" is a label the owner gives to lines: checked in Settings → Time (owner, 2026-10-28). **Asked once, where it is first shown,** in Time's Day (`time.md` § Day; until 2026-12-31: on the first open of the popover or of Today with a timer): a small sheet `Which lines are work?` lists the lines with checkboxes, `Save` and `Not now`. `Not now` leaves none checked: then no Work term appears anywhere (the day balance shows tracked against not tracked), and the question stays in Settings → Time. It is not asked again.

## Layout (popover, `MenuBarTimer`)

380 wide, radius 14, overlay shadow, anchored under the menu bar item. Top to bottom:

1. **Running timers.** One row per running session, up to three, the earliest first: emoji badge 32 (selection tint) · title 13 semibold (the task, else the project, else the line or category) · subtitle 11 tertiary (`Workshop 2026 · since 14:38`; `· alongside` for a session started alongside) · elapsed `0:22` 20 semibold, tabular, accent · pause or resume 26 · stop 26. A paused session shows its elapsed time in secondary with the pause glyph. A marked session carries the check glyph (§ Check mark). Nothing running: one quiet line `No timer running` and the keys below.
2. **Filter field** (28): `Start a timer…`, with the system-wide shortcut shown on the right (`⌃⌥T`). Typing filters every section (prefix or substring, case and diacritics ignored, as ⌘K) and adds matching projects and today's tasks as rows under the grid.
3. **Tiles**, four per row, 82 × 56, gap 6: emoji 18 · name 11, one line, tail truncation · today's tracked time 10, tertiary (`—` when none). Running: 1.5 pt accent outline, selection fill and an accent dot. Hover: tooltip with the full name and its shortcut (`⌘3`).
4. **Today so far**, the compact `DayBalance` on the `band` background (`components.md` § DayBalance). The panel that has taken the popover's place (`overlay.md`) holds neither this block nor `Still open`. ⌃⌥A shows the facts of the checkpoints, or the coach's question (`checkpoints.md` § The rows).
5. **Footer** (30): `Time view ⌘6` (accent) · `↩ start · ⌥↩ alongside · ⌘Z undo`.

**The menu bar item** (`TimerStates`, panel "Menu bar item"):

| State           | Item                                                                                         |
| --------------- | -------------------------------------------------------------------------------------------- |
| nothing running | MoonShine's mark, empty (`app-icon.md`)                                                      |
| one running     | the mark, full + line or category emoji + `0:22` (h:mm, tabular, so the width does not jump) |
| two or three    | the mark, full + the earliest started + `+1` / `+2`                                          |
| paused          | the mark, empty, then the pause glyph, emoji and time, dimmed                                |
| marked          | `clock.badge.questionmark` after the time                                                    |
| popover open    | the system highlight                                                                         |

With `Show in the menu bar: While a timer runs` and nothing running, the item is hidden; ⌃⌥T then shows it for as long as the popover is open, so the popover always has its anchor. No colour in the item but the emoji's own. The state is told by the mark's shape: an empty disc, or a full one with its light under the horizon. VoiceOver: "MoonShine timer, AI/ML, 22 minutes, 1 more running"; with nothing running, "MoonShine, no timer running". The mark comes with TM3, after a look on a real menu bar; on a notched screen `emoji and time` without it is the way back (owner, 2026-12-25).

## Starting a timer where the work already is

**One affordance, one shortcut** (`TimerStates`, panel "Start a timer where the work is"):

- **▶ `TimerButton`** at the trailing edge of the row's name or title cell, on hover and on the selected row. A click starts a timer on that subject; ⌥-click starts it alongside.
- **⌘T** (Timer ▸ Start Timer on Selection) starts on whatever is selected: a task, a project, a line, an event or a timed task on the Day rail. **⌥⌘T** starts alongside. Both are menu commands acting on the selection, never shortcuts on lazily drawn rows (CLAUDE.md rule 9).
- **Running pill.** On the running subject an accent pill with a dot and the elapsed time (`● 0:28`) stands under `When`, where every time on Today stands; on a line-only session on its section header, at the end. Paused, a neutral pill with the pause glyph. A click on the pill pauses or resumes. A line-only session shows the pill on its line section header and its Lines row.

| Where                                                           | What starts                                                                                                                                                            | Phase or slice                                       |
| --------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------- |
| Today: task rows (Top 3, line sections, From earlier, Life ops) | the task (its project and line are stored with the entry)                                                                                                              | Timer (Mac)                                          |
| Today: line section headers                                     | the line, with no task                                                                                                                                                 | Timer (Mac)                                          |
| Lines rows; Line detail toolbar `▶ Start timer`                 | the line (⌘T in Line detail with nothing selected)                                                                                                                     | Timer (Mac)                                          |
| Line detail: project rows and next-action rows                  | the project or the task                                                                                                                                                | Timer (Mac)                                          |
| Day rail: an event block (hover ▶, or selected + ⌘T)            | the event's line, target = the event's length (ADR-0016 keeps only the duration). An event in a calendar with no line opens the palette filtered to lines, to pick one | Timer (Mac)                                          |
| Day rail: a timed task block                                    | the task                                                                                                                                                               | Timer (Mac)                                          |
| The calendar suggestion, five minutes before a mapped event     | `🎻 17:00 · Start timer?` · `Start` · `Not now` (ADR-0016 § Nudges)                                                                                                    | Timer (Mac)                                          |
| The coach's offer                                               | `Start now, 15 minutes?` starts the thing's timer with a target of 15 minutes                                                                                          | C1b, from TM1 on                                     |
| A memo's "before" card (ADR-0018)                               | a button `▶ 🎻 Violin · 1 h` in the card: the event's line and length, or the task                                                                                     | P1 draws the card; the button comes with Timer (Mac) |
| Anchors strip chips, Week’s rows                                | no ▶ (too dense): the context menu `Start Timer` and ⌘T on the selection                                                                                               | Timer (Mac); Week from S5                            |
| Reminders strip                                                 | nothing: a reminder is seen, not timed (ADR-0017)                                                                                                                      | —                                                    |

## Switching and the notice

ADR-0016 § Up to three running timers: **a plain start switches and never blocks**. Every running session stops at that instant; the new one starts.

- **The notice.** Started from another app it is the second row of the overlay's pill, or of the panel, with `Undo`; a background goes on and the notice says so (`overlay.md` § Switching). It shows for about eight seconds, non-modal, never taking focus. Started from the main window it sits in the centre of the status bar: `🤖 stopped · Keep running · ⌘Z`. Started from the popover it replaces the popover's footer line. Two stopped: `🤖 🔬 stopped · Keep running`. Three were running: an alongside start stops the oldest, `🤖 stopped (three at most)`; a plain start stops all three, `🤖 🔬 🎻 stopped (three at most)`. Neither has a button: Keep running would need a fourth session (ADR-0016). ⌘Z still undoes the start.
- **Keep running** resumes the stopped sessions from the instant they stopped, with no gap, within the cap of three.
- **⌘Z** (Edit ▸ Undo Start Timer) undoes the start itself: the new session is removed and the stopped ones resume with no gap. This is the mis-tap fix on the Mac; on the iPhone the notice carries an `Undo` button (`iphone-capture.md`). This is the undo of `StartTimer` that ADR-0013 requires of every command (ADR-0016, amendment 2026-10-28). The button is `Keep running`, as the ADR says (owner, 2026-10-28).
- VoiceOver announces the notice once.

## Timer menu and keys

A **Timer** menu between View and Window:

| Command                  | Keys | Notes                                                                           |
| ------------------------ | ---- | ------------------------------------------------------------------------------- |
| Start Timer on Selection | ⌘T   | switches; disabled with nothing selected outside Line detail                    |
| Start Alongside          | ⌥⌘T  | stops nothing while fewer than three run                                        |
| Pause All / Resume All   | ⇧⌘T  | one command, the title follows the state                                        |
| Stop All                 | ⌃⌘T  | stops at once; the question about a long record is `overlay.md` § A long record |
| Activity Palette         | ⌃⌥T  | system-wide; a setting (Settings → Time)                                        |
| Focus / End Focus        | ⇧⌘F  | on what runs, else on the selection (`focus.md`)                                |
| Show Overlay             | ⌃⌥O  | system-wide; a setting                                                          |
| Show Time View           | ⌘6   | also in the sidebar (`time.md`)                                                 |

`⌃⌥A` is the coach's, system-wide like `⌃⌥T` and through the same adapter (`coach.md` § Keys).

⌘T is free in MoonShine (no tabs, no font panel). If automatic window tabbing would add New Tab, it is turned off for the main window. Time takes ⌘6; ⌘5 stays reserved for Plan (owner, 2026-10-28; `design/README.md`, iPad open question 4).

In the panel: `↩` start the selected tile · `⌥↩` alongside · `1` … `0` the ten places · arrows move · `⇧⌘T` pause or resume · `⌃⌘T` stop · `⌘Z` undo the last timer command · `esc` close.

## Check mark

ADR-0016 § A forgotten timer is visible. A session that ran past its own line's limit without a pause (the line's `check_after_h` in the budget note, else the Settings → Time default, 4 h; a Life ops category's own value in Settings → Time, Sleep 12 h), or across Mac sleep, gets `clock.badge.questionmark` on its menu bar item, its running row and its resulting interval. Stopping it opens a small sheet: `🤖 Stop the timer from 11:20?` · `It ran 4 h 12 min without a pause. The Mac was asleep from 13:40.` · `End at 13:40` (default) · `Keep as it is`. Without sleep the first button is `Edit…`. Nothing is trimmed silently.

## Nudges

macOS notifications, wording as ADR-0016 § Nudges: `🤖 50 min · short break?` (`Break` · `Keep going`); `🎻 1 h reached`; `🎻 Today’s 1 h is in`; `🎻 17:00 · Start timer?` (`Start` · `Not now`). Shown in `TimerStates`.

**Values per line** (owner, 2026-10-28; ADR-0016 makes both per line): the break nudge's N is the line's `break_after_min` and the check limit its `check_after_h`, both optional keys of the budget note (`docs/discovery/vault-contract.md` § 1, "Nudge values"); without them the Settings → Time defaults apply (50 min, 4 h). A Life ops category has no budget-note entry, so its values are set in Settings → Time; **Sleep has no break nudge and a 12 h check limit** by default, or every night would be marked and nudged.

In a focus none comes; the agreed minutes are a word on the panel (`focus.md`).

## Data

- Sessions and entries: ADR-0016 (`TimerSession`, `TimeEntry`), through the `CommandBus` (`StartTimer`, `PauseTimer`, `ResumeTimer`, `StopTimer`), every command undoable.
- Tile times: today's entries per subject, full duration of each (tracked, not by the clock).
- Pinned items, category list, section order, the palette shortcut, the work lines: native settings, synced under ADR-0010 when sync is on.
- Per-line nudge values: the budget note (`break_after_min`, `check_after_h`), read from this slice.

## SwiftUI

`NSStatusItem` and one `NSPanel` in place of `MenuBarExtra` (`overlay.md` § SwiftUI). What follows about the popover and its tiles is history.

`MenuBarExtra(content:label:)` with `.menuBarExtraStyle(.window)`; the label is a `TimelineView(.everyMinute)` text with `.monospacedDigit()`. Tiles: `LazyVGrid` of `Button`s with `.keyboardShortcut` only for ⌘1–⌘9 inside the popover. The system-wide shortcut (owner, 2026-10-28): Carbon's `RegisterEventHotKey` behind an adapter in the app target (Carbon stays out of Core, CLAUDE.md rule 3), no new dependency, no Accessibility permission; the key combination is a setting. The notice: a `safeAreaInset` overlay in the status bar with a timer task that clears it.

## Acceptance

- [ ] From another app: ⌃⌥T, type `res`, ↩ starts 🔬 Research and stops the running timer; ⌘Z inside the panel restores the earlier state with no gap; the notice offers `Undo` and `Keep running`.
- [ ] ⌥↩ runs two; a third alongside runs three; a fourth alongside stops the oldest and the notice has no button.
- [ ] With three running, a plain start stops all three: `🤖 🔬 🎻 stopped (three at most)`, no button; ⌘Z restores all three with no gap.
- [ ] A line with `break_after_min: 25` nudges after 25 min while another line uses the 50-min default; with both running, the smaller N applies (ADR-0016). A night of Sleep gets no break nudge and no check mark under 12 h.
- [ ] Time's Day asks `Which lines are work?` once, where its bar first shows it; `Not now` leaves no Work term anywhere.
- [ ] ⌘T on a selected task row, line header, Lines row, project row, event block and timed task block starts that subject; an event in an unmapped calendar asks for a line.
- [ ] The running pill appears on every row of the running subject and nowhere else; a click pauses and resumes.
- [ ] No red anywhere; no "missed", "overdue" or "behind" in the popover, the notice, the sheet or the nudges, in English and Russian.
