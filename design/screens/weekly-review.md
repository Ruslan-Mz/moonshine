---
title: Weekly review
status: draft-1 (accepted; the owner's answers of 2026-12-25 applied)
date: 2026-12-25
slice: "not planned yet; three, after Week and before T-2: WR-1 Core, WR-2 the screen, WR-3 the copied text (§ In this order)"
replaces: "[[week]] § Weekly review mode"
changes: "[[quarterly-review]] and [[year-review]]: the switch and the menu; [[week]], [[week-2]] (§ What changes elsewhere)"
artboards:
  [
    mockups/WeekReview2.dc.html,
    mockups/WeekReview2-Quiet.dc.html,
    mockups/WeekReview2-1100-RU.dc.html,
    mockups/WeekReview2-Copy.dc.html,
    mockups/WeekReview2-Text.dc.html,
    "+ -Dark variants",
  ]
related:
  [
    "[[week-2]]",
    "[[today-wide]]",
    "[[lines-2]]",
    "[[quarterly-review]]",
    "[[year-review]]",
  ]
---

# Weekly review (draft-1)

**The review answers: what was this week, what must not get lost, and what is the next one about?** Week answers what each day holds, one week at a time. The review is the page between two weeks.

Three questions, three columns, in the order of time: the week that was, what is still open, the week to come. Read from left to right they walk him through; nothing has to be finished; and at the end of the third stands the way on, one key to Week on the next week.

**What is only read stands on grey, what asks for something on white.** The numbers and the week that was are read. What is open and what comes next can be pressed, and they change while he works.

Every name and number on the artboards is invented (`demo-data.md` § Weekly review).

## The nine problems

| Problem                           | Answer                                                                                                                                                                                                                                     |
| --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| A place of its own                | `Week`, the first mode of the review: `Week \| Quarter \| Year`. ⇧⌘R opens it from any screen (§ The place)                                                                                                                                |
| An order without a wizard         | Three columns. ↓ alone goes through all of them, ⇥ jumps to the next one. No steps and no `Next`                                                                                                                                           |
| Not a second Time, Lines or Week  | Five numbers, the foundation, three rows of change (four when there are exactly four, § What changed), titles; every part leads to the screen that has the whole of it (§ The parts)                                                       |
| What changed                      | A row is listed when it is farther from the seven weeks before than they are from each other, the odd one left out, or has gone one way for five weeks. Else one line: `Nothing stands out: a week like those before it.` (§ What changed) |
| Leaks                             | `Leaks 4:35 avg 4:45`: one of the five numbers, like the others, and never listed under What changed                                                                                                                                       |
| The way into next week            | Its dates, each goal of the month and the quarter with what stands there for it, and ⇧⌘R (§ The week to come)                                                                                                                              |
| Taking the facts out              | ⇧⌘C shows the whole text and its parts first; ↵ copies it (§ The copied text)                                                                                                                                                              |
| Sunday or later                   | On Sunday the running week, on every other day the one that has ended. A running week is compared with weeks cut at the same hour (§ Which week)                                                                                           |
| Marks of what he has gone through | None: what is dealt with leaves the page by itself (§ No marks)                                                                                                                                                                            |

## The place

|                                  | **A third mode of the review (taken)** | The end of Week                                                        | A sheet over Week                            |
| -------------------------------- | -------------------------------------- | ---------------------------------------------------------------------- | -------------------------------------------- |
| What it can show                 | two weeks side by side                 | one: Week shows one week at a time                                     | two, over a page that shows one of them      |
| On a Sunday                      | the whole of it, at 1100 × 700 too     | after seven days and From earlier, so under the fold in a small window | the whole of it, and nothing else            |
| Open a task or a line, come back | ⌘[ or ⌘7, to the same row              | nothing to come back to                                                | the sheet closes first, or stands in the way |
| Half now, half tomorrow          | a place can be left                    | yes                                                                    | closing it ends it                           |
| Another week                     | `‹ ›`, as for quarters and years       | Week's steps move the whole page                                       | needs steps of its own                       |
| Costs                            | a third segment                        | a part of Week that is used once a week                                | a window over the numbers it talks about     |

The review is about two weeks at once, and Week is about one: that decides it. It is also where he already looks back, with one switch, one pair of steps and one key.

**A row in the sidebar** (owner, 2026-12-26): `Review` · `Обзор`, last, after Time. U-13 builds it before this screen. Nothing else reminds of it: on Sunday and Monday the hints in Week's status bar end with `⇧⌘R Review`, as before.

## Layout

Toolbar: `Week 17 review`, subtitle `26 April – 2 May 2027 · so far` (then `last week`, `2 weeks ago`), `Week | Quarter | Year`, `‹ ›`, Refresh, Settings, `Copy…`. The switch and the steps stay where the app has them now.

**The numbers,** 40 pt on `band` over the full width: `Sleep` by the night, `6:40 a night`, since nobody reads sleep by the week; then `Lines`, `Life ops`, `Leaks`, `Not tracked` by the week. Each has its `avg`, and at the end stands what that is: `avg = weeks 13–16, to the same hour`. No budget and no drawing.

Under it three columns. Each scrolls by itself; its head (36) and its foot stay.

1. **`Week 17`,** on `rail`: Foundation, What changed, Done; at the foot the rule in words.
2. **`Still open`:** From earlier, New without a plan, No next action, Quiet lines, Not mapped.
3. **`Week 18`** `3–9 May`**:** its dates, After that, the month's focus, the quarter's; at the foot the button `Plan week 18 ⇧⌘R`, the only filled control on the page.

**One row for everything:** whose it is (the line's emoji), what it is (13, one line, whole in the tooltip), one fact at the end (12 `secondary`). 24 high, 17 more for a next step under it. A block's head is 12 semibold `secondary` with its count; at its end stands what the facts are (`last done`) or where the whole of it is: `Week ›`, `Time ›`, `Note ›`.

| Right of the sidebar | For example | Columns                                                                                                                                                                                         |
| -------------------- | ----------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 864–1079             | window 1100 | 270 · 284 · 310 at 864, each wider by the same share up to 1079; the averages' caption and the rule are tooltips; under Done the lines without a starred goal are one row, `+ 6 on other lines` |
| from 1080            | window 1440 | three equal ones                                                                                                                                                                                |
| from 1440            | window 1920 | 480 each; the rest is margin                                                                                                                                                                    |

At 1100 × 700 the sample week stands without scrolling, in Russian too. For that titles are cut and not wrapped, and under Done the lines without a starred goal fold into one row: a cut title is still recognised, a row under the fold is not.

## The parts, and why each is here

| Part                | Shows                                                                                                                   | Why it is on this page                                                                  | The whole of it                             |
| ------------------- | ----------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- | ------------------------------------------- |
| The numbers         | five of them and their averages                                                                                         | the first thing he writes down; nowhere else do they stand together                     | Time, on that week                          |
| Foundation          | its lines: the floor he set, and the mean day of the week beside it; a line with a weekly number its week               | it is what is cut last, so once a week it is looked at first, also when nothing changed | Line detail                                 |
| What changed        | at most three rows                                                                                                      | thirty rows were compared, so he need not                                               | Lines; a row: Line detail                   |
| Done                | the titles of one-off tasks, by line; the lines of the quarter's starred goals first, in `text`, the others `secondary` | the week in words, for his note. Week has them by day, cut                              | Week, on that week                          |
| From earlier        | Week's group: the task, the day it was planned for                                                                      | each wants a new day or to be let go                                                    | Week, on the next week, on top              |
| New, without a plan | how many were added in this week and stand on no day                                                                    | what came in and has not been looked at since                                           | Week, on the next week, with the lens `New` |
| No next action      | projects of foundation and active lines where nothing can be done next; when something was last done                    | nowhere else does it show: a thing that is absent                                       | OmniFocus                                   |
| Quiet lines         | Today's rule; the days, the next step                                                                                   | once a week there is time to decide: a step, or a pause on purpose                      | Line detail                                 |
| Not mapped          | hours on no line, by name                                                                                               | until they are mapped every average is short of them                                    | Time                                        |
| Dates               | deadlines and milestones of the next week                                                                               | what stands before anything is planned                                                  | Week                                        |
| After that          | those of the four weeks after it: `due 13 May`, `2 of 5 · 22 May`                                                       | what is due in three weeks is work for the next one                                     | Line detail, Ahead                          |
| May focus, Q2 focus | each goal with the number of its tasks in the next week; where there is none, its next step                             | what the next week is about                                                             | the two notes                               |

**Not here,** because another screen says it: hours by day, all the lines and their budgets, what each day holds, sessions. The copied text has a table by line and day, since whoever reads it can't open Time.

**Floor and mean day stand side by side,** `floor 2 h/day … 1:41`, and nothing joins them: no "held on 3 of 6 days", no colour, no word. The mean is over the whole days of the week, a day without the line as zero; on a Sunday the running day is left out, and the head says `a day, Mon–Sat`. A line with a number for the week shows its week, `2:20 a week`. When a foundation line has changed as well, it stands in both blocks: here its day, there its week.

**Long lists:** From earlier shows 8, After that 4, No next action 5, Quiet lines 3, then `+ 6 more`, which opens in place; never `+ 1 more`. The tasks of one line under Done take three lines of text, in a narrow window four, and are cut there.

## What changed

**The rule,** also written at the foot of the column. A row is listed when

1. it is farther from the seven weeks before than they are from each other, the odd one left out, and by more than an hour; or
2. it has gone one way for five weeks, each less than the one before or each more, by an hour or more in all.

- **What is compared:** the week's hours of each line, of Sleep and of each Life ops category. A line without hours by its sessions, with three of them in place of the hour. A paused line only when it has hours. A line that has just begun had nothing in the weeks before, and its row says so: `usually none`. **Leaks, Not mapped and Not tracked are never listed:** their numbers are on the page, and a row about them would be a reproach.
- **The seven weeks** are the ones that are drawn. A week in which nothing at all is stored is not known and is passed over, in the marks too. **The odd one** is the week that lies farthest from the rest, of two equally far the one longer ago. The averages of the numbers stay Week's, over four.
- **Order:** the most hours first, counted to the nearest end of the usual, or in the second case to where it began. Three rows, or four when there are four; what more there is opens with `+ 2 more`.
- **Words:** `usually 7:20–8:20` · `usually up to 1:20` · `usually none` · `less every week, from 5:00 in week 10`. Sleep is compared by its week and worded by its night: `usually 7:08–7:27 a night`. A line with nothing this week has an empty end, in the text `nothing`. When both halves fit, the second speaks. More and less look alike: no arrow, sign, colour or per cent.
- **The drawing:** the line's eight weeks, the marks of Lines, by the highest of them; this week in `hoursMark`, those before in `loadSegment`. It is the only one on the page, so in a quiet week there is none.

| The sample    | W10     | W11   | W12   | W13   | W14   | W15    | W16    | W17   |                                                                                                               |
| ------------- | ------- | ----- | ----- | ----- | ----- | ------ | ------ | ----- | ------------------------------------------------------------------------------------------------------------- |
| 🪵 Woodcut    | 7:50    | 8:05  | 7:55  | 7:20  | 7:30  | 8:20   | (9:00) | 15:40 | 7:20 from the nearest, the other six lie 1:00 apart: listed                                                   |
| 📐 Math       | 5:00    | 4:45  | 4:00  | 3:35  | 2:45  | 2:00   | (1:15) | 0:55  | 1:05 from the nearest, the six lie 3:00 apart; but less in every week since week 10: listed                   |
| 🤖 AI/ML      | (19:40) | 21:30 | 23:25 | 23:10 | 20:50 | 23:45  | 21:55  | 19:10 | 1:40 from the nearest, the six lie 2:55 apart: not listed                                                     |
| 🥾 Long walks | ·       | 2:30  | 2:20  | ·     | 2:35  | (3:30) | 2:30   | ·     | two of the six were the same: not listed                                                                      |
| 🌱 Огород     | ·       | ·     | ·     | ·     | 0:45  | 1:35   | (2:20) | 2:35  | 1:00 from the nearest, the six lie 1:35 apart: not listed. In week 15 it was, with 1:35 after next to nothing |

In brackets the odd one, which is left out. Every week ends on Sunday at 19:30, as the running one does so far.

**Why no distance from the average.** Every week differs from an average. What is worth seeing is a week that differs more than weeks do. A factory watches a process this way: a point inside its usual spread is left alone, since to explain it would be to explain noise. The second half is there for what the first can't see: a slow slide takes its weeks along with it.

**Why one is left out.** A week away has next to nothing on most lines. Were it counted, next to nothing would be usual for as long as it stands among the seven, and a line that stops would not be listed.

**Tried.** On weeks 8 to 17 of the invented year it lists something in seven weeks of ten, never more than three rows. On 60,000 made-up weeks of 25 rows in which nothing changes it stays silent in 69 % of them if a row varies by 12 % from week to week, in 47 % if by 30 %, and lists more than three in under 1 %. A line that varies by 12 % and falls to half its hours is listed 85 times in 100, to a quarter always; with a week away among the seven 60 and 95 times. The first draft took Week's four weeks and left none out: a little louder in weeks in which nothing changed, and with a week away among the four a line that stopped was never listed.

## Which week

- **On Sunday the review opens on the running week, on every other day on the one that has ended.** So Sunday evening and Monday morning show the same week; `so far` goes, and the third column says `this week`.
- `‹ ›` step by a week, as far back as Week does and forward to the running one, on any day. ⌘7 on the review goes back to the week it opens on.
- **The same hour.** A running week is never set against whole ones. On Sunday at 19:30 the weeks before are cut at Sunday 19:30, for the averages and for the rule, and the caption says so. Otherwise sleep and the lines would be short on every Sunday, and the shorter the earlier he sits down. On Monday the averages are those of Week, to the minute; on Sunday Week keeps its whole weeks.
- An entry without clock times counts for its whole day. When one of the seven weeks has no clock times at all on that day (the workbook's, so before the review of week 7 of 2027), both sides end with the last whole day, and the caption says `Monday to Saturday`.
- **The second and the third column are about now.** They stand as long as the week after the shown one is not over: for the running week and for the last one. An older week has its numbers and the first column; beside it one line, `What is open and what comes next are in the review of week 17`, a link.
- Midnight does not move the shown week.

## The week to come

**Dates:** the deadlines of the week with the amber badge, `Due Tue 4, 17:00`, and its milestones; both by the app's rules (`settings.md` § Deadlines, U-5's tag). After that everything is plain: only what is due in the week itself is amber. None: `No deadline and no milestone.`

**Goals** are Today's `GoalRow` with its rule turned from a day to a week: a goal the week already serves is one line with the number of its tasks, a goal it doesn't serve shows its next step.

| On the goal's line, in that week | At the end       | Under it                                                               |
| -------------------------------- | ---------------- | ---------------------------------------------------------------------- |
| one-off tasks                    | `3 tasks`        |                                                                        |
| none, but some from earlier      | `1 from earlier` |                                                                        |
| only repeating ones              | `repeating`      |                                                                        |
| nothing                          |                  | the first available one-off task and its estimate, or `no next action` |

- An empty place is the only "nothing", as in Week. The gap in the column is how the two goals without a task are found.
- The month's items in the order of the note; of the quarter's artifacts the starred ones that are not done. A step stands once: at the month before the quarter, at a goal before Quiet lines.
- The month is the one that holds the Thursday of that week, and so is the quarter: on Sunday 2 May the goals are May's.
- **A note that isn't there yet** is something for a Sunday: `No quarter note for Q3 2027`, as in the quarterly review; `No focus in the May note yet`, only when the month before had one.

**⇧⌘R goes on:** to Week on the week after the shown one, where From earlier stands open on top and each day has its place. The chord that opened the review; ⌘7 comes back.

**The same line in three columns.** A chosen row tints the rows of its line in the other two, as a chosen task tints its goals on Today. On the artboard: 📐 has had less every week, and its goal has nothing in week 18. The app shows both and says neither.

## The copied text

`Copy…` in the toolbar, `Copy Week as Markdown…` in the Edit menu, ⇧⌘C. It opens a sheet, 840 × 640 (`WeekReview2-Copy`).

- **On the right the whole text,** word for word, in SF Mono. It can be selected, and ⌘C copies a piece of it.
- **On the left its parts,** each with a tick and what it holds: `Done · 16 tasks`, `Still open · 5 tasks, 3 projects`. A part without its tick leaves the text at once; the choice is kept for the next week.
- **`Copy ↩`** closes the sheet, and the status bar says `Week 17 copied, 95 lines` for a few seconds. Esc leaves the clipboard as it was.

**The text is the page in its own order,** with its numbers and words, then what the page leaves to Time: one table by line and day, with Sleep, Life ops, Leaks, Not mapped and Not tracked under the lines, so that every day adds up to its 24 hours. The whole of it is on `WeekReview2-Text` and, as a test's expected text, in `demo-data.md`. Its beginning:

```text
## Week 17 · 26 April – 2 May 2027

As of Sunday 2 May, 19:30, the week still running. avg = weeks 13–16, usually = weeks 10–16 without the odd one, each up to the same hour.

Sleep 6:40 a night (avg 7:21) · Lines 73:15 (avg 70:45) · Life ops 28:50 (avg 28:51) · Leaks 4:35 (avg 4:45) · Not mapped 1:30 (avg 0:55) · Not tracked 8:40 (avg 6:46)

### Foundation

- 🧘 Core practice 1:41 a day, Mon–Sat, floor 2 h/day
- 💪 Calisthenics 0:23 a day, Mon–Sat, floor 30 min/day
- 🥾 Long walks nothing, 2.5 h / week

### What changed

- 🪵 Woodcut and small editions 15:40, usually 7:20–8:20
- 📐 Math 0:55, less every week, from 5:00 in week 10
- Sleep 6:40, usually 7:08–7:27 a night
```

- Its headings begin at `##`, so it can stand under a note's title.
- Where tasks are named, one item a line: easier to check, and to take one out. Nested with four spaces, which every renderer reads.
- It says what a page shows by its layout: as of when, that the week runs, what `avg` and `usually` are, `nothing planned`, and which lines had nothing this week, with their averages, so that the columns add up.
- Names are text: `|`, `*`, `_`, `[`, a leading `#` are escaped. The app's language. No ids, no links, nothing from the notes but the goals' titles.
- Something that couldn't be read is said in the second line: `Hours could not be read.`
- 95 lines and 5,000 characters for the full week, 67 lines without By line. An older week has no parts Still open and Week 18.

**Only by his action.** Nothing copies by itself, nothing is written to a file. A plain string, on this Mac's clipboard only (`.currentHostOnly`): otherwise it would be offered to his other devices at once.

**Its hours part first (U-15, `docs/specs/phase-1-see.md`).** Until this review exists, Time's week copies the hours part alone: `Copy` in Time's toolbar and `Copy Week as Markdown` in the Edit menu, ⇧⌘C, with no sheet and no ellipsis. It copies at once, and the status bar says `Week 41 copied, 31 lines`, or `Week 41 was not copied — press ⇧⌘C again` when the clipboard refuses. The text, in this order:

1. The title, with one month named once inside it (`## Week 41 · 5 – 11 October 2026`), then one line: `As of …` from when the hours were assembled, `the week still running` if it is, and `Hours up to Sat 18:55.`, where the latest entry with clock times ends, in its own zone. While the hours themselves were not read, `No import since MoonShine opened: newer hours from the phone may be missing.`, or, when the last attempt could not read the store after an earlier pass in this run that read a source, `The hours were last read on Sun 18:05: …`, from when that pass ended (PR #141 round 1, the owner's decision: a pass whose sources were all refused or not chosen does not count); only for a week that can hold aTimeLogger's hours, and not in Demo (PR #137 round 1, the owner's decision). Since U-17 the hours are read without OmniFocus (ADR-0011, amendment of 2026-12-31), so OmniFocus' notes no longer count: a launch whose first read has not ended says it, whatever OmniFocus does, and one that read the hours with OmniFocus closed does not. Then what could not be read: the stored hours (`Hours could not be read.`, or Time's `Stored hours can't be read — totals may be short.`), the workbook's and aTimeLogger's notes in the status bar's words for a week that can hold their hours, and in Demo `Demo data: the hours are invented.`
2. `### By line`: the lines with hours in Time's order, `Lines no longer listed` when it has hours, then **Sleep**, **Life ops** (without Sleep and Leaks), **Leaks** and **Not mapped**, then Time's **Tracked** and **By the clock**. Every cell, the Week column too, is `h:mm`; Budget is Time's own words.
3. `Nothing this week:` the lines of the tiers that are not paused and have no hours.
4. `### Activities`: one item with Life ops' categories but Sleep and Leaks, then each row Time can open (two activities or more), and Not mapped whenever it has hours.
5. `### Nights`: each night's Sleep entries with their clock times, `- Tue 22:40–06:05`. A piece that ends at its day's end and the one that starts then are one night; at the week's edges a piece stands alone and its end reads `24:00`. Then `Without clock times: 1 day.`

What it leaves to this review: the averages and `usually`, `Not tracked` (Time does not show it yet), sessions, tasks, notes and goals, and the sheet. When the review comes, it reuses this text's parts (`WeekHoursText`), extends By line with its own columns and rows, and takes ⇧⌘C over (PR #137 round 1).

**Private lines, while private mode is on** (`private-mode.md`). On the page they stand in their places as `Line 1`; in the copied text they are in no part by name: no task, no goal, no date, no row under What changed. Their hours stay in the sums, and that is said, as a number: under the parts `2 private lines, only in the sums`, in the text a sentence after `avg = …` and one row under the lines of By line. So the sums still add up, and nothing is absent without a word. With the numbers of time hidden the sums leave as well, and the text says it in one line. The list in Settings → Assistant is a different one: it is about what Log by text sends, and this text goes nowhere.

## No marks

The old mode had a circle `seen` for every part. Dropped, for three reasons:

- **What asks for something goes when it is dealt with.** A task with a new day leaves From earlier with the next import, a project with a step leaves No next action, and the numbers on the right grow. What still stands there is what is left.
- What is only read needs no tick. Ticking it would be one more thing to do.
- Five circles are a count out of five, and on Monday an open one is a reproach.

He may stop after the first column. The window keeps the place and the chosen row until it closes.

## Keys

| Key               | Does                                                                                                                                                                                                                  |
| ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| ⇧⌘R               | from any screen the weekly review · on it: on to Week, on the week after the shown one · on an older week: back to the one it opens on · with the coach on and on a Sunday: first its question, over the button, once |
| ⌘7                | the review in the mode shown last; on the review back to its default period, as now                                                                                                                                   |
| ⌃⌘1 ⌃⌘2           | Quarter, Year, as now                                                                                                                                                                                                 |
| ⌘← ⌘→             | the week before, the week after                                                                                                                                                                                       |
| ↓ ↑               | the rows, through all three columns. On opening none is chosen, and the first ↓ takes the first; one ↑ above it are the numbers                                                                                       |
| ⇥ ⇧⇥              | the next, the previous column                                                                                                                                                                                         |
| ↵, a double click | the numbers: Time, on that week · a task, a date, a project, a next step: OmniFocus · a line, a goal: Line detail · a category: Time · a head with `›`: that screen · `+ 6 more`: opens                               |
| ⌘↵                | a goal: its note in Obsidian · a task: OmniFocus                                                                                                                                                                      |
| ⇧⌘C               | the text to copy; there ↵ copies and Esc closes                                                                                                                                                                       |
| Esc               | lets go of the chosen row                                                                                                                                                                                             |

All are characters or named keys, none a position. What is pressed most is ↓ and ↵: when a task has left the list, the next one is chosen, so five tasks from earlier are five times ↵. ⌘[ comes back from Line detail to the same row.

## States

- **A quiet week** (`WeekReview2-Quiet`, a Monday): one line under What changed, no drawing, and the blocks that have nothing are absent. No praise for it.
- **Nothing to show yet:** `EmptyPage` with the sentence of `first-setup.md` § A page with nothing to show yet. In the sidebar the view is `tertiary`.
- **Nothing open:** `Nothing is left open.` in the second column.
- **No foundation line:** the block is absent, and What changed stands first. A foundation line without any number of the owner's has its week alone.
- **Fewer than seven known weeks before:** the averages stand on those there are; What changed says `What is usual shows after seven known weeks; so far 3.`
- **No stored hours,** in the week and in those before: no band; Foundation and What changed go by sessions; the text has no Numbers.
- **Hours can't be read:** what was shown stays, with the status bar's sentence as on Lines.
- **The vault was not read:** the third column has its dates and, for the goals, the sentence of the quarterly review.
- **Two things at once:** Not tracked is what has passed of the week less By the clock, as on Lines.
- **The running week on a Thursday,** by ⌘→: the same page, compared to Thursday's hour.

## Words

All strings, English and Russian: `copy.md` § Weekly review. Chosen on purpose:

- **`Still open`,** not "left over" or "unfinished": a state, not a verdict.
- **`usually 7:20–8:20`,** a range and not a norm. Nothing is "more than it should be".
- **`Nothing stands out: a week like those before it.`** says what was compared. Not "all good": the page doesn't know.
- **`Leaks`** stands between Life ops and Not tracked in the same size, with nothing beside it but its average.
- No "highlights", "insights", "progress", "done with", no count of parts gone through.

## SwiftUI

- `ReviewMode` gains `.week`, first. `WeekReviewView` beside the two that exist; its stepper is a `WeekStepper` with the running week as the upper bound.
- `VStack(spacing: 0) { WeekNumbers; Divider(); HStack(spacing: 0) { column; Divider(); column; Divider(); column } }`. A column is a `ScrollView` with its head and foot as `.safeAreaInset`; `ReviewWidths(available:)` is a pure function whose test is the table in § Layout. No `.inspector` in this mode, and ⌃⌘I is off.
- **One order of rows for the three columns,** `[ReviewRow.ID]`, moved through as `TimeTableRow` is. Three `List`s would stop ↓ at the end of each.
- `ReviewRow` is Today's `GoalRow` without its mark column, and with room for the owner's own number after the name (Foundation), which gives way before the name does; a row of change is one with `WeekMarks`. A row is one accessibility element: `Math, 55 minutes, less every week, from 5 hours in week 10`; a goal without a task: `nothing planned in week 18, next step Chapter 6.B`.
- The three columns are landmarks with their heads as headings.
- The sheet: `Text(verbatim:)` with `.textSelection(.enabled)`; `Copy` is the default action. `NSPasteboard` through a small protocol, so a test sees what would be written and that nothing is before ↵.
- The menu: `Weekly Review` ⇧⌘R in View; on the review the same item reads `Plan Week 18`. `Copy Week as Markdown…` stands under Copy in Edit, enabled in this mode only.

## What it needs from Core

1. **`WeekReview`,** one value for a week, a moment and the store: the page and the text are both made from it, so they can't differ.
2. **Hours up to an hour:** a day's minutes from its clock times up to a moment. `LoggedTime` counts whole days now.
3. **The rule** as a pure function of a row's weeks; the table in § What changed and § Tried are its tests.
4. **From earlier, `addedAt`, a line's week and its average:** Week's Core slice. New: a line's mean day over whole days, and Sleep by the night, its hours by the days that are counted.
5. **A goal's fact for a week** instead of today, the month's focus: T-2.
6. **Projects without a next action:** active, on a foundation or active line, with no available task and none that becomes available on a later day; when something in them was last done.
7. **Deadlines and milestones over all lines** for the five weeks ahead: Line detail's Ahead without its line.
8. **Names on no line** in the week, with their minutes: `TimeWeek.parts` of the row Not mapped (U-10).
9. **The text:** `WeekReview` and the ticked parts to a `String`.

## In this order

After Week (its Core and its screen), and before T-2 (owner, 2026-12-25): the third column has the quarter alone until T-2 adds the month's focus.

1. **WR-1, Core:** `WeekReview`, the same hour, the rule. No screen.
2. **WR-2, the screen:** the mode, the three columns, ⇧⌘R in and on, the changes elsewhere.
3. **WR-3, the text and its sheet,** by itself, since it puts the owner's data on the clipboard.

## Acceptance

- [ ] On Sunday 23:59 and on Monday 00:01 the same week is shown; `so far` and the cut of the averages go, `this week` comes.
- [ ] Every day of the copied table adds up to 24:00, the running one to the hour. Its sums are the page's numbers; Sleep's by seven is the page's night.
- [ ] A foundation line shows its floor and its mean day also when nothing changed, and no word, sign or colour between them.
- [ ] On Monday every `avg` equals Week's for that week. On a running week each week before is cut at the same hour.
- [ ] The rule lists the rows of its table and no others; more and less are drawn and worded alike.
- [ ] In a week in which nothing stands out: one line, and no mark anywhere on the page.
- [ ] Leaks has its number and its average, and is in no sentence of the app's, whatever the number.
- [ ] Every row and every head with `›` opens the place it names; ⌘[ or ⌘7 comes back to the same row.
- [ ] ⇧⌘R twice from any screen stands on Week, on the week after the reviewed one. On the page the way on is in view at every size and scroll position.
- [ ] No plan is written, moved or suggested; no row says what he should do.
- [ ] The clipboard changes only on ↵ or `Copy` in the sheet, and holds exactly what the sheet showed.
- [ ] Every number of the text is on the page or in its table. A title with `|` or `*` stays one title.
- [ ] Nothing is amber but the deadlines of the week to come; nothing is red.
- [ ] At 1100 × 700 the sample week stands without scrolling, in English and in Russian. All of it works without the pointer, on Dvorak and with the Russian layout.

**Checked on the artboards:** every sum counted again from what is written in the pages and in the text, not from the data that drew them; the listed rows against the rule, from their marks; greyscale and a blurred page (the chosen line in its two places, the deadlines and the button stand out, in the order of reading); a week with three times as much open and due, at 1440 and at 1100 in Russian. Not checked in the real app, and the rule not on real weeks.

## Room for what comes

- **Writing:** ⌥⌘P (`week-2.md`) on a task from earlier or on a goal's next step puts it on a day of the week to come: it leaves the second column, and the number in the third grows.
- **Calendar:** all-day events and those of a line's calendar stand among the dates; the others are one line, `13 events · 13 h 30 min in calendar`.
- **Days away** (ADR-0023): a week with that mark is passed over among the seven. Until then leaving one out covers one such week, not two.
- **His week's note:** once the reader knows weekly notes, `Note ›` stands at the head of the first column.
- **My take** (cut): stays with Week's By line, which has the rows and the measured facts (`week-2.md`). Here its word would stand after a line under Done.
- **The assistant in the app** reads the text he copies now, made by the same function.

## With the coach on

The page stays as it is: it states facts, and no row says what he should do. The coach asks on the way out (`coach.md` § The week and the month, `Coach-Week-Review`): on a Sunday ⇧⌘R and the button open its question over the button, with three numbers of its own; an answer goes on to Week, Esc stays, the next ⇧⌘R goes on. When week 18 has its main thing, nothing opens. Under Quiet lines his answer about a line stands in place of the days: `paused until 1 June`.

## What changes elsewhere

The passages are written into the files they name (2026-12-25).

**The review's switch** (`quarterly-review.md`, `year-review.md`): `Quarter | Year` becomes `Week | Quarter | Year`. ⌘7 keeps the mode shown last and is called `Review` in the menu, since it may now be any of three. ⌃⌘1 and ⌃⌘2 stay on Quarter and Year: the review's pair is no longer its first two modes, and Week has ⇧⌘R. Quarter and Year keep their cards, their inspector and their button to the next note.

**`week.md`:** § Weekly review mode goes, with ⇧⌘R as a toggle, the checklist and its circles; `Fixed next week` in § Calendar comes here. **`week-2.md`:** the paragraph on the weekly review points here, and on Sunday and Monday its status bar has one more hint. The iPad keeps its drawing until its own round.

## What the owner loses

- The days beside the checklist: they are one key away, on Week.
- The list of all tasks without a plan inside the review: only the new ones are here, as a number.
- The circles.

## The owner's answers

Owner, 2026-12-25 (`Claude outputs/next/design-weekly-review-decisions.md`). Accepted; no second round.

1. **⇧⌘R for both ways:** yes. One chord opens the review and goes on from it; the button and the menu say what it does next.
2. **Seven weeks as the usual, the odd one left out:** yes. Tried on the owner's real weeks, it lists few rows, and the right ones. Looked at again after two months in the app.
3. **The table by line and day in the copied text:** yes, ticked from the start; the choice is kept.
4. **This Mac's clipboard only:** yes.
5. **⌃⌘1 and ⌃⌘2 stay on Quarter and Year:** yes.

Also:

- **A week with missing days** counts among the seven as it is; only a week with nothing at all is passed over (§ What changed).
- **Order:** after Week, and before T-2. The third column begins with the quarter alone, and the month's focus joins it with T-2. Three slices: WR-1 Core, WR-2 the screen, WR-3 the copied text (§ In this order).
- **A row in the sidebar after all** (owner, 2026-12-26): `Review` · `Обзор`, last, after Time; U-13 builds it before this screen (§ The place). The hint `⇧⌘R Review` on Sunday and Monday stays.
