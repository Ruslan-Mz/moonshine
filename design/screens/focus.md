---
title: Focus
status: draft-2 (accepted; the owner's answers of 2026-12-31 applied)
date: 2026-12-31
slice: "after TM2 and the overlay (`overlay.md` § In this order)"
artboards:
  [
    mockups/Overlay.dc.html,
    mockups/Overlay-Question.dc.html,
    mockups/OverlayStates.dc.html,
    "+ -RU and -Dark variants",
  ]
related: ["[[overlay]]", "[[coach]]", "[[timer-mac]]"]
---

# Focus (draft-2)

**One thing in the corner of the screen, and MoonShine silent.** A focus is a running session and a size of the overlay. It opens no window, starts nothing in macOS and closes no app.

**It ends when he ends it.** The agreed minutes are a word on the panel, not a bell.

## Beginning

- `Focus` on the opened panel; the offer beside a task that has just begun, for eight seconds; ⇧⌘F with MoonShine in front or the panel under the keyboard; Timer ▸ `Focus`.
- If something runs, the focus is on it. If nothing does, on the chosen row of Today, and its timer starts.
- `Start now, 15 minutes?` of the coach starts the timer and offers the focus like any task.
- The overlay is off: a focus shows it for its time.

## On the panel for ninety minutes

340 × 108, four things and nothing else:

|           | Example                                                      | What for                                        |
| --------- | ------------------------------------------------------------ | ----------------------------------------------- |
| the thing | `Cover letter for the second revision`                       | what I am doing                                 |
| its time  | `0:28`, whole minutes, `until 13:55` when a length is agreed | how long already                                |
| `next:`   | `answer the second reviewer first`                           | where to begin: his own line from the last time |
| `then:`   | `Renumber the references`, the project's next open task      | that there is something after it                |

- **Nothing moves but the minutes.** No bar that fills, no colour that turns, no seconds: an hour fills nothing up (`principles.md`).
- `next:` can be written over at any time by a click. When the first step is done he writes the second, or clears it, and the panel is one line lower.
- No places, no reminders, no dot. With the pointer on it `End it` and pause.

## What waits

Everything MoonShine says by itself: the coach's questions, checkpoints, reminders, nudges, the break nudge too. The one exception is a deadline of today (ADR-0022): at its set time one row under the panel, `🧾 Upload the budget annex · Due 16:00`, once, without a question and without a sound (`Overlay-Question`). Other apps are not MoonShine's to hold.

## At the agreed minutes

`until 13:55` becomes `45 min are in`. No sound, no banner, nothing opens. He may be in the middle of a sentence, and the sentence is what the hour was for.

## The end

⇧⌘F, `End it`, or a switch to something else.

1. **He ends it:** the coach's last step in its own form, with the minutes filled in by the timer: `How long, and what comes next?` · `minutes 47` · `next: …`. ↵ saves, Esc leaves it. The same step with the coach off: here it is the timer's. The line is worth its ten seconds: four studies found that a short plan for coming back leaves the head free for what comes next ([Leroy and Glomb, 2018](https://ideas.repec.org/a/inm/ororsc/v29y2018i3p380-397.html)).
2. **He switched away:** no step. The notice of any switch, and `next:` can still be written on the panel before.
3. **Then what waited,** `2 things waited · Show`, one after another, the coach's question first. What has gone by meanwhile isn't said again.

One fact about it: `13:10–13:57 · without a pause`, or `paused once` (`OverlayStates` draws the second for this example, where 47 minutes leave no room for a pause; `demo-data.md` wins). No count of interruptions, no comparison with the last one. A short focus is a short focus.

## States

- **The Mac sleeps:** the session runs on, and at the return the question of `overlay.md` § A long record. The focus is over.
- **An agreement is running:** the focus is its start and its end; the coach asks neither.
- **Private mode:** `Line 3`, `•••`, no `next:` and no `then:`.
- **MoonShine comes to the front:** the panel stays.
- **No task, only an activity:** `then:` is absent.

## Copy

English and Russian: `copy.md` § The overlay and Focus.

## SwiftUI

- `FocusState` in Core: the session's id, the agreed end, what waits as a list of references, never of texts. The one planner of ADR-0017 asks it before it sends.
- `then:` comes from the task list Today has; no import is started for it.
- The panel redraws once a minute (`TimelineView(.everyMinute)`).

## Acceptance

- [ ] ⇧⌘F begins and ends it; from another app ⌃⌥T, ⇧⌘F.
- [ ] In ninety minutes the panel changes its minutes and nothing else.
- [ ] No banner, sound, dot or question of MoonShine's during it but a deadline of today, once.
- [ ] At the agreed end no window opens and the app in front keeps the keyboard.
- [ ] The minutes in the last step are the timer's; ↵ stores `next:`, and the next start of that task or project shows it.
- [ ] What waited comes once, in order, and not what has gone by.
- [ ] No count of pauses or switches is compared, coloured or praised.
- [ ] Russian, dark, VoiceOver, private mode.

## Decisions (owner, 2026-12-31)

In `overlay.md`, for all three notes of the round.
