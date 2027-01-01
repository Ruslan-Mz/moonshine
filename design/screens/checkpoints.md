---
title: Checkpoints
status: draft-2 (accepted; the owner's answers of 2026-12-31 applied)
date: 2026-12-31
slice: "DC (`docs/specs/phase-2-plan.md`), after TM2; the mode and the limit are shared with the coach"
changes: "ADR-0022 (§ What changes in ADR-0022); [[today-wide]] § Room for what comes"
artboards:
  [
    mockups/Checkpoints-Today.dc.html,
    mockups/Coach-Today.dc.html,
    mockups/Coach-Today-Morning.dc.html,
    mockups/Coach-Settings.dc.html,
    "+ -Dark variants",
  ]
related: ["[[coach]]", "[[today-wide]]", "[[timer-mac]]"]
---

# Checkpoints (draft-2)

**What is still open, at set times and without being asked for.** It is the quieter half of what MoonShine says by itself: facts, no question, no proposal. The other half is `coach.md`. The two share one place on Today, one way to reach him, one quiet hour and one limit, and he chooses one of them, or neither.

The rules, the kinds and their order are ADR-0022's. This note draws the block and says what changes there.

**Until 3b it offers a deadline and what is still open of the Top 3, and nothing that needs the hours of today.** At noon this Mac knows what was done at the desk and not what the phone has (`overlay.md` § When the Mac's timer is the better tool). The distance to a floor, the share of work, a block of the routine and `not started` would be wrong by all of that, as `Today so far` would. They are marked `from 3b on` below, when the phone's records come by themselves.

## Three modes, one place

The first block of the day's column, under `Today so far` once there is one; it scrolls with the day. It is a block of rows, no card: on Today a box means time (`today-wide.md`). A question of the coach takes its place, above everything, and does not scroll.

| Mode                      | The block                                                                                                                                                     | What comes                                          |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------- |
| `Off`                     | none; Today as accepted                                                                                                                                       | nothing                                             |
| `Checkpoints`             | `Still open` · `next at 16:00`, the current facts, live (`Checkpoints-Today`)                                                                                 | a banner at the set times, one or two facts         |
| `Coach`, nothing asked    | `Still open` · `next question 13:55`, the facts his agreements don't cover. When they cover all of them, as in `Coach-Today`, one line: `Next question 13:55` | the coach's messages (`coach.md` § What comes when) |
| `Coach`, a question waits | the question in its place, on white (`Coach-Today-Morning`)                                                                                                   |                                                     |

With nothing open the block is absent; in `Coach` that one line stays, since nothing else on the page says when it will ask.

## The rows

24 high, as every row of the column: the line's emoji, the name, one fact at the end. In ADR-0022's order, four at most, then `+ 2 more`, which opens in place.

| Kind               | Row                                                    | Offered                             | Why so                                                                                                                                                                                                     |
| ------------------ | ------------------------------------------------------ | ----------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `deadlineDue`      | `🧾 Upload the budget annex` · `Due 16:00` in amber    | from the start                      | the one fact that has a place in the message, the list and here: it stands first in all three                                                                                                              |
| `quotaTime`        | `🥾 Long walks` · `1 of 2 · by Sun`, amber when strong | when quotas exist                   | it counts completed tasks and needs no hours                                                                                                                                                               |
| `top3Open`         | `Top 3 today` · `2 still open`                         | from the start                      | true whatever was tracked. **A number, not the names:** they are the largest text of the same page. One that stands above as a deadline isn't counted again. A click chooses the first of them in the list |
| `top3NotStarted`   | `Top 3 today` · `2 not started yet`                    | from 3b on                          | takes the place of `still open` on a day with tracked time                                                                                                                                                 |
| `floorOpen`        | `🧘 Core practice` · `1 h 12 min to the floor`         | from 3b on                          | a distance, as on `Today so far`                                                                                                                                                                           |
| `routineBlockOpen` | `🎻 Violin` · `20 of 45 min · until 21:00`             | from 3b on, with P2-R2              | what was done of it needs the hours of today                                                                                                                                                               |
| `workShare`        | `Work` · `5 h 24 min of 8 h`                           | from 3b on, once he has set a share |                                                                                                                                                                                                            |

The panel of the timer has no such block (`overlay.md`). ⌃⌥A opens the small window with the same facts and the names of the Top 3, since no list stands beside it.

**The set times** stand in the gutter of the timeline as a ring of 7, full when it has been sent, with its hour where nothing else stands there. In `Coach` there are none: the agreements themselves say when it will ask.

## The banner

As ADR-0022 has it: one or two facts, `+3 more on Today`, `Not Today` and `Later`. The first fact is the title, the second the text. A click opens Today.

## What joins what, in Coach

The two set times do not come by themselves. Their facts travel with the coach's messages:

| Message                                     | Carries                                                                                                                                                                                           |
| ------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| The morning                                 | as proposals: a deadline of today is always among the one or two more, a quota when there is a task for it, from 3b on a floor too                                                                |
| `Started?`                                  | a deadline of today that is open and not agreed on, else nothing: at that moment he is asked to begin one thing                                                                                   |
| `Done?`                                     | the first fact in ADR-0022's order that is offered and that his agreements don't cover: between two things is the time to say what else is open. On the sample day there is none (`Coach-Ladder`) |
| `When?`                                     | nothing: at that moment one thing is asked                                                                                                                                                        |
| Sunday's, and the one of a month's last day | nothing                                                                                                                                                                                           |

One line at most, under the question, in `secondary`. A fact alone never makes a message, but for a deadline that a focus session would hold back.

## Keys

↑↓ and ↵ on the rows once the column has the keyboard (Tab): ↵ opens the line, or the task in OmniFocus. ⌃⌥A opens the small window when the mode is `Checkpoints` (§ The rows). No other key.

## States

- **Before the first set time** the block stands as well: it is live, and does not wait for the message.
- **After the last one:** `Still open` without an hour.
- **After the quiet hour** nothing more is sent. The block stays until the day window ends; then the Top 3 leave it. From 3b on floors leave it too, and a floor not reached is nothing at all.
- **No time tracked today:** until 3b nothing here rests on tracked time. From 3b on, by ADR-0022's gate, `still open` stays on such a day, and there are neither `not started` nor floors.
- **A source that couldn't be read** offers no fact, and the status bar says why, as always.
- **A kind dismissed three days running:** ADR-0022's question as the last row, `Turn off “Top 3 still open” checkpoints?` · `Turn off` · `Keep`.

## Sentences

English and Russian: `copy.md` § Coach and checkpoints.

## SwiftUI

`StillOpenBlock`, a `VStack` of rows over the `DayFacts` value the planner uses, so the block and the message can't differ. The rings are a second layer of `RailTimeGutter`; the height of a moment comes from `DayTimeline`, which knows its gaps. One slot in the column: `if let question { CoachQuestionView } else if !facts.isEmpty { StillOpenBlock }`.

## Acceptance

- [ ] The block shows what the next message would say, at any moment, the message's wording included.
- [ ] With the coach on nothing comes at the set times; the same day in `Checkpoints` sends at both.
- [ ] A task that has an agreement is not in the block.
- [ ] Until 3b the block and the messages of a day are the same before and after the phone's export of that day is read.
- [ ] No box, no fill and no accent in the block; amber at a deadline and at a strong quota alone.
- [ ] Changing the mode changes the block at once and sends nothing.
- [ ] The rings stand at their hour at any height of the timeline, inside a gap too.
- [ ] Checked in Russian at 1100 × 700.

## What changes in ADR-0022

Text to put in its place, for the coach's ADR (number 0025, not written yet) or an amendment of 0022. What is not named stays.

| There                                   | Now                                                                                                                                                                                                                                                                                                                                                                                                                           |
| --------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| § Decision Outcome                      | add: `**A mode, chosen in Settings, off for a new user:** Off, Checkpoints (this ADR) or Coach (the coach's ADR). In Checkpoints MoonShine tells and asks for nothing. The block on Today is the same in both.`                                                                                                                                                                                                               |
| § The day, "The day ends"               | `for checkpoints, at the quiet hour (Settings, 19:00 at first) or at the end of the day window, whichever comes first. Every checkpoint not sent by then, held or waiting, expires. The block on Today stays until the day window ends.`                                                                                                                                                                                      |
| § When, "Checkpoint times"              | add: `In Coach the set times send nothing. Their facts join the coach's messages: all kinds the morning, a deadline a start, the first open fact an end (design/screens/checkpoints.md § What joins what).`                                                                                                                                                                                                                   |
| § What counts, the table                | new, in the place of `top3NotStarted` until 3b: `top3Open`: `a Top 3 task, not completed` · `Top 3 today · 2 still open`. `top3NotStarted`, `floorOpen`, `routineBlockOpen` and `workShare`: from 3b on, when the phone's records come by themselves                                                                                                                                                                          |
| § What counts, "Tracking gate"          | holds for those four, from 3b on; `top3Open` needs no gate                                                                                                                                                                                                                                                                                                                                                                    |
| § What counts, the last bullet          | `DC ships with deadlineDue and top3Open.` From 3b on `top3NotStarted` and `floorOpen` join them, and `routineBlockOpen` and `workShare` no earlier                                                                                                                                                                                                                                                                            |
| § When, "Precedence while sessions run" | `During focus` also holds the coach's messages; an agreement he has confirmed as begun counts as a focus session until its end, and so does an event that came or moved over an agreement after it was agreed, for the questions about that agreement. When what held a question ends and its thing's time is over, the question is `When?`, the same day                                                                     |
| § How many, first bullet                | `At most **4 messages a day** that MoonShine starts by itself: checkpoints, each Later delivery and each split deadline, in Coach the morning, Sunday's question and the month's last day. The points of agreements the owner made come on top, and **all together never more than 8**. Both are settable downwards, 0 turns them off. The limits are hard: once reached nothing more is sent that day, a deadline included.` |
| § How many, second bullet               | `Everything due in the same minute is one message. In Coach the main thing keeps two places, its question and its end, whatever else comes. The end of another thing also leaves a place for each agreement that has not begun, and is asked with the next message.`                                                                                                                                                          |
| § How many, third bullet                | stays: nudges, reminders and memo moments keep their own rules and are not counted                                                                                                                                                                                                                                                                                                                                            |
| § Focus and a deadline                  | `A held checkpoint` becomes `A held message`: the coach's too send the deadline alone                                                                                                                                                                                                                                                                                                                                         |
| § Actions, "Opening it"                 | `shows Today; the block stands first in the day's column.`                                                                                                                                                                                                                                                                                                                                                                    |
| § Actions, a kind dismissed 3 days      | stays for Checkpoints. In Coach: three days without any answer, and it goes quiet. On the next Monday the morning's question comes once; an answer brings the coach back                                                                                                                                                                                                                                                      |
| § What it stores                        | add: `the mode, the quiet hour, the two limits`; the limit's default is 4, not 3                                                                                                                                                                                                                                                                                                                                              |
| § Consequences                          | "at most three interruptions" becomes "at most four, and eight with the owner's agreements"                                                                                                                                                                                                                                                                                                                                   |
| § Confirmation                          | the test `a fourth checkpoint on a day with the limit 3` becomes `a fifth with the limit 4`; the card's test reads `Top 3 today · 2 still open` for the block and the names for the message; the tests of the four kinds from 3b on stay as they are, and until then none of the four is offered; new: nothing after the quiet hour, a deadline included                                                                      |
| § Open question 4                       | answered: 4 of its own, 8 in all, from 0                                                                                                                                                                                                                                                                                                                                                                                      |

"The card" of ADR-0022 is this block: the word may stay there, but on Today it has no frame.
