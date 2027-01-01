---
title: The overlay, and the same panel under the menu bar
status: draft-2 (accepted; the owner's answers of 2026-12-31 applied)
date: 2026-12-31
slice: "Time's Day first, read only, without any timer (`time.md` § Day); TM1 takes the rule for two devices; TM3 builds the panel, then the overlay (§ In this order)"
changes: "[[timer-mac]] § Layout, § Activities, § Switching, § Check mark; [[coach]] § The question; [[today]] § Time; [[time]] § Day"
artboards:
  [
    mockups/Overlay.dc.html,
    mockups/Overlay-RU.dc.html,
    mockups/Overlay-Private.dc.html,
    mockups/Overlay-Question.dc.html,
    mockups/OverlayStates.dc.html,
    mockups/OverlayStates-RU.dc.html,
    mockups/MenuBarTimer2.dc.html,
    mockups/MenuBarTimer2-RU.dc.html,
    mockups/TimerStates2.dc.html,
    mockups/TimerStates2-RU.dc.html,
    mockups/Today-Running.dc.html,
    mockups/Today-Running-1100-RU.dc.html,
    "+ -Dark variants",
  ]
related:
  ["[[focus]]", "[[timer-mac]]", "[[time]]", "[[coach]]", "[[private-mode]]"]
---

# The overlay (draft-2)

**One panel, wherever it stands.** October's popover of 380 × 820, the coach's small window and the overlay are one thing: at rest a pill, opened 340 wide, over whatever app is in front. It is built once.

**The act is a switch.** One stroke more than opening it goes back to what he did before, one digit reaches any of ten, three letters the rest. No confirmation, no field to fill.

**The Mac's timer knows the desk, not the day.** Until the phone's records come by themselves (3b), no sum of the day stands on this panel, in the menu bar or on Today.

Every name and number on the artboards is invented (`demo-data.md` § A timer at the desk). The day of forty records is in `time.md` § Day, the focus in `focus.md`.

## The eight problems

| Problem                     | Answer                                                                                                                                                         |
| --------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| One switch in one act       | ⌃⌥T ↩ goes back, ⌃⌥T and a digit reaches ten; with the mouse one click on the pill's `↩ 🤖` (§ Ten places)                                                     |
| Smaller than a line         | A place is an activity, `Scales`; its line gets the hours, 🎻 Violin (§ Activities)                                                                            |
| The background              | A mark on the activity. It runs on under every switch, one at a time; the day counts each minute once, for what lies on top (§ In the background)              |
| Phone and Mac               | The phone for the day, the Mac for the desk. A start on one ends what runs on the other (§ When the Mac's timer is the better tool, § One hour on two devices) |
| Pill, menu bar, Today, Time | One question each (§ What each shows)                                                                                                                          |
| A forgotten timer           | One question when he is back at the Mac, three answers, nothing cut (§ A long record)                                                                          |
| Focus                       | A size of this panel (`focus.md`)                                                                                                                              |
| What of October holds       | § October                                                                                                                                                      |

## When the Mac's timer is the better tool

**The phone is the tool of the day. The Mac's timer is the tool of the desk,** from sitting down to getting up.

| Part of the day                                             | Tool              | Why                                                                                         |
| ----------------------------------------------------------- | ----------------- | ------------------------------------------------------------------------------------------- |
| up, food, the way, errands, the family, the evening session | the phone, as now | it is in his hand, one tap on the Lock Screen; the Mac is closed                            |
| one thing at the desk, from half an hour on                 | the Mac, in Focus | it knows the task, the agreed minutes and where to begin. The phone may lie in another room |
| many short things at the desk                               | the Mac, by ⌃⌥T   | two strokes without lifting the hands                                                       |
| after the day's last record                                 | neither           | he types the evening later: Add time, Log by text                                           |

What the phone can't do: name the task, show what to begin with, keep MoonShine silent, answer the coach. What the Mac can't do before 3b: know the day. At noon it has the two hours at the desk and not the four before them. So `Today so far`, `Not tracked` and the distance to a floor leave the panel, the menu bar and Today, and the coach and the checkpoints don't tell them either: they would be wrong by all that the phone has. The time of a **task** is whole, since the phone knows no tasks.

## One hour on two devices

`TimerStates2`. ADR-0016 leaves this rule to TM1's plan; this is the design's proposal.

**The phone's tracker and this Mac are treated as one timer on two devices.** The rule counts, it doesn't cut: what each of them wrote stays stored as it came, and Core makes the counted day from both.

1. **A start on one ends what runs on the other.** He sits down and starts here: the phone's Tea counts until that minute, though it runs on there. He gets up and taps the phone: a timer forgotten here counts until that tap.
2. **On the same line it is one hour,** and the name it has here stands, since it knows the task.
3. **What was ended doesn't come back by itself.** The time after it is open, `Not tracked · on the phone: Tea`, and `Count it` gives it back with one click. That is a decision, stored beside the two records and not in them: the record's name, its start and the stretch. If a later export doesn't have that record, the decision counts nothing.
4. **A background is ended by another background alone.**

So he needs to do nothing on the phone when he sits down, and nothing here when he gets up. Until the phone's export of a day is read, the Mac's records stand alone. An export that is read again changes nothing, since nothing was cut when it was read before.

**The rule knows the two timers and nothing else.** Records he typed and the workbook's hours aren't touched by it, and they end nothing.

Compared: "what the Mac didn't cover stays with the phone". It loses nothing and says something false whenever the phone was forgotten: two hours of Tea. An open gap is honest, and he sees it. The rule is in `rules.py`: on 4,000 invented days with both devices no minute counts twice, a day never has more than its 24 hours, and every minute that a start took is either filled or shown open; an export read a second time leaves the day as it was.

It is also the rule that sync will have in 3b: ADR-0016 § Up to three running timers begins with the same sentence for two devices without a network.

## The panel

| Size                               | When                                   | What it holds                                                                             |
| ---------------------------------- | -------------------------------------- | ----------------------------------------------------------------------------------------- |
| at rest, 36 high, 240 wide at most | always, if the overlay is on           | one thing (§ At rest)                                                                     |
| opened, 340 wide, about 430 high   | a click on the pill, or ⌃⌥T            | what runs · the field · back and ten places · one or two reminders · the way into the app |
| focus, 340 × 108                   | ⇧⌘F, the button, the offer             | one thing, its first step and the next (`focus.md`)                                       |
| a question, 340 wide               | a click on the pill's question, or ⌃⌥A | the coach's window as in `coach.md`                                                       |

**A click never takes the keyboard.** He clicks a place and goes on typing in his own app. The keyboard comes with ⌃⌥T and ⌃⌥A, which ask for it, and with a click into a field. It goes back when the panel folds.

It folds after a choice, on Esc, and by a click on its head. Opened by a click it otherwise stays: he may want the places in sight.

### At rest

One thing, the first of these:

1. **a question** of the coach, two rows high (§ The coach in it);
2. **what runs:** emoji, name, `0:28`. The name gives way first, the time never. Whole minutes; nothing moves in between;
3. **what comes next,** in grey with its time, `🎻 Movement 2 … 16:10`: what he agreed on, else the next task with a time. With the pointer on it ▶ stands there;
4. **MoonShine's mark** alone, 36 wide.

At its end: a dot in accent when something waits inside (a reminder whose window has opened, a question he put off), `🚌` for a background, `+1` for a second one, `?` for a long record. With the pointer on it: pause, and `↩ 🤖`, one click back to what ran before.

It is opaque. Two texts through each other are read by nobody.

### Opened

- **What runs:** title 14 semibold, up to two lines, its time 17. Under it line, since, estimate; then `next: …`, what he left himself for this start (`coach.md` § The ladder). The line can be written at any time while the thing runs, and it is what he finds the next time. Buttons: `Focus`, pause, stop.
- **The field,** then **back and ten places** (§ Ten places).
- **One or two reminders,** always: those whose window is open now, else the next to come. A reminder is seen, not ticked (ADR-0017).
- `Open MoonShine` leads to Today, on the row of what runs.

## Ten places

- **`↩ Back to Evaluation`** stands first and is chosen when the panel opens: most switches go back and forth (`iphone-capture.md`).
- **Ten numbered places** in two columns, `1` to `0`, the activities he switches to most in this part of the day: the last 28 days, three parts, morning until 12:00, day until 18:00, evening. A digit switches at once while the field is empty.
- **A number stays with its activity.** Whoever stays among the ten keeps it, whoever comes back gets it again. The ten change at noon and at six, never while the panel is open.

| The ten are chosen                  | Switches that need no typing | Numbers that change in a day |
| ----------------------------------- | ---------------------------- | ---------------------------- |
| once for the whole day              | 71 %                         | 0                            |
| **for each of three parts (taken)** | **77 %**                     | **18**                       |
| anew every hour                     | 78 %                         | 46                           |

From `rules.py`, on invented weeks with 40 kinds of activity in which every third switch goes back, so the numbers are an illustration; his own weeks can be put through the same function. Why standing still is worth that one per cent: in an experiment with 27 people, menus whose upper part stood still were faster than menus whose upper part followed use ([Findlater and McGrenere, 2004](https://www.cs.ubc.ca/labs/edapt/papers/findlater2004.pdf)).

**The other thirty: type.** Prefix or substring as everywhere, plus his other words (`also:`). First activities with the line's name at the end, then today's tasks, then `New: “soldering” · no line yet`, which starts at once: a name is enough, the line can be given later in Time. Nothing asks anything.

|                  | Strokes from any app |
| ---------------- | -------------------- |
| back             | ⌃⌥T ↩                |
| one of ten       | ⌃⌥T `4`              |
| any other        | ⌃⌥T `car` ↩          |
| back, by mouse   | one click on `↩ 🤖`  |
| beside what runs | ⌥ with any of them   |

## Activities

- **A place is an activity:** a name with its line's emoji. MoonShine knows them from the mapping files (`activity`, `names:`), from the hours stored in the last 90 days, and from what he typed (U-10's rule: one name whatever its source). A line without activities of its own is one.
- **The hours go to the line.** The place never shows them: today's are not known here before 3b.
- **A task** started from Today or typed: the pill says the task; in Time it stands under its project's name, the task behind it.
- Pinned projects and the three sections of October are gone (§ October).

## In the background

`TimerStates2`. A long thing that runs under others: the train.

- **It is a mark on the activity,** `background: true` in the mapping file, or `Runs in the background` in the place's menu. Starting it puts it under what runs.
- **A plain start doesn't stop it.** The notice says so, `🚌 goes on · End it`, since arriving is when one forgets.
- **One at a time.** With it at most two things run beside each other: three in all, as ADR-0016 has it.
- **Counted twice nowhere:** its line gets all of its hours; the day gives each minute to what lies on top, and to the background where nothing does. Work, everything else and not tracked add up to the clock.
- It looks like an organ's pedal note: a thin line under the others that rises to full height where nothing lies on it.

## Switching

The notice of October stays eight seconds and takes its place under the pill's first row: `🔬 stopped · Undo · Keep running`. `Undo` is new here: the panel has no keyboard, so ⌘Z can't be said. In MoonShine's own window it stays in the status bar as drawn in October. When a **task** begins, `Focus` stands in the place of `Keep running`.

## A long record

A long record may be real. So nothing is cut, and there is one question, once for each session:

| When                                                                 | Question                                         | Answers                                                                                          |
| -------------------------------------------------------------------- | ------------------------------------------------ | ------------------------------------------------------------------------------------------------ |
| he is back and the Mac slept 15 minutes or more meanwhile            | `Did it go on?` with `The Mac slept 12:41–14:05` | `Yes, all the time` · `It ended at 12:41` · `A break, now it goes on`, which takes the sleep out |
| past the limit of its line (`check_after_h`, 4 h) with the Mac awake | `Still going?`                                   | `Yes` · `It ended at…`                                                                           |

It comes in the pill as `?` and opens with it; without the overlay the menu bar item has the `?`. No banner, no sound, and no question again. Without an answer the record stands whole and keeps its mark in Time. A background has no limit. Where the phone went on to something else, the rule for two devices has answered already.

## The coach in it

One panel, so nothing meets in a corner:

- **The overlay is on the screen: the question comes in it, and no banner is sent.** The pill grows by one row, with the banner's two answers. It takes no keyboard.
- **`Started?` keeps its push.** The banner it stands for has a sound and stays in Notification Center; a second row that goes after two minutes, without a sound, is easier to pass over. So at a start the row stays until it is answered or the thing's time has gone by, and it comes with the one sound of `coach.md`. MoonShine plays it here, since no notification is sent.
- **Every other question** comes without a sound and is the dot after two minutes. Who doesn't look at the screen is away, which `coach.md` has a rule for.
- A click or ⌃⌥A opens the whole question where the pill is.
- **The panel is open or in focus:** the question waits for it to fold. In a focus everything waits but a deadline of today (`focus.md`).
- **The overlay is off or hidden:** the banner, and the small window at the top right, as `coach.md` says.

## Where it stands

- At first at the top right, 12 from the edge and the menu bar, where macOS puts what comes by itself. A banner of another app covers it for five seconds; it doesn't move.
- It can be dragged by its ground, sticks to corners and to the middle of an edge, and opens away from the edge it sticks to. Its place is kept for each display; when a display goes, it stands where it stood on the other.
- On every Space. Over another app's full screen: § SwiftUI.
- **While MoonShine is in front it isn't there:** Today says the same. In a focus it stays.
- ⌃⌥O shows and hides it, in the menu View too.

## What each shows

|          | Its question        | Shows                                                                                                                | Leaves to others           |
| -------- | ------------------- | -------------------------------------------------------------------------------------------------------------------- | -------------------------- |
| menu bar | does something run? | the mark, full or empty. Emoji and time beside it while the overlay is off                                           | names                      |
| at rest  | what am I on?       | one thing and its time                                                                                               | everything else            |
| opened   | what now?           | back, ten places, `next:`, one or two reminders                                                                      | plans, sums                |
| Today    | what is to do?      | the running pill under `When`; in the day's column what was planned as an outline, what happened filled, in one lane | sums, the phone's records  |
| Time     | what was it?        | every record, both devices, the background                                                                           | the plan of the days ahead |

`Settings → Time: Show the timer in: Menu bar | Overlay | Both`. At first both.

## October

What of draft-5 holds. The boards that changed are drawn again, the others stand.

| Drawn in October                    | Stays                                                             | Changes                                                                                | Goes                                                                               | Why                                                                                               |
| ----------------------------------- | ----------------------------------------------------------------- | -------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| `MenuBarTimer`, the popover         | ⌃⌥T; typing finds everything; ↩, ⌥↩, ⌘Z; one row for each session | the panel of the overlay; activities instead of lines; ten places by number            | 25 tiles in three sections, pins, today's time on a tile, ⌘1 to ⌘9, `Today so far` | the panel would be built twice; ten places make most switches; the times would be wrong before 3b |
| Menu bar item                       | the mark, emoji and time, `+1`, paused                            | the mark alone while the overlay is on; `?` in place of the clock with a question mark |                                                                                    |                                                                                                   |
| `TimerStates`: where a timer starts | ▶ on a row, ⌘T, ⌥ beside; the event with its length               | the running pill stands under `When`                                                   |                                                                                    | on the wide Today every time stands there                                                         |
| … the notice                        | eight seconds, `Keep running`                                     | `Undo`, the background, `Focus` for a task                                             |                                                                                    | the panel has no keyboard                                                                         |
| … the check mark                    | a limit for each line, nothing trimmed                            | asked when he is back, three answers                                                   | the sheet at the stop                                                              | at the stop he no longer knows                                                                    |
| … nudges                            | the agreed minutes, the day's marks                               | silent in a focus                                                                      | the break nudge while in focus                                                     |                                                                                                   |
| … an edit that overlaps             | all                                                               |                                                                                        |                                                                                    |                                                                                                   |
| Work lines                          | the label                                                         | asked where it is first shown, in Time's Day                                           | the question on the first opening                                                  | the panel shows no work                                                                           |
| `Today-Time`: Today so far          | for 3b, as drawn                                                  |                                                                                        | on Today until then                                                                | § When the Mac's timer is the better tool                                                         |
| … two lanes                         |                                                                   | one lane: a session takes the place of its plan                                        | `Tracked` on Today                                                                 | the past is what happened, the rest is the plan; to compare them is Time's                        |
| `TimeDay`                           | plan and tracked on one axis, the editor, gaps, day marks         | every record a row beside its layer                                                    | clusters, three zooms, sub-lanes, the strip on top                                 | 8 of 40 records had a name (`time.md` § Day)                                                      |
| `TimeWeek`                          | all                                                               | a background's hours stand in its row in full                                          |                                                                                    | not drawn again                                                                                   |
| The iPhone's boards                 | all, for 3b                                                       |                                                                                        |                                                                                    |                                                                                                   |

**What he loses:** the whole palette at one glance, today's hours on the tiles, and the day's balance one click away in the menu bar.

## Private mode

`Overlay-Private`. It holds here first: this is what a shared screen shows. The pill is `● Line 3 •••`; `next:` and tasks are not said; reminders of a private line leave. **Places keep their numbers,** two of one private line as `Line 3` twice: his fingers know them. It is the one exception to "rows that can't be told apart are one row".

## Keys

| Key                | Does                                                                                     |
| ------------------ | ---------------------------------------------------------------------------------------- |
| ⌃⌥T                | opens the panel with the keyboard, at the overlay or under the menu bar; again closes it |
| ⌃⌥O                | shows, hides the overlay                                                                 |
| ⌃⌥A                | the coach's question (`coach.md`)                                                        |
| ↩ · ⌥↩             | the chosen place: switch · beside                                                        |
| `1` … `0` · with ⌥ | a place, while the field is empty                                                        |
| ↑ ↓ ← →            | choose                                                                                   |
| ⇧⌘F                | Focus, when the panel has the keyboard or MoonShine is in front                          |
| ⇧⌘T · ⌃⌘T · ⌘Z     | pause, stop, undo, as in `timer-mac.md`                                                  |
| Esc                | closes                                                                                   |

The three with ⌃⌥ are system-wide and settings. ⇧⌘F is not system-wide: other apps search with it. From another app: ⌃⌥T, ⇧⌘F.

## States

- **Nothing was ever tracked:** no places; the field says `Start…`, and under it stand today's tasks.
- **Fewer than ten activities:** as many places as there are.
- **The phone's export is old:** the ten come from the last 28 days that are known. Nothing is said about it here.
- **Three run:** one row for each under the first; the notice as in October.
- **MoonShine is quit:** the overlay goes with it (§ SwiftUI, B and C). A session runs on, its start is stored.
- **Reduce Motion:** the sizes change without a movement.

## Copy

English and Russian: `copy.md` § The overlay and Focus.

## SwiftUI

**The panel** is an `NSPanel` with a SwiftUI view in it, one controller for all four sizes and both anchors:

- Style `.nonactivatingPanel`, `hidesOnDeactivate = false`, and `becomesKeyOnlyIfNeeded = true`: a panel that doesn't activate its app becomes key only when the view that was hit asks for it ([documentation](https://developer.apple.com/documentation/appkit/nspanel/becomeskeyonlyifneeded)). So buttons work without the keyboard, and a field takes it.
- `collectionBehavior`: `.canJoinAllSpaces`, `.stationary`, `.ignoresCycle` ([documentation](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct)).
- **`NSStatusItem` instead of `MenuBarExtra`:** its window can't be opened from code (a [package](https://github.com/orchetect/MenuBarExtraAccess) exists to work around that), and ⌃⌥T has to. The item hangs the same panel under itself.

**Over another app's full screen.** An Apple engineer in the developer forum names three conditions, tested on macOS 26: a panel that doesn't activate, the level `.screenSaver`, and an app without a Dock icon, since regular apps are not layered above other apps' full-screen Spaces ([forum](https://developer.apple.com/forums/thread/826308)). MoonShine is a regular app.

|                                                             | Over windows, on all Spaces | Over full screen | Costs                                                                                            |
| ----------------------------------------------------------- | --------------------------- | ---------------- | ------------------------------------------------------------------------------------------------ |
| **A. In MoonShine (first)**                                 | yes                         | no               | nothing more                                                                                     |
| B. MoonShine gives up its Dock icon while no window is open | yes                         | only then        | the icon comes and goes                                                                          |
| C. A helper without a Dock icon, started at login           | yes                         | yes              | a second process on the store. It also holds the menu bar and the keys while MoonShine is closed |

A first. C when he misses it: the chat's server makes a second process on the store in January anyway.

**It can't:** stand on the lock screen; stand above a system banner; tell that the screen is being shared (`private-mode.md`).

**One controller for the overlay, the menu bar and the coach.** The first slice that needs it looks at three things on a Mac: that the caret comes back in every app he writes in; that a drag by the ground activates nothing; whether the overlay is in the picture when he shares one window. Stage Manager after that.

**The hot keys** go by key code, so the letter is looked up in the layout's ⌘ layer and registered anew when the layout changes. With Russian on that gives the key macOS itself uses for ⌘T.

**The ten** are a function of the stored entries and the clock (`rules.py` § 3), computed when the panel is closed.

## In this order

- **Time's Day, read only,** comes before the timer (`time.md` § On its own): the phone's records and the typed ones. It needs none of what follows, and `background: true` in the mapping file comes with it.
- **TM1** (as planned) with the rule for two devices and `activity` on a session. Time's Day gets this Mac's records and `Count it` with it; changing them comes with TM5.
- **TM3a:** the panel under the menu bar: what runs, back, ten places, typing, ⌃⌥T, the notice. It takes the place of the popover.
- **TM3b:** the overlay: at rest, dragging, ⌃⌥O, the setting. The long record's question.
- **Focus** (`focus.md`), after TM2.
- **C1b** puts the coach's question into it.
- **TM4** becomes smaller: the pill under `When` and one lane. `Today so far` waits for 3b.

## Acceptance

- [ ] From another app `⌃⌥T ↩` goes back and `⌃⌥T 4` switches; the caret is where it was, and the app in front stays in front.
- [ ] A click on a place, on pause, on `↩ 🤖` never takes the keyboard. A click into the field does, and Esc gives it back.
- [ ] A place keeps its number for as long as its activity is among the ten, over days and after a relaunch.
- [ ] A plain start leaves the background running, and the notice says so.
- [ ] The rules of `rules.py` hold in Core on the same random days: no minute twice, none gone without a word.
- [ ] A record from the phone that began after a session here ends it in the counted day, unless both are on one line. The stored records of both devices are the same before and after.
- [ ] The same export read twice, or read again after `Count it`, leaves the counted day as it was. Typed records and the workbook's hours never change by the rule.
- [ ] No sum of the day, no floor and no `Not tracked` on the panel, in the menu bar or on Today before 3b.
- [ ] With the overlay on, a question of the coach sends no banner; hidden, it does.
- [ ] `Started?` stands in the pill until it is answered or the thing's time has gone by, and comes with one sound. Any other question is the dot after two minutes and makes none.
- [ ] After the Mac slept 15 minutes under a running session the question is there once; without an answer nothing changes.
- [ ] Dragged to a corner on two displays, unplugged and plugged in again: it stands where it was on each.
- [ ] Private mode: no name, no time, the same numbers.
- [ ] Russian, dark, VoiceOver, Reduce Motion; no red, amber on a deadline alone.

## Decisions (owner, 2026-12-31)

For all three notes of the round.

1. A start on one device ends what runs on the other, and what is left open says so. The rule counts, it doesn't cut: both records stay stored as they came, and `Count it` is a decision beside them.
2. No sum of the day on Today and in the menu bar until 3b. The same holds for the coach and the checkpoints (`checkpoints.md` § The rows).
3. Time's Day is a core with rows beside it. It stands on its own and comes before the timer. A record of the phone's is read there and changed in aTimeLogger.
4. The background is a mark on an activity, travel first.
5. The first version doesn't stand over another app's full screen.
6. `Started?` keeps its push in the pill: it stays, with one sound. The two minutes are for all other questions.
7. Until 3b the timer on the Mac is a tool for the desk alone. Whether it is built before the coach's agreements is decided at the review at the end of January.
