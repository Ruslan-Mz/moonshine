---
title: Year review
status: draft-1
date: 2026-12-13
slice: R1 follow-up — the Year mode of the review screen; built right after this round; read-only
artboards:
  [
    mockups/YearReview.dc.html,
    mockups/YearReview-Dark.dc.html,
    mockups/YearReview-Note.dc.html,
    mockups/YearReview-Note-Dark.dc.html,
    mockups/YearReview-RU.dc.html,
    mockups/YearReview-RU-Dark.dc.html,
  ]
related: ["[[quarterly-review]]", "[[time]]"]
---

# Year review (draft-1)

The year-end ritual, as the second mode of the review screen: what became of the year's artifacts, where the hours went line by line, and what the next year's notes say. **Read-only**, like the quarterly review: the app shows facts and questions; decisions are written in the year note in Obsidian.

Every name and number on the artboards is invented (the Demo's lines from `demo-data.md` § Year review). The review day drawn is **Sun 27 Dec 2026** (end of W52).

## Mode and period

- Toolbar: a segmented switch `Week | Quarter | Year` (Week since 2026-12-25: `weekly-review.md`; the same control on the quarterly review; View menu `Quarter` ⌃⌘1 and `Year` ⌃⌘2, the pair Time's modes take when Day or Routine arrives; ⌘7 keeps the mode last shown; owner, 2026-12-14, PR #102 round 1. They open the review in that mode from any screen, and from Settings bring the main window forward first; on the review they switch modes. This replaces "enabled only on the review" of 2026-12-14: owner, 2026-12-22, U-8. Where a view has modes, the pair switches that view's first and second mode, and on every other screen it opens the review. On the review the pair stays on Quarter and Year although Week stands before them (2026-12-25): Week has ⇧⌘R, which opens it from any screen, and nothing the owner has learned moves; until Time's `Day | Week` exists (TM5), it opens the review from Time too; ⌘7 always opens the review. With no main window open, it opens one on the review: owner, 2026-12-22, PR #116 round 1), then a stepper `‹ 2026 ›`. ⌘← / ⌘→ step years in Year mode (quarters in Quarter mode). The mode is view state, remembered per window.
- Default year: the **current year in December, the previous year in January**; February–November → the current year.
- Title `2026 review`; subtitle `2026 · 53 ISO weeks · read-only — decisions go into the year note`. The week count is computed (2026 has 53 ISO weeks: Mon 28 Dec 2026 is W53; 2027 has 52). Button `Open Год_2027` (the next year note; absent → the button is not shown).

## Layout (artboard drawn at full scroll height, 1440 × 1960)

Sidebar as on every screen, main column, inspector 340.

### 1. 2026 artifacts — what happened

Caption `5 year artifacts from Год_2026 · status as written in the note · under each, the quarter steps that serve it`.

- One row per artifact in the year note (`type: year_artifacts`, `year: 2026`): status glyph · line emoji · title · `id` (monospaced, tertiary) · status word **as written** (`planned` · `in progress` · `done` · `dropped on purpose`) · `Open in Obsidian`.
- Under it, indented, its **quarter steps**: quarter artifacts whose `serves:` names this artifact's `id`, from the four quarter notes of the year. Each step: quarter · glyph · title · outcome.
- Outcomes, as on the quarterly review: `done` (`status: done`) · `carried` (`carried_to` set; drawn **once**, as `Q3 → Q4`, not once per quarter) · `dropped on purpose` (`status: dropped`) · `to decide` (anything else, in a quarter that has ended). A step in the **current** quarter that is not done reads `in focus` (dot glyph), not `to decide` — it has not ended yet (owner, 2026-12-13). The two modes differ only once the running quarter is in review, its last 21 days (owner, 2026-12-13, Q10, narrowed by U-16): there Quarter mode reads `to decide`, since that review exists to decide, so on 27–31 Dec the same Q4 artifact reads `to decide` in Quarter mode and `in focus` in Year mode. While the quarter is under way, both read `in focus` (`quarterly-review.md` § Under way and in review).
- An artifact with no step: one tertiary line `no quarter step`.
- `to decide` is in primary text and semibold; everything else is secondary. No colour carries meaning.

Drawn: 🤖 Eval toolkit v1 published (Q3 Harness skeleton done; Q4 Eval toolkit v1 published in focus) · 🎻 Spring recital programme (Q3 → Q4 Recital programme chosen, carried) · 🔬 Practice-drift paper (Q4 draft, in focus; the artboard's `to decide` is stale, PR #98 round 1) · 💪 10 strict pull-ups (`no quarter step`) · 📐 Linear algebra ch. 1–8 (Q4 ch. 5–8 done).

### 2. Lines over the year

Caption `hours from the workbook · from 4 May · December so far, to Sun 27 Dec`; from U-9 it names the sources the shown figures hold (`hours from the workbook and aTimeLogger`, § Decisions while building, U-9). A `Grid` table like Time § Week (X5):

| Column                  | Width | Content                                                                                                        |
| ----------------------- | ----- | -------------------------------------------------------------------------------------------------------------- |
| Line                    | 104   | emoji + name; pinned when the table scrolls sideways                                                           |
| Jan–Apr                 | 44    | one band over all rows, `no data` (months before the hours start; never `0`, never empty cells)                |
| May … Dec               | 46 ×8 | `h:mm`, tabular, right-aligned, empty when zero; December on the `track` fill with `so far` under its header   |
| Year                    | 56    | sum of the months, semibold                                                                                    |
| Budget                  | 92    | only the owner's numbers from the budget note (`6 h / week`, `floor 3 h/day`; Math on two lines)               |
| Avg / week · from 4 May | 58    | Year ÷ the weeks with data (238 days = 34 weeks)                                                               |
| Avg / week · Q3         | 46    | the last full quarter's hours ÷ its weeks (1 Jul–30 Sep, 92 days = 13.1 weeks); equals Avg / week on Q3 review |

- Rows: tiers from the budget note (Foundation · Active this season · Maintenance · `Not in focus — on purpose` only for paused lines with hours in the year), then **Life ops** (only categories with hours: Sleep · Food · Cooking · Hygiene · House · Transport · Inbox), then **Not mapped**, then three totals: `Lines` · `Life ops` · `Tracked`.
- Paused rows in `paused` text with the emoji at 50 %.
- The two averages are facts **beside** Budget, never compared with it: no word, colour, bar, percentage or icon joins a number to the budget. No "on track", no 2027 budget suggestions.
- Footnote: `Avg / week = the hours ÷ the weeks with data (since 4 May: 34; Q3: 92 days = 13.1). Cells are h:mm; empty means no hours.`
- Keyboard: ↑↓←→ move the selected cell (as Time § Week); the selection is drawn as the accent outline on `selBg`.

### 3. 2027 setup

Caption `what next year is about · decided in Год_2027`. Two columns:

- **Left** — `Lines by tier · budget note`: chips by tier (Foundation with its floor, Active this season, Maintenance, Not in focus — dimmed).
- **Right** — `2027 artifacts · 4 · from Год_2027`: the next year note's artifacts (emoji + title). No year note → `No 2027 year note yet`, and the toolbar button is not shown.
- **Questions for this review**, each with a link to where it is answered:
  1. every year artifact **not done and not carried** to next year (same `id` in `Год_2027` or `carried_to: 2027`): `<title> — <status>, not carried to 2027: carry, reshape or drop?` → `Open Год_2026`;
  2. every line **with a budget and no hours in Q4**: `🇮🇹 Italian — budget 2 h / week, no hours in Q4` → `Open budget note`;
  3. active lines against `active_lines` in the budget note: `7 active lines — the plan says 3–5` → `Open budget note` (absent `active_lines` → no row);
  4. the new notes' problems, one row each, linked to the note where it is fixed: a `serves` naming no year artifact (`Квартал_2027-Q1: serves a27-recital names no year artifact` → `Open Квартал_2027-Q1`), a duplicate id (`Год_2027: the id a27-eval-v2 appears twice`), an unknown line (`Год_2027: line guitar is not in the budget note`).

### Inspector (340)

- **A month cell selected** (drawn: 🤖 AI/ML · November): title `🤖 AI/ML · November 2026`, total in words (`134 h 30 min`), `134:30 · workbook · 30 days`, then the cell's workbook items **by workbook group, most minutes first** (`AI/ML` → Eval toolkit 104 h 30 min · Paper reading 30 h). Same component as Time's week inspector, so a month with aTimeLogger's days lists their activities on MoonShine's side too (AT-b). A Year cell lists the twelve months instead; Budget and average cells select their row.
- **Nothing selected** (`YearReview-Note`): the year note, read-only (frontmatter, body), header `Год_2026 · read-only · Open in Obsidian`.

## Data

- **Year note**: `type: year_artifacts`, `year: 2026`, `artifacts:` list items (`id`, `title`, `line`/`lines`, `status`, `priority`) — vault contract §2.1. Status shown as written.
- **Quarter steps**: the year's quarter notes (`type: quarter_focus`, `period: 2026-Qn`); a quarter artifact belongs under a year artifact when its `serves:` names that `id`. A carry is the same quarter `id` in the next quarter's note with `carried_to` (contract §2.2); the step is drawn once with both quarters.
- **Hours**: the hours ledger (Time § Week, X5): workbook items mapped to lines or Life ops categories by `excel-mapping.yaml`, and from 2027 aTimeLogger's activities by `atimelogger-mapping.yaml` (AT); unmapped items → Not mapped. A month cell = the sum of its items; Year = the sum of its months; Avg / week = Year ÷ (days with data ÷ 7). The first day with shown hours, from any source, decides where `no data` ends (O7; 4 May in the Demo); months before it are never zeros.
- **December so far**: up to the review day (27 Dec); the header says `so far`.
- **Tiers and budgets**: the budget note, as Time.
- **Problems** come from the vault parser (`duplicateArtifactId`, unknown line, dangling `serves`) — the same problems the Problems list shows; here only those in `Год_2027` and `Квартал_2027-Q1`.

## Tone

Facts, then a question. No scores, percentages, streaks, grades, "failed", "missed", "behind", "on track". No horizons and no `essence` on this screen. Avg / week is never compared with Budget. `to decide` and `no quarter step` are plain facts.

## SwiftUI

- `ScrollView` with three card sections + `.inspector(isPresented:)`; toolbar: `Picker` (`.segmented`) for Quarter | Year, a stepper (`ControlGroup` with two buttons) for the year, the `Open Год_2027` button.
- Artifacts: `Grid` rows; steps are nested `GridRow`s with a leading inset.
- Lines over the year: `Grid` (not `Table`) with fixed column widths as above, `.monospacedDigit()`, right-aligned numbers. The `no data` band is a background on the Jan–Apr column with one centred label (an `overlay` aligned to the column), not twelve labels. Narrow windows: the Line column pinned, the rest in a horizontal `ScrollView` (the same split as Time § Week, narrow windows).
- Chips: the shared `FlowLayout`.
- Inspector: the Time week inspector view, with the month as the period.

## Narrow window (1100 × 700, inspector shown) — `YearReview-RU`

- Main column 521 pt: the lines table keeps Line (104) pinned; months, Year, Budget and averages scroll sideways (scroller at the table's foot); the selected cell (🤖 AI/ML · сентябрь) stays in view.
- The subtitle truncates at the tail (`…решения записываются…`); artifact titles truncate at the tail at ~90–100 pt; step titles, outcomes, tier labels and the `нет данных` band do not.
- The page scrolls vertically; the toolbar search collapses to an icon.

## Decisions while building (R1-Y, owner 2026-12-14)

Dated deviations and additions, from `r1y-decisions.md` (the plan's O1–O7 and the critic's C1–C4):

- **The read** starts no later than 1 January of last year (C1 b), so January's review of last year is whole. Months wholly before the read say `not read`, never `no data` or `0` (C1 c); a month the read starts inside of is data, its cell what was read, and Avg / week divides by its read days only (owner, PR #102 round 1, fix (a)). Since the read starts on 1 January of last year, only older years have such a month.
- **The first data day** is the earliest day with any shown hours, workbook or MoonShine's own (O7; a deviation from r1-decisions Q6's "workbook's first day", the same day while only the workbook writes).
- **Months after today** are empty: no band, no `so far`; only the running month says `so far`, and the caption names it (`October so far, to Thu 1 Oct`) (O2). With no hours at all the caption reads `no hours yet` (`no hours from the workbook yet` before U-9); a year wholly before the read reads `this year's hours were not read` (PR #102 round 1).
- **A carry** is one row over its quarters with its **last** appearance's title and outcome: carried Q3 → Q4 and done in Q4 reads `Q3 → Q4 · done` (O3; the artboard draws `carried` and Q3's title). `carried` only when the last appearance itself carries on.
- **In focus** for an unfinished step in any quarter not yet ended, not only the running one (C4).
- **Section 1's empty states**, as the quarterly review's: `The vault was not read — the status bar says why`, `No year note for 2026`, `The year note lists no artifacts`.
- **Year and Avg / week in words** (`441 h 15 min`, not `441:15`), as r1-design Q5 decided for every total column; month cells stay `h:mm`. So those two columns are 80 and 72 pt, not 56 and 58; the others keep this table's widths, and a band is one 44-pt column. The Avg / week header's second line is the first data day (`from 4 May`), absent when the hours fill the year (PR #102 round 1).
- **Stored hours that can't be read** show Time's note under the table (`Stored hours can't be read — totals may be short`).
- **Demo** stays on Thu 1 Oct 2026 (O1): since R1-Yd its year view shows May to October so far, with hours from 4 May (Jan–Apr `no data`); the 27 Dec figures of `demo-data.md` § Year review are checked in tests. Demo's 2027 notes are clean; the setup's problem rows are tested with invented fixtures only (O5).
- **Built in four PRs**: R1-Ya the mode, the year, sections 1 and 2 (Avg / week since the first data day); R1-Yc section 3; R1-Yb the inspector, cell selection, the Avg / week · Q<n> column and paused-row styling; **R1-Yd** Demo's May–December workbook and the reshaped year note (owner, 2026-12-16; the "after 24 Dec" gate lifted 2026-12-17: the owner's review runs on his own vault). Demo's year changes the Today, Line detail, Week and Lines screenshots, which are retaken together in a follow-up after the owner's review (after 2026-12-28; owner, 2026-12-17, R1-Yd's decisions). In Demo, section 1 shows 📐's step as `Q4 Linear algebra ch. 1–4 · done` (its Q4 title), not the artboard's `ch. 5–8`.
- **Section 3 (R1-Yc, owner 2026-12-17)**:
  - Question 1 leaves out a year artifact with `status: dropped`: dropped on purpose is already decided, as on the quarterly review. Any `carried_to` carries it, as does the same `id` in the next year note.
  - Questions 2 and 3 are the quarterly review's of the year's Q4, by its rules: (2) only when the workbook's first day and the read lie on or before 1 October, and not while the stored hours can't be read (A2); (3) in R1b's words, `7 active lines — the plan says 3–5. Move 2 to maintenance or not in focus?`.
  - A stored problem keeps a note's path and line, never a value from it. So a duplicate id is one row per note by line: `Год_2027: an artifact id appears more than once (lines 14, 22)`, not the id. A `focus[].artifact` naming no year artifact is a row by line: `Квартал_2027-Q1: a focus link on line 8 names no year artifact`. A dangling `serves` shows its value, which the stored artifact keeps. An unknown line is matched to the next year note or its Q1 note by the artifact's key in that note (A8), and named only when no other stored note holds that key (owner, 2026-12-17, PR #106 round 1): the problem keeps the key, not the note, so a key carried as is to 2027 may be the older note's line. Residual: an unknown line on such a key is named nowhere in section 3.
  - A stored 2027 or Q1 note that the last read rejected whole is still shown from the read before, so its first row says so, with `Open <note title>`: `Год_2027: could not be read on the last import — showing what was read before` (owner, 2026-12-17, PR #106 round 1).
  - Each question has its link after it: `Open <note title>`, or `Open budget note`.
  - No next year note while the last read rejected a whole note (C3): the app has no Problems list yet, so instead of `see Problems` each rejected path gets one row, `No 2027 year note read — a note or folder could not be read: <path>` (a rejected path may be a folder; owner, 2026-12-17, PR #106 round 1). C3 names only notes rejected whole (owner, 2026-12-17, PR #106 round 1: keep). Residual: on a first read, a 2027 note read but skipped for a missing or mistyped `year` is not rejected whole, so section 3 says `No 2027 year note yet`, not why.
  - Demo's 2027 notes are `Artifacts_2027` (4 artifacts) and `Q1_2027_focus` (3 steps, each serving one of them), clean.

R1-Yb (owner, 2026-12-16):

- **Nothing selected**: the inspector shows the year note as MoonShine read it, `year`, `status` and each artifact's keys as written, with `Open in Obsidian`, no frontmatter text and no body, as the quarterly review's (R1b Q2). It is a deviation from § Inspector's "frontmatter, body": the body is not stored.
- **One inspector state** for both modes: ⌃⌘I hides or shows it on the review, whichever mode is shown.
- **A month cell's sources** read `134:30 · workbook · 30 days`, and MoonShine's minutes get their own line when a day has both sides, so the items never pass for the cell. A Year, Budget or average cell lists its row's twelve months: `not read` and `no data` as the bands say, `·` for a month with no hours, nothing after today.
- **The arrows** go over the months with hours and the running month, then Year, Budget and the averages. A band or a month after today is never chosen, and the first ↓, ← or → chooses the first row's first month with hours, the first ↑ the last row's, as Time. The arrows work as soon as Year shows, with no click. The chosen cell stays in view while the table scrolls sideways.
- **Avg / week · Q<n>** is the year's last quarter that has ended (a past year's Q4; none before 1 April) and holds data days. It is absent, with its footnote part, when no quarter of the year has ended or that quarter has no data day, never `0`. It is 72 pt like Avg / week, since both are in words. It divides by O7's data days through `PeriodHours.perWeek(_:in:)`, which R1c's quarterly hours are to call. The quarterly review's question (e) still uses the workbook's first day; the two agree while only the workbook writes, and from 2027 the workbook's first day stays in 2026, so (e) is still asked for 2027's quarters (U-9).

U-7 (2026-12-18):

- **Nothing selected again**: Esc, or a click on the chosen cell, chooses nothing, so the inspector shows the year note and its artifacts again; the inspector's hint reads `↑↓←→ cell · esc year note · ⌘← ⌘→ year`. Before, only a year or mode change did, so the artifacts seemed gone after a click.

U-9 (owner, 2026-12-22, `Claude outputs/next/u9-decisions.md`):

- **The caption names its sources**: the sources whose minutes the year's shown figures hold, in its read days through today, by the ledger's rule. On a day both sides hold for one unit, only the native side is named.
  - The order is `the workbook`, `aTimeLogger`, `typed entries` (typed and dictated together) and `MoonShine` (the timer, Health and calendar). The locale's list joins them: `hours from the workbook, aTimeLogger and typed entries`, `часы из таблицы учёта, aTimeLogger и ручных записей`.
  - A year with data days but no entry of its own (2027 before its first import) reads `no hours yet`.
- **A month cell keeps `MoonShine`** for the native side, aTimeLogger's minutes included: it is the side's name (`design/copy.md`, Week inspector), not a source's.

## Acceptance

- [x] Every hour is traceable: month cell = sum of its workbook items (MoonShine's minutes named beside them when a day has both); Year = sum of months; Avg / week = Year ÷ weeks with data (R1-Yb; the 27 Dec figures of `demo-data.md` § Year review, checked in Core tests).
- [ ] Q3 average equals the quarterly review's Avg / week: open until R1c builds the quarterly hours on `PeriodHours.perWeek(_:in:)`.
- [x] Months before the first day with hours read `no data`, never `0`.
- [x] Nothing joins hours and budget (no word, colour, bar, percentage); no 2027 budget suggestions.
- [x] A carried quarter step is one row `Q3 → Q4`; an artifact without steps shows `no quarter step`.
- [x] Defaults: December → this year, January → last year; ⌘← ⌘→ step years.
- [x] No 2027 year note → `No 2027 year note yet`; the rest renders.
- [ ] Checked in Russian at 1100 × 700 with the inspector shown.
- [ ] Out of scope and absent: horizons, `essence`, scores, percentages, streaks, "failed", "missed".
