---
title: Demo data used in the mockups
status: draft-2
date: 2026-10-01
---

# Demo data (draft-2)

An invented dataset; no real people. "Today" = **Thursday 1 October 2026, ISO week 40**. Use it to extend `DemoVault` / fixtures so the app renders like the mockups.

## Lines

| Emoji | Line          | Block      | State                         | Budget h/week | Parent artifact             | Notes                                                                                             |
| ----- | ------------- | ---------- | ----------------------------- | ------------- | --------------------------- | ------------------------------------------------------------------------------------------------- |
| 🧘    | Core practice | Foundation | **foundation**, floor 3 h/day | —             | `Artifacts 2026` (the note) | morning + evening session; both are anchors                                                       |
| 💪    | Calisthenics  | Foundation | **foundation**, floor 1 h/day | —             | 10 strict pull-ups          | moved from "active" (draft-2)                                                                     |
| 🤖    | AI/ML         | Profession | active                        | 6             | Eval toolkit v1 published   | no repeating tasks → rhythm "—"                                                                   |
| 🔬    | Research      | Profession | active                        | 3             | Practice-drift paper        |                                                                                                   |
| 🎻    | Violin        | Creative   | active                        | 6             | Spring recital programme    |                                                                                                   |
| 🎹    | Piano         | Creative   | maintenance                   | 1             | `Artifacts 2026` (the note) | last activity 2 Sep, **not** flagged                                                              |
| ✒️    | Calligraphy   | Creative   | paused                        | —             | —                           | no completed task in the fixture; its last workbook hours 14 Jul: Last activity `14 July` (R1-Yd) |
| 🇮🇹    | Italian       | Languages  | active                        | 2             | `Artifacts 2026` (the note) | last activity 2 Sep → **quiet for 29 days**                                                       |
| 🇯🇵    | Japanese      | Languages  | active                        | 1             | `Artifacts 2026` (the note) | no completions since 6 July; its last Kana hours 30 Jun → **quiet for 93 days** (R1-Yd)           |
| 📐    | Math          | Science    | active                        | 4             | Linear algebra ch. 1–8      |                                                                                                   |
| 👨‍👩‍👧    | Family        | Life       | active                        | —             | `Artifacts 2026` (the note) |                                                                                                   |
| 🧺    | Life ops      | —          | (bucket)                      | —             | —                           | household, errands, inbox                                                                         |

**Parents and last activity since R1-Yd (owner, 2026-12-16).** `Год_2026` holds the five artifacts of § Year review, so five lines have none: their trace ends at the year note itself, which Today's artifact column and Line detail's parent card show. Kana's and Calligraphy's workbook hours count as activity (C2's fallback (a), owner 2026-12-14). `Adapters/Tests/OmniFocusAdapterTests/DemoDataGoldenTests.swift` builds the overview from the tasks only, with no logged time, so it still pins 🇯🇵 `no completions since 6 July` and ✒️ `—` (owner, 2026-12-17, R1-Yd decisions).

## Weekly stats W33–W40 (W40 partial)

| Line         | Rhythm          | Progress        |
| ------------ | --------------- | --------------- |
| Violin       | 6 5 2 1 3 6 6 4 | 1 2 0 0 1 2 1 1 |
| Piano        | 2 1 1 0 0 0 0 0 | 0 …             |
| Italian      | 3 2 1 0 0 0 0 0 | 1 1 0 …         |
| Math         | 2 3 2 1 2 2 3 1 | 2 1 2 1 2 2 1 1 |
| AI/ML        | —               | 3 4 2 3 3 4 2 3 |
| Research     | —               | 1 2 1 0 1 2 1 1 |
| Calisthenics | 4 4 3 2 3 4 4 4 | 0 1 0 0 0 1 0 0 |
| Family       | 5 6 4 6 5 5 4 3 | 1 0 1 1 0 2 1 1 |

The Violin dip in W35–W37 is the same story the forecast drift chart tells.

**In the fixture (S4-DD, 2026-10-28):** `…` and `—` are 0, except 🇮🇹 and 🎹, whose "last activity 2 Sep" is a one-off on Wed 2 Sep (W36): their progress rows read `1 1 0 1 0 0 0 0` and `0 0 0 1 0 0 0 0`, so their W40 averages are rhythm 0.0 and progress 0.25 (`0.3`), not the `0.0` drawn in `mockups/Week.dc.html`. `Adapters/Tests/OmniFocusAdapterTests/DemoDataGoldenTests.swift` pins every row.

## Draft-2 additions for Today

- **Anchors (5):** 🧘 Morning session (done) · 🎻 Violin 15 min (done) · 💪 Walk 30 min (done) · 👨‍👩‍👧 Evening reading with the kids · 🧘 Evening session. → `3 of 5 done`.
- **Flagged (Top 3):** 🤖 Submit workshop abstract (due 23:59) · 🎻 Allemande, bars 1–16 · 📐 Chapter 3.A exercises — plus 2 more flagged (`5 flagged — 3 shown`).
- **Quarter focus (Q4, 5 artifacts):** Spring recital programme chosen 🎻 (done) · Eval toolkit v1 published 🤖 · Practice-drift paper draft 🔬 · Linear algebra ch. 1–4 📐 (done) · 10 strict pull-ups 💪.
- **Q3 focus (quarterly review, 6 artifacts):** Allemande — notes learned 🎻 (done) · Linear algebra, chapters 1–2 📐 (done) · Eval harness prototype 🤖 (carried to Q4) · Italian A2 exam 🇮🇹 (to decide) · 8 strict pull-ups 💪 (done) · Drift paper — related work 🔬 (done). As in `mockups/QuarterReview.dc.html`.
- **Q3 focus as Demo has it (R1a, owner 2026-12-13, Q9; `fixtures/vault/00_Strategy/Years/Q3_2026_focus.md`):** the Year review section's two Q3 steps (below) with draft-2's five items that do not conflict, seven in all: Allemande — notes learned 🎻 done 18 Sep · Linear algebra, chapters 1–2 📐 done 28 Aug · Harness skeleton 🤖 done 10 Sep (`serves: a26-eval-toolkit`) · Recital programme chosen 🎻 `carried_to: 2026-Q4` (`serves: a26-recital-programme`) · Italian A2 exam 🇮🇹 to decide · 8 strict pull-ups 💪 done 14 Aug · Drift paper — related work 🔬 done 30 Jul. The Q4 note's recital item carries the Q3 id `recital-programme`, so the carry reads `continues as “Spring recital programme chosen”`. Since R1-Yd reshaped the year note as § Year review (owner, 2026-12-16), only the year view's quarter steps serve a year artifact (R1-Y plan A5, owner O4): in Q4, Spring recital programme chosen → `a26-recital-programme`, Eval toolkit v1 published → `a26-eval-toolkit`, Practice-drift paper draft → `a26-drift-paper`, Linear algebra ch. 1–4 → `a26-linear-algebra`; 10 strict pull-ups serves none (`no quarter step`). Before R1-Yd every item served one of the ten old artifacts. R1-Yc adds the 2027 notes, clean (owner, 2026-12-14, O5). Demo's clock stays on Thu 1 Oct 2026 (O1): the 27 Dec figures are checked in tests only. The budget note has `active_lines: {min: 3, max: 5}` (7 active lines) and, from BH, `sleep_h_day: 7.5` (invented). The OmniFocus snapshot adds invented completions for W28–W32 (from Mon 6 Jul, the window's start), so Q3's July weeks are not blank.

## Today (21 line tasks + 3 from earlier + 5 Life ops)

Anchor and Top 3 tasks are part of this table; the UI shows them in the Anchors strip and Top 3 and does not repeat them in their line sections.

| Line | Task                                           | Project                 | Est. | Flags                                  |
| ---- | ---------------------------------------------- | ----------------------- | ---- | -------------------------------------- |
| 🧘   | Morning session                                | Daily practice          | 90   | anchor, repeat, **done**               |
| 🧘   | Evening session                                | Daily practice          | 60   | anchor, repeat                         |
| 🎻   | Violin 15 min                                  | Daily technique         | 15   | anchor, repeat, **done**               |
| 🎻   | Scales & arpeggios — G minor, 3 octaves        | Daily technique         | 20   | repeat, **done**                       |
| 🎻   | Allemande, bars 1–16 at ♩ = 60                 | Bach Partita No. 2      | 45   | flagged, selected in mock              |
| 🎻   | Record bars 1–8, listen back with the score    | Bach Partita No. 2      | 15   |                                        |
| 🎻   | Kreutzer No. 2 — détaché, slow bow             | Études                  | 25   |                                        |
| 🎻   | Send recital repertoire list to teacher        | Recital prep            | 10   | **due today 18:00**, deadline          |
| 📐   | Chapter 3.A — exercises 1–6                    | Linear algebra textbook | 60   | flagged                                |
| 📐   | Re-derive rank–nullity from memory             | Linear algebra textbook | 20   |                                        |
| 📐   | Definitions deck — 15 cards                    | Definitions deck        | 10   | repeat                                 |
| 🤖   | Eval harness — deterministic seeds             | Eval toolkit            | 90   | flagged (not in Top 3)                 |
| 🤖   | Notes on conformal prediction intervals        | Paper reading           | 40   |                                        |
| 🤖   | Submit workshop abstract                       | Workshop 2026           | 30   | flagged, **due today 23:59**, deadline |
| 🔬   | Outline section 3 — method                     | Drift paper draft       | 45   | flagged (not in Top 3)                 |
| 🔬   | Export 12 weeks of session logs                | Drift paper draft       | 30   |                                        |
| 💪   | Walk 30 min                                    | Daily mobility          | 30   | anchor, repeat, **done**               |
| 💪   | Pull session — 5 × 5 band-assisted + negatives | Pull-up progression     | 40   | repeat                                 |
| 💪   | Mobility — hips & shoulders                    | Daily mobility          | 15   | repeat, **done**                       |
| 👨‍👩‍👧   | Evening reading with the kids                  | Evenings                | 20   | anchor, repeat                         |
| 👨‍👩‍👧   | Plan Saturday trip to the lake                 | Weekends                | 15   | **done**                               |

From earlier: 🔬 Email co-author about the dataset licence (planned Mon 28 Sep, 10) · 🤖 Refactor tokenizer benchmark script (Tue 29 Sep, 45) · 👨‍👩‍👧 Book dentist appointment for the kids (Sat 26 Sep, 5).

Life ops: Pay electricity bill (5) · Return parcel at the post office (20) · Compare car insurance quotes (30) · Process inbox — 3 items (15) · Order printer toner (5).

Totals: 29 tasks — 23 open, 6 done, ≈ 11 h 15 min est. (open tasks only). Anchors 3 of 5 done; 5 flagged, 3 shown in Top 3.

## Week 40 extras

Fri 2 Oct: 🎻 Book rehearsal room for November, **due Fri 12:00**, no `deadline` tag.

**Deadlines.** The two due tasks of today carry the tag `deadline` (the task's own tag, leaf name). The Friday task does not: under the default rule "all due dates" all three are deadlines and amber; under "due date + tag" the Friday task reads `due Fri 12:00` in plain text — the neutral example. Reason for the setting (owner's live data, counts only): 61 live repeating tasks carry a due date used as a reminder. Since U-5 the two also carry `срок`, the Russian default name, so Demo's deadlines read alike in either language (owner, 2026-12-10).

**Milestones (U-5).** The project 🤖 Workshop 2026 (due Fri 16 Oct 17:00) carries `milestone` and `веха`, so it is a milestone in either language: 🤖 AI/ML's Ahead shows it `in 15 days`, with one step, Submit workshop abstract (due today), `0 of 1`, and Line detail's header names it. It is not amber: in "All due dates" it is a hard date, but 15 days away. The fixture has 17 tags since U-5. No plan tray: 12 undated tasks (see `mockups/Week.dc.html`, `TR` array). **In the fixture: 8** — the 🤖 and 🔬 pairs are left out, because Draft-5's Lines table gives those lines 4 and 3 next actions, which their Today tasks already fill (owner, 2026-10-29).

## Month plan note

`Месяц_2026-09.md`, frontmatter `type: month_plan`, `month: 2026-09`; sections Focus, Weekly budget (table), Not this month. Full text in `mockups/Month.dc.html`.

## Forecast and board

See `screens/forecast.md` and `screens/planning-board.md`.

## Draft-3: calendar

Invented events for **week 40** (Mon 28 Sep – Sun 4 Oct 2026). "Today" is Thu 1 Oct, "now" is **16:20**. Calendars: **Work** (account "Work · Exchange"), **Family**, **Music lessons** (→ 🎻 Violin), **Personal** (iCloud). Day window **08:00–22:00** (14 h).

| Day           | Events                                                                                                                                                                       | Fact                                                                                                                                                                         |
| ------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Mon 28 Sep    | 09:30–10:00 Team stand-up (Work) · 14:00–15:30 Design review (Work)                                                                                                          | 2 events · 2 h · ≈ 12 h free                                                                                                                                                 |
| Tue 29 Sep    | 09:30–10:00 Team stand-up (Work) · 15:00–16:30 Quarterly planning (Work) · 16:00–17:00 Dentist — kids (Family) — **overlap 16:00–16:30**                                     | 3 events · 2 h 30 min · ≈ 11 h 30 min free                                                                                                                                   |
| Wed 30 Sep    | 09:30–10:00 Team stand-up (Work) · 12:30–13:30 Physio (Personal)                                                                                                             | 2 events · 1 h 30 min · ≈ 12 h 30 min free                                                                                                                                   |
| **Thu 1 Oct** | 09:30–10:00 Team stand-up (Work) · 13:00–14:00 Lunch with Marta (Personal) · 17:00–18:00 Violin lesson (Music lessons, 🎻) · 18:30–20:00 Parents' evening at school (Family) | **4 events · 4 h in calendar · 1 h 15 min planned · ≈ 2 h 25 min free until 22:00** at 16:20 (whole window: 8 h 45 min); next = Violin lesson, `in 40 min`; `+ 1 more today` |
| Fri 2 Oct     | 09:30–10:00 Team stand-up (Work) · 15:00–16:00 Sprint demo (Work, **tentative**) · 19:00–21:00 Concert — string quartet (Personal)                                           | 3 events · 2 h 30 min · ≈ 11 h 30 min free (tentative not counted)                                                                                                           |
| Sat 3 Oct     | all-day "Weekend in Sigulda" (Family, Sat–Sun) · 11:00–12:30 Castle walk (Family)                                                                                            | 1 timed event · 1 h 30 min                                                                                                                                                   |
| Sun 4 Oct     | all-day "Weekend in Sigulda" · 18:00–19:00 Call with parents (Family)                                                                                                        | 1 timed event · 1 h                                                                                                                                                          |

**Week 40 total:** 16 timed events + 1 two-day all-day event = `17 events · 15 h in calendar`.

**Rules behind the numbers:** busy time = union of timed events (overlaps count once), clipped to the day window, from calendars that count as busy; tentative, all-day and free events are shown but not counted; declined, delegated and cancelled events are hidden (`settings-calendars.md` § Data); free = 14 h − busy for a whole day (the other days of the table); on Today, free counts from now to the end of the window (Thursday row).

**Next week (W41), for the weekly review — 5 events:** Mon 5 Oct 06:40–08:55 Flight to Munich (Work) · Tue 6 Oct 10:00–17:00 Workshop, day 1 (Work) · Wed 7 Oct 21:10–23:25 Flight home (Work) · Thu 8 Oct 17:00–18:00 Violin lesson (Music lessons) · Sat 10 Oct 12:00–15:00 Grandmother's birthday (Family).

**Line detail (Violin) — Upcoming:** Thu 1 Oct 17:00, Thu 8 Oct 17:00, Thu 15 Oct 17:00 (weekly Violin lesson).

**Month view (September artboard):** every weekday has the Team stand-up; Tuesdays add "Planning sync" (15:00–16:00, Work); Thursdays add the Violin lesson. All-day: "Dacha weekend" 12–13 Sep (Family), "Conference day" 26 Sep (Work). W40 uses the table above.

**Mixed-language titles (`Today-CalB-Mixed`):** Планёрка команды (RU) · Pranzo con Marta (IT) · バイオリンのレッスン (JA) · אסיפת הורים בבית הספר (HE).

**Tasks with a time (Thu 1 Oct, day rail on Today):** planned — 07:30 Mobility — hips & shoulders (💪, ≈ 15 min, done; before the day window → pinned above) · 12:00 Definitions deck — 15 cards (📐, ≈ 10 min, open, time already passed) · 15:00 Scales & arpeggios — G minor, 3 octaves (🎻, ≈ 20 min, done) · 20:30 Allemande, bars 1–16 at ♩ = 60 (🎻, ≈ 45 min, open). Due — 18:00 Send recital repertoire list to teacher (🎻) · 23:59 Submit workshop abstract (🤖; after the day window → pinned below). Day window 08:00–22:00. These tasks are the same rows as in the Today list. Planned time inside the window: 10 + 20 + 45 = **1 h 15 min** (Mobility is before 08:00; due times occupy nothing), so Thursday's whole window would be 14 h − 4 h − 1 h 15 min = 8 h 45 min free; at 16:20 Today reads `4 events · 4 h in calendar · 1 h 15 min planned · ≈ 2 h 25 min free until 22:00` (16:20–22:00 = 5 h 40 min − Violin lesson 1 h − Parents' evening 1 h 30 min − Allemande 45 min). No other day of the demo week has planned tasks, so their free time is unchanged.

**Examples used only on the states sheet:** a private event shown as `Busy` (Work, 11:00–12:00); "Webinar: evaluation methods", Wed 7 Oct 18:00–19:00 local, created as 11:00–12:00 EDT.

**Settings (Demo):** iCloud — Family, Music lessons (→ 🎻 Violin), Personal, Birthdays (off); Work · Exchange — Work; Subscribed — Holidays in Latvia (shown, does not count as busy).

**Future (board):** "Conference trip", 3–9 Nov, moves the Allemande forecast from 20 Nov to 27 Nov.

## Draft-4: takes

Invented. Weeks 33–40; today is Thu 1 Oct 2026 (W40, in progress). ISO weeks: W33 10–16 Aug · W34 17–23 Aug · W35 24–30 Aug · W36 31 Aug–6 Sep · W37 7–13 Sep · W38 14–20 Sep · W39 21–27 Sep · W40 28 Sep–4 Oct. Marks: ✦ Leap · ▶ Rise · ● Steady · ◀ Dip; hollow (✧ ▷) = draft; `⋯` = draft note without a direction; `·` = blank.

| Line             | W33 | W34 | W35 | W36 | W37 | W38 | W39 | W40 |
| ---------------- | --- | --- | --- | --- | --- | --- | --- | --- |
| 🧘 Core practice | ·   | ▶   | ·   | ●   | ✦   | ·   | ●   | ·   |
| 💪 Calisthenics  | ·   | ·   | ·   | ·   | ▶   | ·   | ·   | ·   |
| 🤖 AI/ML         | ·   | ·   | ·   | ·   | ✦   | ·   | ▶   | ▷   |
| 🔬 Research      | ·   | ·   | ·   | ·   | ·   | ◀   | ●   | ·   |
| 🎻 Violin        | ·   | ·   | ▶   | ✦   | ·   | ▶   | ●   | ▷   |
| 🇮🇹 Italian       | ·   | ·   | ·   | ·   | ·   | ·   | ·   | ·   |
| 🇯🇵 Japanese      | ·   | ·   | ·   | ·   | ·   | ·   | ·   | ·   |
| 📐 Math          | ·   | ·   | ·   | ·   | ·   | ✧   | ·   | ·   |
| 👨‍👩‍👧 Family        | ·   | ·   | ·   | ·   | ·   | ·   | ▶   | ·   |
| 🎹 Piano         | ·   | ·   | ·   | ·   | ·   | ·   | ·   | ·   |

**Notes (confirmed takes):** 🎻 W35 `Allemande bars 1–8 from memory` · 🎻 W36 `Vibrato finally works` (the week with 1 session, the lowest of the eight) · 🤖 W37 `Found a way to grade answers without a reference set` · 🔬 W38 `Section 3 outline does not hold; starting again` · 🧘 W37 `Held the whole morning session without a break` · 💪 W37 `First clean set of 8` · 👨‍👩‍👧 W39 `Evening reading every day`. The other confirmed takes have no note.

**Drafts:** W40 🎻 Mon 28 Sep `Bars 9–16 clean at ♩ = 60` (Rise) and Wed 30 Sep `Teacher asked for the Sarabande next` (no direction) → mark ▷, prefilled note `Bars 9–16 clean at ♩ = 60 · Teacher asked for the Sarabande next` · W40 🤖 Tue 29 Sep `Harness runs end to end` (Rise) · W38 📐 Thu 17 Sep `Finally understood change of basis` (Leap) — a past draft that was never confirmed.

**Project-level take:** Bach Partita No. 2 — Allemande, W36 Leap, `Vibrato finally works`.

**Dates the takes were set (added for the mockups):** the Sunday of their week (W35 30 Aug, W36 6 Sep, W37 13 Sep, W38 20 Sep, W39 27 Sep), except 🎻 W39, which was changed after the week ended and shows `set Tue 29 Sep`.

**Measured facts shown next to the takes in the review (W40, 4-week average W36–W39):** 🧘 8 sessions · avg 12.0 · 💪 4 sessions · avg 3.3, 0 tasks · avg 0.3 · 🤖 3 tasks · avg 3.0 · 🔬 1 task · avg 1.0 · 🎻 4 sessions · avg 4.0, 1 task · avg 1.0 · 🇮🇹 quiet for 29 days · 🇯🇵 no completions since 6 July (since R1-Yd, with its Kana hours to 30 Jun: quiet for 93 days) · 📐 1 session · avg 2.0, 1 task · avg 1.5 · 👨‍👩‍👧 3 sessions · avg 5.0, 1 task · avg 1.0. 🧘 Core practice weekly sessions W33–W40: 12 13 11 9 12 13 14 8 (as on Lines; it was missing from the weekly-stats table above).

**Used only on the states sheet (not demo data):** hours against the budget — 🎻 W36 `2 h of 6 h budget`, 🔬 W38 `5 h of 3 h budget` (phase-2 time data; the states sheet still shows the prompt's `of 6 planned`) · a 🇮🇹 Italian draft `Rise` in W40 to show `my take: Rise` in place of `quiet for 29 days` · the Sunday confirmation of 🎻 W40 as `Steady`, `set Sun 4 Oct` · the notes in other scripts: `Вибрато наконец получилось`, `Sarabande: темп ♩ = 54, legato come una voce — やっと`, `סוף סוף ויברטו עובד`.

**🤖 W37 (decided, owner, 3 Oct 2026):** the AI/ML Leap stays in W37, an ordinary week (3 tasks against an average of 3.0); the prompt's claim "fewer tasks done than average" is dropped. The case of a Leap in a low week is carried by 🎻 Violin W36 (1 session, the lowest of the eight).

## Draft-5: time, reminders, lines

Invented. The day is Thu 1 Oct 2026 (W40), as everywhere; the time artboards look at it at **15:00** (`Today-Time`, `MenuBarTimer`, the iPhone artboards) and at **21:40** (`TimeDay`). The calendar events and timed tasks are those of § Draft-3; at 15:00 Today's calendar fact reads `4 events · 4 h in calendar · 1 h 15 min planned · ≈ 3 h 25 min free until 22:00` (15:00–22:00 = 7 h − Violin lesson 1 h − Parents' evening 1 h 30 min − Scales 15:00–15:20 − Allemande 20:30–21:15).

### Settings behind the numbers

- **Work lines:** 🤖 AI/ML and 🔬 Research.
- **Floors:** 🧘 Core practice 3 h/day and 💪 Calisthenics 1 h/day (foundation, as before); **📐 Math `floor_h_day: 0.33`**, shown `floor 20 min/day` under its `4 h / week` (the floor on a line that is not foundation; made in `DemoVault` by S4-DD, owner 2026-10-29).
- **Day portion:** 🎻 Violin 1 h, the 17:00–18:00 Violin lesson in the Music lessons calendar (mapped to 🎻).
- **Life ops categories** (defaults): 😴 Sleep · 🍽️ Food · 🍳 Cooking · 🪥 Hygiene · 🏠 House · 🚌 Transport · 🛒 Errands · 📥 Inbox · 📺 Leaks (LT2c-5; Demo has no Leaks time).
- **Pinned in the palette:** 🤖 Eval toolkit, 🤖 Workshop 2026, 🔬 Drift paper draft.
- **iPhone Lock Screen places:** 1 🤖 AI/ML · 2 🔬 Research · 3 🧘 Core practice · 4 🍽️ Food.

### The tracked day, Thu 1 Oct

| From  | To    | Subject                   | Project · task                                    |
| ----- | ----- | ------------------------- | ------------------------------------------------- |
| 00:00 | 06:40 | 😴 Sleep (from Wed 23:10) | —                                                 |
| 06:40 | 06:50 | 🪥 Hygiene                | —                                                 |
| 06:50 | 07:40 | 🧘 Core practice          | Daily practice · Morning session                  |
| 07:40 | 07:55 | 💪 Calisthenics           | Daily mobility · Mobility — hips & shoulders      |
| 07:55 | 08:10 | 🍽️ Food                   | —                                                 |
| 08:10 | 08:35 | 🚌 Transport              | —                                                 |
| 08:15 | 08:30 | 📐 Math, alongside        | —                                                 |
| 08:35 | 10:00 | 🤖 AI/ML                  | Eval toolkit · Eval harness — deterministic seeds |
| 10:00 | 12:40 | 15 short intervals, below | lines only                                        |
| 13:00 | 13:30 | 🍽️ Food                   | —                                                 |
| 13:30 | 14:38 | 🔬 Research               | Drift paper draft · Outline section 3 — method    |
| 14:38 | 15:20 | 🤖 AI/ML                  | Workshop 2026 · Submit workshop abstract          |
| 15:20 | 15:40 | 🎻 Violin                 | the line                                          |
| 15:40 | 16:40 | 🤖 AI/ML                  | Eval toolkit · Eval harness — deterministic seeds |
| 16:40 | 16:55 | 🚌 Transport              | —                                                 |
| 17:00 | 18:00 | 🎻 Violin                 | the line (started from the calendar suggestion)   |
| 18:00 | 18:25 | 🚌 Transport              | —                                                 |
| 18:30 | 20:00 | 👨‍👩‍👧 Family                 | —                                                 |
| 20:00 | 20:30 | 🍳 Cooking                | —                                                 |
| 20:30 | 20:50 | 🍽️ Food                   | —                                                 |
| 20:50 | 21:10 | 👨‍👩‍👧 Family                 | Evenings · Evening reading with the kids          |
| 21:10 | now   | 🧘 Core practice, running | Daily practice · Evening session                  |

**The 10:00–12:40 run** (minutes, in order): 🤖 12 · 🔬 8 · 🤖 15 · 📥 5 · 🤖 10 · 🔬 12 · 🤖 6 · 🔬 14 · 🤖 9 · 📥 6 · 🤖 13 · 🔬 10 · 🤖 15 · 🔬 7 · 🤖 18 = 15 intervals, 2 h 40 min: 🤖 1 h 38 min, 🔬 51 min, 📥 11 min. Not tracked: 12:40–13:00, 16:55–17:00, 18:25–18:30.

**At 15:00** (🤖 running since 14:38, `0:22`): since 06:40 = 8 h 20 min; work 5 h 24 min (🤖 3 h 25 min + 🔬 1 h 59 min); everything else 2 h 36 min by the clock; not tracked 20 min; since 06:40 tracked 8 h 15 min, by the clock 8 h, in parallel 15 min (📐 beside 🚌). Day marks: 🧘 50 min of floor 3 h (2 h 10 min to it), 💪 15 min of 1 h (45 min), 📐 15 min of 20 min (5 min), 🎻 0 of the 1 h portion. Life ops since 06:40: 1 h 31 min. Next free stretch 15:20–17:00 (1 h 40 min); suggested start 🧘. Palette tiles: 🧘 50 min · 💪 15 min · 📐 15 min · 🤖 3 h 25 min · 🔬 1 h 59 min · 😴 6 h 40 min · 🍽️ 45 min · 🪥 10 min · 🚌 25 min · 📥 11 min; projects: Eval toolkit 1 h 25 min · Workshop 2026 22 min · Drift paper draft 1 h 8 min. Before 08:00: 8 h tracked (😴 🪥 🧘 💪 🍽️).

**At 21:40** (🧘 running since 21:10): tracked 21 h 25 min · by the clock 21 h 10 min · in parallel 15 min · 36 intervals; since 06:40 (15 h): work 6 h 44 min, everything else 7 h 46 min, not tracked 30 min. By subject: 😴 6 h 40 min · 🪥 10 min · 🧘 1 h 20 min · 💪 15 min · 🍽️ 1 h 5 min · 🚌 1 h 5 min · 📐 15 min · 🤖 4 h 45 min · 🔬 1 h 59 min · 📥 11 min · 🎻 1 h 20 min · 👨‍👩‍👧 1 h 50 min · 🍳 30 min. 🎻's day portion was reached at 17:40.

### Week 40 so far (minutes; Thu to 21:40; Fri–Sun empty)

| Subject          | Mon | Tue | Wed | Thu |
| ---------------- | --- | --- | --- | --- |
| 🧘 Core practice | 120 | 95  | 120 | 80  |
| 💪 Calisthenics  | 60  | 30  | 45  | 15  |
| 🎻 Violin        | 35  | 20  | 40  | 80  |
| 📐 Math          | 45  | 0   | 30  | 15  |
| 🤖 AI/ML         | 340 | 365 | 310 | 285 |
| 🔬 Research      | 90  | 120 | 150 | 119 |
| 👨‍👩‍👧 Family        | 60  | 140 | 60  | 110 |
| 😴 Sleep         | 420 | 400 | 410 | 400 |
| 🍽️ Food          | 80  | 85  | 80  | 65  |
| 🍳 Cooking       | 35  | 30  | 40  | 30  |
| 🪥 Hygiene       | 20  | 20  | 20  | 10  |
| 🏠 House         | 15  | 0   | 30  | 0   |
| 🚌 Transport     | 50  | 60  | 45  | 65  |
| 📥 Inbox         | 15  | 20  | 10  | 11  |
| in parallel      | 20  | 10  | 0   | 15  |
| intervals        | 31  | 28  | 26  | 36  |

🇮🇹, 🇯🇵, 🎹 and 🛒 Errands have no time this week. Derived: tracked per day 1385 · 1385 · 1390 · 1285 min; by the clock 22 h 45 min · 22 h 55 min · 23 h 10 min · 21 h 10 min; not tracked 1 h 15 min · 1 h 5 min · 50 min · 30 min; work 7:10 · 8:05 · 7:40 · 6:44. Week so far: tracked 90 h 45 min · by the clock 90 h · in parallel 45 min; work 29 h 39 min; 🤖 21 h 40 min, 🔬 7 h 59 min, 🧘 6 h 55 min, 👨‍👩‍👧 6 h 10 min.

**Demo's workbook (X5, owner 2026-12-12):** until TM1 writes timer entries, Demo carries the table above as an invented hours workbook (`MoonShineFixtures/DemoWorkbook.swift`), one item row per subject, mapped by item. Its 28 Sep – 1 Oct days are this table's; since R1-Yd it has a sheet for each month of May–December, whose other days carry § Year review's month totals. Two exceptions: 🤖 AI/ML is two items in its group, `Eval toolkit` 250 · 245 · 250 · 225 and `Paper reading` 90 · 120 · 60 · 60; and one label no rule names, `Hobby › Woodwork`, 30 min on Tuesday, shows Not mapped. So the Time view's Week reads Tracked 1385 · 1415 · 1390 · 1285 min, week so far 91 h 15 min (the table's 90 h 45 min plus Woodwork), and no clock totals: a workbook has no clock times. The two-sources pair below needs MoonShine's own entries, so it comes with TM1, which also raises the workbook's 🤖 Monday from 340 to 360 min (`Eval toolkit` 250 → 270), so the pair opens as written (PR #97 round 1).

**Two sources:** the workbook has 🤖 AI/ML on Mon 28 Sep = 6 h; MoonShine has 5 h 40 min (9 intervals: Eval toolkit 3 h 10 min, of it Eval harness 2 h 25 min; Paper reading 1 h; the line only 1 h 30 min). The 20 min difference is above the 10-min tolerance, so the pair is open.

### Reminders (OmniFocus tasks with the reminder tag)

Demo fixtures: 🧘 `Shoulders down, breathe out` · 💪 `Stand up and stretch` · 🧺 `Water the balcony plants`. States sheet only: 🎻 `Loosen the bow after practice` · 🇮🇹 `Italian radio while cooking` · 👨‍👩‍👧 `Ask the kids about their day`.

### Lines (`Lines-Periods`)

These values **replace** the Last activity, Next actions and Estimated this week cells drawn in `Lines.dc.html` (which shows, for example, Research `yesterday` · 5 · `≈ 2 h 25 min`): the generated file is not edited and is listed as stale in `README.md` § Pending design rounds, Before 3b.

| Line             | Last activity             | Next actions | Estimated this week |
| ---------------- | ------------------------- | ------------ | ------------------- |
| 🧘 Core practice | today                     | 2            | ≈ 2 h 30 min est.   |
| 💪 Calisthenics  | today                     | 2            | ≈ 1 h 25 min est.   |
| 🤖 AI/ML         | yesterday                 | 4            | ≈ 3 h 25 min est.   |
| 🔬 Research      | 2 days ago                | 3            | ≈ 1 h 25 min est.   |
| 🎻 Violin        | today                     | 9            | ≈ 2 h 20 min est.   |
| 🇮🇹 Italian       | quiet for 29 days         | 3            | —                   |
| 🇯🇵 Japanese      | quiet for 93 days (R1-Yd) | 2            | —                   |
| 📐 Math          | yesterday                 | 5            | ≈ 2 h est.          |
| 👨‍👩‍👧 Family        | today                     | 3            | ≈ 20 min est.       |
| 🎹 Piano         | 29 days ago               | 1            | —                   |

The Estimated this week column is the output of S4-2's rule (`docs/specs/phase-1-see.md` → S4-2a) on the Demo fixture. Draft-5's first figures were not produced by a rule: four lines came out higher with the rule and four lower (🤖, 🎻, 🇯🇵, 👨‍👩‍👧, whose first figures also counted next actions not placed in this week). Examples the rule counts on purpose: tomorrow's occurrence of a daily repeating task (deferred to Friday 06:00) and a task planned earlier this week (owner, 2026-11-12); it leaves out tasks placed in another week or in none, parents of open tasks, and tasks of on-hold projects (owner, 2026-11-13). `scripts/demo-snapshot.mjs` was not tuned to the old figures.

**Practice lines (phase 2):** 📓 Reflection, `within: core`, `measure: entries`, targets diary 5 per week and report 1 per month; diary entries W33–W40: 5 6 4 5 5 7 5 4 (W40 so far); the September report exists, October's not yet; last entry today; streak 4 weeks (W36–W39). 🎼 Practice journal, `within: violin`, target note 3 per week; entries 3 3 1 0 2 3 3 2; last entry yesterday; streak 2 weeks (W38–W39).

**Quota tasks (phase 2):** 💪 `Long walk — 90 min`, `2/нед`, done Mon and Wed → `2 of 2 ✓` (met, out of Today until Monday). 📐 `Proof practice — one theorem`, `4/нед!` (strong), done Mon → 1 of 4, 3 needed, 4 days left (Thu–Sun) → `time · 1 of 4 · by Sun`, amber. 👨‍👩‍👧 `Board game evening`, `1/нед`, none yet → `0 of 1 · this week`. These completions are inside the W40 rhythm counts above (💪 4 = two walks + today's Walk and Mobility; 📐 1 = Monday's proof).

**States sheet only (`TimerStates`, 15:32):** 🎻 Scales running since 15:20, 📐 Math alongside since 15:22, 🤖 Eval harness since 11:20, `4:12` with the check mark: 4 h 12 min without a pause (Mac asleep from 13:40). The memo text on the "before" card is invented for the sheet.

## Year review (draft-1)

Invented for `YearReview*` and the hours columns of `QuarterReview*`. **In the app (owner, 2026-12-14, R1-Y O1 and O5):** Demo's clock stays on Thu 1 Oct 2026, so Demo's year view shows hours to 1 Oct and these 27 Dec figures are checked in tests only; R1-Yd (owner, 2026-12-16: moved from R1-Yb; the date gate lifted 2026-12-17) brought the May–December workbook below into Demo (W40's days unchanged; each month's total spread evenly over its days, Kana to 30 Jun, Calligraphy to 14 Jul, Italian's and Piano's September on 1–2 Sep), the reshaped `Год_2026`, and the Lines table's Kana and Calligraphy facts and lost parent artifacts; the README screenshots these change are retaken after the owner's review (after 2026-12-28; owner, 2026-12-17, R1-Yd's decisions). The table's figures are checked on Demo's workbook and on an invented one in Core tests; R1-Yc brings the 2027 notes **clean**: no listed-twice id, no unknown line, no dangling `serves`. The three problems below are tested with invented fixtures only. Review day **Sun 27 Dec 2026** (end of W52; 2026 has 53 ISO weeks). The workbook starts **Mon 4 May 2026**: Jan–Apr read `no data`. Days with data: May 28 · Jun 30 · Jul 31 · Aug 31 · Sep 30 · Oct 31 · Nov 30 · Dec 27 (to the 27th) = 238 days = 34 weeks. Q3 = 1 Jul–30 Sep = 92 days = 13.1 weeks. Generator: every cell is the sum of the workbook items below; Year = sum of months; Avg / week = Year ÷ 34.

### Workbook items by month (h:mm; `·` = none)

| Group › Item             | Maps to          | May    | Jun    | Jul    | Aug    | Sep    | Oct    | Nov    | Dec    |
| ------------------------ | ---------------- | ------ | ------ | ------ | ------ | ------ | ------ | ------ | ------ |
| Practice › Core practice | 🧘 Core practice | 48:45  | 56:05  | 55:40  | 51:45  | 57:45  | 60:50  | 59:55  | 50:30  |
| Practice › Calisthenics  | 💪 Calisthenics  | 16:00  | 19:55  | 21:35  | 15:40  | 19:00  | 20:35  | 20:55  | 16:15  |
| AI/ML › Eval toolkit     | 🤖 AI/ML         | 81:35  | 95:00  | 102:05 | 58:55  | 99:45  | 106:00 | 104:30 | 72:40  |
| AI/ML › Paper reading    | 🤖 AI/ML         | 30:50  | 28:30  | 27:55  | 21:40  | 30:00  | 32:35  | 30:00  | 21:35  |
| Research › Drift paper   | 🔬 Research      | 26:10  | 31:30  | 36:10  | 27:10  | 38:30  | 41:35  | 36:45  | 28:20  |
| Creative › Violin        | 🎻 Violin        | 16:20  | 18:20  | 18:05  | 11:25  | 12:35  | 18:05  | 18:55  | 15:00  |
| Creative › Violin lesson | 🎻 Violin        | 4:00   | 4:00   | 3:00   | ·      | 4:00   | 5:00   | 4:00   | 3:00   |
| Creative › Piano         | 🎹 Piano         | 3:30   | 3:00   | 2:30   | 3:00   | 0:30   | ·      | ·      | ·      |
| Creative › Calligraphy   | ✒️ Calligraphy   | 2:30   | 2:00   | 1:00   | ·      | ·      | ·      | ·      | ·      |
| Languages › Italian      | 🇮🇹 Italian       | 9:20   | 9:00   | 8:00   | 7:00   | 0:40   | ·      | ·      | ·      |
| Languages › Kana         | 🇯🇵 Japanese      | 2:00   | 1:30   | ·      | ·      | ·      | ·      | ·      | ·      |
| Science › Math           | 📐 Math          | 12:35  | 15:00  | 14:45  | 10:50  | 15:45  | 17:05  | 15:00  | 11:30  |
| Home › Family            | 👨‍👩‍👧 Family        | 44:20  | 49:50  | 56:25  | 63:50  | 45:10  | 46:40  | 47:30  | 51:20  |
| Daily › Sleep            | Sleep            | 196:00 | 207:55 | 221:20 | 225:40 | 207:55 | 217:00 | 210:00 | 194:40 |
| Daily › Food             | Food             | 36:25  | 39:00  | 42:20  | 44:20  | 39:00  | 40:20  | 38:15  | 37:55  |
| Daily › Cooking          | Cooking          | 15:25  | 15:40  | 17:05  | 18:45  | 16:30  | 17:05  | 16:50  | 17:05  |
| Daily › Hygiene          | Hygiene          | 8:25   | 9:00   | 9:20   | 9:20   | 9:00   | 9:20   | 9:00   | 8:05   |
| Daily › House            | House            | 7:10   | 6:20   | 5:45   | 8:40   | 7:00   | 7:55   | 6:20   | 8:10   |
| Daily › Transport        | Transport        | 24:15  | 26:00  | 25:30  | 16:05  | 27:20  | 28:15  | 26:00  | 19:55  |
| Daily › Inbox            | Inbox            | 6:30   | 7:00   | 6:30   | 5:05   | 7:40   | 7:15   | 7:00   | 5:40   |
| Hobby › Woodwork         | Not mapped       | ·      | 2:00   | 3:00   | 4:00   | 0:30   | ·      | 1:30   | 1:00   |

### Totals shown

| Row              | Year    | Avg / week (from 4 May) | Avg / week (Q3) | Q3 hours (Quarterly review) |
| ---------------- | ------- | ----------------------- | --------------- | --------------------------- |
| 🧘 Core practice | 441:15  | 12:59                   | 12:34           | 165:10                      |
| 💪 Calisthenics  | 149:55  | 4:25                    | 4:17            | 56:15                       |
| 🤖 AI/ML         | 943:35  | 27:45                   | 25:54           | 340:20                      |
| 🔬 Research      | 266:10  | 7:50                    | 7:45            | 101:50                      |
| 🎻 Violin        | 155:45  | 4:35                    | 3:44            | 49:05                       |
| 🇮🇹 Italian       | 34:00   | 1:00                    | 1:12            | 15:40                       |
| 🇯🇵 Japanese      | 3:30    | 0:06                    | —               | —                           |
| 📐 Math          | 112:30  | 3:19                    | 3:09            | 41:20                       |
| 👨‍👩‍👧 Family        | 405:05  | 11:55                   | 12:35           | 165:25                      |
| 🎹 Piano         | 12:30   | 0:22                    | 0:27            | 6:00                        |
| ✒️ Calligraphy   | 5:30    | 0:10                    | 0:05            | 1:00                        |
| Lines            | 2529:45 | 74:24                   | 71:41           |                             |
| Life ops         | 2507:20 | 73:45                   | 73:49           |                             |
| Not mapped       | 12:00   | 0:21                    | 0:34            |                             |
| Tracked          | 5049:05 | 148:30                  | 146:04          |                             |

No hours in Q4 (Oct–Dec) for three lines with a budget: 🇮🇹 Italian (quiet since 2 Sep), 🇯🇵 Japanese, 🎹 Piano (last play-through 2 Sep). Calligraphy is paused since 14 Jul.

### Notes

- **`Год_2026`** (`type: year_artifacts`, `year: 2026`): `a26-eval-toolkit` 🤖 Eval toolkit v1 published, `in_progress` · `a26-recital-programme` 🎻 Spring recital programme, `in_progress` · `a26-drift-paper` 🔬 Practice-drift paper, `in_progress` · `a26-pullups` 💪 10 strict pull-ups, `planned` · `a26-linear-algebra` 📐 Linear algebra ch. 1–8, `done`.
- **Quarter steps** (`serves:`): Q3 Harness skeleton → eval toolkit, done · Q4 Eval toolkit v1 published → eval toolkit, current quarter (`in focus`) · Q3 Recital programme chosen → recital programme, `carried_to: 2026-Q4` (drawn `Q3 → Q4`) · Q4 Practice-drift paper draft → drift paper, current quarter (`in focus`; the round 1 fix of PR #98, as the year review's rule says) · Q4 Linear algebra ch. 5–8 → linear algebra, done. Pull-ups: no step. **Demo** (R1-Yd) keeps its Q4 title `Linear algebra ch. 1–4` (Today's Quarter focus and `DemoDataGoldenTests.swift` pin it), so its step reads `Q4 Linear algebra ch. 1–4 · done`.
- **`Год_2027`**: 🎻 Spring recital performed · 🤖 Eval toolkit v2 (`a27-eval-v2`, listed twice) · 🔬 Practice-drift paper submitted · 🇮🇹 Italian B1 exam; one artifact names line `guitar`, not in the budget note. **`Квартал_2027-Q1`** has a `serves: a27-recital` that names no year artifact. These three problems are the artboards'; Demo's notes leave them out (O5, above). **Demo's own (R1-Yc):** `fixtures/vault/00_Strategy/Years/Artifacts_2027.md`, four artifacts, all `planned`: 🎻 Spring recital performed (`a27-recital`, priority) · 🤖 Eval toolkit v2 (`a27-eval-v2`, priority) · 🔬 Practice-drift paper submitted (`a27-drift-paper`) · 🇮🇹 Italian B1 exam (`a27-italian-b1`); and `Q1_2027_focus.md`, three `planned` steps, each with `serves` into it: Recital dress rehearsal 🎻 · Eval toolkit v2 — design 🤖 · Drift paper — submission draft 🔬. Budget note: 7 active lines, `active_lines: {min: 3, max: 5}`.
- The inspector sample: 🤖 AI/ML · November = Eval toolkit 104:30 + Paper reading 30:00 = 134:30; RU board: September = 99:45 + 30:00 = 129:45.
- Known mismatch with the draft-2 quarter demo, settled for Demo on 2026-12-13 (Q9: Demo's Q3 note joins both, § Draft-2 additions above; the artboards keep draft-2's names until the next design round): the Q3 review artboard lists Q3 artifacts (Allemande, Linear algebra ch. 1–2, Eval harness prototype …) that are not the year view's quarter steps.

## Add time (draft-1)

Invented for `AddTime*`: the evening of **Wed 3 Feb 2027, 22:40**, week 5 (Mon 1 – Sun 7 Feb).

**Stored, imported from the phone at 21:40** (15 entries, clock times): 00:00–06:40 Sleep · 06:40–07:05 Hygiene · 07:05–08:35 🧘 Core practice · 08:35–09:00 Food · 09:00–09:40 Transport · 09:05–09:35 📐 Math (in parallel with Transport) · 09:40–13:00 🤖 AI/ML · 13:00–13:40 Food · 13:40–15:30 🤖 AI/ML · 15:30–17:10 🔬 Research · 17:10–17:50 Transport · 17:50–18:40 💪 Calisthenics · 18:40–19:20 Cooking · 19:20–19:45 Food · no entry 19:45–20:10 · 20:10–21:34 🎻 Violin. Tracked 21 h 39 min · by the clock 21 h 9 min · in parallel 30 min.

**Typed rows:** Core practice `21:34–22:14` → 🧘 (40 min, chained) · Woodwork `25` → Not mapped · Paper reading `19:30–20:00` → 🤖 AI/ML (overlaps Food 19:20–19:45 by 15 min) · Dishes `15` → House (Life ops) · Italian podcast `25` → 🇮🇹 Italian (no time in the refused state). Together 2 h 15 min, 2 with clock times.

**Wed 3 after Confirm:** 🧘 2:10 · 💪 0:50 · 🎻 1:24 · 🇮🇹 0:25 · 📐 0:30 · 🤖 5:40 · 🔬 1:40 · Sleep 6:40 · Food 1:30 · Cooking 0:40 · Hygiene 0:25 · House 0:15 · Transport 1:20 · Not mapped 0:25 · Tracked 23:54 · by the clock 22:04 · in parallel 0:45 · intervals 17.

**Mon 1 and Tue 2** (phone and typed): Mon 🧘 2:05 · 💪 0:45 · 🎻 1:10 · 📐 0:40 · 🤖 5:10 · 🔬 1:30 · 👨‍👩‍👧 0:40 · Sleep 7:00 · Food 1:25 · Cooking 0:35 · Hygiene 0:25 · House 0:20 · Transport 1:00 · Inbox 0:15; Tracked 23:00 · by the clock 21:50 · in parallel 0:25 · intervals 22. Tue 🧘 1:50 · 💪 0:50 · 🎻 1:10 · 🇮🇹 0:30 · 📐 0:35 · 🤖 5:00 · 🔬 1:40 · 👨‍👩‍👧 1:10 · Sleep 6:40 · Food 1:30 · Cooking 0:40 · Hygiene 0:25 · Transport 1:25 · Inbox 0:20 · Not mapped 0:20; Tracked 24:05 · by the clock 22:50 · in parallel 0:15 · intervals 24. By the clock = Tracked − minutes-only entries − in parallel (Mon 45 min, Tue 1 h without clock times).

**Week so far:** before Confirm Tracked 68 h 44 min · by the clock 65 h 49 min · in parallel 1 h 10 min; after, 70 h 59 min · 66 h 44 min · 1 h 25 min.

## Log by text (draft-2)

Invented for `LogText*`, two nights after the Add time evening, in the same week 5 (Mon 1 – Sun 7 Feb 2027). Mon, Tue and Wed stand as in § Add time, Wed after Confirm.

**Stored from the phone, with clock times:**

- **Thu 4** (12 entries, imported Fri at 09:12, last entry ends 19:05): 00:00–06:45 Sleep · 06:45–07:05 Hygiene · 07:05–08:30 🧘 · 08:30–08:55 Food · 08:55–09:35 Transport · 09:35–12:50 🤖 · 12:50–13:25 Food · 13:25–15:40 🤖 · 15:40–17:00 🔬 · 17:00–17:40 Transport · 17:40–18:25 💪 · 18:25–19:05 📐. Tracked and by the clock 19:05.
- **Fri 5** (9 entries, imported Sat at 09:05, last entry ends 20:30): 08:15–08:55 Transport · 08:55–12:10 🤖 · 12:10–12:45 Food · 12:45–15:30 🔬 · 15:30–16:10 Transport · 16:10–17:25 🎻 · 17:25–18:10 Cooking · 18:10–18:40 Food · 18:40–20:30 👨‍👩‍👧. Tracked and by the clock 12:15.
- **Sat 6** (8 entries, last entry ends 19:30): 09:50–11:20 👨‍👩‍👧 · 11:20–12:05 House · 12:05–12:50 Food · 13:30–15:00 📐 · 15:00–16:20 🎻 · 16:20–17:10 💪 · 17:10–18:45 👨‍👩‍👧 · 18:45–19:30 Food. Tracked and by the clock 9:00.

**Week so far** (tracked · by the clock · in parallel): on Fri 90 h 4 min · 85 h 49 min · 1 h 25 min; on Sat 102 h 19 min · 98 h 4 min · 1 h 25 min; on Sun 111 h 19 min · 107 h 4 min · 1 h 25 min.

**Text A**, written Fri 5 Feb at 09:20 (`LogText`, `-Reading`, `-Rows`, `-Setup`):

- EN: "February 4, phone in the drawer. From 7:20 to 20:10 I made a risotto with far too much saffron, then supper together, 35 minutes. Then the Dante episode until 22:00, and breath counting from 22:10 to 22:30. Went to bed at 22:30. The radiators ticked all night long. Woke up at 6:40, long tones for 25 minutes, and frost ferns on the kitchen window the whole time."
- RU: «4 февраля, телефон в ящике. С 7:20 до 20:10 варил ризотто, шафрана вышло с избытком, потом ужинали вместе, 35 минут. Потом выпуск про Данте до 22:00, а с 22:10 до 22:30 счёт дыхания. Лёг в 22:30. Всю ночь тикали батареи. Проснулся в 6:40, 25 минут долгие ноты, и всё это время ледяные папоротники на кухонном окне.»

| Row             | Line or boundary                        | Time        | Length     | Mark                                   |
| --------------- | --------------------------------------- | ----------- | ---------- | -------------------------------------- |
| risotto         | Cooking · Life ops (from history)       | 19:20–20:10 | 50 min     | ○ the half of the day assumed          |
| supper together | Food · Life ops, or 👨‍👩‍👧 Family           | 20:10–20:45 | 35 min     | ● two lines fit                        |
| Italian podcast | 🇮🇹 Italian                              | 20:45–22:00 | 1 h 15 min | ○ a known name for "the Dante episode" |
| breath counting | 🧘 Core practice (from history)         | 22:10–22:30 | 20 min     | after `no entry · 10 min`              |
| Went to bed     | Thursday's bedtime                      | 22:30       |            |                                        |
| Sleep           | derived; 1 h 30 min Thu, 6 h 40 min Fri | 22:30–06:40 | 8 h 10 min |                                        |
| Woke up         | Friday's wake                           | 06:40       |            |                                        |
| long tones      | 🎻 Violin                               | 06:40–07:05 | 25 min     |                                        |

Eight rows, 11 h 35 min; stored as 7 entries (Sleep is two) and 2 boundaries. "The radiators ticked all night long." gives no row.

**Text B**, written Sat 6 Feb at 09:31, when the provider was busy (`LogText-Failed`), and read on Sun 7 Feb (`LogText-Night`):

- EN: "February 5. From 21:10 to 22:20 quartet parts with pencil marks for every bowing. Went to bed at 22:50. Woke up at 2:40, the atlas of islands for 30 minutes, went to bed again at 3:20. Woke up at 6:55 and sat with the breath for 20 minutes."
- RU: «5 февраля. С 21:10 до 22:20 партии квартета, карандашом отметил каждый штрих. Лёг в 22:50. Проснулся в 2:40, полчаса атлас островов, снова лёг в 3:20. Проснулся в 6:55 и 20 минут сидел с дыханием.»

| Row                  | Line or boundary                        | Time        | Length     | Mark                             |
| -------------------- | --------------------------------------- | ----------- | ---------- | -------------------------------- |
| quartet parts        | 🎻 Violin                               | 21:10–22:20 | 1 h 10 min |                                  |
| Went to bed          | Friday's bedtime                        | 22:50       |            | after `no entry · 30 min`        |
| Sleep                | derived; 1 h 10 min Fri, 2 h 40 min Sat | 22:50–02:40 | 3 h 50 min | chosen on the artboard           |
| Woke up              | in the night, not stored                | 02:40       |            |                                  |
| the atlas of islands | Not mapped                              | 02:40–03:10 | 30 min     |                                  |
| Went to bed          | back to bed, not stored                 | 03:20       |            | after `no entry · 10 min`        |
| Sleep                | derived                                 | 03:20–06:55 | 3 h 35 min |                                  |
| Woke up              | Saturday's wake                         | 06:55       |            |                                  |
| sat with the breath  | 🧘 Core practice                        | 06:55–07:15 | 20 min     | ○ line proposed by the assistant |

Nine rows, 9 h 25 min.

**Kept texts on Sun 7 Feb** (`LogText-Kept`): text A, 8 rows, 1 to answer, kept 5 more days (to Fri 12 Feb, 09:20); text B, not read yet.
