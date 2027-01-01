---
title: The coach
status: draft-2 (accepted; the owner's answers of 2026-12-31 applied)
date: 2026-12-31
slice: "not planned yet; C1a, C4, C1b, C2, C3 in the architect's order (§ In this order), after the coach's ADR (agreements and the coach mode; number 0025 is kept for it, not written yet)"
changes: "[[today-wide]] § The list 2 and § Room for what comes; [[weekly-review]] § Keys; [[settings]] § Tabs, the Time tab; ADR-0022 (`checkpoints.md` § What changes in ADR-0022)"
artboards:
  [
    mockups/Coach-Today.dc.html,
    mockups/Coach-Today-1100-RU.dc.html,
    mockups/Coach-Today-Morning.dc.html,
    mockups/Coach-Line.dc.html,
    mockups/Coach-Line-RU.dc.html,
    mockups/Coach-Ladder.dc.html,
    mockups/Coach-Ladder-RU.dc.html,
    mockups/Coach-Corner.dc.html,
    mockups/Coach-Morning.dc.html,
    mockups/Coach-Morning-RU.dc.html,
    mockups/Coach-Week.dc.html,
    mockups/Coach-Week-RU.dc.html,
    mockups/Coach-Week-Review.dc.html,
    mockups/Coach-Month.dc.html,
    mockups/Coach-Month-RU.dc.html,
    mockups/Coach-Voices.dc.html,
    mockups/Coach-Voices-RU.dc.html,
    mockups/Coach-Days.dc.html,
    mockups/Coach-Settings.dc.html,
    mockups/Coach-Settings-RU.dc.html,
    "+ -Dark variants",
  ]
related:
  [
    "[[checkpoints]]",
    "[[today-wide]]",
    "[[add-time]]",
    "[[weekly-review]]",
    "[[timer-mac]]",
  ]
---

# The coach (draft-2)

**One form for every question.** In the morning, at a start, at an end, on a Sunday it is the same small thing: what it is about, a question of a few words, answers by number. It stands in the corner of the screen while another app is in front, and on top of Today's day when MoonShine is.

**What he has agreed on is written in ink.** A planned time is in pencil: grey and thin. An agreed one has the colour of text, in the list and on the timeline. No new kind of row, no new colour, no sign.

**The push is in the offer, not in the voice.** It comes at the agreed minute, with a number in it, once. Then it is silent.

Every name and number on the artboards is invented (`demo-data.md` § Today with the coach).

## The nine problems

| Problem                                 | Answer                                                                                                                                                                                                                                                   |
| --------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Agreements on Today                     | They take the three places of Top 3: the main thing first, at 17, then one or two more. A time in ink tells one from a task, a block with an outline of ink from an event (§ On Today)                                                                   |
| One line, five seconds                  | ⌥⌘A opens the line under the three places. On a task its name is there: `1610 ↵`. On an agreement the same key moves it (§ The line)                                                                                                                     |
| Notification and answer                 | Two buttons on the banner. The rest in a small window at the same corner, which takes the keyboard and not the app; ⌃⌥A opens it at any time (§ The question)                                                                                            |
| The morning                             | One form in two places, never in both at once. One press when the first proposal is right, five for all of it (§ The morning)                                                                                                                            |
| The tone                                | Of three voices the one that asks: one to six words, no word about him (§ The voice)                                                                                                                                                                     |
| Checkpoints beside it                   | One block, the first in the day's column: a question while there is one, else what is still open (`checkpoints.md`)                                                                                                                                      |
| Week and month                          | Wednesday and the 15th live inside the morning. Sunday's question stands on the way out of the weekly review, whose page does not change. A month's last day has a message of its own, with the numbers of three months in it (§ The week and the month) |
| Settings                                | One card at the top of the Time tab, eight rows with the coach on, one when it is off (§ Settings)                                                                                                                                                       |
| A day of eight, a day without an answer | The main thing always has its place, an end gives way and is asked with the next message. Unanswered, every question comes once (§ What comes when)                                                                                                      |

## On Today

`Coach-Today`: Wednesday 3 March, 13:22. The main thing was moved to the afternoon, the second runs, the third was agreed on by a chat.

**The three places.** While the coach is on, Top 3 is filled in this order: the main thing, the other agreements by their time, then flagged tasks as before, a deadline first. A fourth agreement stands in its line's section with its time in ink. The header and its caption stay.

- **The main thing is 17 semibold,** up to two lines; one or two more are 15 medium. Without a main thing the three titles stay 15 semibold, as they are. Size still says one thing: priority.
- **The second line** says what it is for, as before, and `from the chat` when a chat has agreed on it.
- **`When` holds the agreed time in ink** (12 medium, `text`), and under it one state, the first that applies: `● 0:12` in accent while it runs, the `Due` badge, `overlaps 14:00` when an event has moved into it, `was 10:10` after a move. No reason stands on Today: it is between him and the coach, and others see this page.
- **The estimate stays the task's.** An agreement of 50 minutes on a task of 40 shows both.

**One task, one row, one block.** The planned time of a task that has an agreement is not drawn; the tooltip keeps it. A task without a date in OmniFocus stands on Today because of its agreement and is counted with the others.

**On the timeline** three things can be told apart without colour:

|                | Drawn                                         | Says      |
| -------------- | --------------------------------------------- | --------- |
| an event       | a fill, a bar in its calendar's colour        | given     |
| a planned task | an outline of 1, `checkboxStroke`             | in pencil |
| an agreement   | an outline of 1.5, `text`, the title semibold | in ink    |

| State     | In the list                                                                                                                              | On the timeline                |
| --------- | ---------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------ |
| agreed    | its place, the time in ink                                                                                                               | outline of ink                 |
| started   | the same, `● 0:12`; with a timer the running pill of `timer-mac.md` stands there instead                                                 | now's dot at its edge          |
| moved     | at the new time, `was 10:10`                                                                                                             | at the new time alone          |
| done      | leaves its place; the task goes back to its line, or to Done today when OmniFocus has it done; a thing without a task goes to Done today | faded like all that has passed |
| dropped   | gone; the task is where it was                                                                                                           | gone                           |
| no answer | unchanged, as every open task after its time                                                                                             | unchanged                      |

The circle stays the task's: before the Act phase it shows what OmniFocus knows, and closing an agreement does not fill it.

**The first block of the day's column** holds one thing at a time. While a question waits, the question; else what is still open and, at its head, `next question 13:55`; when his agreements cover all of that, as here, `Next question 13:55` alone (`checkpoints.md`). Until 3b nothing in it needs the hours of today. A question stands on the window's own ground from edge to edge of the grey column: what asks for something stands on white, as in the weekly review. It is no card. It stands above everything in the column and does not scroll, since the day opens at now; what is still open goes under `Today so far`, once that exists, and scrolls.

## The line

`Coach-Line`. Under the three places, a row like the others in the colour of a hint: `Agree on a time… ⌥⌘A`. While he types, the row fills its own columns: the emoji, the length under `Estimate`, the time under `When`. **↵ agrees on what stands in the row,** nothing else.

| He types                                        | It reads                                                                                                                                             |
| ----------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| `mov`                                           | a name: today's tasks, the next steps of the goals, projects, goals, lines, found as Add time finds an activity. The list closes when a time follows |
| `1610`, `16:10`                                 | the start                                                                                                                                            |
| `1610 1700`, `16:10–17:00`                      | start and end                                                                                                                                        |
| `1610 40`, `1610 1:20`, `1610 +40`              | start and length                                                                                                                                     |
| `40`, `90m`, `1h20` alone                       | a length, at the time it proposes                                                                                                                    |
| `after print`, `после print`                    | ten minutes after that event; when the event moves, this moves with it, and that is not counted as a move                                            |
| `tomorrow 10`, `fri 940`, `завтра 10`, `пт 940` | another day                                                                                                                                          |
| a name it doesn't know                          | the thing itself, without a task                                                                                                                     |

- **One difference from Add time:** there `1:20` alone is a length, here the first time is always a start. Everything else is the same function (`add-time.md` § Fields).
- **The time it proposes** is the first stretch that is long enough: ten minutes after an event, an anchor or another agreement, at a full ten, before the quiet hour. Planned times don't block it: pencil gives way to ink. → takes it, as in Add time.
- **The length,** when none is typed: the task's estimate times what the project usually takes, to the nearest five; without an estimate what the last ones there took; else 30.
- **Facts stand under the field** and stop nothing: an overlap, a time after the quiet hour, `usually ×1.3`. A time that has gone is refused, in Add time's manner.
- **⌥↵ without a time** keeps the thing for a morning (§ The morning, Not to forget).
- **Moving:** ⌥⌘A on the agreement, in the list or on the timeline: the time is selected, type over it. Dragging the block on the timeline is not in the first version. No reason is asked: reasons belong to the ladder.
- **⌘Z** takes back the last thing agreed, moved, answered or dropped, a chat's included. The status bar says it for eight seconds.

Counted in presses: from a task `⌥⌘A 1610 ↵`, six; from nothing `⌥⌘A mov 1610 ↵`, ten.

**From any app:** ⌃⌥A with no question waiting opens the small window with what has been agreed for today and the same line.

## The question

Top to bottom: the thing (emoji, title 13 semibold, up to two lines), its time in ink, at a start the line he left himself (`next: the turn into the coda, slowly`), the question (17 semibold; 15 on Today), the answers, 28 high with their numbers, and the way out. One edge for all text; emoji and numbers hang left of it.

- **A number answers at once,** ↑↓ and ↵ do the same. `0` is `Not today` on every step that is about today. In a step with a field the answers have no numbers, since he types; `Not today` is its last row there.
- **Esc is later:** the window closes, the question waits on Today. It is not asked again by itself.
- **⌘↵** opens the thing: the task in OmniFocus, the note in Obsidian. **⌥⌘A** gives the chosen row another time. **⌘Z** goes back one answer.

| In front                                                   | Where the question comes                                                                                                                                                                                                                                                                                                                        |
| ---------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| another app, and the overlay is on the screen              | in the overlay: a second row of its pill with the banner's two answers. No banner. `Started?` stays there until it is answered or the thing's time has gone by, with the one sound; any other question makes none and is the pill's dot after two minutes. A click or ⌃⌥A opens the question where the pill is (`overlay.md` § The coach in it) |
| another app, and the overlay is open or in focus           | nothing until it folds; in a focus nothing but a deadline                                                                                                                                                                                                                                                                                       |
| another app                                                | a banner. From its second button, or by ⌃⌥A, the small window: 340 wide, at the corner where the banner was                                                                                                                                                                                                                                     |
| MoonShine, on Today                                        | no banner: the question stands on top of the day, with nothing chosen and without taking the keyboard. ⌃⌥A or a click goes into it                                                                                                                                                                                                              |
| MoonShine, on another screen or with its right side hidden | a banner, as from another app                                                                                                                                                                                                                                                                                                                   |

**The small window** is a panel that takes the keyboard without making MoonShine the active app: his own app stays in front, and its caret is back when the panel closes. It closes after the last answer, on Esc, and when he clicks elsewhere. It has no title bar and no buttons, and comes on the screen where the banner came. It is the overlay's panel; with the overlay off it stands at the top right.

**The banner:** the question is the title, the thing its text, at most two actions. Apple shows the first two actions in a banner ([documentation](https://developer.apple.com/documentation/usernotifications/unnotificationcategory/actions)); how the Mac lays them out, side by side or behind `Options`, is the system's, and nothing here depends on it.

| Banner                                                                                                      | First action                              | Second action                                |
| ----------------------------------------------------------------------------------------------------------- | ----------------------------------------- | -------------------------------------------- |
| `Started?`                                                                                                  | `Started`: done                           | `Not Yet…`: the small window, at the reasons |
| `Done?`                                                                                                     | `Done…`: the small window, at the minutes | `Still Going`: asked again in 30 minutes     |
| `When?`, once its time has gone by                                                                          | `At 15:10`: the first proposal, done      | `Answer…`: the small window                  |
| `The main thing today?` with the first proposal                                                             | `Agreed`: the morning is over             | `Answer…`: the small window                  |
| the morning when the main thing is settled: `One or two more?`, else `Still needed?`, else `Did it happen?` | `Enough` · `Later` · `Yes`                | `Answer…`                                    |
| Sunday's, and the one of a month's last day                                                                 | `Answer…`                                 | `Later`: it waits on ⇧⌘R, or behind ⌃⌥A      |

- A click on the banner itself opens Today, as macOS does it. The actions leave MoonShine in the background.
- **Never more than one of ours in Notification Center:** a new message takes the place of the last one. So nobody comes back to a pile of old questions.
- One more line at most, a fact (`checkpoints.md` § What joins what): until 3b a deadline or how many of the Top 3 are still open, from 3b on a floor too. Sound: at a start alone, the system's own.
- Private mode holds here first: `Line 1` in place of a name, `•••` in place of a number.

## The ladder

`Coach-Ladder`. Every step is the same window.

| Question                                                                              | Answers                                                       | What follows                                                                                                                                 |
| ------------------------------------------------------------------------------------- | ------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| `Started?` five minutes after the start                                               | `Started` · `Starting now` · `Not yet`                        | began at the agreed time, or now; its end will be asked · the next row                                                                       |
| `What got in the way?`                                                                | nine, in his order; `other…` takes a few words                | a reason that is enough: `When?` · any other: `Start now, 15 minutes?` · its third move, whatever the reason: `Make it smaller, or drop it?` |
| `When?`                                                                               | a time as in the line, three proposals, `Not today`           | the new time is the new point                                                                                                                |
| `Start now, 15 minutes?`, but `When?` while an event runs or begins within 15 minutes | `Start now` · `At an exact time today…`                       | runs from this minute, its end comes in 15; the timer starts with that target once there is one (TM1) · `When?` with today's times           |
| `Make it smaller, or drop it?`                                                        | `Smaller: 45 min` · `Drop it`                                 | half the length at the next free time; ⌥⌘A for another · the task stays in OmniFocus                                                         |
| `Done?` at its end                                                                    | `Done` · `Still going`                                        | the next row · asked once more in 30 minutes, then it waits on Today                                                                         |
| `How long, and what comes next?`                                                      | the minutes from its start to now, to be corrected; `next: …` | an empty line means that it is finished. A filled one stands in the window the next time that task or project starts                         |

- **Its time went by while something else ran:** a focus session, another agreement, an event that came later, or he was away. When that ends the question is `When?` at once, the same day. No reason is asked, since MoonShine knows it: `was 10:10 · Seminar on sampling until 12:00`. The new time is a move like any other. While its time still runs the question is `Started?` as always. For a thing of twenty minutes or less it is `Done?`, and `Not yet` there leads to `When?`.
- **Its own timer, or a focus session on it, is the answer to `Started?`.** Nothing is asked, and its end is counted from there.
- **It insists by one offer.** After it nothing comes until the new time; without a new time, nothing until the next morning.
- **Twenty minutes or less: one question, at the end.** `Done?` with `Done` · `Not yet`, on the banner too, and `Not yet` leads into the same ladder. Two messages within ten minutes about a quarter of an hour would cost more than they give.
- **`Not today`** keeps it for the next morning, where it is proposed first. It counts as a move, so at the third one it leads to `Make it smaller, or drop it?` like any other.
- **What counts as a move:** a new time given in the ladder, at `When?`, in the line or by a chat. Not an event that took it along.
- **The minutes stay with the agreement.** They are compared with the planned ones and never become logged hours.

## The morning

`Coach-Morning`, and with MoonShine in front `Coach-Today-Morning`.

|                               | A card on Today                    | A window                                       | **One form in both places (taken)**                       |
| ----------------------------- | ---------------------------------- | ---------------------------------------------- | --------------------------------------------------------- |
| Reaches him in another app    | no                                 | yes                                            | yes                                                       |
| The day in view               | yes, the timeline                  | needs a drawing of its own                     | the timeline, or one row of the hours in which it may ask |
| When he opens MoonShine first | there it is                        | a window over the page that shows the same day | there it is                                               |
| Costs                         | the day begins with opening an app | a second place to look for what was agreed     | one view, two hosts                                       |

The conversation is the window's, the result is Today's. Never the same question in two places at once.

| Step | Asks                                                                | When                                                                   |
| ---- | ------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| 1    | `Did it happen?` about an agreement of yesterday that has no answer | once each; none on most days                                           |
| 2    | `The main thing today?`                                             | when the day has none: neither agreed the evening before nor by a chat |
| 3    | `One or two more?`                                                  | when nothing but the main thing is agreed; ↵ is `Enough`               |
| 4    | `Still needed?` about one thing not to forget                       | when there is one                                                      |
| 5    | what was agreed, and when the first question comes                  | closes by itself after five seconds                                    |

**What is settled is not asked.** With no step left there is no message, and the day begins with the first question about a thing. Wednesday, the 15th and a chat follow the same rule.

- **What it proposes as the main thing:** the week's main thing, then the starred goals that have stood longest, by their next step, then flagged tasks. Three at most and `Something else…`. **Each with a time there is for it,** in ink, and one fact why it is here: `1 of 3 this week` · `last Fri 26` · `flagged`. A deadline of today is always among the one or two more, unless it is the main thing.
- **Honest minutes:** a task of 40 on a project that usually takes ×1.3 is proposed with 50, and says so.
- **The row of hours** goes from the day window's start to the quiet hour: events as fills, anchors in pencil, what is being agreed in ink. It fills while he answers. On Today it is left out: the timeline is under it.
- **When:** every day, at his time (08:45 on the artboard), and at the latest 45 minutes before the first event, but never before the day window starts. An all-day event is no first event, nor is one that began before the window. A day off is `0`, one press. If he is not at the Mac it waits until he is, until 13:00; after that it stands on Today.
- **Counted in presses:** `Agreed` on the banner, one. All of it with two agreements: `1` · `2` · `↵` · `4` · `↵`.
- **`Not today`** in step 2: no question until tomorrow, `Quiet until tomorrow` on Today. What he agrees on after that is asked about.

**Not to forget:** his own list (⌥↵ in the line), OmniFocus tasks planned 14 days ago or earlier, and open boxes under named headings of the notes he lists. One a day, the one shown longest ago. `Later` brings it back after seven days; a date brings it back that morning.

**What MoonShine can't write it says.** Before the Write and Act phases `Done` and `Drop it` end its question, not the thing: the next row reads `Still open in OmniFocus · ⌘↵ Open it`.

## What comes when

The rules are code, `rules.py` of this round. The days of `Coach-Days` are its output. On 40,000 invented days with focus sessions, absences and events that came later it never sent more than eight and nothing after the quiet hour. It asked about the main thing on every one of them, at the first minute nothing held it, unless the quiet hour came first; a second piece of code finds that minute without the rules. It asked nothing settled, nothing about the end of what had not begun, and nothing twice but an end after `Still going`. One thing is not in it: the facts a message carries.

| Comes                                      | When                                                                      | Counts as                                                                                 | If it can't come then                                                           |
| ------------------------------------------ | ------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| The morning, if a step is left             | his time, or 45 minutes before the first event; not before the day window | its own                                                                                   | when he is at the Mac, until 13:00                                              |
| A start (more than 20 minutes)             | the agreed time + 5                                                       | a point                                                                                   | when what held it ends: `Started?` while its time runs, after that the next row |
| `When?`: its time went by                  | when what held it ends                                                    | a point: the main thing's is a message of its own, the others' goes with the next message | on Today; the next morning asks once                                            |
| An end                                     | the start he confirmed + its length                                       | a point                                                                                   | waits; asked with the next message                                              |
| A thing of 20 minutes or less              | its end                                                                   | a point                                                                                   | as an end                                                                       |
| Wednesday, the 15th                        | inside that morning                                                       | —                                                                                         | —                                                                               |
| Sunday, if the next week has no main thing | an hour before the quiet hour                                             | its own                                                                                   | on ⇧⌘R                                                                          |
| A month's last day                         | an hour before the quiet hour; on a Sunday in Sunday's message, after it  | its own                                                                                   | behind ⌃⌥A, for three days                                                      |
| A deadline alone                           | when a focus session holds a message and something is due today           | its own                                                                                   | —                                                                               |
| The set times of the checkpoints           | not while the coach is on (`checkpoints.md`)                              |                                                                                           |                                                                                 |

| What gives way                | To what                                                                                                                                                                             |
| ----------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Everything                    | the quiet hour: the earlier of 19:00 and the day window's end                                                                                                                       |
| Everything but a deadline     | a focus session, his absence, an agreement that runs; not a focus session on the thing itself                                                                                       |
| A question about an agreement | an event that came or moved over it after it was agreed, until the event ends. Today says `overlaps 14:00` at once. What he agreed on over an event he could see is asked as agreed |
| All but the first             | another message of the same minute: one message, the others follow it in the window. First a deadline, then a start or `When?`, the morning, an end, Sunday, the month              |
| Everything                    | the main thing's two places in the eight, its question and its end                                                                                                                  |
| An end                        | a start within the next 15 minutes, with which it is asked; and the places of what has not begun                                                                                    |
| Sunday's question             | the limit of four of its own, and of eight in all                                                                                                                                   |
| The older message             | the newer one, in Notification Center                                                                                                                                               |

- **An ordinary day has four:** the morning, the main thing twice, one short thing. The sample day has seven, since its main thing moved.
- **A day of eight:** at 13:55 five have come; one thing has not begun and the main thing still has its start and its end. So `Done?` about the cards waits and comes with the sixth.
- **The main thing goes by:** agreed for 10:40, and at 10:20 an event of 10:30–12:00 comes over it. Nothing at 10:45; at 12:00 `When?`. Later a focus session runs over the cards, and their `When?` goes with the main thing's `Started?`.
- **He is away or the Mac sleeps:** on coming back one message, with everything that still holds behind it.
- **No answer at all:** each question once. What has no answer is not "missed": it stays as it is, the next morning asks once, and after that MoonShine says nothing more about it.
- **Three days without a single answer:** it goes quiet by itself, and it ends by itself. On the next Monday the morning's question comes once. An answer brings the coach back, none keeps it quiet for another week: otherwise it would stop for good in the weeks when it is needed most. A day counts when at least one question reached him, and an answer in a chat is an answer. On Today: `Quiet since Friday · asks on Monday` · `Ask Again` · `Turn Off`. A holiday or an illness needs no setting.

## The voice

`Coach-Voices`: three on one example, the cover letter at 13:15, then `distracted`, then a third move.

|                  | The trainer                                                                                           | The friend                                                                                                                                                 | **The colleague (taken)**                                    |
| ---------------- | ----------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| At the start     | `Time! … Go!` · «Пора! … Поехали!»                                                                    | `How is the cover letter going? No rush, a friendly check-in.` · «Как там cover letter? Без спешки, просто спрашиваю.»                                     | `Started?` · «Начали?»                                       |
| Distracted       | `Distracted? Phone away. 15 minutes, now!` · «Отвлеклись? Телефон в сторону. 15 минут, прямо сейчас!» | `That happens to everybody! How about a tiny 15 minutes?` · «Со всеми бывает! Может, хотя бы 15 минуточек?»                                                | `Start now, 15 minutes?` · «Начать сейчас, на 15 минут?»     |
| The third move   | `Third time. Do it or drop it.` · «Третий раз. Делайте или снимайте.»                                 | `You have moved this a few times, and that’s fine! Could it be too big?` · «Вы несколько раз переносили, и ничего страшного! Может, дело слишком большое?» | `Make it smaller, or drop it?` · «Сделать меньше или снять?» |
| On the tenth day | noise, or something to argue with                                                                     | says that something is wrong while denying it                                                                                                              | still a question                                             |

**Why not a louder one.** He asked for a push, so the trainer was the obvious voice. Two large experiments say what a voice can do. With 25,718 people in 89 countries the controlling wording left more defiance than the one that gave room, though no more than no message at all, and neither changed what people meant to do ([PNAS 2022](https://pmc.ncbi.nlm.nih.gov/articles/PMC9295806)); commands made people angrier at the message, and what they did was the same ([Krpan and Dolan 2021](https://eprints.lse.ac.uk/108999/2/19485506211005582_1_.pdf)). Both are about a pandemic, not about a task at ten past one. What does move people is a plan with its when: 642 tests, d between .27 and .66 ([Sheeran, Listrom and Gollwitzer 2024](https://informahealthcare.com/doi/full/10.1080/10463283.2024.2334563)). So the push is put where it works: at the agreed minute, small, with a number.

**The rules for every sentence:**

1. A question or an offer, never a statement about him. No "you", in Russian no «вы» and no form with a gender. (Settings speak as Settings do.)
2. Six words at most. An offer has a number in it.
3. Once. The next step is another question, not the same one louder.
4. No praise, no comfort, no apology, no exclamation mark.
5. Facts have a time or a number: `was 10:10`, `quiet for 46 days`.
6. **His reasons are his words.** They appear as answers and nowhere else: no sentence, sum or summary of MoonShine names one. That is why `distracted` may stand among them (`tone-glossary.md`).

## The week and the month

`Coach-Week`, `Coach-Week-Review`.

**Wednesday has no message of its own.** That morning already chooses the day's main thing, and it knows how far the week's is: `1 of 3 this week`. Then one more step about the next time that has none, `And the third?`, with a free one, and `Two are enough this week`: a week gets smaller on Wednesday and not on Sunday.

**The weekly review does not change.** It states facts; no row of it says what he should do. The coach asks **on the way out**: on Sunday the foot button `Plan week 18 ⇧⌘R` first opens the question over itself, once. An answer goes on to Week, Esc leaves him on the review, ⇧⌘R again goes on without it. Who has not opened the review by an hour before the quiet hour gets the same question as a message. **A week whose main thing is chosen,** on the review or by a chat, gets neither: ⇧⌘R goes on to Week, and what stands still is asked about on the 15th.

1. **Three numbers** the review doesn't have: how often the week's main thing was done, how many agreements, planned against taken.
2. **`The main thing of week 18?`** The quarter's starred goals, those with nothing in that week first: the gap in the review's third column is the first proposal here.
3. **`How many times?`** The number is the answer. The times get their places on Week, not here.
4. **What stands still,** at most three, one at a time.

**What stands still** is a goal of the quarter, an item of the month's focus or an active line with a budget that for 14 days has neither hours nor a completed task: `Do it on…` · `Make it smaller…` · `Pause it until…` · `Drop it`. MoonShine keeps the answer with its day. **The note stays the truth:** nothing is written into it, ⌘↵ opens it, and until he changes it the goal stands everywhere as the note has it. Where the line or the goal would be called quiet, his answer stands instead: `paused until 1 June`.

**What it learns** is one number for a project: the middle one of what the last five agreements took against what was planned, from the third on. Between ×0.9 and ×1.1 it says nothing.

### The month

`Coach-Month`. **The 15th** is a step of the morning: the items of the month's focus, each with its last activity, and the card above for one that has stood still for 14 days. When nothing stands still the step is left out.

**The last day** shows the numbers of the month, once a month and nowhere else, and asks one thing at the end. Four places were compared:

|                               | A step of the last morning                   | A page `Month` in Review                                           | On the way out of the weekly review               | **A message of its own, in the same small window (taken)** |
| ----------------------------- | -------------------------------------------- | ------------------------------------------------------------------ | ------------------------------------------------- | ---------------------------------------------------------- |
| The month is over             | no, its last day begins                      | on any day of it                                                   | on the last Sunday, up to six days early          | an hour before the last quiet hour                         |
| Time for it                   | a morning is under a minute, this takes five | enough                                                             | two questions at once, the week's and the month's | enough; it is the hour of Sunday's question                |
| Once a month and nowhere else | yes                                          | no: it is there every day, and a number that is there is looked at | yes                                               | yes                                                        |
| Room for three months         | 340                                          | a page                                                             | 340 over a page                                   | 400                                                        |
| Costs                         | the short morning                            | a page, its place in the sidebar, its states                       | the review stops being a page of facts            | one of the four messages of its own, twelve times a year   |

It is the same form, 400 wide: facts first, one question under them. The facts stay while the question changes.

1. **For the lines he chooses,** at first those with a floor and those of the quarter's starred goals, six at most: the budget, the hours a week of the last three months, and under them the days on which the floor was reached. This month in `text`, the two before in `secondary`. No sum, no difference, no arrow. Before 3b the last day's own hours aren't known yet: both numbers are counted up to the last day the phone's export has, and the tooltip says of how many days.
2. **Numbers MoonShine doesn't have,** from the key `numbers:` of the month's notes, in the note's order. MoonShine reads them and writes nothing. A month without one has `·`, and under the table `March isn't written yet · ⌘↵ Open the note`.
3. **A gate,** in its month: the key `gate:` of a horizon's note, a date and a criterion in one line. The criterion, and beside it the number whose name stands in it. `What happens with it?` · `As it was` · `Another date…`. MoonShine says nothing about whether it is met.
4. **`Into April?`** for each item of the focus that is still open: `Yes` · `Make it smaller…` · `Drop it`. At the end what goes into April. MoonShine writes no notes, so ⌘C copies the lines for April's `focus:`.

The window stands at its corner in front of Today too: the day's column is for the day. It closes when he clicks elsewhere, as always, and ⌃⌥A opens it at the same step, so that he can write a number into the note in between. While it waits the first block on Today has one row for it, `Into April? ⌃⌥A`.

```yaml
# the month's note                    # a horizon's note
numbers:                              gate: 2027-03 · 12 passes fitted
  passes fitted: 9
  resting pulse: 56
```

## Settings

`Coach-Settings`. One card, `Through the day`, at the top of the Time tab: it comes with C1a, before the rest of that tab, so there is no eighth tab.

| Row                                                                                                                  | Off | Checkpoints | Coach | At first                                              |
| -------------------------------------------------------------------------------------------------------------------- | --- | ----------- | ----- | ----------------------------------------------------- |
| `Mode`, and what it does, in one sentence                                                                            | ✓   | ✓           | ✓     | off                                                   |
| `Morning`                                                                                                            |     |             | ✓     | 08:45                                                 |
| `Times`                                                                                                              |     | ✓           |       | 13:00, 16:00; three at most                           |
| `Quiet after`                                                                                                        |     | ✓           | ✓     | 19:00                                                 |
| `At most`: 0 to 8, half of it its own; without the coach 0 to 4                                                      |     | ✓           | ✓     | 8; 4                                                  |
| `It may tell`: the kinds that are offered (`checkpoints.md` § The rows), until 3b `deadlines` and `Top 3 still open` |     | ✓           | ✓     | all                                                   |
| `Enough of a reason` · `Choose…`                                                                                     |     |             | ✓     | health, children, urgent work                         |
| `Not to forget` · `Choose…`                                                                                          |     |             | ✓     | his own list, OmniFocus                               |
| `At a month’s end` · `Choose…`: the lines beside their budgets                                                       |     |             | ✓     | the lines with a floor and those of the starred goals |

- Fixed, and said here so that nobody looks for a switch: five minutes after the start, 15 minutes of an offer, 14 days, one thing a day, Wednesday, Sunday, the 15th and the last day, a try on Monday after a silence.
- The first time a mode is chosen macOS asks about notifications. When it keeps them back, the card says so with the next step, and questions wait on Today. MoonShine opens at login from the slice that brings the `Notifier` (ADR-0017).
- A note is added with its heading. One with `moonshine_ai: false` is refused with that fact.
- Turning the coach off keeps the agreements: their times stay in ink, nothing is asked.

## Keys

| Key     | Does                                                                                                                                |
| ------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| ⌥⌘A     | on Today: the line · on a task: the line with its name · on an agreement: moves it · in a question: another time for the chosen row |
| ⌃⌥A     | from any app: the question that waits, else the line. System-wide and a setting, like ⌃⌥T                                           |
| 1–9 · 0 | an answer · not today                                                                                                               |
| ↑ ↓ ↵   | chooses, takes                                                                                                                      |
| →       | in the line: the proposed time                                                                                                      |
| ⌥↵      | in the line, without a time: keeps it for a morning                                                                                 |
| ⌘↵      | opens the task or the note                                                                                                          |
| ⌘Z      | takes back the last agreement, move or answer                                                                                       |
| Esc     | later; the question waits on Today                                                                                                  |
| ⇧⌘R     | on Sunday's review: the coach's question, then on to Week                                                                           |

⌥⌘A stands beside ⌥⌘P (`week-2.md`): one gives a day, the other a time. All are letters or signs, none a position; plain numbers answer where there is no field. ⌃⌥ is VoiceOver's own pair, so whoever uses it sets another.

## States

- **The coach is new:** no agreement yet. Today is as it was, with the line under Top 3. The first morning comes the next day.
- **No proposal:** the question with the line in place of rows.
- **No calendar access:** the line and the morning propose times between agreements and anchors, and say nothing about events.
- **More than three agreements:** three places, the others in their lines. A fact under the line from the fifth on: `Eight messages at most: some ends will wait`.
- **An event comes or moves into an agreement:** `overlaps 14:00` under its time at once. Its question waits until the event ends (§ What comes when). He can move it before: ⌥⌘A.
- **The event it follows is gone:** the time stays, and the tooltip says so.
- **Two days in one:** an agreement belongs to the day of its start. After midnight yesterday's questions are the morning's.
- **A month's note without `focus:`:** neither the 15th's step nor `Into April?`. The numbers come all the same, and `↵ Close`.
- **The Mac is in a Focus of macOS:** the system holds the banner; ⌃⌥A and Today have the question.

## Sentences

English and Russian: `copy.md` § Coach and checkpoints.

## SwiftUI

- **`CoachQuestion`,** an enum with one case for each step, and **`CoachQuestionView`,** which draws it. Two hosts: the panel and the first block of the day's column. The host sets the size of the question and the width.
- **The panel:** `NSPanel` with `.nonactivatingPanel` (it [can receive keyboard input without activating the owning app](https://developer.apple.com/documentation/appkit/nsnonactivatingpanelmask)), `canBecomeKey` true, `hidesOnDeactivate` false, `level = .statusBar`, `collectionBehavior` with `.canJoinAllSpaces` and `.fullScreenAuxiliary`; the content in an `NSHostingView`. Numbers through `.onKeyPress(characters: .decimalDigits)` on the steps without a field.
- **Banners:** one `UNNotificationCategory` for each kind, its actions without `.foreground`; always the same request identifier, so the new one replaces the old; `hiddenPreviewsBodyPlaceholder` is `A question`. The default action opens Today. When Today and its right side are in front `willPresent` returns nothing, else the banner. On Today the question is a `.safeAreaInset(edge: .top)` of the day's column.
- **⌃⌥A:** the hot key adapter of `timer-mac.md`; the key is found by its letter in the current layout.
- **The line:** a row of the `Table`'s section with a plain `TextField`; the reading is one Core function, shared with Add time. The list of names is Add time's overlay.
- **Ink:** `AgreementTimeText` and a stroke style in `DayRailRow`; no new colour.
- **The row of hours:** a `Canvas` over the same marks as the timeline, not compressed.
- **The month:** a `Grid` with five columns above the question, `.gridColumnAlignment(.trailing)` for the numbers; the window is the same panel with a width of 400.

## What it needs from Core

1. **`Agreement`:** title, an optional link (task, project, line, goal), day, start (a time, or after an event), length, main or not, source (Today, the morning, a chat), state, when it began, minutes taken, `next`, and its moves with their reasons. Commands with undo: agree, move, answer, drop. the coach's ADR amends ADR-0013 for the chat's.
2. **`CoachPlanner`,** a pure function: settings, agreements, events with the minute each was first seen or last moved, sessions, whether he is at the Mac, the clock → the next message and what waits. The table of § What comes when, the five days of `rules.py` and its checks are its tests. A second pure function over the last days says whether it is quiet.
3. **The free time** for a length, over events, anchors with a time and agreements.
4. **What a project usually takes.**
5. **The week's main thing** (a goal and a number) and **a decision about what stands still** (its subject, the answer, its day).
6. **Boxes of the listed notes:** open `- [ ]` items under a named heading, and nothing else of the body. It is an exception to the vault contract, which reads bodies for links and tags alone; the coach's ADR makes it.
7. **The month's numbers:** hours a week and days with the floor by calendar month; `numbers:` of a month's note and `gate:` of a horizon's note, two keys for the vault contract.
8. **Reasons** stay in the store of this Mac: not in a log, not in the copied week, and to a chat with that switch alone (round 9).

## In this order

As the architect has them, each useful alone:

- **C1a:** the record, the line, the ink; then the questions on Today, the morning and the mode in Settings. Likely two slices. Nothing comes by itself yet.
- **C4:** a chat agrees, moves and closes.
- **C1b:** banners, the small window, ⌃⌥A, the limit, the quiet hour.
- **C2:** the week, what stands still, Not to forget; the month and its numbers.
- **C3:** what a project usually takes.

## Acceptance

- [ ] Blurred until nothing can be read, the main thing is the darkest text under the toolbar. In greyscale an event, a planned task and an agreement are told apart on the timeline.
- [ ] With an agreement no task stands twice in the list, and its planned time stands nowhere but in a tooltip.
- [ ] From a selected task an agreement takes `⌥⌘A 1610 ↵`; ↵ stores exactly the time and the length the row showed.
- [ ] Moving an agreement moves its questions; the old ones never come.
- [ ] From another app `⌃⌥A 1` answers, and typing goes on where it was. MoonShine's windows do not come forward.
- [ ] The nine reasons, a new time, the offer and the minutes can be answered without the pointer, on Dvorak and with the Russian layout.
- [ ] After a reason that is not enough: one offer, then nothing until a new time or the next morning. No offer while an event runs or begins within 15 minutes.
- [ ] The main thing's time goes by under a focus session, an absence, another agreement or an event that came later: `When?` the minute that ends, the same day, without a reason, unless the quiet hour comes first.
- [ ] The main thing agreed on the evening before: the morning doesn't ask about it. Nothing left to ask, nothing comes. The same on a Sunday whose next week has its main thing.
- [ ] After three days without an answer it is quiet, asks once on Monday, and an answer brings it back, one given in a chat too.
- [ ] The third move shows no field for a time.
- [ ] No message before the day window or after the quiet hour, none in a focus session but a deadline; four of its own and eight in all at most; `CoachPlanner` over random days, as in `rules.py`.
- [ ] A day without an answer: as many messages as things agreed, and the morning. One of them in Notification Center.
- [ ] The minutes answered change no hour on Time, Lines or the weekly review.
- [ ] On a month's last day the hours a week of the three months are those of Line detail; no other page shows them side by side. MoonShine writes into no note.
- [ ] With the coach on the weekly review differs in two things: what ⇧⌘R does on a Sunday, and his answer in place of the days at a quiet line.
- [ ] No reason stands on Today, in a log, in the copied week or in a banner.
- [ ] No question and no answer has "you", more than six words, a banned word or an exclamation mark, in English and in Russian; nothing is red, and amber stands at a deadline alone.
- [ ] Off for a new user: no row, no block, no key does anything.
- [ ] Checked in Russian at 1100 × 700, light and dark, and with VoiceOver.

**Checked on the artboards:** every time, length and sum computed from the invented day by the rules above; the four days are the output of the code; the hours of the three months from the weeks of § Lines' quarter; greyscale and blur; the Russian sentences in the same frames; contrast of the ink on both grounds. **Not checked:** anything on a real Mac. Three things need a look there first: how a banner shows two actions, whether the panel gives the caret back in every app, and whether it comes over an app in full screen.

## What he loses

- The three equal titles of Top 3 on a day with a main thing.
- A flagged task its place, when three things have been agreed: it stands in its line, with its flag's caption in the header.
- One quiet line under Top 3, taken by the field.
- The numbers of three months beside each other on any day but the last of a month. Whoever wants them earlier has Line detail, one line at a time.
- Notes on what got in the way: MoonShine keeps them and shows them nowhere. Whoever wants to look back at them asks a chat, with that switch on.

## Decisions (owner, 2026-12-31)

1. ⌥⌘A opens the line, ⌃⌥A the question from any app.
2. Twenty minutes or less get one question, at the end.
3. Wednesday stands inside the morning, Sunday an hour before the quiet hour. What is settled is not asked, neither in the morning nor on Sunday.
4. After three days without an answer it goes quiet, and asks once on the next Monday.
5. The main thing is 17 and the others 15 medium, while there is a main thing.
6. A thing whose time went by while something else ran is asked about the same day, with `When?` and without a reason. An event that came later holds the question; one he could see does not.
7. The morning never comes before the day window starts.
8. The month's last day shows its numbers, once a month and nowhere else, in a message of its own.
9. What needs the hours of today waits for 3b (with the answers on the timer's round). Until then the block and the messages offer deadlines and `Top 3 today · 2 still open`, which is true whatever was tracked.
