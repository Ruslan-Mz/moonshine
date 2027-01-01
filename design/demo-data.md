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

## Every day (draft-1)

Invented for `AddTime-EveryDay*`: week 6, Mon 8 – Sun 14 Feb 2027, after Add time's and Log by text's. The phone stops in the evening and has no sleep. His rows: `Woke up`, `Got up`, 🧘 `Stretching`, 🎻 `Violin`, `Went to bed`; the time between waking and getting up is `Before getting up`, not mapped. The numbers come from the round's `rules.py`.

- **The phone wrote,** Mon: 07:05–07:25 Hygiene · 07:25–08:45 🧘 Core practice · 08:45–09:10 Food · 09:10–09:50 Transport · 09:50–12:45 🤖 AI/ML · 12:45–13:20 Food · 13:20–15:20 🤖 AI/ML · 15:20–16:45 🔬 Research · 16:45–17:25 Transport · 17:25–18:10 💪 Calisthenics · 18:10–18:50 Cooking · 18:50–19:20 Food · 19:20–20:05 🎻 Violin. Tue: 07:00–07:20 Hygiene · 07:20–08:40 🧘 Core practice · 08:40–09:05 Food · 09:05–09:45 Transport · 09:45–12:35 🤖 AI/ML · 12:35–13:15 Food · 13:15–15:05 🔬 Research · 15:05–16:50 🤖 AI/ML · 16:50–17:30 Transport · 17:30–18:20 💪 Calisthenics · 18:20–19:00 📐 Math · 19:00–19:35 Food · 19:35–20:25 🎻 Violin. Wed: 07:15–07:35 Hygiene · 07:35–08:50 🧘 Core practice · 08:50–09:15 Food · 09:15–09:55 Transport · 09:55–12:55 🤖 AI/ML · 12:55–13:30 Food · 13:30–15:45 🤖 AI/ML · 15:45–17:05 🔬 Research · 17:05–17:45 Transport · 17:45–18:30 💪 Calisthenics · 18:30–19:05 Cooking · 19:05–19:40 Food. Thu (in the evening): 07:20–07:40 Hygiene · 07:40–08:50 🧘 Core practice · 08:50–09:15 Food · 09:15–10:00 Transport · 10:00–12:40 🤖 AI/ML · 12:40–13:15 Food · 13:15–15:10 🤖 AI/ML · 15:10–16:40 🔬 Research · 16:40–17:20 Transport · 17:20–18:05 💪 Calisthenics · 18:05–18:50 Cooking · 18:50–19:20 Food · 19:35–20:20 🎻 Violin.
- **Typed by Wed 10 in the morning:** bed Sun 22:55 · Mon woke 06:40, up 06:55, Stretching 20 min, Italian podcast 30 min, bed 22:40 · Tue woke 06:30, up 06:40, Stretching 21:05–21:25, Board game 45 min, bed 23:10 · Wed woke 06:45, up 07:05. Nights: 7 h 45 min, 7 h 50 min, 7 h 35 min.
- **Thu 11 Feb at 07:25** (`AddTime-EveryDay`, `-RU`): still to type are Wed Stretching `15`, Violin `2115 2150`, bed `0010`, Thu waking `0655`, up `0710`. They make a night of 6 h 45 min and 15 min before getting up: 4 entries, 7 h 50 min, and two boundaries.
- **At 22:20** (`-Evening`, `-Rows`): 15 entries on Thu, the last one ends 20:20; typed are Stretching `20`, Violin `2105 2135` beside 45 min on the phone, and the row Dishes `10`.
- **At 22:26** (`-List`): 18 entries, 20 h 45 min tracked, 20 h 15 min by the clock.
- **The week so far:** at 07:25 tracked 63 h 35 min, by the clock 62 h; at 22:20 84 h 10 min and 82 h 20 min.
- **The fullest window** (`-Cells`): six activities, 🧘 Stretching · 🎻 Violin · 🇯🇵 Kana deck · 🇮🇹 Italian podcast · 👨‍👩‍👧 Board game · Dishes (House), and the row Woodwork `2135 2205`.

## Settings with the Assistant (draft-2)

- **Data** (`SettingsData*`): Live over Time on Sun 7 Feb 2027 (§ Log by text's week). OmniFocus `last full import 4.0 s`, `groups found: 4 of 6`; vault `Fieldnotes`; exports `Timer exports`; the workbook is the one with a problem, `Workbook only in the cloud`.
- **Assistant, set up:** consent on and key saved 5 February 2027; `claude-opus-5-5`, Low; 11 lines, 👨‍👩‍👧 Family and 🧘 Core practice left out, so 9 go; 9 Life ops categories; 34 activity names.
- **Assistant, to look at:** the key can't be read; `calligraphy`, left out, is no longer in the budget note, so 10 lines are left, 👨‍👩‍👧 is left out and 9 go.
- **The sheet, a stress sample, not Demo data** (25 lines, six groups): Foundation: 🧘 Core practice ✓, 💪 Calisthenics, 🫁 Breathwork, 🥾 Long walks · Profession: 🤖 AI/ML, 🔬 Research, 🗂️ Archive index, 🧾 Grant papers ✓, 🛰️ Orbit models · Creative: 🎻 Violin, 🎹 Piano, ✒️ Calligraphy, 🪵 Woodcut, 🎭 Puppet theatre · Languages: 🇮🇹 Italian, 🇯🇵 Japanese, 🇬🇪 Georgian, 🏛️ Latin · Science: 📐 Math, 🔭 Astronomy, 🌿 Herbarium · Life: 👨‍👩‍👧 Family ✓, 🌱 Allotment, 🐝 Beehives, 🏹 Archery. ✓ = left out.
- **Later (AP2):** a server at `http://localhost:8127/v1`, model `orchard-14b`, consent on since 9 February 2027.
- Real and dated, not invented: the host `api.anthropic.com`, the model id, and the facts "Kept there" and "Training". The artboards show `claude-opus-5-5` and pages read on 24 December 2026; the app's default is `claude-sonnet-5-6` and its pages were read on 30 December 2026 (LT3d-1).

## Week, drawn again (stress sample)

Invented for `Week2*`. Not Demo's data: Demo has 11 lines and 8 tasks without a plan and shows the same screen with less. This sample exists to be too much: 24 lines, a day with twenty tasks, 134 tasks without a plan, two names that do not fit, one of them Russian. Every total below is computed from the rows.

**Now:** Thursday 25 February 2027, 16:20, week 8 (Mon 22 – Sun 28). `Week2-Next`: Sunday 28 February, 19:30, looking at week 9 (Mon 1 – Sun 7 March). Averages are over weeks 4–7 in both.

**Lines** (hours `h:mm`; `·` = none):

| Line                          | Tier        | Mon  | Tue  | Wed  | Thu so far | Sessions | Tasks | avg hours | avg sessions | avg tasks | No plan |
| ----------------------------- | ----------- | ---- | ---- | ---- | ---------- | -------- | ----- | --------- | ------------ | --------- | ------- |
| 🧘 Core practice              | foundation  | 1:35 | 1:30 | 1:20 | 1:25       | 6        | ·     | 11:40     | 12.5         | ·         | 2       |
| 💪 Calisthenics               | foundation  | 0:40 | ·    | 0:45 | ·          | 2        | ·     | 2:50      | 3.0          | 0.5       | 3       |
| 🫁 Breathwork                 | foundation  | ·    | 0:15 | ·    | 0:10       | 2        | ·     | 0:45      | 4.0          | ·         | ·       |
| 🥾 Long walks                 | foundation  | ·    | ·    | ·    | ·          | ·        | ·     | 2:10      | 1.0          | ·         | 2       |
| 🤖 AI/ML                      | active      | 3:55 | 3:10 | 4:10 | 2:50       | ·        | 1     | 22:30     | ·            | 3.5       | 21      |
| 🔬 Research                   | active      | 1:00 | 1:25 | ·    | 0:45       | ·        | 1     | 5:15      | ·            | 1.5       | 12      |
| 🗂️ Archive index              | active      | 0:45 | ·    | 0:30 | ·          | ·        | 1     | 2:00      | ·            | 2.0       | 14      |
| 🧾 Grant papers               | active      | ·    | 0:50 | ·    | 0:35       | ·        | 1     | 1:10      | ·            | 1.0       | 4       |
| 🛰️ Orbit models               | active      | ·    | ·    | ·    | ·          | ·        | ·     | 1:35      | ·            | 0.8       | 9       |
| 🎻 Violin                     | active      | 0:35 | 0:30 | 0:25 | ·          | 3        | ·     | 4:20      | 5.5          | 1.0       | 11      |
| 🪵 Woodcut and small editions | active      | ·    | ·    | 1:10 | ·          | ·        | 1     | 1:30      | ·            | 1.0       | 7       |
| 🎭 Puppet theatre             | active      | ·    | 0:40 | ·    | ·          | ·        | ·     | 2:00      | ·            | 1.5       | 8       |
| 🇮🇹 Italian                    | active      | ·    | 0:20 | ·    | ·          | 1        | ·     | 1:05      | 3.0          | 0.5       | 6       |
| 🇯🇵 Japanese                   | active      | ·    | ·    | ·    | ·          | 2        | ·     | ·         | 5.0          | ·         | 9       |
| 🇬🇪 Georgian                   | active      | ·    | ·    | ·    | ·          | ·        | ·     | 0:50      | 1.5          | 0.5       | 5       |
| 📐 Math                       | active      | ·    | 0:55 | ·    | ·          | ·        | 1     | 2:25      | ·            | 1.5       | 8       |
| 🔭 Astronomy                  | active      | ·    | ·    | ·    | ·          | ·        | 1     | 0:30      | ·            | 0.5       | 4       |
| 👨‍👩‍👧 Family                     | active      | 0:45 | ·    | 0:40 | ·          | 2        | ·     | 6:30      | 5.5          | 1.0       | 6       |
| 🌱 Огород и библиотека семян  | active      | ·    | ·    | ·    | ·          | ·        | 1     | 0:40      | 3.5          | 1.5       | 3       |
| 🎹 Piano                      | maintenance | ·    | ·    | ·    | ·          | ·        | ·     | 0:20      | 1.0          | ·         | ·       |
| 🏛️ Latin                      | maintenance | ·    | ·    | ·    | ·          | ·        | ·     | 0:35      | 1.0          | 0.5       | ·       |
| 🌿 Herbarium and field notes  | maintenance | ·    | ·    | ·    | ·          | ·        | ·     | ·         | ·            | 0.5       | ·       |
| 🐝 Beehives                   | maintenance | ·    | ·    | ·    | ·          | ·        | ·     | ·         | ·            | 0.5       | ·       |
| 🏹 Archery                    | maintenance | ·    | ·    | ·    | ·          | ·        | ·     | 0:25      | 1.0          | ·         | ·       |

Paused, and nowhere on the screen: ✒️ Calligraphy. On lines: Mon 9 h 15 min · Tue 9 h 35 min · Wed 9 h · Thu so far 5 h 45 min. Without a plan: 134, of them 16 on the eight lines with nothing this week (🥾 🛰️ 🇬🇪 🎹 🏛️ 🌿 🐝 🏹). Lenses: New 9 · 30 min or less 17 · Flagged 3.

**Done:**

- Mon 22 (8): 🗂️ Loan letter to the map room · 🔬 Reviewer notes, first pass; sessions 🧘 Morning, 🧘 Evening, 💪 Push, 🎻 Scales in thirds, 🇯🇵 Kana deck, 👨‍👩‍👧 Bedtime story
- Tue 23 (8): 📐 Chapter 5.B, exercises 1–5 · 🧾 Budget table, first draft · 🧺 Pick up the parcel; sessions 🧘 Morning, 🧘 Evening, 🫁 Box breathing, 🎻 Scales, 🇮🇹 Radio news
- Wed 24 (7): 🪵 Cut the second block · 🤖 Run the held-out set; sessions 🧘 Morning, 💪 Pull, 🎻 Scales, 🇯🇵 Kana deck, 👨‍👩‍👧 Bedtime story
- Thu 25 so far (4): 🔭 Moon log, February · 🌱 Заказать семена фасоли; sessions 🧘 Morning, 🫁 Box breathing

**From earlier (5):** 🗂️ Ask the museum for scan rights (17 Feb, 15 min) · 🎭 Refit the lighthouse keeper’s left hand (Mon 22, 40) · 🏛️ Ablative, sheet 3 (Tue 23) · 🤖 Back up the old runs (Tue 23) · 🪵 Varnish samples, second coat (Wed 24).

**Open, week 8** (minutes in brackets; none = no estimate):

| Day    | Tasks                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               | Open | Estimates                              | Without one |
| ------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---- | -------------------------------------- | ----------- |
| Thu 25 | 18:30 🎻 Quartet rehearsal, movement 2 (90) · ⚑ 🔬 Answer reviewer 2, point by point (45) · 🧾 Contour plot for the grant annex · repeating: 🧘 Evening session (40), 👨‍👩‍👧 Bedtime story                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              | 5    | 2 h 55 min                             | 2           |
| Fri 26 | 09:30 🪵 Call the paper mill about the April batch (15) · **due 12:00** 🗂️ Send the loan form to the map room · 15:00 🔭 Reserve the March slot when booking opens (10) · ⚑ 🛰️ Residuals for the March orbit (90) · 🤖 Write up the last six runs (60) · 🔬 Reviewer 3: add the second table · 🧾 Grant budget, page 2 · 🎭 Scene 4: the lighthouse goes dark · 🇬🇪 Verbs of motion, one table · 📐 Chapter 5.B, exercises 6–12 (75) · 🌱 Ответить библиотеке семян · repeating: 🧘 Morning session (45), 💪 Push session (40), 🫁 Box breathing, 🎻 Scales in thirds (20), 🇯🇵 Kana deck, 🇮🇹 Radio news, 🌱 Полить рассаду · 🧺 Read the water meter, Parcel to the post office (20) | 20   | 6 h 15 min, of it repeating 1 h 45 min | 11          |
| Sat 27 | 10:00 🥾 Long walk to the reservoir (120, repeating) · 🪵 Print the second block, five proofs (90) · 🌱 Перевернуть компост                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         | 3    | 3 h 30 min                             | 1           |
| Sun 28 | —                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   | 0    | —                                      | —           |

**Week 9, seen on Sunday.** From earlier (5): 🗂️ Ask the museum for scan rights (17 Feb, 15) · 🪵 Varnish samples, second coat (Wed 24) · 🧾 Contour plot for the grant annex (Thu 25) · 🧾 Grant budget, page 2 (Fri 26) · 🇬🇪 Verbs of motion, one table (Fri 26).

| Day   | Tasks                                                                                                                                                                                                                                                            | Open | Estimates                              | Without one |
| ----- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---- | -------------------------------------- | ----------- |
| Mon 1 | 11:00 🔬 Call about the second table (30) · **due 17:00** 🧾 Grant application, final version (120) · 🤖 Tune the threshold on the new set · repeating: 🧘 Morning (45), 🧘 Evening (40), 💪 Pull (40), 🫁, 🎻 (20), 🇯🇵, 🇮🇹, 👨‍👩‍👧, 🌱 · 🧺 Change the water filter | 13   | 4 h 55 min, of it repeating 2 h 25 min | 7           |
| Tue 2 | 📐 Chapter 5.C, first read (50) · 🪵 Plate for the third block                                                                                                                                                                                                   | 2    | 50 min                                 | 1           |
| Wed 3 | 19:00 🎭 Read-through with the whole cast (120) · 🗂️ Index cards 240–280, **due Fri 15:00**                                                                                                                                                                      | 2    | 2 h                                    | 1           |
| Thu 4 | —                                                                                                                                                                                                                                                                | 0    | —                                      | —           |
| Fri 5 | 13:00 🗂️ Return the borrowed plates                                                                                                                                                                                                                              | 1    | —                                      | 1           |
| Sat 6 | 10:00 🥾 Long walk, the river loop (120, repeating)                                                                                                                                                                                                              | 1    | 2 h                                    | —           |
| Sun 7 | 🌱 Обрезать яблоню (60)                                                                                                                                                                                                                                          | 1    | 1 h                                    | —           |

Twenty tasks on its days: two each for 🧘 🗂️ 🌱, one each for thirteen other lines and Life ops; none for 🛰️ 🇬🇪 🔭.

**Opened lines** (one task per project): 🛰️ Orbit models, 9: Fit the drag term on January’s passes (Decay model, 90, added 5 weeks ago) · Plot two ground tracks side by side (Pass viewer, 12 days) · Notes on solar pressure, chapter 2 (Reading, 4 months). 🗂️ Archive index, 14 (`Week2-1920`): Index cards 281–320 (Map room index, 60, 6 weeks) · Name the 1913 flood photographs (Scans 1911–1924, 3 months) · Date the letter with the torn corner (Donors’ letters, 5 days) · Measure the top shelf (Shelf plan, 10, 2 weeks).

**Events, week 8** (`Week2-Cal`; calendars Work, Family, Personal as in § Draft-3): Mon 10:00–11:30 Planning round · Tue 14:00–15:00 Map room meeting, 18:30–20:00 School concert · Wed 09:30–10:00 Check-in, 16:00–17:00 Dentist · Thu 11:00–12:00 Grant office hours, 17:00–18:00 Printmaking society, committee · Fri 10:00–11:30 Review of the runs, 13:00–14:00 Lunch with the paper mill, 16:00–17:00 Visit to the observatory (**tentative**) · Sat 18:30–21:00 Dinner at the neighbours’ · Sun 17:00–18:00 Call with the grandparents · all day Sat–Sun Seed fair. In calendar: 1 h 30 min · 2 h 30 min · 1 h 30 min · 2 h · 2 h 30 min · 2 h 30 min · 1 h = `13 events · 13 h 30 min in calendar`; the tentative one is shown and not counted.

## Today on a wide window (stress sample)

Invented for `TodayWide*`. The world of § Week, drawn again (the same 24 lines and projects), some days on. Not Demo's data. Minutes in brackets; none = no estimate. Every total is computed from the rows, and the day's rail is laid out by `DayTimeline`'s rules (§ `day-rail-dense.md`: the same code gives 395 pt for the demo Thursday and 497 for the dense Monday).

**Wednesday 3 March 2027, 09:40, week 9** (`TodayWide`, `-Goal`, `-1512`, `-1440`, `-1100`, `-RU`; `-NoFocus` without the two notes):

- **Anchors:** 07:00 🧘 Morning session (45, repeating, done 07:48) · 🫁 Box breathing (repeating, done 08:05) · 12:15 💪 Push session (40, repeating) · 🎻 Scales in thirds (20, repeating) · 21:15 🧘 Evening session (40, repeating).
- **Flagged (Top 3):** **due 16:00** 🧾 Upload the budget annex (15) · 10:15 🔬 Cover letter for the second revision (45) · 🎻 Movement 2, the bars before the coda (40).
- **🔬 Research:** Check the figure numbers against the text (20) · Ask the second author to read section 4 · Renumber the references (15).
- **🎻 Violin:** Change the A string (10) · Email the cellist about Friday (5).
- **🤖 AI/ML:** Rerun the two odd cases (40) · Write down the seeds (10).
- **🎭 Puppet theatre:** action group “Read-through evening”: Print four copies of scene 4 (10) · Bring the spare lamp · 19:00 Read-through with the whole cast (120).
- **One task each:** 🗂️ Index cards 240–280 (due Fri 5 Mar) · 🪵 Trim the paper for the April batch (30) · 📐 Chapter 5.C, exercises 1–4 (60) · 15:00 🔭 Book the dome for 12 March (5) · 👨‍👩‍👧 Bedtime story (repeating) · 🌱 Пересадить томаты (20).
- **From earlier:** 🗂️ Ask the museum for scan rights (15, planned 14 days ago) · 🪵 Varnish samples, second coat (planned 7 days ago).
- **Life ops:** Pay the heating bill (5) · Replace the hall lamp (10) · Renew the library cards.
- **Done, besides the anchors:** 09:10 🧾 Reply to the grant office (10, done 09:19) · 08:30 🇯🇵 Kana deck (repeating, done 08:41).
- **Events:** 09:30–10:00 Check-in (Work) · 11:00–12:00 Seminar on sampling (Work) · 14:00–15:00 Map room meeting (Work) · 17:30–18:15 Print room, open hours (Personal).
- **Totals:** 27 open · 4 done · ≈ 9 h 35 min est.; 4 events · 3 h 15 min in calendar · 4 h 20 min planned · ≈ 5 h 5 min free until 22:00.

**March focus** (the month note's `focus:`) with what the screen says at the end of the row: 🔬 Answers and cover letter written: 4 today · 🎻 Movement 2 from memory: 3 today · 🗂️ Cards 240 to 320: 2 today · 🧘 Evening session before ten: 1 of 2 done · 👨‍👩‍👧 One weekend out of town: yesterday → Ask about the lake house (10).

**Q1 2027 artifacts,** starred first, with state and fact (a star is `priority: true` on the artifact in `Квартал_2027-Q1` itself, never one taken over through `serves`): ★ 🔬 Second revision sent, in progress: 4 today · ★ 🎻 Movement 2 at tempo, in progress: 3 today · ★ 🛰️ Decay model fits two passes without the January outlier, in progress: last Fri 26 → Fit the drag term on January’s passes (90) · ★ 🥾 Reservoir loop in one day, planned: Sat 6, 10:00 → Long walk, the river loop (120) · ★ 🗂️ Map room index to card 400, in progress: 2 today · 🧾 Spring application sent, done: done 1 Mar · 🪵 Spring edition, five proofs, in progress: 2 today · 🎭 The Lighthouse, four scenes, in progress: 3 today · 📐 Topology, chapters 1–5, planned: 1 today · 🌱 Каталог семян на бумаге, done: done 30 Jan.

**Lines this week** (Mon 1, Tue 2 and this morning; hours up to 2 March): 🧘 4:00, 5 sessions · 💪 0:40, 1 session · 🫁 0:20, 3 sessions · 🥾 nothing · 🔬 2:55, 2 tasks · 🗂️ 1:10, 1 task · 🛰️ nothing · 🎻 1:25, 2 sessions, 1 task. **Quiet:** 🇬🇪 Georgian, 16 days, last Unit 5 review on 15 February, next Verbs of motion, one table. **Paused:** ✒️ Calligraphy. **Year artifacts** in the headers of lines without a starred goal: 🤖 Benchmark kit released · 🔬 Sampling paper published · 🗂️ Map room catalogue online · 🎻 Quartet recital in June · 🎭 The Lighthouse performed.

**Sunday 28 February 2027, 11:20, week 8** (`TodayWide-Sunday`):

- **Anchors:** 07:30 🧘 Morning session (45, repeating, done 08:12) · 🫁 Box breathing (repeating, done 08:20) · 21:15 🧘 Evening session (40, repeating).
- **One task each:** 👨‍👩‍👧 Bedtime story (repeating) · 🌱 Полить рассаду (repeating).
- **From earlier:** 🗂️ Ask the museum for scan rights (15, planned 11 days ago) · 🪵 Varnish samples, second coat (planned 4 days ago) · 🧾 Contour plot for the grant annex (planned 3 days ago) · 🧾 Grant budget, page 2 (planned 2 days ago) · 🇬🇪 Verbs of motion, one table (planned 2 days ago).
- **Done, besides the anchors:** 🇯🇵 Kana deck (repeating, done 10:05).
- **Events:** 17:00–18:00 Call with the grandparents (Family) · all day Seed fair (Family).
- **Totals:** 8 open · 3 done · ≈ 55 min est.; 2 events · 1 h in calendar · 40 min planned · ≈ 9 h free until 22:00.

**February focus:** 🔬 All three reviewers answered: Mon 1, 11:00 → Call about the second table (30) · 🧾 Application ready to sign: 2 today · 🛰️ Residuals for two passes: last Fri 26 → Fit the drag term on January’s passes (90) · 🎭 Scene 4 on its feet: Wed 3, 19:00 → Read-through with the whole cast (120).

**Q1 2027 artifacts:** ★ 🔬 Second revision sent, in progress: Mon 1, 11:00 · ★ 🎻 Movement 2 at tempo, in progress: last Fri 26 → Movement 2, the bars before the coda (40) · ★ 🛰️ Decay model fits two passes without the January outlier, in progress: last Fri 26 · ★ 🥾 Reservoir loop in one day, planned: Sat 6, 10:00 → Long walk, the river loop (120) · ★ 🗂️ Map room index to card 400, in progress: 1 today · 🧾 Spring application sent, in progress: 2 today · 🪵 Spring edition, five proofs, in progress: 1 today · 🎭 The Lighthouse, four scenes, in progress: Wed 3, 19:00 · 📐 Topology, chapters 1–5, planned: Tue 2 · 🌱 Каталог семян на бумаге, done: done 30 Jan.

**Lines this week** (hours up to 27 February): 🧘 10:00, 12 sessions · 💪 2:05, 3 sessions · 🫁 0:45, 5 sessions · 🥾 2:10, 1 session · 🔬 5:20, 3 tasks · 🗂️ 1:35, 2 tasks · 🛰️ 1:35, 1 task · 🎻 3:20, 4 sessions, 1 task.

## A line's time by activity (stress sample)

Invented for `LineDetail-Activities*`. The world of § Week, drawn again, in spring: 🪵 Woodcut and small editions while its edition is printed. Not Demo’s data. Its days are written so that every number on the artboards is a sum of them.

**Now:** Thursday 29 April 2027, 18:10, week 17. Creative · active · 8 h a week. Hours come from the phone app; Binding and the entries without a name were typed.

| Minutes as h:mm |  W10 |  W11 |  W12 |  W13 |  W14 |  W15 |  W16 |  W17 |       Sum |
| --------------- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --------: |
| Carving         | 4:50 | 5:30 | 5:45 | 4:20 | 2:30 | 1:35 | 1:00 | 0:40 |     26:10 |
| Printing        |      |      |      | 1:10 | 3:55 | 5:30 | 6:25 | 4:30 |     21:30 |
| Drawing         | 2:45 | 2:00 | 1:15 | 0:50 | 0:35 | 0:20 | 0:30 |      |      8:15 |
| Paper           |      |      | 0:10 | 0:30 | 0:25 | 0:35 | 0:40 | 0:25 |      2:45 |
| Заточка         | 0:15 | 0:10 | 0:15 | 0:10 | 0:05 | 0:10 | 0:05 |      |      1:10 |
| Ink tests       |      | 0:15 | 0:30 | 0:20 |      |      |      |      |      1:05 |
| Binding         |      |      |      |      |      |      | 0:20 | 0:30 |      0:50 |
| (no name)       |      | 0:10 |      |      |      | 0:10 |      |      |      0:20 |
| **Hours**       | 7:50 | 8:05 | 7:55 | 7:20 | 7:30 | 8:20 | 9:00 | 6:05 | **62:05** |

**Sessions** (`Studio evening`, Tuesdays and Saturdays): 2 2 1 2 2 2 2 1 · **tasks done:** 1 2 1 3 2 2 3 2. First days: Printing 2 Apr, Paper 25 Mar, Binding 22 Apr; Ink tests last on 31 Mar. The first three hold 90 % of the time.

**April** (1–29): Printing 21:30 · Carving 8:30 · Paper 2:35 · Drawing 1:50 · Binding 0:50 · Заточка 0:30 · no name 0:10; 35:55 in all. By week, 1–4 · 5–11 · 12–18 · 19–25 · 26–29 April: 5:00 · 7:30 · 8:20 · 9:00 · 6:05. Highest day Sat 10 Apr, 3:00. 8 sessions, 11 tasks. Ink tests has no row.

**Ahead:** Spring edition signed, Fri 14 May, in 15 days (Proof on the April paper Fri 16 Apr, done · Print the last ten sheets Tue 4 May · Sign and number Wed 12 May). Next: Call the paper mill about June, planned Fri 30 Apr · Sew the second signature, planned Sun 2 May · Cut the boards for the covers, planned Thu 6 May.

**Projects:** Spring edition (one-off, 4, ≈ 2 h 45 min) · Studio evenings (repeating, 1, ≈ 2 h) · Bindery (one-off, 3, ≈ 1 h 55 min). **Next actions:** Print the last ten sheets (1 h 30 min) · Call the paper mill about June (15 min) · Dry the second colour, two days · Sign and number (1 h) · Studio evening (2 h) · Sew the second signature (50 min) · Cut the boards for the covers (45 min) · Paste test on the grey cloth (20 min).

**`-Two` and `-Goal`: Demo’s 🤖 AI/ML** on Thursday 1 October 2026, from Demo’s workbook (§ Draft-5) spread over its days as `DemoWorkbook.swift` does it. Tasks done 3 4 2 3 3 4 2 3 (§ Weekly stats); no repeating tasks. The soft goal of `-Goal`, `about 45 min a day` on Paper reading, is the artboard’s alone.

| Minutes as h:mm |   W33 |   W34 |   W35 |   W36 |   W37 |   W38 |   W39 |   W40 |        Sum |
| --------------- | ----: | ----: | ----: | ----: | ----: | ----: | ----: | ----: | ---------: |
| Eval toolkit    | 13:18 | 13:18 | 13:18 | 21:20 | 22:38 | 22:38 | 22:38 | 16:10 |     145:18 |
| Paper reading   |  4:54 |  4:54 |  4:53 |  6:23 |  6:39 |  6:37 |  6:32 |  5:30 |      46:22 |
| **Hours**       | 18:12 | 18:12 | 18:11 | 27:43 | 29:17 | 29:15 | 29:10 | 21:40 | **191:40** |

## Lines, with the hours in it (four moments)

Invented for `Lines2*`. Not Demo's data: Demo has 11 lines and shows the same screen with less. The lines are those of the rounds of 24 December, 22 of them; 🪵 Woodcut has the weeks of `LineDetail-Activities`, so ↵ on it opens that artboard. The Week round's February is another sample. Hours are `h:mm`, `·` is none, the last week of a table is the running one. Every sum below is computed from the weeks.

### April: `Lines2`, `-1100`, `-1100-RU`, `-1920`, `-Scales`

**Now:** Thursday 29 April 2027, 18:10, week 17. Averages stand on W10–W16. Chosen: 🛰️ Orbit models.

| Line                          | Tier        | Budget a week           | W10   | W11   | W12   | W13   | W14   | W15   | W16   | W17   | Avg / week | Sessions | Tasks |
| ----------------------------- | ----------- | ----------------------- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ---------- | -------- | ----- |
| 🧘 Core practice              | foundation  | 14:00 (floor 2 h/day)   | 11:30 | 10:55 | 12:00 | 11:40 | 12:15 | 10:40 | 12:05 | 6:35  | 11:35      | 12.4     | ·     |
| 💪 Calisthenics               | foundation  | 3:30 (floor 30 min/day) | 2:30  | 3:10  | 2:45  | 2:55  | 2:50  | 2:40  | 3:00  | 1:35  | 2:50       | 3.1      | 0.4   |
| 🥾 Long walks                 | foundation  | 2:30                    | ·     | 2:30  | 2:20  | ·     | 2:35  | 3:30  | 2:30  | ·     | 1:55       | 0.7      | ·     |
| 🤖 AI/ML                      | active      | 28:00                   | 19:40 | 21:50 | 23:25 | 23:10 | 21:25 | 23:45 | 21:55 | 13:50 | 22:10      | ·        | 3.6   |
| 🔬 Research                   | active      | 8:00                    | 6:35  | 6:00  | 5:40  | 5:30  | 5:45  | 5:00  | 4:35  | 2:40  | 5:35       | ·        | 1.4   |
| 🗂️ Archive index              | active      | 0:45                    | 2:30  | 2:15  | 2:45  | 2:05  | 1:35  | 2:30  | 2:05  | 1:25  | 2:15       | ·        | 1.9   |
| 🧾 Grant papers               | active      | —                       | 3:05  | 1:00  | ·     | ·     | ·     | ·     | ·     | ·     | 0:35       | ·        | 0.4   |
| 🛰️ Orbit models               | active      | 6:00                    | ·     | 1:50  | ·     | ·     | 2:20  | ·     | 1:05  | ·     | 0:45       | ·        | 0.3   |
| 🎻 Violin                     | active      | 5:00 (floor 20 min/day) | 4:05  | 4:30  | 3:50  | 4:25  | 4:40  | 3:55  | 4:20  | 2:00  | 4:15       | 5.4      | 0.7   |
| 🪵 Woodcut and small editions | active      | 8:00                    | 7:50  | 8:05  | 7:55  | 7:20  | 7:30  | 8:20  | 9:00  | 6:05  | 8:00       | 1.9      | 2.0   |
| 🎭 Puppet theatre             | active      | 3:00                    | 1:30  | 1:00  | 1:15  | 1:35  | 2:00  | 2:05  | 2:15  | 0:40  | 1:40       | ·        | 1.1   |
| 🇯🇵 Japanese                   | active      | —                       | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | 5.0      | ·     |
| 🇬🇪 Georgian                   | active      | 0:30                    | 0:30  | 0:35  | 0:25  | 0:30  | 0:30  | 0:20  | 0:40  | ·     | 0:30       | 1.3      | 0.4   |
| 📐 Math                       | active      | 4:00                    | 5:00  | 4:45  | 4:00  | 3:35  | 2:45  | 2:00  | 1:15  | 0:55  | 3:20       | ·        | 1.4   |
| 👨‍👩‍👧 Family                     | active      | 4:00                    | 7:20  | 6:15  | 6:55  | 6:20  | 7:05  | 6:05  | 6:40  | 3:10  | 6:40       | 5.4      | 0.9   |
| 🌱 Огород и библиотека семян  | active      | 1:30                    | ·     | ·     | ·     | ·     | 0:45  | 1:35  | 2:20  | 1:00  | 0:40       | 1.3      | 0.7   |
| 🎹 Piano                      | maintenance | 0:30                    | 0:25  | ·     | 0:30  | 0:20  | ·     | 0:35  | 0:30  | ·     | 0:20       | ·        | ·     |
| 🏛️ Latin                      | maintenance | 1:00                    | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | 0.9      | ·     |
| 🌿 Herbarium and field notes  | maintenance | 0:30                    | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | ·        | ·     |
| 🐝 Beehives                   | maintenance | —                       | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | ·        | 0.6   |
| ✒️ Calligraphy                | paused      | —                       | ·     | ·     | 2:20  | ·     | ·     | ·     | ·     | ·     | 0:20       | ·        | ·     |
| 🏹 Archery                    | paused      | —                       | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | ·        | ·     |
| **Lines**                     |             | **90:45**               | 72:30 | 74:40 | 76:05 | 69:25 | 74:00 | 73:00 | 74:15 | 39:55 | **73:25**  |          |       |

Sessions of 🇯🇵 Japanese by week: 5 · 4 · 6 · 5 · 5 · 5 · 5 · 3. Of 🏛️ Latin: 1 · 1 · 0 · 1 · 1 · 1 · 1 · 0. Tasks of 🐝 Beehives: 0 · 1 · 0 · 0 · 1 · 2 · 0 · 1. 🧾 Grant papers was last seen on 17 March, 🌿 Herbarium on 14 February; 🌱 begins on 5 April.

| Outside the lines        | W10   | W11   | W12   | W13   | W14   | W15   | W16   | W17   | Avg / week |
| ------------------------ | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ---------- |
| Sleep                    | 51:30 | 52:30 | 51:00 | 53:05 | 52:00 | 50:45 | 53:10 | 29:20 | 52:00      |
| Food                     | 7:50  | 8:15  | 8:00  | 8:25  | 7:40  | 7:55  | 7:55  | 4:25  | 8:00       |
| Cooking                  | 4:30  | 4:05  | 4:50  | 4:15  | 4:40  | 4:00  | 4:35  | 2:30  | 4:25       |
| Hygiene                  | 4:15  | 4:20  | 4:10  | 4:15  | 4:25  | 4:05  | 4:15  | 2:25  | 4:15       |
| House                    | 4:00  | 7:00  | 4:45  | 6:00  | 4:15  | 6:30  | 4:15  | 1:50  | 5:15       |
| Transport                | 5:10  | 4:25  | 4:55  | 4:10  | 5:05  | 4:30  | 4:25  | 2:55  | 4:40       |
| Errands                  | 1:35  | 3:00  | 1:50  | 2:30  | 1:30  | 2:45  | 2:00  | 1:00  | 2:10       |
| Inbox                    | 1:15  | 1:10  | 1:05  | 1:15  | 1:00  | 1:20  | 1:05  | 0:40  | 1:10       |
| Drift (his own category) | 3:45  | 4:05  | 5:10  | 4:40  | 5:30  | 4:55  | 5:45  | 3:10  | 4:50       |
| Not mapped               | ·     | 0:30  | 1:05  | ·     | 1:25  | 0:55  | 1:20  | 0:35  | 0:45       |
| Not tracked              | 11:40 | 4:00  | 5:05  | 10:00 | 6:30  | 7:20  | 5:00  |       | 7:05       |

- **Tiers,** average and budget: foundation 16:20 and 20:00 · active 56:25 and 68:45 · maintenance 0:20 and 2:00. Not in focus 0:20.
- **Plan:** sleep 52:00 as slept + budgets 90:45, left 25:15. **Average:** sleep 52:00 + lines 73:25 + everything else 42:35 = 168:00.
- **Everything else:** Life ops 29:55 without Sleep and Drift, Drift 4:50, not mapped 0:45, not tracked 7:05.

### January: `Lines2-January`

**Now:** Tuesday 5 January 2027, 20:40, week 1. The workbook holds the days to 31 December, the phone app those from 1 January, so W53 has four days of one and three of the other. Averages stand on W47–W53. The budgets are new.

| Line                          | Tier        | Budget a week           | W47   | W48   | W49   | W50   | W51   | W52   | W53   | W1    | Avg / week | Sessions | Tasks |
| ----------------------------- | ----------- | ----------------------- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ---------- | -------- | ----- |
| 🧘 Core practice              | foundation  | 17:30 (floor 2.5 h/day) | 11:40 | 11:30 | 12:00 | 11:45 | 10:45 | 9:25  | 9:55  | 2:50  | 11:00      | 12.0     | ·     |
| 💪 Calisthenics               | foundation  | 5:15 (floor 45 min/day) | 3:00  | 2:45  | 3:10  | 2:50  | 2:30  | 1:30  | 1:45  | 0:45  | 2:30       | 2.7      | 0.1   |
| 🥾 Long walks                 | foundation  | 3:00                    | 2:00  | ·     | 2:30  | ·     | 2:10  | 3:00  | 3:45  | ·     | 1:55       | 0.9      | ·     |
| 🤖 AI/ML                      | active      | 40:00                   | 26:00 | 28:00 | 25:15 | 24:50 | 23:00 | 10:45 | 15:00 | 5:30  | 21:50      | ·        | 3.0   |
| 🔬 Research                   | active      | 12:00                   | 7:00  | 6:20  | 7:35  | 6:00  | 5:40  | 2:00  | 2:45  | 1:00  | 5:20       | ·        | 1.1   |
| 🗂️ Archive index              | active      | 0:30                    | 1:00  | 1:25  | 0:45  | 1:30  | 1:10  | 0:30  | 0:40  | ·     | 1:00       | ·        | 0.9   |
| 🧾 Grant papers               | active      | 5:00                    | ·     | 0:45  | 1:20  | 1:50  | 2:30  | 1:35  | 3:05  | 1:35  | 1:35       | ·        | 1.0   |
| 🛰️ Orbit models               | active      | 6:00                    | 2:30  | ·     | 1:35  | ·     | 1:20  | ·     | 0:25  | ·     | 0:50       | ·        | 0.3   |
| 🎻 Violin                     | active      | 7:00 (floor 20 min/day) | 4:50  | 4:35  | 5:10  | 4:45  | 4:20  | 2:30  | 1:50  | 0:20  | 4:00       | 4.9      | 0.4   |
| 🪵 Woodcut and small editions | active      | 8:00                    | 6:20  | 7:00  | 6:05  | 7:20  | 6:35  | 3:30  | 2:50  | ·     | 5:40       | 1.6      | 1.3   |
| 🎭 Puppet theatre             | active      | 3:00                    | 1:00  | 1:30  | 1:15  | 1:50  | 2:10  | ·     | 0:25  | ·     | 1:10       | ·        | 0.7   |
| 🇯🇵 Japanese                   | active      | —                       | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | 4.1      | ·     |
| 🇬🇪 Georgian                   | active      | 1:00                    | 0:25  | 0:30  | 0:30  | 0:35  | 0:25  | ·     | 0:30  | ·     | 0:25       | 1.0      | ·     |
| 📐 Math                       | active      | 6:00                    | 4:20  | 4:00  | 4:35  | 3:50  | 3:30  | 1:00  | 1:30  | 0:45  | 3:15       | ·        | 1.3   |
| 👨‍👩‍👧 Family                     | active      | 7:00                    | 6:30  | 6:50  | 6:25  | 7:10  | 7:50  | 16:00 | 14:35 | 2:20  | 9:20       | 6.0      | 0.9   |
| ✒️ Calligraphy                | active      | 1:00                    | 1:10  | 0:45  | 1:00  | 0:35  | 0:50  | ·     | 0:20  | ·     | 0:40       | 0.7      | ·     |
| 🎹 Piano                      | maintenance | 0:30                    | 0:20  | 0:30  | ·     | 0:25  | 0:30  | 0:40  | 0:30  | 0:15  | 0:25       | ·        | ·     |
| 🏛️ Latin                      | maintenance | 1:00                    | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | 0.6      | ·     |
| 🌿 Herbarium and field notes  | maintenance | 0:30                    | ·     | 0:35  | ·     | ·     | ·     | ·     | ·     | ·     | 0:05       | ·        | ·     |
| 🐝 Beehives                   | maintenance | —                       | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | ·        | 0.3   |
| 🌱 Огород и библиотека семян  | paused      | —                       | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | ·        | ·     |
| 🏹 Archery                    | paused      | —                       | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·          | ·        | ·     |
| **Lines**                     |             | **124:15**              | 78:05 | 77:00 | 79:10 | 75:15 | 75:15 | 52:25 | 59:50 | 15:20 | **71:00**  |          |       |

| Outside the lines        | W47   | W48   | W49   | W50   | W51   | W52   | W53   | W1    | Avg / week |
| ------------------------ | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ---------- |
| Sleep                    | 52:10 | 51:45 | 52:40 | 51:30 | 52:00 | 57:00 | 57:25 | 16:00 | 53:30      |
| Food                     | 8:00  | 7:50  | 8:15  | 8:05  | 8:25  | 10:45 | 10:30 | 2:20  | 8:50       |
| Cooking                  | 4:20  | 4:30  | 4:10  | 4:40  | 4:55  | 6:50  | 6:45  | 1:15  | 5:10       |
| Hygiene                  | 4:10  | 4:15  | 4:05  | 4:20  | 4:10  | 4:00  | 4:10  | 1:10  | 4:10       |
| House                    | 5:00  | 4:45  | 6:30  | 4:00  | 6:00  | 7:00  | 6:25  | 0:40  | 5:40       |
| Transport                | 5:00  | 5:10  | 4:40  | 5:20  | 5:50  | 3:10  | 2:20  | 1:25  | 4:30       |
| Errands                  | 1:50  | 1:35  | 2:30  | 2:05  | 4:00  | 3:00  | 0:45  | 0:30  | 2:15       |
| Inbox                    | 1:10  | 1:15  | 1:05  | 1:20  | 1:10  | 0:20  | 0:40  | 0:25  | 1:00       |
| Drift (his own category) | 4:00  | 4:20  | 3:55  | 4:30  | 4:45  | 7:00  | 6:30  | 1:35  | 5:00       |
| Not mapped               | ·     | ·     | 0:25  | ·     | ·     | ·     | 3:40  | 1:20  | 0:35       |
| Not tracked              | 4:15  | 5:35  | 0:35  | 6:55  | 1:30  | 16:30 | 9:00  |       | 6:20       |

- **Plan:** sleep 53:30 as slept + budgets 124:15 = 177:45, 9:45 more than 168 h. **Average:** sleep 53:30 + lines 71:00 + everything else 43:30 = 168:00.
- **New names on no line since 1 January:** Linocut 2:05, Quartet 1:50, Shadowing 1:05, 5:00 together.

### The first days: `Lines2-FirstDays`

The same evening and the same budgets, with nothing logged before Friday 1 January (Fri–Sun in W53, Mon–Tue in W1).

| Line                          | Fri–Sun | Mon–Tue | 1–5 Jan |
| ----------------------------- | ------- | ------- | ------- |
| 🧘 Core practice              | 4:15    | 2:50    | 7:05    |
| 💪 Calisthenics               | 0:45    | 0:45    | 1:30    |
| 🥾 Long walks                 | 2:00    | ·       | 2:00    |
| 🤖 AI/ML                      | 4:00    | 5:30    | 9:30    |
| 🔬 Research                   | 1:00    | 1:00    | 2:00    |
| 🗂️ Archive index              | 0:25    | ·       | 0:25    |
| 🧾 Grant papers               | 1:25    | 1:35    | 3:00    |
| 🎻 Violin                     | 0:40    | 0:20    | 1:00    |
| 🪵 Woodcut and small editions | 0:45    | ·       | 0:45    |
| 🇬🇪 Georgian                   | 0:15    | ·       | 0:15    |
| 📐 Math                       | 0:40    | 0:45    | 1:25    |
| 👨‍👩‍👧 Family                     | 8:00    | 2:20    | 10:20   |
| 🎹 Piano                      | 0:15    | 0:15    | 0:30    |

- **Outside the lines:** Sleep 41:15 · Food 6:50 · Cooking 4:10 · Hygiene 3:00 · House 2:50 · Transport 2:10 · Errands 0:45 · Inbox 0:40 · Drift 4:15 · Not mapped 5:00 · Not tracked 6:00.
- **So far** 116:40 of 168: sleep 41:15, lines 39:45, everything else 35:40. **Plan:** budgets 124:15, left for sleep and everything else 43:45.

### The quarter: `Lines2-Quarter`

Q1 2027 seen on 29 April with April's budgets: 90 days, W53 and W13 with three days each. It holds the first three days of January and W10–W12 as above; the weeks between are generated (`minutes × 7 ÷ 90` is the average).

- **Average:** 🧘 11:33 · 💪 2:50 · 🥾 1:37 · 🤖 22:45 · 🔬 5:59 · 🗂️ 1:56 · 🧾 2:29 · 🛰️ 0:38 · 🎻 4:16 · 🪵 7:21 · 🎭 1:22 · 🇬🇪 0:30 · 📐 4:16 · 👨‍👩‍👧 7:16 · 🎹 0:19 · 🌿 0:05 · ✒️ 0:26.
- **Sleep** 51:34, **lines** 75:38, **everything else** 40:48 (Food 8:13 · Cooking 4:30 · Hygiene 4:10 · House 5:14 · Transport 4:43 · Errands 2:13 · Inbox 1:09 · Drift 4:23 · Not mapped 0:35 · Not tracked 5:38). **Left** by the plan 25:41.

`Drift (his own category)` is invented for the artboards; in the app that row is the default `Leaks` (owner, 2026-12-25).

## Weekly review (two weeks)

Invented for `WeekReview2*`. Not Demo's data. The world of § Lines, with the hours in it: the same 22 lines, week 17 carried on from Thursday evening to Sunday, and 🪵 Woodcut with the days, the tasks and the milestone of `LineDetail-Activities`. `Leaks` is the row that is called `Drift` there. Hours are `h:mm`, `·` is none. Every sum is computed.

### Week 17: `WeekReview2`, `-1100-RU`, `-Copy`, `-Text`

**Now:** Sunday 2 May 2027, 19:30; 163:30 of the week have passed. Chosen: 📐 Math. The lines and the sums stand by day in the text below; here is Life ops by its categories. The average is weeks 13–16, the usual weeks 10–16, each up to Sunday 19:30: the weeks of § Lines less what they held after that hour (second table).

| Life ops  | Mon 26 | Tue 27 | Wed 28 | Thu 29 | Fri 30 | Sat 1 | Sun 2 | Week 17 | avg  |
| --------- | ------ | ------ | ------ | ------ | ------ | ----- | ----- | ------- | ---- |
| Food      | 1:10   | 1:05   | 1:10   | 1:20   | 1:15   | 1:10  | 1:00  | 8:10    | 7:41 |
| Cooking   | 0:40   | 0:35   | 0:45   | 0:45   | 0:40   | 0:30  | 0:30  | 4:25    | 4:18 |
| Hygiene   | 0:35   | 0:40   | 0:35   | 0:40   | 0:35   | 0:35  | 0:25  | 4:05    | 4:01 |
| House     | 0:25   | 0:30   | 0:25   | 0:30   | 0:45   | 1:00  | 0:30  | 4:05    | 5:01 |
| Transport | 0:50   | 0:45   | 0:45   | 0:45   | 1:00   | 0:40  | ·     | 4:45    | 4:33 |
| Errands   | 0:20   | ·      | 0:25   | 0:15   | 0:40   | 0:30  | ·     | 2:10    | 2:11 |
| Inbox     | 0:10   | 0:10   | 0:10   | 0:15   | 0:10   | 0:05  | 0:10  | 1:10    | 1:06 |

| After Sunday 19:30 | W10  | W11  | W12  | W13  | W14  | W15  | W16  |
| ------------------ | ---- | ---- | ---- | ---- | ---- | ---- | ---- |
| Sleep              | 0:50 | 0:45 | 0:55 | 0:55 | 0:40 | 0:50 | 0:45 |
| 🧘 Core practice   | 0:55 | 1:00 | 0:50 | 0:50 | 0:55 | 0:45 | 1:00 |
| 🤖 AI/ML           | ·    | 0:20 | ·    | ·    | 0:35 | ·    | ·    |
| 🎻 Violin          | 0:15 | ·    | ·    | ·    | 0:20 | ·    | 0:25 |
| 👨‍👩‍👧 Family          | 0:45 | 0:35 | 0:40 | 0:40 | 0:45 | 0:35 | 0:50 |
| Food               | 0:15 | 0:20 | 0:15 | 0:20 | 0:15 | 0:20 | 0:15 |
| Cooking            | ·    | 0:10 | ·    | 0:10 | ·    | 0:10 | ·    |
| Hygiene            | 0:10 | 0:15 | 0:15 | 0:15 | 0:15 | 0:10 | 0:15 |
| House              | 0:10 | 0:15 | 0:10 | 0:15 | 0:10 | 0:20 | 0:10 |
| Inbox              | 0:05 | ·    | 0:05 | 0:05 | 0:05 | ·    | 0:05 |
| Leaks              | 0:25 | 0:30 | 0:20 | 0:30 | 0:20 | 0:35 | 0:25 |

Sessions after that hour: one of 🧘 Core practice every Sunday, one of 👨‍👩‍👧 Family on all but those of weeks 12 and 14.

**By the day and the night:** 🧘 Core practice 10:05 from Monday to Saturday, by six 1:41 · 💪 Calisthenics 2:20, by six 0:23 · Sleep 46:40, by seven 6:40, and 7:14, 7:24, 7:09, 7:27, 7:20, 7:08, 7:29 in the seven weeks before.

**What changed,** by the rule: 🪵 Woodcut and small editions 15:40, 7:20 from the nearest of the six, which lie 1:00 apart (the odd one: 9:00) · 📐 Math 0:55, less in every week since week 10, 4:05 in all · Sleep 46:40, 3:15 from the nearest of the six, which lie 2:15 apart (the odd one: 52:25).

On weeks 8 to 16 of the same year, each whole, the rule lists: week 10 House 4:00 · week 11 House 7:00 · week 12 ✒️ Calligraphy 2:20 · week 14 🛰️ Orbit models 2:20, 📐 Math 2:45 · week 15 📐 Math 2:00, 🌱 Огород и библиотека семян 1:35 · week 16 📐 Math 1:15, 🌱 Огород и библиотека семян 2:20, 🎭 Puppet theatre 2:15. Nothing in weeks 8, 9, 13.

**The tasks, projects, dates and goals** are those of the text below. The deadlines are Tuesday 4 May 17:00 and Friday 7 May; six tasks were added in the week and stand on no day.

**The copied text,** the expected text of its test. The fence says `text` on purpose: inside a `markdown` fence prettier would rewrite the lists and the table. Its By line part is WR-3's later form, with `avg`, Sessions, Tasks and Not tracked, and Budget as hours; the form Time's week copies until then, Budget in Time's words and no averages, is in `screens/weekly-review.md` § The copied text, "Its hours part first" (U-15), and its expected texts are in `Apps/Mac/Tests/WeekHoursTextTests.swift`.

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

### Done, 16 tasks

- 🤖 AI/ML: Seed sweep on the spring set · Write up run 41 · Drop the two broken prompts
- 🔬 Research: Answer the editor’s three questions · Figure 3, redrawn
- 🪵 Woodcut and small editions: Register the second colour · Print sheets 21–30 · Call the paper mill about June · Print sheets 31–40 · Sew the second signature
- 🗂️ Archive index: Cards 480 to 520
- 🎭 Puppet theatre: Light cues for the storm
- 👨‍👩‍👧 Family: Book the lake house for June
- 🌱 Огород и библиотека семян: Высадить томаты под плёнку · Подписать грядки
- 🐝 Beehives: First look into hive two

### Still open

- From earlier
    - Mark the forest loop on the map (Long walks, 14 Apr)
    - Mend the lantern hinge (Puppet theatre, 22 Apr)
    - Ask about the missing plate (Archive index, 27 Apr)
    - Rehair the second bow (Violin, 28 Apr)
    - Clean the March logs (AI/ML, 30 Apr)
- New, without a plan: 6
- No next action
    - Reading list, spring (AI/ML, last done 26 Mar)
    - Ground track plots (Orbit models, last done 3 Apr)
    - Touring box (Puppet theatre, last done 17 Apr)
- Quiet lines
    - Grant papers (46 days), next step: File the decision letter, ≈ 10 min
- Not mapped: Choir 0:50 · Paper sorting 0:40

### Week 18 · 3–9 May

- Due
    - Plates back to the library (Archive index, Tue 4, 17:00)
    - Final files to the journal (Research, Fri 7)
- After that
    - Заявка на обмен семенами (Огород и библиотека семян, due 13 May)
    - Spring edition signed (Woodcut and small editions, milestone 14 May, 1 of 3)
    - First night of The Lighthouse (Puppet theatre, milestone 22 May, 2 of 5)
- May focus
    - Every scene lit and run twice (Puppet theatre): 3 tasks
    - A long weekend at the lake (Family): 1 task
    - The forest loop in one day (Long walks): 1 from earlier
    - Теплица до двадцатого (Огород и библиотека семян): 2 tasks
- Q2 focus
    - Benchmark kit, second release (AI/ML): 4 tasks
    - The revision accepted (Research): 3 tasks
    - Movement 3 from memory (Violin): 2 tasks
    - First edition out of the studio (Woodcut and small editions): 2 tasks
    - One model for all spring passes (Orbit models): nothing planned; next step: Fit the drag term to April, ≈ 1 h 30 min
    - Topology, chapters 6 to 8 (Math): nothing planned; next step: Chapter 6.B, first read, ≈ 50 min

### By line

| Line | Mon | Tue | Wed | Thu | Fri | Sat | Sun | Week | avg | Budget | Sessions | Tasks |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 🧘 Core practice | 1:45 | 1:40 | 1:35 | 2:15 | 1:35 | 1:15 | 1:10 | 11:15 | 10:48 | 14:00 | 12 |  |
| 💪 Calisthenics | 0:45 |  | 0:50 |  | 0:45 |  | 0:30 | 2:50 | 2:51 | 3:30 | 3 |  |
| 🤖 AI/ML | 3:55 | 3:30 | 3:45 | 2:40 | 3:50 |  | 1:30 | 19:10 | 22:25 | 28:00 |  | 3 |
| 🔬 Research | 0:45 | 1:00 |  | 0:55 | 1:40 | 2:00 |  | 6:20 | 5:13 | 8:00 |  | 2 |
| 🗂️ Archive index | 0:30 |  | 0:30 | 0:25 | 0:20 |  |  | 1:45 | 2:04 | 0:45 |  | 1 |
| 🎻 Violin | 0:35 | 0:45 | 0:40 | 0:45 | 0:30 |  | 0:40 | 3:55 | 4:09 | 5:00 | 5 |  |
| 🪵 Woodcut and small editions | 1:10 | 1:45 | 1:10 | 2:00 | 1:35 | 5:30 | 2:30 | 15:40 | 8:03 | 8:00 | 2 | 5 |
| 🎭 Puppet theatre |  | 0:40 |  |  |  | 1:30 |  | 2:10 | 1:59 | 3:00 |  | 1 |
| 🇯🇵 Japanese |  |  |  |  |  |  |  |  |  |  | 5 |  |
| 🇬🇪 Georgian |  |  |  |  |  |  | 0:25 | 0:25 | 0:30 | 0:30 | 1 |  |
| 📐 Math |  | 0:55 |  |  |  |  |  | 0:55 | 2:24 | 4:00 |  |  |
| 👨‍👩‍👧 Family | 0:55 | 0:30 | 1:00 | 0:45 | 0:45 | 1:00 | 1:00 | 5:55 | 5:50 | 4:00 | 5 | 1 |
| 🌱 Огород и библиотека семян |  |  |  | 1:00 |  | 0:50 | 0:45 | 2:35 | 1:10 | 1:30 | 4 | 2 |
| 🎹 Piano |  |  |  |  |  |  | 0:20 | 0:20 | 0:21 | 0:30 |  |  |
| 🏛️ Latin |  |  |  |  |  |  |  |  |  | 1:00 | 1 |  |
| 🐝 Beehives |  |  |  |  |  |  |  |  |  |  |  | 1 |
| **Sleep** | 7:20 | 7:25 | 7:20 | 7:15 | 5:50 | 5:20 | 6:10 | 46:40 | 51:28 |  |  |  |
| **Life ops** | 4:10 | 3:45 | 4:15 | 4:30 | 5:05 | 4:30 | 2:35 | 28:50 | 28:51 |  |  |  |
| **Leaks** | 0:45 | 0:50 | 0:40 | 1:15 | 0:30 | 0:25 | 0:10 | 4:35 | 4:45 |  |  |  |
| **Not mapped** |  | 0:15 | 0:20 |  | 0:20 | 0:25 | 0:10 | 1:30 | 0:55 |  |  |  |
| **Not tracked** | 1:25 | 1:00 | 1:55 | 0:15 | 1:15 | 1:15 | 1:35 | 8:40 | 6:46 |  |  |  |

Nothing this week: 🥾 Long walks (avg 2:09), 🧾 Grant papers, 🛰️ Orbit models (avg 0:51), 🌿 Herbarium and field notes.
```

### A quiet week: `WeekReview2-Quiet`

**Now:** Monday 8 March 2027, 08:40; week 9 has ended, week 10 is the running one. The weeks are those of § Lines' quarter, which are generated; here they are:

|                               | W2    | W3    | W4    | W5    | W6    | W7    | W8    | W9    | avg   | Sessions | Tasks |
| ----------------------------- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | -------- | ----- |
| 🧘 Core practice              | 12:10 | 13:00 | 10:35 | 10:05 | 12:35 | 11:00 | 11:05 | 12:30 | 11:11 | 14       | ·     |
| 💪 Calisthenics               | 3:00  | 2:50  | 2:30  | 2:45  | 2:40  | 3:00  | 3:10  | 3:05  | 2:54  | 3        | ·     |
| 🥾 Long walks                 | ·     | 2:40  | 2:30  | ·     | 2:00  | 3:00  | ·     | 2:20  | 1:15  | ·        | ·     |
| 🤖 AI/ML                      | 27:30 | 22:20 | 25:45 | 23:55 | 25:45 | 23:55 | 19:15 | 19:20 | 23:13 | ·        | 4     |
| 🔬 Research                   | 7:15  | 5:45  | 6:55  | 5:50  | 5:30  | 6:00  | 6:35  | 5:15  | 5:59  | ·        | 2     |
| 🗂️ Archive index              | 1:15  | 1:35  | 1:35  | 1:40  | 1:55  | 1:55  | 2:30  | 2:10  | 2:00  | ·        | 2     |
| 🧾 Grant papers               | 2:00  | 2:30  | 3:00  | 2:40  | 3:30  | 4:00  | 5:00  | 1:35  | 3:48  | ·        | 1     |
| 🛰️ Orbit models               | ·     | ·     | 3:00  | ·     | 1:35  | ·     | ·     | 0:45  | 0:24  | ·        | ·     |
| 🎻 Violin                     | 4:15  | 4:35  | 4:40  | 5:05  | 4:05  | 4:10  | 4:00  | 4:00  | 4:20  | 4        | 1     |
| 🪵 Woodcut and small editions | 6:25  | 7:05  | 7:50  | 7:35  | 7:55  | 8:30  | 6:50  | 8:25  | 7:43  | 2        | 2     |
| 🎭 Puppet theatre             | 1:20  | 1:30  | 1:25  | 1:30  | 1:35  | 1:20  | 1:25  | 1:20  | 1:28  | ·        | 1     |
| 🇯🇵 Japanese                   | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | 5        | ·     |
| 🇬🇪 Georgian                   | 0:30  | 0:30  | 0:25  | 0:30  | 0:30  | 0:30  | 0:30  | 0:30  | 0:30  | 1        | ·     |
| 📐 Math                       | 3:40  | 4:10  | 4:40  | 3:50  | 4:35  | 4:50  | 4:15  | 4:20  | 4:23  | ·        | 2     |
| 👨‍👩‍👧 Family                     | 7:40  | 7:30  | 6:35  | 6:40  | 6:55  | 7:35  | 6:10  | 6:05  | 6:50  | 6        | 1     |
| 🎹 Piano                      | 0:20  | 0:25  | 0:20  | 0:20  | 0:20  | 0:20  | 0:20  | 0:15  | 0:20  | ·        | ·     |
| 🏛️ Latin                      | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | ·     | 1        | ·     |
| 🌿 Herbarium and field notes  | ·     | 0:40  | ·     | ·     | 0:25  | ·     | ·     | ·     | 0:06  | ·        | ·     |
| ✒️ Calligraphy                | 1:00  | ·     | 0:40  | 0:25  | ·     | ·     | 0:30  | ·     | 0:14  | ·        | ·     |
| Sleep                         | 49:50 | 53:25 | 49:45 | 53:05 | 50:20 | 49:25 | 50:25 | 53:05 | 50:49 |          |       |
| Food                          | 8:05  | 8:10  | 8:05  | 8:10  | 8:20  | 8:05  | 8:20  | 7:55  | 8:14  |          |       |
| Cooking                       | 4:25  | 4:25  | 4:15  | 4:30  | 4:25  | 4:30  | 4:25  | 4:20  | 4:28  |          |       |
| Hygiene                       | 4:20  | 4:10  | 4:00  | 4:10  | 4:05  | 4:05  | 4:05  | 4:15  | 4:06  |          |       |
| House                         | 5:15  | 5:05  | 5:05  | 5:25  | 5:05  | 5:20  | 5:10  | 5:20  | 5:15  |          |       |
| Transport                     | 5:00  | 5:05  | 4:55  | 4:45  | 4:35  | 4:50  | 4:45  | 4:25  | 4:44  |          |       |
| Errands                       | 2:20  | 2:25  | 2:15  | 2:20  | 2:15  | 2:15  | 2:15  | 2:15  | 2:16  |          |       |
| Inbox                         | 1:10  | 1:10  | 1:10  | 1:10  | 1:10  | 1:10  | 1:10  | 1:10  | 1:10  |          |       |
| Leaks                         | 4:10  | 4:25  | 4:25  | 4:25  | 4:25  | 4:20  | 4:20  | 4:10  | 4:23  |          |       |
| Not mapped                    | 0:10  | 0:10  | 0:15  | 0:15  | 0:20  | 0:20  | 0:20  | 0:25  | 0:19  |          |       |
| Not tracked                   | 4:55  | 2:25  | 1:25  | 6:55  | 1:10  | 3:35  | 11:10 | 8:45  | 5:43  |          |       |

🧘 Core practice 1:47 and 💪 Calisthenics 0:26 a day, 🥾 Long walks 2:20 a week. Nothing stands out. The goals are those of § Today on a wide window, five days on: March focus with 2, 2, 2 tasks, `repeating` and 1 task; Q1 focus with 2, 2, 1, 1 and 2. One task from earlier (Ask the second author to read section 4, Fri 5), three new ones without a plan, `Hallway shelf 0:25` on no line; no deadline and no milestone in week 10, after it Reservoir loop in one day (Sat 20 March, 0 of 2) and Plates for the spring show (due 24 March).

## Horizons (a stress sample and Demo's notes)

Invented for `Horizons*`. The 22 lines of § Lines, with the hours in it, in the spring of 2027; the starred goals of the quarter are those of § Weekly review.

### The ladder: `Horizons`, `-Thread`, `-1512`, `-1920`, in Russian `-1100-RU`, `-RU`

**Now:** Sunday 2 May 2027. Each note names the next one up as its `parent`.

| Note                                   | Name on the ladder   | EN                                                                   | RU                                                                                                       |
| -------------------------------------- | -------------------- | -------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| `lifetime`                             | A lifetime           | To make things worth repairing, and to know the names of what grows. | Делать вещи, которые стоит чинить, и знать по имени всё, что растёт вокруг дома и за рекой.              |
| `horizon_corridor`, `horizons: [2077]` | 2077 in 50 years     | The seed library is older than any of its keepers.                   | Библиотека семян старше своих хранителей, и в ней всё так же берут горсть, а возвращают две.             |
| `horizon_corridor`, `horizons: [2052]` | 2052 in 25 years     | A workshop open to the street, where anyone may ask how it is done.  | Мастерская с дверью на улицу, где любой может спросить, как это сделано, и остаться до вечера.           |
| `horizon_corridor`, `horizons: [2037]` | 2037 in 10 years     | One table for science, print and music.                              | Один стол для науки, гравюры и музыки, и за ним хватает места тем, кто только начинает.                  |
| `horizon_corridor`, 2027–2030          | 2027–2030 4 years    | From many beginnings to four things other people use.                | От множества начатого — к четырём вещам, которыми пользуются другие, и к одному свободному дню в неделю. |
| `year_artifacts`                       | 2027 this year       | A year of finished things.                                           | Год законченных вещей: меньше начинать, доводить до последнего листа и отдавать людям.                   |
| `quarter_focus`                        | Q2 2027 this quarter | Out of the studio and onto the stage.                                | Из мастерской — в печать и на сцену, и две недели в горах без единого письма.                            |

### The rows

`★` is `priority: true`; `→` names the goal a step serves where the row doesn't show it; `·` is none. Followed: the year's goal `Two small editions, printed and signed` (`-Thread`), the phrase of the quarter (`-1512`), 🎻 (`-RU`).

| Line                          | Why (`essence`)                                     | 2027                                                            | Q2 2027                                                      |
| ----------------------------- | --------------------------------------------------- | --------------------------------------------------------------- | ------------------------------------------------------------ |
| 🧘 Core practice              | The quiet everything else stands on.                | ·                                                               | ·                                                            |
| 💪 Calisthenics               | Strong enough to carry the press upstairs.          | ·                                                               | ·                                                            |
| 🥾 Long walks                 | To know this land on foot.                          | The long ridge walked, hut to hut (in focus)                    | ·                                                            |
| 🤖 AI/ML                      | To see how a machine comes to know.                 | ★ Benchmark kit released · A talk on the odd cases, given twice | ★ Benchmark kit, second release → Benchmark kit released     |
| 🔬 Research                   | To leave one thing better measured than I found it. | ★ Sampling paper published                                      | ★ The revision accepted                                      |
| 🗂️ Archive index              | So that a map can be found again.                   | ★ Map room catalogue online                                     | Index to card 900 · Scan rights from the museum              |
| 🧾 Grant papers               | ·                                                   | ·                                                               | Print grant decided → Two small editions, printed and signed |
| 🛰️ Orbit models               | To know what passes overhead.                       | Passes predicted a week ahead                                   | ★ One model for all spring passes                            |
| 🎻 Violin                     | Always something to play with friends.              | ★ Quartet recital in June                                       | ★ Movement 3 from memory                                     |
| 🪵 Woodcut and small editions | Pictures that can be given away.                    | ★ Two small editions, printed and signed                        | ★ First edition out of the studio                            |
| 🎭 Puppet theatre             | Big stories on a small stage.                       | The Lighthouse performed                                        | First night of The Lighthouse                                |
| 🇯🇵 Japanese                   | To read the woodcut masters in their own words.     | ·                                                               | Three prefaces read (serves none)                            |
| 🇬🇪 Georgian                   | For the songs.                                      | ·                                                               | ·                                                            |
| 📐 Math                       | For the joy of an exact thought.                    | Topology, read to the last exercise                             | ★ Topology, chapters 6 to 8                                  |
| 👨‍👩‍👧 Family                     | The people all of this is with.                     | ·                                                               | ·                                                            |
| 🌱 Огород и библиотека семян  | Чтобы сортам было где жить.                         | Библиотека семян открыта для соседей                            | ·                                                            |
| 🎹 Piano                      | To hear the other voices.                           | ·                                                               | ·                                                            |
| 🏛️ Latin                      | For the names of plants.                            | ·                                                               | ·                                                            |
| 🌿 Herbarium and field notes  | To notice what grows here.                          | ·                                                               | ·                                                            |
| 🐝 Beehives                   | The garden needs them, and so do I.                 | ·                                                               | ·                                                            |
| ✒️ Calligraphy                | A steady hand.                                      | ·                                                               | ·                                                            |
| 🏹 Archery                    | ·                                                   | ·                                                               | ·                                                            |

In Russian, with longer names for everything:

| Линия                         | Ради чего                                               | 2027                                                                                                              | Q2 2027                                                                                                                |
| ----------------------------- | ------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| 🧘 Практика                   | Тишина, на которой стоит всё остальное.                 | ·                                                                                                                 | ·                                                                                                                      |
| 💪 Калистеника                | Чтобы хватало сил поднять пресс на второй этаж.         | ·                                                                                                                 | ·                                                                                                                      |
| 🥾 Долгие прогулки            | Знать эту землю ногами.                                 | Длинный хребет пройден от хижины до хижины (in focus)                                                             | ·                                                                                                                      |
| 🤖 ИИ и ML                    | Увидеть, как машина приходит к знанию.                  | ★ Набор бенчмарков выпущен, и им пользуется хотя бы одна чужая группа · Доклад о странных случаях прочитан дважды | ★ Второй выпуск набора: установка одной командой → Набор бенчмарков выпущен, и им пользуется хотя бы одна чужая группа |
| 🔬 Исследование               | Оставить хоть одну вещь измеренной лучше, чем она была. | ★ Статья о выборках опубликована вместе с данными и кодом                                                         | ★ Правка статьи принята                                                                                                |
| 🗂️ Картотека карт             | Чтобы карту можно было найти снова.                     | ★ Каталог комнаты карт открыт для читателей                                                                       | Картотека до карточки 900 · Права на сканы от музея                                                                    |
| 🧾 Гранты                     | ·                                                       | ·                                                                                                                 | Решение по гранту на второй тираж → Два малых тиража отпечатаны и подписаны                                            |
| 🛰️ Модели орбит               | Знать, что пролетает над головой.                       | Пролёты предсказываются за неделю                                                                                 | ★ Одна модель для всех весенних пролётов                                                                               |
| 🎻 Скрипка                    | Чтобы всегда было что сыграть с друзьями.               | ★ Квартетный концерт в июне                                                                                       | ★ Третья часть наизусть                                                                                                |
| 🪵 Гравюра и малые тиражи     | Картины, которые можно дарить.                          | ★ Два малых тиража отпечатаны и подписаны                                                                         | ★ Первый тираж вышел из мастерской                                                                                     |
| 🎭 Театр кукол                | Большие истории на маленькой сцене.                     | «Маяк» сыгран три вечера подряд                                                                                   | Премьера «Маяка»                                                                                                       |
| 🇯🇵 Японский                   | Читать мастеров гравюры их собственными словами.        | ·                                                                                                                 | Прочитаны три предисловия мастеров (serves none)                                                                       |
| 🇬🇪 Грузинский                 | Ради песен.                                             | ·                                                                                                                 | ·                                                                                                                      |
| 📐 Математика                 | Радость точной мысли.                                   | Топология прочитана до последнего упражнения                                                                      | ★ Топология, главы 6–8                                                                                                 |
| 👨‍👩‍👧 Семья                      | Те, с кем всё это.                                      | ·                                                                                                                 | ·                                                                                                                      |
| 🌱 Огород и библиотека семян  | Чтобы сортам было где жить.                             | Библиотека семян открыта для соседей                                                                              | ·                                                                                                                      |
| 🎹 Фортепиано                 | Слышать остальные голоса.                               | ·                                                                                                                 | ·                                                                                                                      |
| 🏛️ Латынь                     | Ради имён растений.                                     | ·                                                                                                                 | ·                                                                                                                      |
| 🌿 Гербарий и полевые заметки | Замечать, что здесь растёт.                             | ·                                                                                                                 | ·                                                                                                                      |
| 🐝 Ульи                       | Они нужны огороду, и мне тоже.                          | ·                                                                                                                 | ·                                                                                                                      |
| ✒️ Каллиграфия                | Твёрдая рука.                                           | ·                                                                                                                 | ·                                                                                                                      |
| 🏹 Стрельба из лука           | ·                                                       | ·                                                                                                                 | ·                                                                                                                      |

### Three horizons: `Horizons-Three`

**Now:** Wednesday 3 March 2027. `Q1 2027 focus` and `Artifacts 2027` have no phrase; 2037 has the one above. The quarter's goals are the ten of § Today on a wide window. Year: 🤖 ★ Benchmark kit released · 🔬 ★ Sampling paper published · 🗂️ ★ Map room catalogue online · 🎻 ★ Quartet recital in June · 🎭 The Lighthouse performed · The attic cleared, dry and lit, with room for the second press and a table by the window (no line). Served: 🔬 ★ Second revision sent → Sampling paper published · 🗂️ ★ Map room index to card 400 → Map room catalogue online · 🎻 ★ Movement 2 at tempo → Quartet recital in June · 🎭 The Lighthouse, four scenes → The Lighthouse performed. Only 🧘, 🇯🇵, 👨‍👩‍👧, 🎹 and 🐝 have a reason.

`Horizons-Empty`: the same lines, no note of any horizon, and reasons for 🇯🇵, 👨‍👩‍👧 and 🐝.

### For Demo

`DemoVault` lives in the autumn of 2026. It gets the far notes above: the lifetime, and 2037, 2052 and 2077 as notes of one target year each, 11, 26 and 51 years away from there; the corridor's phrase stands on Demo's own `Corridor 2026–2030`, and `Long horizons` keeps its three target years and no phrase (owner, 2026-12-29); `essence` on its year's note, `A year of steady hands.`, and on its quarter's, `Short days, long practice.`; and the reasons of the lines that both worlds have. One line and one far note stay without a phrase, so that the two cases are in Demo and in the golden test. Its artifacts stay as they are.

## A chat, and private mode

Invented for `SettingsAssistant-Chat`, `-Connect`, `-Notes`, `Private-*`, `PrivateMoments`, `PrivateNames` and `SettingsPrivate`. Not Demo's data, but for the last paragraph.

**Six private lines** of the 22 of the stress sample, in the order of its budget note: 🧾 Grant papers `Line 1` · 🛰️ Orbit models `Line 2` · 🎭 Puppet theatre `Line 3` · 🇬🇪 Georgian `Line 4` · 👨‍👩‍👧 Family `Line 5` · 🐝 Beehives `Line 6`.

**Private mode:** `Private-Today*` is Wednesday 3 March 2027 (§ Today on a wide window) at 09:40; `Private-Lines2` the April moment of § Lines, with the hours in it; `Private-Horizons` the quarter Q2 2027 of § Horizons. `PrivateMoments`: the same Wednesday, a meeting 14:00–15:00; a banner at 16:15 for 🎭 Puppet theatre. Names of his own in `SettingsPrivate`: `Applications`, `Evenings`, `Weekends`; in `PrivateNames` also `Reading`, `Languages`, `Outdoors`.

**The chat:** Tuesday 16 February 2027; connected since 12 February; the provider's consent of 5 February (§ Settings with the Assistant). It can read 16 lines, their hours and names; 6 private lines and the text of notes are off. The log: Today, Tuesday 16 February: 14:32 the day, the week (4 lines hidden) · 14:31 hours, eight weeks (6 lines hidden) · 09:06 goals of Q1 2027 (3 lines hidden) · 08:58 the day (hours hidden: private mode was on); Yesterday: 21:12 one line · 21:10 lines (6 lines hidden) · 18:44 nothing (the switch was off); Sunday 14 February: 19:02 the week, goals of Q1 2027 (5 lines hidden).

**Notes a chat may read:** folder `Strategy`, 16 of 19 go: out by `moonshine_ai: false` are `Hearing, first notes` and `Letter to the board`, left out in the sheet is `Birthday list`; in are `2037`, `Corridor 2027–2030`, `March 2027`, `Q1 2027 focus` and 12 more. Folder `Studio, prints`, 41. The note `Quartet`. Together 58 go, 3 stay out.

**For Demo:** two of its lines carry the key, one `private: true`, one a name of its own, so that the mode can be seen and its check (`private-mode.md` § Acceptance) has something to look for.

## Today with the coach (one day at four moments, a Sunday, a month, four days)

Invented for `Coach-*` and `Checkpoints-Today`. Not Demo's data. Times and lengths are proposed by the rule of `coach.md` § The line, the messages come from the round's `rules.py`.

**Wednesday 3 March 2027, week 9:** the day of § Today on a wide window, with its events, tasks and goals.

- **08:45, the morning** (`Coach-Morning`; at 08:47 `Coach-Today-Morning`). Done by then: the morning session, box breathing, the Kana deck. Proposed as the main thing: 🎻 Movement 2, the bars before the coda, 10:10–11:00 (40 in OmniFocus, this project usually ×1.3, so 50; the week's main thing is `Movement 2 at tempo`, 1 of 3 times) · 🛰️ Fit the drag term on January’s passes, 15:10–16:40 (90, last Fri 26) · 🔬 Cover letter for the second revision, 10:10–10:55 (45, flagged). After the main thing: 🧾 Upload the budget annex, 09:00–09:15 (15, due 16:00) · 🔬 Cover letter, 13:10–13:55. Not to forget: 🗂️ Ask the museum for scan rights, planned 14 days ago. From yesterday, without an answer: 🗂️ Index cards 240–280, 17:00–17:30. He agrees on 🎻 and 🔬.
- **10:15** (`Coach-Ladder`): 🎻 not yet, urgent work (🤖 Rerun the two odd cases, done 10:50); a new time, 16:10. His line from the last time: `the turn into the coda, slowly`. The other branches of the board are examples: 🔬 with another reason; 🛰️ on Friday 5 March after Wed 15:10 and Thu 14:30; and, at 12:00, 🎻 whose time went by, because the seminar had moved to 10:00–12:00 at 09:50.
- **13:04, without the coach** (`Checkpoints-Today`): nothing agreed on; Top 3 as flagged, a set time at 13:00 has been, the next is 16:00. Open: 🧾 due 16:00 · two more of the Top 3. 23 open · 8 done · ≈ 8 h est.; 3 h 15 min in calendar · 4 h 20 min planned · ≈ 4 h 26 min free until 22:00.
- **13:22** (`Coach-Today`, `-1100-RU`, `Coach-Line`): 🎻 the main thing 16:10–17:00, was 10:10 · 🔬 13:10–13:55, running · 🧾 15:10–15:25, from a chat, due 16:00. Done besides the anchors: 🎭 Print four copies of scene 4 (12:08) · 🎻 Email the cellist about Friday (12:03) · 🤖 Rerun the two odd cases (10:50) · 🧾 Reply to the grant office · 🇯🇵 Kana deck. Nothing is open that the three don't cover. 23 open · 8 done · ≈ 8 h est.; 3 h 15 min in calendar · 5 h 25 min planned · ≈ 2 h 30 min free until 22:00. The day's messages: 1. 08:45 the morning · 2. 10:15 `Started?` 🎻 · 3. 13:15 `Started?` 🔬 · 4. 13:55 `Done?` 🔬 · 5. 15:25 `Done?` 🧾 · 6. 16:15 `Started?` 🎻 · 7. 17:00 `Done?` 🎻.
- **13:57:** 🔬 done, 47 minutes of 45; next `renumber the references`.
- **16:15** (`Coach-Corner`): 🎻 again, over an invented app, Galley.

**Not to forget, in Settings** (`Coach-Settings`): his own list with `Ask Ilse about the winter tyres` and three more; the notes `March plan` under “Loose ends” (3 open boxes) and `Quartet` under “Before June” (2).

**Sunday 2 May 2027, week 17** (`Coach-Week`, `-Review`): the week of § Weekly review. Its main thing was 🪵 First edition out of the studio, 3 of 3 times. Agreements, planned minutes and what they took: 🪵 Print sheets 21–30 (60, took 85) · 🔬 Answer the editor’s three questions (40, took 45) · 🪵 Print sheets 31–40 (60, took 95) · 🤖 Write up run 41 (45, took 50) · 📐 Chapter 5.D, exercises (50, took 55) · 🛰️ Fit the drag term to April (90, open) · 🌱 Высадить томаты под плёнку (45, took 60) · 🪵 Sew the second signature (60, took 100) · 🗂️ Cards 480 to 520 (30, took 30) · 📐 Chapter 6.B, first read (50, dropped) · 🎻 Movement 3, the first page (30, took 45). So 9 of 11 done, planned 7 h, taken 9 h 25 min. The goals proposed for week 18 are those of the review's third column. Standing still: 🧾 Grant papers, quiet for 46 days, last 17 March.

**March 2027** (`Coach-Month`). _Monday the 15th:_ the five of § Today's March focus: 🔬 Answers and cover letter written, done Thu 11 · 🎻 Movement 2 from memory, last Fri 12 · 🗂️ Cards 240 to 320, last Sat 13 · 🧘 Evening session before ten, last Sun 14 · 👨‍👩‍👧 One weekend out of town, quiet for 14 days, next `Ask about the lake house`. _Wednesday the 31st, 18:00:_ 2 of 5 done (🔬, 👨‍👩‍👧). Hours a week in January, February and March, from the weeks of § Lines' quarter, whose first week is 1–3 January and whose last is 29–31 March, so that the months end with weeks: 🧘 11:45 11:11 11:40 · 💪 2:44 2:54 2:53 · 🎻 4:21 4:20 4:08 · 🔬 6:07 5:59 5:52 · 🤖 23:46 23:12 21:19. Days with the floor: 🧘 12 · 9 · 11 (2 h) · 💪 13 · 12 · 13 (30 min) · 🎻 21 · 19 · 23 (20 min). The month notes' `numbers:`: passes fitted 4 · 7 · 9, resting pulse 58 · 57 · 56. The gate in the note of 2037: `gate: 2027-03 · 12 passes fitted`. Into April: 🎻 Movement 2 from memory · 🗂️ Cards 281 to 320, smaller · 🧘 Evening session before ten.

**Four days** (`Coach-Days`):

- **An ordinary one:** 🛰️ Fit the drag term on January’s passes 09:30 (75, the main thing) · 🧾 Reply to the grant office 14:20 (20). 1. 08:45 the morning · 2. 09:35 `Started?` 🛰️ · 3. 10:45 `Done?` 🛰️ · 4. 14:40 `Done?` 🧾.
- **Eight:** 🪵 Proof of the third block 09:00 (45) · 🛰️ 10:40 (75, the main thing), moved to 15:20 · 🗂️ Index cards 281–320 13:10 (40, begun at 13:15) · 🎭 Call the hall about the lamp 14:20 (15). 1. 08:45 the morning · 2. 09:05 `Started?` 🪵 · 3. 09:45 `Done?` 🪵 · 4. 10:45 `Started?` 🛰️ · 5. 13:15 `Started?` 🗂️ · 6. 14:35 `Done?` 🎭 and `Done?` 🗂️ · 7. 15:25 `Started?` 🛰️ · 8. 16:35 `Done?` 🛰️. At 13:55 `Done?` 🗂️ gives way.
- **The main thing goes by:** 🛰️ 10:40 (75, the main thing) · 🗂️ Index cards 281–320 13:10 (40). At 10:20 an event of 10:30–12:00 comes; a focus session on something else from 12:50 to 14:00. 1. 08:45 the morning · 2. 12:00 `When?` 🛰️ · 3. 14:15 `Started?` 🛰️ and `When?` 🗂️ · 4. 15:25 `Done?` 🛰️ · 5. 15:55 `Started?` 🗂️ · 6. 16:30 `Done?` 🗂️. New times: 🛰️ 14:10, 🗂️ 15:50.
- **Without an answer:** the Wednesday's three things. 1. 08:45 the morning · 2. 10:15 `Started?` 🎻 · 3. 13:15 `Started?` 🔬 · 4. 15:25 `Done?` 🧾; the next morning `Did it happen?`.

## A timer at the desk (two days)

Invented for `Overlay*`, `OverlayStates`, `MenuBarTimer2`, `TimerStates2`, `Today-Running*` and `TimeDay2*`. Not Demo's data. The numbers come from the round's `rules.py`.

**Wednesday 3 March 2027, 13:38:** the day of § Today on a wide window, coach and checkpoints off. This Mac's records: 🤖 Rerun the two odd cases 10:31–10:50 · 📥 Email 12:01–12:09 · 🔬 Cover letter for the second revision, since 13:10, estimate 45 min, `next: answer the second reviewer first`, `then: Renumber the references`; it ends at 13:57 after 47 min without a pause (`OverlayStates` still draws `paused once`; these words win). The ten places of the day's middle part: 1 📥 Email · 2 🔬 Paper reading · 3 🤖 Evaluation · 4 🗂️ Index cards · 5 🎻 Scales · 6 📐 Topology textbook · 7 🇯🇵 Kana deck · 8 🍽️ Lunch · 9 🚌 Train (in the background) · 0 🏠 Laundry; before it 🤖 Evaluation. Typed `car`: Index cards, Car home, 🎭 Carving, the task Index cards 240–280. Reminders: 🧘 Shoulders down, breathe out · 🧺 Water the balcony plants. In `Overlay-Private` places 3 and 8 are 🧾 Annex (`Line 1`) and 🇬🇪 Letters (`Line 4`), and what runs is on 🎭 (`Line 3`). Examples beside the day: the focus on 📐 Chapter 5.C at 15:35 with the deadline of 16:00; 🔬 Paper reading since 10:20 with the Mac asleep 12:41–14:05.

**Thursday 4 March 2027:** to the museum by train, home by car, three hours at the desk.

- **The phone wrote:** 06:38–06:46 🪥 Hygiene · 06:46–07:21 🧘 Morning session · 07:21–07:31 💪 Push session · 07:31–07:49 🍽️ Breakfast · 07:49–07:54 🏠 Dishes · 07:54–10:31 🚌 Train, in the background · 08:09–08:31 🇯🇵 Kana deck · 08:31–08:42 📥 Email · 08:42–09:24 🔬 Paper reading · 09:24–09:33 📺 News · 09:33–09:58 📐 Topology textbook · 09:58–10:12 🎻 Sight-reading · 10:31–10:40 🍽️ Coffee · 10:40–11:34 🗂️ Map room · 11:34–11:41 📥 Email · 11:41–12:06 🗂️ Scan rights · 12:06–12:38 🍽️ Lunch · 12:38–12:49 🥾 Harbour wall · 12:49–13:29 🗂️ Index cards · 13:29–14:22 🚌 Car home · 14:22–15:57 🍽️ Tea · 15:57–16:06 🏠 Laundry · 16:47–17:01 🎻 Scales · 17:01–17:09 💪 Stretching · 17:16–17:35 🛒 Groceries · 17:35–18:08 🍳 Cooking · 18:08–18:31 🍽️ Supper · 18:31–18:39 🏠 Dishes · 18:39–19:12 👨‍👩‍👧 Board game · 19:12–19:24 👨‍👩‍👧 Bedtime story · 19:24–19:58 🎭 Cutting the gulls · 19:58–20:07 🇬🇪 Letters · 20:07–20:23 🇬🇪 Reader, story 4 · 20:23–20:29 📥 Email · 20:29–20:51 🌱 Seed list · 20:51–20:57 🪥 Hygiene · 20:57–21:28 🧘 Evening session.
- **This Mac wrote:** 14:33–15:19 🔬 Second revision (Answer reviewer two) · 15:19–15:27 📥 Email · 15:27–15:49 🤖 Evaluation (Write down the seeds) · 16:06–17:20 🎻 Movement 3.
- **Counts:** 40 records, the background among them. Left open: 15:49–15:57 (🍽️ Tea) · 17:09–17:16 (🎻 Movement 3).
- **The phone alone,** as Time's Day has it before there is a timer here: work 2 h 41 min, everything else 11 h 21 min, not tracked 48 min (16:06–16:47 and 17:09–17:16), by the clock 14 h 2 min, in parallel 2 h 3 min.
- **Sums** from 06:38 to 21:28: work (🔬 🤖 🗂️ 🧾) 3 h 49 min · everything else 10 h 46 min · not tracked 15 min; by the clock 14 h 35 min, tracked 16 h 38 min, in parallel 2 h 3 min. By line: 🚌 3 h 30 min · 🗂️ 1 h 59 min · 🍽️ 1 h 33 min · 🔬 1 h 28 min · 🎻 1 h 9 min · 🧘 1 h 6 min · 👨‍👩‍👧 45 min · 🎭 34 min · 🍳 33 min · 📥 32 min · 📐 25 min · 🇬🇪 25 min · 🏠 22 min · 🇯🇵 22 min · 🤖 22 min · 🌱 22 min · 🛒 19 min · 💪 18 min · 🪥 14 min · 🥾 11 min · 📺 9 min.
- **Planned:** 08:05–10:20 Train to the museum · 10:45–11:30 Map room, with the keeper · 14:30 Answer reviewer two, 50 min · 16:00 Movement 3, bars 40–72, 50 min · 19:15 Bedtime story, 20 min · 19:45 Cutting the gulls, 30 min · 21:00 Evening session, 40 min. 🎻's floor of 20 min a day was reached at 16:12.

## A second person (first steps)

Invented for `Setup-*` and `SetupStates*`. Not Demo's data, and nobody's. Runs a bike workshop, rows, surveys footpaths for a parish map, learns Finnish, weaves; an old canoe waits for spring. No notes before the sitting; the phone logs hours. The numbers come from the round's `rules.py`. In Russian artboards the names are Russian: Гребля, Веломастерская, Карта троп, Финский, Ткачество, Старое каноэ.

- **Saturday 10 April 2027, 10:20,** the sitting; **Tuesday 13 April, 09:20** (week 15), three days on.
- **In the task app:** 96 open tasks. Twelve names, each with what was done in weeks 7 to 14: Workshop (folder, 4 projects, 21 open, done 6-5-7-4-6-8-5-6) · Errands (project, 6 open, done 4-3-5-2-4-3-3-4) · Home (folder, 3 projects, 11 open, done 3-2-4-3-2-3-4-2) · Finnish course (project, 5 open, done 2-3-2-3-3-2-3-3) · Maps (folder, 3 projects, 9 open, done 2-1-3-2-0-2-3-1) · Rowing club (folder, 2 projects, 4 open, done 1-2-1-1-2-0-1-2) · Weaving (folder, 2 projects, 5 open, done 0-1-1-0-2-1-0-1) · Spring trip (project, 7 open, done 0-0-0-0-1-1-2-1) · Gifts (project, 3 open, done 1-0-0-1-0-0-0-1) · Canoe (project, 8 open, done 1-0-0-0-0-0-0-0) · Cellar (project, 4 open, done 0-0-0-0-0-0-0-0) · Someday (folder, 2 projects, 13 open, done 0-0-0-0-0-0-0-0).
- **Six lines:** 🚣 Rowing, foundation, “half an hour a day” = 3 h 30 min, from the folder Rowing club · 🚲 Bike workshop, active, “5 × 7 h” = 35 h, from the folder Workshop · 🗺️ Footpath maps, active, “4 h” = 4 h, from the folder Maps · 🇫🇮 Finnish, active, “3 × 45 min” = 2 h 15 min, from the project Finnish course · 🧶 Weaving, maintenance, “2 h” = 2 h, from the folder Weaving · 🛶 Old canoe, paused, from the project Canoe. Sleep 8 h a night.
- **A week:** sleep 56 h, lines 46 h 45 min, left 65 h 15 min. **A day:** 8 h, 6 h 41 min, 9 h 19 min.
- **Saturday's twelve tasks,** in the task app's order: 🚲 Order spokes, two sizes, 10 min · Fix the shed door, 30 min · 🗺️ Draw the stile at Mill Lane, 30 min · 🇫🇮 Flashcards, places · Buy light bulbs, 5 min · 🚣 Row to the weir and back, 14:00 · 🚲 Call back about the green tandem, 5 min · 🧶 Thread the second heddle, 45 min · Wrap the gift for Sunday, 10 min · 🗺️ Answer the parish clerk, 10 min · 🇫🇮 Chapter 7, exercise 3, 20 min · Pay the water bill, 5 min.
- **The phone's log,** 1 February to 11 April (W5–W14), forty names, hours a week: Sleep 54:50 · Nap 0:40 · Breakfast 2:20 · Lunch 3:00 · Dinner 4:05 · Coffee 1:00 · Cooking 5:00 · Baking 0:30 · Shower 1:35 · Getting dressed 1:00 · Cleaning 2:00 · Laundry 1:10 · Dishes 1:30 · Commute 2:55 · Train 1:00 · Bus 0:35 · Groceries 1:25 · Pharmacy 0:10 · Mail 1:10 · Rowing 2:30 · Repairs 10:20 · Wheels 4:00 · Stock 1:30 · Paperwork 1:15 · Maps 2:00 · Mill Lane survey 1:35 · Parish sheet 0:45 · Finnish 1:25 · Finnish radio 0:50 · Weaving 1:40 · Canoe 0:15 · Shop floor 13:00 · Customers 1:50 · Phone 2:10 · News 1:35 · Flashcards 0:45 · Erg 0:40 · Stretching 0:35 · Committee 0:30 · Warping 0:25. Clear by their words are 31; asked about Shop floor, Phone, Customers, News, Flashcards, Erg, Stretching, Committee, Warping, in this order. Answered: Shop floor → 🚲 · Customers → 🚲 · Flashcards → 🇫🇮 · Erg → 🚣 · Stretching → 🚣 · Committee → 🗺️ · Warping → 🧶 · Phone, News → Leaks.
- **What came back,** in the folder Planning: `Lines.md`, `2027.md`, `Q2 2027.md.txt`, with a colon in `essence: A year for the hands: fewer screens, more wood.`, `budget_h_week: 2,25` on 🇫🇮 and `folders: ["Rowing Club"]` on 🚣. Goals of the year: The parish sheet is printed (🗺️) · The canoe is on the water (🛶); of the quarter: Mill Lane is surveyed (🗺️).
- **The first window** uses Demo's people: eight tasks of 🎻, 🔬, 💪 and Life ops, and the average week of § Lines, with the hours in it.
- **The example in the text for the chat** is a third person's: 🧗 Climbing, 🥐 The bakery, 📮 Stamps.
