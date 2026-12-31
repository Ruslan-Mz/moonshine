---
title: Quarterly review
status: draft-3 (2026-12-13; hours added by the design round, the owner's R1 decisions taken in)
date: 2026-10-01
slice: R1 — three PRs, R1a to R1c (owner, 2026-12-13), scheduled to land before the Q4 review (by 2026-12-28); read-only
artboards: [mockups/QuarterReview.dc.html, mockups/QuarterReview-Dark.dc.html]
related: ["[[week]]", "[[year-review]]"]
---

# Quarterly review (draft-3)

The owner's end-of-quarter ritual: look back at the quarter's artifacts and lines, then set up the next quarter. **Read-only.** The app shows facts and questions. Decisions are written in the quarter note in Obsidian (MoonShine writes to the vault from the Write phase, ADR-0015).

Opened from (owner, 2026-12-13): the View menu's `Review` ⌘7 (R1a; renamed with the weekly review, since the key keeps the mode shown last and that may be any of three; on the review it goes back to the default period of the mode shown: the week, the quarter or the year); a second footer link `Open quarter review` on the Quarter focus card (next to phase 1's `Open quarter note`, `components.md`; since `today-wide.md` the link `Review` in the header of Quarter focus on Today), which opens the default quarter as ⌘7 does (owner, 2026-12-14, R1b decisions 3), and a link `Open Q3 2026 review` at the top of the Today rail, above the day's timeline, during the first 14 days **and the last 21 days** of a quarter (R1b): the previous quarter in the first 14, the current one in the last 21, never a quarter before the first one the store can speak of. The link alone keeps the rail from its "Nothing on the rail today" line. ⌘K waits for the palette, which does not exist yet. A sidebar row `Review`, last after Time, from U-13 (owner, 2026-12-26; `weekly-review.md` § The place).

Built in three PRs (owner, 2026-12-13): **R1a** the toolbar and section 1; **R1b** section 3, the questions, the inspector and the Today links; **R1c** section 2.

## Reviewed quarter

A stepper `‹ ›` in the toolbar with the title `Q3 2026 review` (⌘← / ⌘→ step quarters, same as Month) picks the **reviewed quarter**, from the first quarter the store can speak of (the earliest quarter note, or the quarter of the store's `knownSince`, whichever is earlier) to the current one. Default (owner, 2026-12-26, U-13): the previous quarter in the first 14 days of a quarter, otherwise the current one, since the review is also a view of where the quarter goes, not only of its end: on 2026-10-14 → Q3 2026; on 2026-10-15, in the quarter's middle and on 2026-12-28 → Q4 2026, set-up for Q1 2027. This replaces "the current quarter if it ends within 21 days, otherwise the previous one" (owner, 2026-12-13); the 21 days stay for Today's link (Opened from, above), which still offers nothing in the quarter's middle. Everything derives from the reviewed quarter: the quarter note looked back on, the next quarter's note for the setup, and the statistics range (its ISO weeks; edge weeks that cross the quarter boundary are drawn partial). The text below uses Q3 2026 as the example.

## Under way and in review (U-16)

A running quarter is **under way** until its last 21 days (`ReviewPeriod.reviewWindowDays`), and **in review** from then on and once it has ended: Q1 2027 is under way to 10 March and in review from 11 March, the day Today's link starts offering it. The rule is Core's (`ReviewPeriod.isUnderWay`, `reviewFrom`), one function of the quarter and today, and holds however the quarter was reached (⌘7, the stepper, the sidebar). In review the page is as below. Under way it says where the quarter goes and asks for nothing (architect's brief of 2026-12-29, for the owner's six phrases of PR #134):

1. An artifact that is not done, carried or dropped reads `in focus` · `в фокусе`, the Year review's word and glyph (`smallcircle.filled.circle`), in secondary; its evidence stays. This replaces Q10 (owner, 2026-12-13), given when the page opened on a running quarter only at its end.
2. Section 1's heading is `Q1 focus — so far` · `Фокус Q1 — пока`.
3. `no activity in Q1` is `no activity in Q1 so far` · `в Q1 пока нет активности`.
4. Section 3 and the questions are not shown. In their place, one quiet line in secondary: `Q2 setup and the questions come on 11 March` · `Настройка Q2 и вопросы появятся 11 марта`, the day being `reviewFrom`. The toolbar's `Open Q2 focus` stays.

The Year review does not change: it has `in focus` already.

## Layout (artboard drawn at full scroll height, 1440 × 1900)

Toolbar: the mode switch `Week | Quarter | Year` (Week: `weekly-review.md`, ⇧⌘R; Year mode: `year-review.md`; shown since R1-Ya, 2026-12-14; View menu `Quarter` ⌃⌘1 and `Year` ⌃⌘2, ⌘7 keeping the mode last shown, owner, PR #102 round 1; since U-8 they open the review in that mode from any screen, owner, 2026-12-22, `year-review.md`); the stepper `‹ ›`, the title `Q3 2026 review`, subtitle `July – September · 14 ISO weeks · read-only — decisions go into the quarter note` (the weeks computed: 14 for Q3 2026 and for Q4 2026, which runs W40–W53), button `Open Q4 2026 focus` (the next quarter note's title; absent without one).

1. **Q3 focus — what happened.** One row per artifact in the reviewed quarter note, in source order: status glyph · line emoji · artifact, with `↳ <year artifact>` under it when its `serves` names one · outcome · evidence · `Open in Obsidian`.
   - Outcomes: `done` (check), `carried to Q4` (arrow; `carried to Q1 2027` across a year), `dropped on purpose` (minus), `to decide` (dashed circle). Neutral colours only. `to decide` is in primary text, semibold, so it stands out without colour. An unfinished artifact reads `to decide` once its quarter is in review, and `in focus` while it is under way (U-16, § Under way and in review, replacing Q10 of 2026-12-13).
   - Evidence is one plain fact, as built in R1a: `done 18 Sep` (from `done`); for a carry, looked up in the note of the `carried_to` period: `continues as “<title>”` (same id, another title), `in the Q4 note` (same id and title), `not in the Q4 note yet`, `no Q1 2027 note yet`; for `to decide`, the first line's last activity on or before the quarter's last day (or today while it runs), completions and logged days inside the days the app reads: `last activity 21 Sep`, `line quiet since 2 Sep`, or `line paused on purpose` (now: the store does not know since when); none for `dropped on purpose`, a `done` without a day or an artifact with no line. The draft-2 artboard's richer texts (`learned by 18 Sep`, `exam date not booked`) were hand-written.
   - Empty: `No quarter note for Q3 2026`; `The vault was not read — the status bar says why` when the vault was not read for the workspace shown; `The quarter note lists no artifacts`.
2. **Lines over the quarter.** Rows grouped under tier headers (Foundation · Active this season · Maintenance · Not in focus — on purpose). Columns (widths in pt): Line 148 · quarter sparkline 184 (one rhythm/progress pair per ISO week that intersects the quarter, 4 pt bars 1 pt apart, 4 pt between weeks so 14 fit; boundary weeks on Lines' dashed backdrop; a week before the Monday of the store's first known week, or after today, draws no bars over a dotted baseline; VoiceOver `Q3 weeks`) · `Sessions · avg / week` 120 · Tasks done 64 · **Hours** 80 · **Avg / week** 72 (R1c: the year review's measured widths for the same words, `year-review.md`) · **Budget** 108. No disclosure column: My take is cut (owner, 2026-12-13). For a quarter other than the default one the rows are today's lines, under `as the budget note says now` (owner, 2026-12-17, R1c). One fact per row moves to a sub-line under it, starting under the sparkline; a row without a fact has none (R1c), the first that applies:
   - `paused on purpose · last activity 2 Sep`, or `paused on purpose` with none;
   - with no completion and no logged day on or before the quarter's end (or today): `no activity in Q3`, said of the quarter, never of today, so a line first active on 1 Oct reads it in Q3's review (owner, 2026-12-17, PR #105 round 1); no fact when no day of the quarter is known, that is when the Monday of the store's first known week falls after the quarter's last day, and `no activity in Q3` otherwise, a partly known quarter included: its unknown weeks already draw the dotted baseline (owner, 2026-12-17, PR #105 round 2);
   - `quiet since 2 Sep`, as Lines' quiet (active lines that are not foundation, 14 days);
   - `fewer sessions in W35–W36, back to usual since W37`, or `fewer sessions since W38` when no week came back (owner, 2026-12-17, R1c decision 3; "dip" stays My take's word): see § Data.
   - The bars, Sessions and Tasks done count only the days inside the quarter, so a completion on 1 Oct counts for Q4 and never in Q3's W40.
   - **Hours** = the line's hours from the hours ledger (as Time) in the quarter (1 Jul–30 Sep), in words as Time's totals (`21 h 40 min`; owner, 2026-12-13); `—` when none inside days with data; `no data` when the quarter has no day with data, never `0`; `not read` when the whole quarter lies before the days the app reads (R1c, as the year review). **Avg / week** = Hours ÷ (data days ÷ 7): data days are the quarter's days from the later of its first day, the first day with any shown hours and the first day the app reads, to the earlier of its last day and today (owner, 2026-12-13, Q6; the first day with any shown hours, workbook or MoonShine's own, since R1-Y O7, owner 2026-12-14, which is the workbook's first day while only the workbook writes). R1c computes it with `PeriodHours.perWeek(_:in:)`, as the Year review's `Q3` column does, so the two are equal by construction (R1-Yb, PR #104 round 1). Question (e) still counts no hours over the workbook's days (`PeriodReview.swift`), a separate rule. For a whole quarter that is 92 days = 13.1 weeks, the `Q3` average in the Year review. On Demo's 1 Oct, Q4 has one data day, so its Avg / week is seven times that day; Demo's Q3 has hours on all its 92 days since R1-Yd brought the workbook from May (`demo-data.md` § Year review). **Sessions' avg / week** divides by its own known days instead (owner, 2026-12-17, R1c decision 2, amending Q6 for sessions only): the quarter's days from the Monday of the store's first known week to the earlier of its last day and today, independent of the workbook; with no such day the cell shows the count alone.
   - **Budget** shows only the owner's numbers from the budget note, as Time writes them: `6 h / week`, `floor 3 h/day`, Math `4 h / week` over `floor 20 min/day`. Empty for a line without a budget.
   - Nothing joins Hours and Budget: no word, colour, bar or percentage, and no "floor met" check. Sessions, Tasks done and the facts stay as they were.
3. **Q4 setup.**
   - Left: chips by tier for the next quarter (Foundation with floor, Active this season, Maintenance, Not in focus). When the Active tier holds more lines than the budget note's `active_lines.max`, a neutral fact row: `7 active lines — the plan says 3–5. Move 2 to maintenance or not in focus?`, the number being the active lines above the plan's max (owner, 2026-12-14, PR #103 round 1: with 9 lines, `Move 4 …`).
   - Right: the Q4 focus artifacts (from the next quarter note), then **Questions for this review**, each with a link to where it is answered (owner, 2026-12-13, Q5; the letters (a)–(f) below are the order they are asked in; `Q1` stands for the next quarter's label, `Q1 2027` across a year): (a) each `to decide` artifact → `<title> — carry, reshape or drop?` → the reviewed note; (b) the Active tier above `max` → the budget note; (c) each priority artifact of the **next quarter's year** note neither done nor dropped (owner, 2026-12-14, R1b decisions 2: as the Quarter focus card leaves dropped ones out) that no next-quarter artifact serves → `<title> — what must happen in Q1?` → that year note (no rows without it: on 28 Dec the next quarter is Q1 2027, so 2027's note); (d) `Weekly budgets for Q1 — still right?` → the budget note, when known; (e) a line with a budget, not paused on purpose, and no hours in the reviewed quarter → `🇯🇵 Japanese — budget 1 h / week, no hours in Q3` (Demo since R1-Yd's workbook from May; Italian has hours in Q3) → the budget note, asked only when the workbook's first day and the first day the app reads lie on or before the quarter's first day (owner, 2026-12-14, R1b decisions 1 (b)), so a workbook that starts mid-quarter asks nothing, and not while the stored hours can't be read, as in the year review (owner, 2026-12-17, PR #106 round 1); (f) on that row, the line's first available next action in source order (the owner's rule of 2026-10-24, as Today's quiet-line card) as a second link, to OmniFocus. With no budget note found, (b) and (e) are shown without a link, and the budgets question is not asked (PR #103 round 1). With no question: `No questions for this review`. The note-problem questions of `copy.md` stay with R1-Y.
   - With the vault not read, section 3 and the inspector say so, as section 1; with no next note: `No Q4 note yet`. For a quarter other than the default one the chips are today's lines, under `as the budget note says now`.

Right inspector 340, shown by default and hidden with ⌃⌘I as Time's (R1b): what MoonShine read from the reviewed quarter note, read-only (title, period, status, each artifact with its status, `done`, `carried_to`, `serves`, as written; a `status` the note leaves out shows as the reader stores it, `planned`, PR #103 round 1), "Open in Obsidian". **Deviation (owner, 2026-12-13, Q2):** no frontmatter text and no body; the vault contract reads bodies only for links and tags, never for values.

## Data and contract

- Previous and next quarter notes: `scale: quarter`, `quarter: YYYY-Qn`, `artifacts:` list (see README "Contract changes").
- **Artifact outcome (resolved).** Artifacts are **list items** in the quarter note's `artifacts:` frontmatter (vault contract §artifacts), not separate notes, so the outcome lives on the list item, reusing the existing `status` field plus two optional keys:

  ```yaml
  artifacts:
    - id: q3-recital-programme
      title: Recital programme chosen
      line: violin
      status: done # planned | in_progress | done | dropped (unchanged contract)
      done: 2026-09-18 # optional, date the artifact was finished
      carried_to: 2026-Q4 # optional, set during the review
  ```

  Outcome shown: `status: done` → **done**; `carried_to` present → **carried to Q4**; `status: dropped` → **dropped on purpose**; anything else → **to decide**, or **in focus** while the quarter is under way (U-16). No new enum in the vault; the owner sets `carried_to` / `status` in Obsidian during the review. A linked completed project never overrides what the note says (the note is the truth, ADR-0004).

- **`serves: <year artifact id>`** on a quarter item (owner, 2026-12-13; vault contract v0.8 § Review keys) names the year artifact it serves, in the year note of the same year; the row shows it by title. One that names nothing is a problem on the link (`unresolvedArtifactLink`), and the item is still read. A bad `done`, `carried_to` or `serves` skips its item, as every other bad value (Q3 (b)).
- **Which note** (one rule for every lookup; owner, 2026-12-14, PR #98 round 1): among the notes of the period's type (`quarter_focus`, `year_artifacts`) whose period has the period's scale and holds it, the first by path that holds any artifact, else the first by path. A sync conflict copy that the reader read holds the artifacts and is shown; a stored copy rejected on a later import holds none (the importer gave them to the note it read), so the note that has them is shown.

- **"The plan says 3–5"** is data, not a constant: budget note frontmatter `active_lines: {min: 3, max: 5}` (owner's rule from the strategy notes). Absent → the row is not shown.
- **Week buckets are derived from the quarter's date range**: every ISO week that intersects it (Q3 2026 = 1 Jul–30 Sep = W27–W40, 14 buckets). A boundary week shared with the next or previous quarter counts only its days inside the quarter and is drawn partial. The mockups still draw 13 weeks; the spec wins.
- **Hours** come from the hours ledger over the quarter's calendar days, as Time § Week (X5) reads it: the workbook items mapped to the line, from 2027 aTimeLogger's activities, typed entries and MoonShine's own (timer, Health, calendar), native over the workbook on a day both hold (ADR-0016; U-9). Budgets from the budget note, in Time's words.
- Line facts come from the Stats service over those weeks. **Fewer sessions** (draft-2's "dip", R1c): two or more consecutive weeks whose sessions are below 50 % of the line's median, counting only whole weeks inside the quarter, on or after the Monday of the store's first known week and ended before today; any other week breaks a run and never counts as back. Sessions only (owner, 2026-12-17, R1c decision 1), so a line with only one-off tasks has none; a median of 0 has none; with two runs the latest is shown.

## Tone

No scores, percentages, grades or streaks. "to decide", never "failed" or "missed". The "too many active lines" row is a question, not a warning.

## SwiftUI

`ScrollView` with three `GroupBox`-like cards + `.inspector`. Focus rows and lines: `Grid` (or `Table` for lines). Sparklines: `QuarterSparkline` (R1c), shapes as Lines' `Sparkline`, with one pair per quarter week (13 or 14) and the unknown and future weeks above. Chips: `FlowLayout` (custom `Layout`).

## Acceptance

- [ ] Every number is traceable to the store (sessions, tasks), the hours ledger (the workbook, aTimeLogger, typed entries, MoonShine) or a note (artifacts, tiers, budgets).
- [x] Hours and Budget are never joined (no word, colour, bar, percentage) (R1c: separate columns, `QuarterLinesSection`).
- [ ] A line's Avg / week equals its Q3 average in the Year review (the Year review's Q3 column is R1-Yb's).
- [ ] No amber anywhere on this screen (no real due dates shown here).
- [ ] Works with no previous quarter note: section 1 shows "No quarter note for Q3 2026", the rest still renders; with the vault not read it says so instead.
- [ ] Checked in Russian.
- [x] With `active_lines` absent, no "too many active lines" row appears (R1b, `PeriodReviewSetupTests`).

## My take (draft-4) — cut

Artboards: `QuarterReview-Take`, `QuarterReview-Take-Dark` (1440 × 2180, with the hours columns).

**Cut (owner, 2026-12-13).** R1 reserves no place for the take strip and has no code for takes; My take was cut from phase 2 on 2026-11-01. The plan of 2026-10-10 (a reserved place, filled by a follow-up after My take) is withdrawn. The section stays as the design of a possible later slice.

### Layout

- **Lines over the quarter**: each line's sparkline gets a strip of `TakeMark`s (8 pt, Leap 10 pt) under its weeks, one slot per ISO week of the quarter. Row height 46 (was 36). The legend gains `My take — set by you` and `dashed = draft`. A line with takes has a disclosure chevron at the end of the row; opened, its takes are listed below in week order: `W35 · Rise — Allemande bars 1–8 from memory`, `W36 · Leap — Vibrato finally works`, `W38 · Rise`, `W39 · Steady`. Drawn opened: 🎻 Violin.
- **Focus outcomes** ("Q3 focus — what happened"): under an artifact's title, the Leaps of its line in the quarter as supporting notes — `✦ W36 · my take: Leap — “Vibrato finally works”`. A draft Leap is shown with the dashed mark and `(draft)`. Other directions are not listed here.
- No column counts takes; no line is ranked by them.

### Data

Takes and drafts of every line for the quarter's ISO weeks. Artifact → line from the quarter note (`artifacts[].line`).

### Behaviour

Read-only, like the rest of the review: marks and notes are shown, not edited (the take history in Line detail is the place to change them). The chevron state is view state.

### SwiftUI

Same sparkline + mark strip as Lines, with 13 or 14 slots. Opened notes: a `DisclosureGroup` row content.

### Acceptance (follow-up after My take)

- [ ] 🤖 AI/ML shows one spark (W37), one ▶ (W39) and a dashed ▷ (W40 draft) in an otherwise blank strip; the spark is found at a glance.
- [ ] 📐 Math shows a dashed spark in W38, and the artifact "Linear algebra, chapters 1–2" lists it as `(draft)`.
- [ ] No counts, sums or averages of takes; no amber.
