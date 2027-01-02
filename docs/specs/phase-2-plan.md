# Phase 2 — Plan (until ~2027-01-27)

Revision 2 of 2026-11-01, decided by the owner on 2026-11-01 (§ Decided). Every example is invented (CLAUDE.md rule 5). Revision 2 takes the owner's decisions of 2026-11-01: time capture first, DC inside the phase after TM2, F6 and N1 cut for P2-R1 and P2-R2, the Health bridge H, no iPhone capture before 3b; and the new requirements: the routine template (ADR-0023) and the evidence base (ADR-0024).

The slice plans drafted with this revision are not committed: each slice's plan is written and critiqued when the slice starts (CLAUDE.md § Plans), and the raw estimates below are those drafts' estimates.

**Goal:** MoonShine knows where the owner's time actually goes, from what he says, a timer, his watch and his workbook. It compares the days with the routine he set himself, and turns the result into plans with steps, effort levels and honest forecasts. During the day it tells him, in facts and only a few times, what is still open. Keyboard-first and calm, as in phase 1.

**Gate:** phase 2 starts after phase 1 has been used for real for ≥ 2 weeks and its "done" link exists (`docs/ROADMAP.md:3`). With phase 1 ending ~2026-11-20 (`docs/specs/phase-1-see.md:3`), that is **not before ~2026-12-04**. R1 Quarterly review (deadline 2026-12-28) and the Month view are built in that usage period (`docs/ROADMAP.md:11`, `docs/specs/phase-1-see.md:28`); they are not this spec's P2-R1 and P2-R2, which are the routine slices. No phase-2 slice starts before this spec is merged into `docs/specs/` (CLAUDE.md rule 1). X2 started on 2026-11-29, before the ~2026-12-04 gate (owner): phase 1's last PR (P-GX, #78) was in review, and the second checkout was free. Phase 2 slices run beside the week of use.

## Timebox (re-baselined from `docs/method/forecast.md`, on the order of question 1)

The ROADMAP gave phase 2 "3 weekends" until this spec; a phase's timebox is re-baselined from the forecast when its spec is written (`docs/ROADMAP.md:3`). Inputs:

- **Size factor 1.49** (`docs/method/forecast.md:9`).
- **Pace about 250 production lines a day** (`docs/method/forecast.md` § Basis).
  - Checked against the latest merged code slices, dated 2026-10-20 to 2026-10-30 in `docs/method/log/2026-10.md`, net lines at their final heads: S4-1a 829, S4-1b-1 401, S4-1b-2 363, S4-3a 104 (its only head in the log), S4-DD 472, H1a 270, H1b 160.
  - That is 2,599 lines in 11 days ≈ 236 a day, so 250 holds within 6 %.
- **Slow scenario:** 0.6 of the pace from January, 150 a day (`docs/method/forecast.md` § Basis).

Raw estimates by group, from the slice rows below:

| Group                 | Slices              | Raw lines  |
| --------------------- | ------------------- | ---------- |
| Time capture          | X2, LT1–LT4         | 1,545      |
| Timer and checkpoints | TM1, TM2, DC, TM3   | 1,330      |
| Routine               | P2-R1, P2-R2, P2-RV | 1,149      |
| Health                | H                   | 492        |
| Workbook              | X1, X3, X4, X5      | 1,055      |
| Timer, the rest       | TM4–TM6             | 1,250      |
| Plans and forecast    | F1–F5               | 1,500      |
| Charts                | P2-RC               | 300        |
| Vault-backed          | P1, PL, Q           | 1,050      |
| **Total, 2026-11-01** |                     | **9,671**  |
| aTimeLogger           | AT (2026-12-20)     | 1,570      |
| **Total with AT**     |                     | **11,241** |

Time reconcile (300) is a slice outside the phase, built right after it. BK (~880 raw; owner, 2026-12-21) came later, beside the order, and is not in these totals or the dates below.

| Scope                                        | Estimate (raw) | × 1.49 | Days at 250 | Ends (base, from 12-04) | Ends (slow from January) |
| -------------------------------------------- | -------------- | ------ | ----------- | ----------------------- | ------------------------ |
| Every phase-2 slice, without AT              | 9,671          | 14,410 | 57.6 → 58   | 2027-01-31              | 2027-02-20               |
| After cut candidates 1–2 (P2-RC, P1: 700)    | 8,971          | 13,367 | 53.5 → 54   | **2027-01-27**          | 2027-02-13               |
| Then TR, outside the phase                   | 300            | 447    | 1.8 → 2     | + 2 days                | + 3 days                 |
| After the cuts, with AP2 (owner, 2026-11-01) | 9,091          | 13,546 | 54.2 → 55   | 2027-01-28              | 2027-02-14               |
| The same with AT (owner, 2026-12-21)         | 10,661         | 15,885 | 63.5 → 64   | 2027-02-06              | 2027-03-02               |

Both columns count the same way: the end is the start + N days, so 12-04 + 54 days is 01-27. The slow column works like this: December's 28 days (12-04 to 12-31, ending on 01-01) carry 28 × 250 = 7,000 lines, and the rest goes at 150 a day from 01-01.

- After the cuts: (13,367 − 7,000) / 150 = 42.4 → 43 days → 02-13.
- Full scope: (14,410 − 7,000) / 150 = 49.4 → 50 days → 02-20.
- After the cuts, with AP2: (13,546 − 7,000) / 150 = 43.6 → 44 days → 02-14.
- The same with AT: (15,885 − 7,000) / 150 = 59.2 → 60 days → 03-02.

**Timebox: until ~2027-01-27, with cut candidates 1–2 taken now** (owner, 2026-11-01; questions 1 and 2).

- Revision 1 proposed ~01-15. The difference is real scope: the Health bridge, P2-R1, P2-R2 and P2-RV, and DC moving into the phase. F6, N1 and X6 come out. The four critic runs of revision 2 grew P2-R1, P2-R2 and H by about 220 raw lines.
- **AP2 and LT3's configurability** (owner, 2026-11-01, § Decided) came after the arithmetic above: AP2 is about 120 raw lines, one day at the base pace; LT3's provider list, per-feature models and eval command are sized at LT3's planning. The timebox stays ~2027-01-27; the timebox review after X5 decides whether that day comes from the cut list.
- **AT and the cutover** (owner, 2026-12-21, PR #112 round 1). AT adds about 1,570 raw lines, which puts the arithmetic past the timebox. The timebox stays ~2027-01-27. AT, the backup (BK), LT2b and LT2c (the add-time window) are needed by the cutover on 2027-02-01, so a timebox review near the end of January chooses what to cut from the rest. BK and LT2c are not in the totals above.
- The ROADMAP's "3 weekends" and the forecast's stage row "Phase 2 Plan, Timer (Mac) last · 11-17 to 12-22" were replaced with this spec's PR (`docs/method/forecast.md` § Stages).
- **Timebox review** after X5 merges (the first usable slice, the 8th PR since X4's split of 2026-12-05; after LT4 until the reorder of 2026-11-28, owner), with the measured pace, as phase 1 had one after S4-1b. The reorder moves no date: the same slices with the same estimates.

## Scope

What the ROADMAP's phase-2 row asks for (`docs/ROADMAP.md:9`), the Time reconcile row (`docs/ROADMAP.md:10`), and the owner's additions:

1. **Time entries** with the ADR-0016 fields that phase-2 sources fill, from their first slice (X2): day, optional clock times with the time zone at capture, minutes, subject, source, edited. `session` comes with TM1 and `step` with F2 (question 17).
   - Sources:
     - `timer` · `excel` · `dictation` (stated);
     - `manual` (stated): what the owner types in the add-time window (owner, 2026-12-21; until then reserved);
     - `calendar` stays a reserved source value, not built in phase 2 (owner, 2026-11-01; Non-goals);
     - **`health`** (measured; owner, 2026-11-01);
     - **`atimelogger`** (measured; owner, 2026-12-20; slice AT);
     - `omnifocusEstimate` (derived, computed, never stored).
   - The ADR-0016 amendments land with this spec's PR.
   - ADR-0016's two-sources rule is in the hours ledger from X2. Within the tolerance the native entries stand; beyond it they count and the cell is marked; the two are never summed. The owner's choice comes with Time reconcile.
2. **Workbook hours import with label mapping** ("decision 2026-10-01: forecast calibration needs the hours"; `docs/discovery/excel-contract.md`), now first, right after X2 and LT2a (owner, 2026-11-28): months of the owner's hours are already in the workbook, and imported first they show where the time goes and test the line mapping. Still before the forecast engine that needs the hours.
   - "Column mapping" in the ROADMAP means two things. The day columns are found by structure (layout A or B) and checked against the sheet's month. Item labels map to lines through a mapping file in the data folder.
   - The time view's week table (X5) shows its hours with the other sources.
3. **Log by text** (owner, 2026-11-01), the first model-backed feature (and the first native capture until 2026-12-21: the add-time window comes before it).
   - The owner dictates (macOS dictation) or pastes a sentence about what he did.
   - The model only extracts, as literal spans: activities; start, duration or end; "then" links.
   - Code computes the times from the anchor and the local date, maps activities through aTimeLogger's mapping and the lines of the names he stored before (no other file of spoken names: owner, 2026-12-24, at LT3's planning), and checks overlaps and gaps.
   - The owner confirms a list with inline edits: one `confirm` command (ADR-0013) with undo, source `dictation`.
   - **Provider and model are configurable** (owner, 2026-11-01; ADR-0005, amendment 2026-11-01): other users will want other models. The `AIProvider` port is provider-neutral, Settings → Assistant keeps a model per feature, and LT3 ships the Claude adapter, AP2 an OpenAI-compatible one (§ Decided, Q8).
4. **The `CommandBus` and the activity log with undo** for native writes (ADR-0013), from LT2b. The ROADMAP's first native slice was My take until this spec, then Log by text; since 2026-12-21 it is LT2b with the add-time window. My take is cut from phase 2.
5. **Timer (Mac)** (ADR-0016, `design/screens/timer-mac.md`, `design/screens/time.md`, `design/screens/today.md` § Time), in two groups:
   - the sessions, the notifier and the menu bar (TM1–TM3) early;
   - the Today time lane, the Day view's editing and Settings → Time (TM4–TM6) after the Health bridge; the Day view itself, read only, is TD's, before TM1 (owner, 2027-01-01).
     With the notification planner and the `Notifier` (ADR-0017: whichever of Timer (Mac) or Reminders (Mac) ships first brings them).
6. **Day checkpoints, L1** (owner requirement 2026-10-30; ADR-0022, proposed), **inside the phase, right after TM2** (owner, 2026-11-01). They work like this:
   - at set times, plan and fact are compared;
   - each checkpoint sends one notification with one or two items, at most 3 a day;
   - rules only, on the device;
   - the kind `routineBlockOpen` joins from P2-R2.
7. **Routine template, adherence and progression** (owner, 2026-11-01; ADR-0023, proposed):
   - **the routine note**: a vault note `moonshine: routine` (P2-R1), with versions stored;
   - **adherence per block, and ladders** that suggest advancing or stepping back, by rules, in Core (P2-R2);
   - **the views**: ghosts on the day rail and a week adherence table (P2-RV);
   - **line charts** of plan, template and fact on one axis (P2-RC, cut from phase 2 on 2026-11-01);
   - **the move into a native entity**: after phase 2 (question 27).
8. **The Health bridge** (owner, 2026-11-01; slice H).
   - An iOS Shortcuts automation overwrites a fixed set of CSV files in iCloud Drive with a rolling window, so nothing accumulates there (owner, 2026-11-04); the Mac reads them read-only, under the same kind of guards as the workbook.
   - H1's setup doc says the files are end-to-end encrypted only with Advanced Data Protection, and that this is the owner's choice.
   - Sleep gives the day's wake and bed boundaries.
   - Workouts become entries with source `health`; steps become a `Measurement`.
   - The CSV format is open until the owner tests the shortcut (question 12). Whether HealthKit replaces the bridge is an open item for 3b's planning (open question 38); the bridge stays until it is decided.
9. **Plans with steps** of any kind (`effort`, `sessions`, `quantity`, `metric`, `checkpoint`), three-point estimates, `minDuration`, `maxRate`, prerequisites (ADR-0006).
   - **Effort levels** min / normal / max per project. Normal comes from the vault budget (ADR-0006); a routine's template minutes are shown beside it (question 28) and seed the Board's capacity in phase 3 (ADR-0023).
   - Capacity per week.
   - Native measurements for `metric` steps.
10. **Forecast engine:** calibration (bias, adherence per line) and Monte Carlo (p10 / p50 / p90), modes Actual pace and Scenario (Inverse is phase 3, `docs/ROADMAP.md:18`), and weekly snapshots (F5). **The project forecast view with the drift chart (F6) is cut** (owner, 2026-11-01). F5's snapshots keep the history for it.
11. **Practice lines, then Quotas**, last in the phase. The ROADMAP placed Memos on Today (P1) before them; P1 is cut from phase 2 (owner, 2026-11-01), so Practice lines brings the `moonshine` scanner itself (`docs/ROADMAP.md:9`). Quotas use Practice lines' period, streak and read-state code (ADR-0019, amendment of 2026-10-26).
12. **Time reconcile** (`docs/ROADMAP.md:10`): a slice outside the phase, right after it.

## Non-goals

- **Cut from phase 2** (owner, 2026-11-01): F6, the forecast view with the drift chart; N1, My take, with the weekly review mode it needs. X6, the workbook's indicator rows, is not in the order either: steps now come from Health (question 29).
- **Later phases:**
  - the Planning board, scenarios A/B and the inverse mode (phase 3);
  - the iPad and iPhone apps and sync (3b);
  - **a minimal iPhone capture before 3b: no** (owner, 2026-11-01; question 13);
  - HealthKit on the iPhone (3b planning decides it, open question 38; the bridge stays until then).
- **The assistant** beyond Log by text's extraction: read tools, "what if", plan drafting, voice `auto` commands, MCP (phase 4). Day checkpoints L2 (phase 4) and L3 (phase 5); P2-R3, the assistant's routine ladders (phase 4); the evidence base's use (ADR-0024, phase 4).
- **Writes:** any write to OmniFocus, the vault or a calendar (CLAUDE.md rule 6). Time entries, measurements, boundaries, routine versions, day marks, plans and captures are MoonShine-native and never written to them; they are written out only as a backup or an export the owner sets up (owner, 2026-12-21, slice BK; until then "never written out").
- **Not built:**
  - an editor for the routine (ADR-0023: the vault note until the import);
  - editors for the mapping files (hand-edited YAML in the data folder);
  - native reminders and P2–P4; the Hub and Library slices;
  - capacity exceptions from the workbook's context rows;
  - idle detection, a watch, standalone countdown timers;
  - **`calendar` entries** (owner, 2026-11-01): a time entry confirmed from an ended event, and with it the calendar-based nudges and the day portion from a line's calendar (ADR-0016), which need the calendar's line mapping cut in phase 1. It stays a reserved source value;
  - **`manual` entries anywhere but in the add-time window**: the owner's decision of 2026-11-01 (no `manual` in phase 2) is reversed for that window only (owner, 2026-12-21). `Fill…` and `LogTime` stay later;
  - **the data rules of ADR-0024's catalogue** (owner, 2026-11-01): built in phase 4; nothing from the catalogue lands inside a phase-2 slice;
  - **a session kind captured by dictation** (owner, 2026-11-01; open question 37).

## Rules this phase adds

- **Hours shown** stay as rule 8 says: next to real time data (entries) or owner-set numbers only (the template's block minutes are owner-set). Derived `omnifocusEstimate` minutes are not shown in the week table in phase 2; they feed the forecast's calibration only.
- **Failed is not empty, for time, health and the routine:**
  - a source that cannot be read (the workbook, the Health folder, the routine note) keeps everything stored from it;
  - a month sheet or a Health day that cannot be read, or that is absent from a read, keeps its rows;
  - a read with a skipped row removes nothing of that month or day, except the workbook's stored entries after its `until`, which any read of their month removes unless the month is left alone (owner, 2026-12-21, AT);
  - only a clean read removes what it no longer has;
  - a mapping file that cannot be read leaves its import unavailable (an absent one is an empty mapping: § Precedence below);
  - a row the read recognises and ignores on purpose (the workbook's context and indicator rows, X3) is not a skipped row; nor is a derived formula cell of an item row, which X1b skips on purpose and counts as `derivedCells` (owner, 2026-11-29; `docs/discovery/excel-contract.md`, the amendment of 2026-11-29);
  - a routine block without tracking evidence is "no data", never "no time".
- **The model never supplies a time or a target on its own.**
  - A time or a duration it returns is always a span of the text, checked by code. A day is read by code alone: the model gives only its span (owner, 2026-12-24; LT3).
  - A line, a category or an activity name may be a choice from a closed list code sent (owner, 2026-12-24; LT3): code checks it against what it sent, the row shows it as a proposal, and the owner's ⌘↩ confirms it. Nothing the model chooses is outside that list.
  - A value only the model could read is shown as such (question 19); a day only the model could read blocks (owner, 2026-12-22; LT1).
  - Times on the clock are computed by code.
  - A subject comes from aTimeLogger's mapping, then the line of the newest stored entry with that name, marked as from history (owner, 2026-12-22; LT1), then a line or category name, then the activity name the model chose from the owner's names (question 40, LT3d). Only when none matches is the model's proposal used, and it is shown as a proposal (ADR-0013 § Conditions for `auto`, applied to a `confirm` command); LT1 says when one proposal is stored with its mark and when several block.
  - **What guards the data is the owner's confirmation** (owner, 2026-11-01). Every value is a checked span, shown beside its span highlighted in the owner's text; spans out of order against their activities are flagged (`spansOutOfOrder`); nothing is stored without the owner's confirmation. A weaker model costs more corrections, whatever the provider. LT1's checks do not prove that a value belongs to its activity: swapped minutes between two activities pass the span check, and the confirmation is the guard.
- **Provider-neutral Core** (owner, 2026-11-01): nothing in Core names an AI vendor or a model id; the network API is allowed only in the AI adapter target. LT3b builds both CI checks (LT3b, its last bullet).
- **The endpoint rule** (owner, 2026-11-04; review round 1), for every AI provider (LT3, AP2):
  - The host is parsed from the base URL each time a request is built, never looked up in DNS.
  - Loopback is only the literal `localhost`, an IPv4 literal in `127.0.0.0/8`, or `::1`. Plain HTTP is allowed for loopback only.
  - A loopback endpoint is labelled "Sent to a server on this Mac (`host:port`). MoonShine can't see where that server sends it."
  - Every other host must use HTTPS and is labelled with its host name.
  - Every provider, local ones included, asks the same one-time consent when it is configured. There is no consent per request.
- **Precedence** (owner, 2026-11-04; review round 1):
  - **Mapping:** the line mapping overrides the category default. H plans its own mapping of workout names (owner, 2026-12-24: no alias file for spoken names).
  - **A mapping file:** an absent file is an empty mapping. A file that exists but cannot be read or parsed fails closed: nothing that needs it is imported, and the problem is shown to the owner.
  - **Two wakes on one day:** the wake confirmed most recently wins; the earlier one stays stored and reachable through undo. The same holds for two beds.
- **Logs, problems, live checks and PRs** carry kinds and counts only: no label, mapping key, sheet name, month, date, dictated word, block name, workout name, step count, id or entry (CLAUDE.md rule 5; `docs/discovery/excel-contract.md` header). Health data is the most sensitive of these. One exception (owner, 2026-12-05): X4's live check prints line keys, in the owner's own terminal only, like `vault --paths` (X4a).

## Slices (one PR each), in the order of question 1

The owner's order, with the architect's two additions: P2-RV right after P2-R2, so the routine is visible (question 24), and P2-RC after F5, as a cut candidate. Reordered by the owner on 2026-11-28: the workbook import moves to the start, because months of real hours are already in the owner's workbook; imported first, they show where the time goes and test the line mapping. LT2a comes right after X2, because X4 writes into its `time_entry` table. The sections below group the slices by theme; this line is the build order.

**Naming:** in the repository, the routine slices are written P2-R1, P2-R2, P2-RV, P2-RC and P2-R3. The bare "R1" stays the Quarterly review (`docs/ROADMAP.md:11`; the vault contract's "read from R1").

**The cutover** (owner, 2026-12-20): from 2027-02-01 the owner types his evening into MoonShine; the day comes from aTimeLogger's exports (AT), and the workbook becomes an archive. The owner may move the cutover: the date in force is the one in his mapping files (owner, 2026-12-23, PR #118 round 1). So AT and LT2b come before LT1, and the add-time window (LT2c) right after LT2b (owner, 2026-12-21; was: … X5 → LT1 → LT2b → LT3 …). LT1 starts beside LT2c, in the main checkout while LT2c's later PRs are built in another (owner, 2026-12-22): from 2027-01-01 the day comes from aTimeLogger, and the owner writes the stretch without his phone, the evening and the next morning, as one text.

X2 → LT2a → X1a → X1b → X3 → X4 → X5 → AT → LT2b → LT2c (the add-time window), with LT1 beside it from 2026-12-22 → LT3 → LT4 → AP2 → TM1 → TM2 → DC → TM3 → P2-R1 → P2-R2 → P2-RV → H → TM4 → TM5 → TM6 → F1 … F5 → P2-RC (cut, 2026-11-01) → P1 (cut, 2026-11-01) → PL → Q; then TR, outside the phase (owner, 2026-11-28, AT 2026-12-20, LT2b and LT2c 2026-12-21; was: X2 → LT1 → LT2 → LT3 → LT4 → AP2 → TM1 → TM2 → DC → TM3 → P2-R1 → P2-R2 → P2-RV → H → X1 → X3 → X4 → X5 → TM4 …).

TD, Time's Day read only, comes after WD and WD-2 and before TM1 (owner, 2027-01-01; `Claude outputs/next/td-decisions.md`).

X5, the first usable slice (the workbook's hours by week), is the 8th PR (X4 is two PRs since 2026-12-05); LT2c, the first native capture since 2026-12-21, is the 12th (AT is two PRs; was: LT4, the 13th). Sizes are each plan's raw estimate × 1.49; a plan re-sizes and splits before coding with the factor `node scripts/method/slices.mjs` prints at its branch point (CLAUDE.md rule 2; P-ML, owner 2026-12-01: `docs/method/forecast.md`'s table is frozen). The limits are CLAUDE.md rule 2's: a risky slice splits only above ~1050 and stops at ~1100 while building (owner, 2026-12-05); a plain one ~800, stop at ~850.

**Time capture**

- [x] **X2 — Time entries in Core** (plain: Core types and rules; ~225 × 1.49 ≈ 335; planned at ~280 × 1.37 ≈ 384). **The first slice; it creates `TimeEntry`.**
  - The types:
    - `TimeEntry` and its validation (clock bounds on whole minutes);
    - `LocalDay`, `CalendarMonth`, `TimeSubject` (`.unmapped` for the workbook and Health);
    - `TimeEntrySource`, with `dictation` and `health`, and its evidence class;
    - the eight default Life ops category keys;
    - `SourceKey` (the workbook's key now, Health's from H).
  - The hours ledger per unit and day with ADR-0016's source rule; the Life ops unit is per category (question 16).
  - Derived entries from completed tasks, an action group counting only when no descendant carries an estimate (question 18). A Life ops task gives no derived time (owner, 2026-11-29, PR #80 round 1): Life ops has no budget, and calibration is per line.
  - The workbook's port moves to X3.
- [x] **LT1 — Log by text: the reading, in Core** (risky: the assistant; ~315 in this spec, two PRs, re-sized at planning to ~455 + ~535 raw × 1.11). No model, no store, no UI.
  - [x] **LT1a — The extraction, spans, readers and wall time** (~177 × 1.49 ≈ 264 in this spec; planned at ~455 × 1.11 ≈ 505).
    - The model's reply as data: items (activity, wake, bed) and a day, each value a span with the model's reading beside it; a wake or bed also carries the span of the word that says it (owner, PR #117 round 1). Only its shape refuses the whole reply; a value out of range blocks its own row. No refusal carries a word of it.
    - Every span located in the owner's text on word boundaries, an item's spans as a set; offsets count the text as given.
    - Code's readers (a fixed table, RU and EN): clock times, with the half of an hour 1–12 from a marker, a part of the day, the chain or the day, never from the model; a time only the model read is open whatever hour it gave («около восьми» read as 20:00 or 08:00 is 8 with both halves) and stays marked as the model's; `полночь`, `полдень`, `midnight` and `noon` are said exactly and never open (owner, PR #117 round 1); the words for a wake (`проснулся`, `проснулась`, `подъём`, `встал`, `встала`, `woke up`, `woke`, `got up`) and a bed (`лёг`, `легла`, `лёг спать`, `заснул`, `заснула`, `уснул`, `уснула`, `отбой`, `went to bed`, `fell asleep`), where a word outside the table blocks its row; lengths; parts of the day; days, as words (`вчера`) or written dates (`22 декабря`, `22.12`, `2026-12-22`, `December 22`); weekday names are not read (they are since WD, below), and a day code cannot read blocks.
    - Wall time: the instant nearest the chain's end, inclusive, forward only across a wake.
  - [x] **LT1b — The chain, subjects and checks** (~138 × 1.49 ≈ 206 in this spec; planned at ~535 × 1.11 ≈ 594, re-planned at ~590 × 1.23 ≈ 726 after #117's round 1).
  - Decided at planning (owner, 2026-12-22; plan `Claude outputs/next/lt1-plan.md` revision 2):
    - **One text spans two days.** The evening's rows are on day D, the morning's after the wake on D+1; in the night of a named day before today, a first row before 06:00 and the rows after it stand on D+1 while D is the named day (WD and WD-2, below). D is the day of the text's first clock time among the rows kept, and in the night of a named day the night's row's, deleted or not: a day the text names, read by code; else the latest day on which that time is not after now; else the add-time window's default day; the owner's choice in the window replaces it. Every row shows its day.
    - **An open first clock time** (owner, PR #117 round 1): a marker or a part of the day settles its half first (the row's part, or since WD the text's day's, below). When neither does, the half is assumed: with no day in the text, the latest instant not after now among both halves gives the half and D (said at 15:00, «с 9» is 09:00 today); when the text gives the day, the later half on that day that is not after now (the owner's dated notes are about evenings). The row then carries a fact that the half was assumed, so the owner sees it before ⌘↩. LT1b builds it. A part settles a row's first clock only: an end after a start takes only the part its own words say («до 11 ночью»), else the first half after the start (owner, PR #143 round 1).
    - **A derived Sleep row**, computed by code, never by the model: from the last evening end, or a bed the text says, to the wake, at most 14 hours; split at midnight. Longer, or with no evening end, there is no row and the gap is shown. The owner confirms or deletes it. Its own time is not edited: it follows the evening's last row, a bed or the wake, and LT4's window shows its time as not editable, so a refused key is never silent (owner, PR #120 round 1).
    - **Several wakes** (owner, PR #120 round 1): each wake ends a stretch of sleep, from the later of the last timed row's end and a bed since the wake before, with its own Sleep row; a stretch with neither after an earlier wake has no Sleep row and says the gap is unknown. A stretch is judged from that start, else from the wake before it (round 2). A stretch that starts from 06:00 to before 18:00 and wakes on that calendar day is a daytime sleep, said bed or not and with one wake in the text or several: its row is stored, and its bed and wake are no boundaries; a late night («лёг в 6:30, проснулся в 13:00») takes its wake from the Sleep row's end. Every other stretch has a bed day: of its start or the wake before, else the day before a wake before 18:00 and the wake's own day from 18:00. The stretches with the same bed day are one night: its last wake is the wake boundary, and every earlier wake and the beds after it are a night waking, no boundary. Of the beds left with one bed day, only the first is the bed boundary; the later ones are marked, and Sleep starts at the last. A «встал» is dropped only when no bed lies between it and the «проснулся» before it, and that wake is marked (PR #120 round 2).
    - **A bed only when the text says it** («лёг», "went to bed"); none is derived. The Sleep row keeps its clock times, so P2-R2 can take a bed from it. A wake or bed is read from its word's span against code's table (LT1a); a word outside it blocks the row. When a text says both «проснулся» and «встал», the wake is «проснулся», and «встал» is no second boundary (owner, PR #117 round 1).
    - **Minutes without «потом»** chain after a clock time in the same stretch, marked as chained.
    - **Subjects:** the name lookup is LT1b's input, with its read state; which file holds the owner's spoken names is decided at LT3. Then the newest stored entry's line for the name, typed or dictated, marked as from history (the add-time window's completions stay typed-only); then a line's or category's own name; then the model's candidates, one to three: one is stored on ⌘↩ with a visible mark, two or three block until the owner picks one or Not mapped. A candidate never overrides the lookup, history or a name. Otherwise Not mapped, kept by name.
    - A value the owner corrects before the first confirmation is marked in the list; `TimeEntry.edited` is not set, since it marks a change to something stored. A wake's or bed's time is corrected as one exact 24-hour clock time, which D, the chain and Sleep follow (owner, PR #120 round 1).
- [x] **LT2 — Native time storage, the command bus and `LogEntries`** (risky: storage and a command; ~380 in this spec, two PRs; LT2a alone was planned at ~485 × 1.48 ≈ 718). It brings the `time_entry` table, split out of X4.
  - [x] **LT2a — `time_entry` and `day_boundary` in the store** (~170 × 1.49 ≈ 253 in this spec; planned at ~485 × 1.48 ≈ 718, with the counted-problem read, the canonical key, the refusals and #80's three round-2 Lows).
    - [x] A numbered migration after phase 1's (`v4`): `time_entry` (core columns, an indexed `source_key`, `attrs`; the `changes` log of ADR-0002) and `day_boundary` (wake or bed, instant, its time zone, the stored day, source, `source_key`). Both keep `recorded_at` (the change's time, which `DayBoundaries.resolve` needs for "confirmed most recently") and `seq` (the order written).
    - [x] `Store` methods for the entries and boundaries of a range, and one transaction that inserts or removes the rows of one command (removals first, then inserts; refused as a whole).
    - [x] Both stores, the contract suite.
    - Decided at planning (owner, 2026-11-29):
      - A row reads back only through `TimeEntry.validated` or `DayBoundary.validated`. One that does not pass is reported with its id and its problem's kind, never thrown and never left out, so a writer can remove it.
      - `source_key` is unique among live rows, stored as one canonical text compared byte for byte, so one cell is one row whatever the labels' normal form.
      - A removal is soft (`removed_at`) and ids are never used again by an insert; the undo of a command that removed a row brings it back under its id (U-19a).
      - A boundary's stored day is the instant's day or, for a bed, the day before; the boundary-day function picks which.
      - Removed rows stay only in the local store, like every other row, and never reach a log or the method log (CLAUDE.md rule 5).
  - [x] **LT2b — `CommandBus`, activity log, `LogEntries`** (~210 × 1.49 ≈ 313 in this spec, with `Capture`; planned at ~555 × 0.82 ≈ 455, with both stores, `DayBoundaries.resolve` and the activity's name, which the 210 did not count).
    - [x] The `CommandBus` in Core (ADR-0013: the id as idempotency key, origin, class, state, undo data) and the activity log table (`v5`).
    - [x] `LogEntries`: a `confirm` command for the confirmed list; its undo removes exactly the rows it inserted: its entries and the day boundaries dictated in the same confirmation. Dictated wake and bed are stored as day boundaries (question 9).
    - Decided at planning (owner, 2026-12-21):
      - `Capture` moves to LT3, with its acceptance line: nothing can write one before.
      - One command serves the add-time window and Log by text: entries of the sources `manual` and `dictation`, with clock times or minutes only, up to 200 rows.
      - The command's id and its rows' ids are made with the list, before it is confirmed. The same command again writes nothing and says so. While it is done, the same ids with other values are refused, so a corrected list is never taken for the stored one. Once it is undone it answers so, whatever the values; storing the list again takes a new command id and new row ids.
      - An activity with no line is stored by its name, under Not mapped. Unmapped minutes are never reconciled, so before 2027-02-01 the same minutes in the workbook would count twice. Accepted: the owner types from the cutover on.
      - A refused or failed command leaves no row in the activity log (ADR-0013, amendment 2026-12-21).
      - A bed is not taken from a Sleep entry until P2-R2.
  - **The boundary-day function** (Core): a bed before 06:00 belongs to the day before. Every writer of boundaries uses it (LT2b, H2); `LogEntries` refuses a boundary on another day.
  - **`DayBoundaries.resolve`** (Core, LT2b), the first slice that stores boundaries; DC, TM4 and P2-R2 reuse it. ADR-0022 § The day and ADR-0023 § Adherence state it in the same words: The day's wake and bed come from one Core rule, `DayBoundaries.resolve` (spec slice LT2b): Health's boundary first (measured), then the one he typed or dictated, whichever was confirmed most recently (stated; U-19b), then a Sleep entry with clock times: for the wake, a Sleep entry wakes the day when no other record of the day, one that is no Sleep entry, starts between 06:00 and it, and of those that do, the latest end is the wake, so a nap after the day began never moves it (PR #149 round 1); with none of these, the day starts at the day window's start. A Sleep entry that ends with the day is no wake: the night's Sleep is split there. A bed comes from Health, dictation or `Every day` only, until P2-R2 (owner, 2026-12-21; U-19b). A bed before 06:00 belongs to the day before; the writer stores the day, and readers take it as stored. The answer says when a stored row of the day does not read, since a stronger boundary may be missing (LT2b).
- [ ] **LT2c — The add-time window** (owner, 2026-12-20). Its class and size are set at its planning, and it is not in the totals of § Timebox. Its design round is done: branch `design/add-time` (`cd9788f`). Rows of an activity, a line, minutes or from–to, in Time; ⌘↩ confirms, ⌘Z undoes. LT4's window grows from it. What LT2b requires of it:
  - on a refused or failed command it **keeps the list open and shows the refusal** (owner, 2026-12-21);
  - it shows what `LogEntries` does not check: rows that overlap, an end after now, a line the workspace no longer has; a row across midnight becomes two entries of one command;
  - its first version types no wake and no bed (owner, 2026-12-21);
  - the Not mapped list in Time shows typed names too: today it is built from workbook labels only.
  - Planned (2026-12-22; plan `Claude outputs/next/lt2c-plan.md` revision 2, decisions `lt2c-decisions.md`) as two risky PRs at the factor 1.11: ~700 raw and ~885 raw (~870 after LT2c-2's plan delta dropped the inspector, `lt2c-2-plan-r3.md`). Two more follow from LT2c-2's split and the night (owner, 2026-12-22).
    - [x] **LT2c-1 — The rules** (Core only): `TypedTime` (the Time field), `AddTimeDraft` (rows, ids, the default day, every refusal, facts and the command), `ActivityLines` (an activity's line, completion), `AddTimeDay` (the day's strip and tail), `AddTimeOutcome` (every answer of `run` and `undo`). Typed names in Time's detail came with AT-b's native items (`TimeWeek.Detail.nativeItems`, PR #113), so LT2c-1's own list went at the merge.
    - [x] **LT2c-2 — The window**: the wiring (the bus, the mapping reader, the draft in memory, the re-read and its guard against an older one), the sheet, ⌘L, both fields' completion lists, the strings, and ADR-0011's second writer. Of the day's stored time it shows the one-line summary only: at 1124 net lines the strip, its legend, the tail and ⌘E moved to LT2c-4 (owner, 2026-12-22, `lt2c-decisions.md`).
    - [x] **LT2c-3 — The night in one list**: a Sleep row runs past 04:00, up to 12:00, and the chain goes on after it (the owner's brief, kept outside the repository with the plans). Below a Sleep row that ends after the chosen day every row may end up to 12:00, and a plain from–to starting before 12:00 is the next morning (owner, 2026-12-23; `design/screens/add-time.md` § Fields). Before LT2c-4: the owner needs it from 2027-01-01.
    - [x] **LT2c-5 — After the owner's live check** (owner, 2026-12-24; before LT2c-4, risky: Core's completion and the mapping file's parser): the icon `plus.circle` and a test that every symbol the app names gives an image; ↩ goes to the next row from any field, ⇧↩ inserts a row, an accepted activity that brings its line goes to Time; completion also finds a rule's `also` words, a built-in RU and EN table of common words, and a line's or category's name; a refused row keeps its name's facts, shown once its list is closed; "so far" only for today; the ninth Life ops category `leaks` (Leaks, «Утечки»); the shortcut rules in `design/principles.md` (`design/screens/add-time.md` § Fields and § Keys; `docs/discovery/atimelogger-contract.md` § Mapping file).
    - [x] **U-19a — The day's list** (owner, 2027-01-01; before U-19b): ⌘E puts the day's entries in the window; a typed entry is changed or deleted there, each as one command with undo (`design/screens/add-time.md` § The day's list). It needs neither the strip nor the text. ADR-0016's amendment for it came with it (2027-01-01); its rules are in `docs/specs/phase-1-see.md` → U-19a.
    - [ ] **U-19b — `Every day`** (owner, 2027-01-01; after U-19a): the table of three days with waking, getting up, going to bed and up to six activities, and the choice of its rows (`design/screens/add-time.md` § Every day). With it Add time types a wake and a bed. Two PRs:
      - [x] **U-19b-1 — Core and the store** (`docs/specs/phase-1-see.md` → U-19b-1): typed boundaries, the cells' rules, the chosen rows; the amendments of ADR-0002, ADR-0016, ADR-0022 and ADR-0023.
      - [ ] **U-19b-2 — The app:** the table, its keys and its line, and the choice of the rows. With the words for a Sleep typed in minutes alone beside a night (`design/screens/add-time.md` § What a cell stores) and for an activity after the next waking.
    - [ ] **LT2c-4 — The day's strip** (after U-19b; owner, 2027-01-01, before that after L-1, 2026-12-25): the low strip over 00:00–24:00 with typed rows dashed, without a legend or a tail (`design/screens/add-time.md` § Layout 2). Core's `AddTimeDay` already holds its blocks, gaps and tail. It also shows the next morning's read state: until then a next day that cannot be read gives the night's rows no overlap and no word (PR #121 round 1).
  - Decided at planning (owner, 2026-12-22):
    - a typed activity that aTimeLogger's mapping ignores is stored as Not mapped under its name, with a fact; the Line field can still choose a line;
    - a range whose end is before its start crosses midnight only when the end is at or before 04:00 (12:00 for sleep and the rows below a night, LT2c-3); otherwise it is refused;
    - after an earlier ⌘↩ that stored although it reported a failure, ⌘↩ is refused while that list is stored, and the footer offers "Undo the earlier list"; then the list is stored under new ids;
    - typed clock times are read in the workspace's zone; "the line last chosen" is the one stored most recently, whatever its day;
    - no Redo; the 3-s highlight of changed cells comes later.
- [ ] **LT3 — The model call** (risky: the assistant, network, a secret, outside data). Planned on 2026-12-24 (`Claude outputs/next/lt3-plan.md` revision 2, with the owner's decisions): four PRs, each risky and reviewed `deep`, at the size factor 1.42 (~2040 raw, ~2900 factored, against ~395 before the configurability of Q8). The configurability did not change.
  - [x] **LT3a — The capture and the port** (~680 raw, ~965 factored).
    - `Capture`: the text as given, stored on the Mac before any network call, `new` then `interpreted`. Local only: hard-deleted, never in `changes`, never synced in phase 2, and emptied from every backup copy; SQLite overwrites what it deletes (`secure_delete`) and folds the WAL after a capture delete, so the text leaves the files. Deleted only by the command that confirms its reading (in that command's transaction, so a done command leaves no capture to offer again) or by the owner's Discard (LT4); closing the window deletes nothing. A corrected text replaces its capture in one transaction; once it was read, it stays until the corrected one has rows (owner, 2027-01-01, PR #146 round 1). One never read stays until read or discarded; one read and not confirmed stays 7 days, purged when the app opens the store and, since LT4b-1, each time the window opens. The open list gives the newest 20 and the count of all (ADR-0013 and ADR-0002, amendments 2026-12-24).
    - The reply is kept beside its text when the capture becomes `interpreted` (one nullable column), with the keys and names that were sent, so a kept reading is built again with no second call (LT4's design, owner 2026-12-24). The same rules as the text: local only, deleted with it, emptied from a backup copy, never logged. A reply that cannot be kept (not UTF-8, or over the reply limit) leaves the capture unread.
    - The `AIProvider` port in Core (`docs/ARCHITECTURE.md:24`), provider-neutral: a request with a JSON-schema output, a typed reply, and failures as kinds (the plan's § 3.5).
    - Log by text's request and Read: the capture is stored first; nothing is sent without consent, or when the mapping, the lines or the list of lines left out do not read, or when a line left out is no longer in the budget note; the provider is made only then; one call at a time. What was sent travels with the reading: a candidate counts only among the keys sent.
    - The reply's schema for the 5.5-class models (question 39): every property required, a kind read whatever its ASCII case, a day as its span only, at most 16 unions and 24 optional properties.
  - [x] **LT3b — The Claude adapter and the CI checks** (~485 raw, ~690 factored; built from plan revision 2 at ~550 raw × 1.10, the factor at `aad3d34`; actual 514 net production lines, `docs/method/slices/P2-LT3b.md`). The target is `AIAdapter`, with `ClaudeProvider` in it (owner, 2026-12-25). Four provider answers have kinds of their own (owner, 2026-12-25): 402 `billing` (new, after `unauthorized`), 504 `timeout`, `model_context_window_exceeded` `cutOff`, `schema_enforcement_failed` `noReply`. The `contentsOf:` reads that changed: one in production (`SnapshotFileTaskProvider`) and 22 lines in 11 test files, two of them the app's.
    - A Claude adapter over `POST /v1/messages` with URLSession (there is no official Swift SDK), with a JSON-schema output (`output_config.format`): redirects refused, every status, network error and stop reason a kind. The only adapter this slice ships.
    - The endpoint rule in Core (§ Rules this phase adds).
    - **Two CI checks**, run in CI beside `scripts/check-core-imports.sh`:
      - the network check fails on a network API outside the AI adapter target, tests included: `URLSession`, `URLRequest`, `Network`, CFNetwork, WebKit, every `NW…` type, sockets, and every `contentsOf:` initialiser; the plan's § 5 fixes the list. A `Process` is outside it (the OmniFocus adapter starts `osascript`) and is left to review;
      - the vendor check fails on an AI vendor's name or a model id in `MoonShineCore`, as far as they stand on its list: the list in `scripts/check-ai-vendors.mjs` is the contract, and a name not on it (a short one such as `phi`, an o-series id) is left to review (owner, 2026-12-27, PR #132 round 1).
  - [x] **LT3c — The Keychain and the eval** (~390 raw, ~555 factored; built from plan revision 2 at ~630 raw × 1.03, the factor at `1f06c40`; the measured figures in `docs/method/slices/P2-LT3c.md`). **The default is `claude-sonnet-5-6` at `low`** (owner, 2026-12-27; `Claude outputs/next/lt3c-choice.md`).
    - The key in the Mac's Keychain (not synchronizable), read as saved, none or can't read, saved by update; never in an argument, an environment variable, a log or a file.
      - **The risk of saved by update** (owner, 2026-12-29, PR #133 round 1): an item with this service and account that another program made first keeps its access list when the key is saved into it, so that program reads the key without a dialog. Accepted in LT3c, where `save()` has no caller. LT3d closes it before Settings saves a key: `save()` deletes the item and adds a new one with the app's own access, unless the app is signed by then so that the data-protection keychain serves better. LT3d's plan says which, and what the owner sees when a rebuilt app reads the key. **Closed in LT3d-1** (§ LT3d-1, the key).
    - **The eval set and `moonshine-import eval-dictation --provider … --model …`** (counts only; with `--details`, a failed case's rows of the invented set, refused for any other set) run against any configured model, so a user can check his choice. About 20 invented dictations, in Russian and English. The estimate and the worst case are printed before any paid run.
    - **Default models** per question 8: `claude-opus-5-5` at low effort, with `claude-haiku-5-5` as the cheaper choice, and `claude-opus-5-6` and `claude-sonnet-5-6` measured beside them (Sonnet 5.6 added by the owner on 2026-12-27: the provider's pages that day list it at $2 / $10 per million tokens, with `json_schema` output and every effort level). The default is what the eval says, accuracy first, then cost: **`claude-sonnet-5-6`**, 54 of 57 at `low`, within two of both Opus models (55 each) and the cheapest of the three; `claude-haiku-5-5` passed 52. Its one weakness, named before the choice: it gives the long text two extra rows without a time, which the design blocks with `noTime`. At `high` it passed 18 of 19 as at `low`, so `low` stays; its slowest ordinary call took 3.2 s at `low` and 3.6 s at `high`, so no streaming plan.
    - **How the runs choose** (owner, 2026-12-27; `lt3c-decisions.md`, changed by `lt3c-run3.md` before any other model ran): three runs of each model at `low`, 57 scored calls, all four on one commit; the most passed cases wins, a provider failure counted as a failed case; every model within two of the most passed is in, and of those the cheapest wins, measured from the best and never pair by pair (owner, 2026-12-29, PR #133 round 1); a case a model fails in all three runs is named to the owner before the choice. Then one run of the winner at `high`, for the time only. The eval prints the median (of an even count, the upper of the two middle calls) and the slowest call of the ordinary texts with a reply; the one long text is timed apart and decides nothing; an ordinary text over 60 s puts a plan for streaming before LT3d (the architect, 2026-12-27).
    - **The request was corrected twice on the invented set** before the comparison (owner, 2026-12-27; `lt3c-run1.md`, `lt3c-run2.md`): candidates are asked for every activity, the best first, none when nothing fits; `wake` and `bed` are named. So the score says that a model can follow the request, not how it does on the owner's own evenings: those are judged in LT4b's live check. `--details` prints a failed case's rows, for the invented set only.
    - **The key's item**: service `MoonShine assistant`, account the provider (`claude`); made in Keychain Access, or with `security add-generic-password -s "MoonShine assistant" -a claude -T "" -w`, which trusts no program; never `-A` or Always Allow. `--run` prints its bound in tokens, and in dollars when the model's price is known, and needs a typed `yes` on the owner's terminal before the key is read.
  - [ ] **LT3d — Settings → Assistant and the names** (~485 raw, ~690 factored; planned again as two PRs, owner, 2026-12-30: plan `Claude outputs/next/p2-lt3d-plan.md` revision 2, decisions `lt3d-decisions.md`).
    - [ ] **LT3d-1 — The tab: consent, key, model** (risky, `deep`; ~845 raw × 1.13 ≈ 955; the actual is in `docs/method/slices/P2-LT3d-1.md`). Nothing is sent yet: the flow has no caller in the app until LT4b.
      - **The key.** Save deletes the item and adds a new one in the login keychain with the system's default access; it never updates. So no program keeps access to a new key through an item it made first. The data-protection keychain gives access by entitlements that need a provisioning profile, and a clone signed ad hoc could not use it. A text that cannot be a key deletes nothing. Opening Settings asks the Keychain for the item's attributes only, never the key.
      - **Open risk: a rebuild that does not ask.** An app signed with the same certificate should read the key after a rebuild without macOS's dialog; an ad hoc build, another certificate and `moonshine-import eval-dictation --run` are asked. This cannot be seen before the first Read, so it stays open until LT4b's live check (owner, 2026-12-30).
      - **The consent** is one record for the host: on or off, the day, the versions of the two facts, the terms, and the model id when its terms are unknown. A move to a model with other terms writes it off, in both directions, and only a press turns it on (owner, 2026-12-30). A record that does not read is off.
      - **The provider's pages, read on 2026-12-30:** API inputs and outputs are deleted within 30 days; when flagged under the usage policy they are kept up to 2 years and their safety scores up to 7; longer when the law requires it (https://privacy.claude.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data). Not used for training by default (https://privacy.claude.com/en/articles/7996868-is-my-data-used-for-model-training).
      - **Three models are offered:** `claude-sonnet-5-6` (the default), `claude-opus-5-5` and `claude-haiku-5-5`. `claude-opus-5-6` is not: since 2026-12-21 it is a Covered Model, kept for at least 30 days and reviewed automatically (https://support.claude.com/en/articles/15425695), and in LT3c it passed as many cases as `claude-opus-5-5` at the same price (owner, 2026-12-30). Any other id can be typed; the tab then says that its terms were not checked.
      - **One Read, one snapshot:** consent, model and effort are taken when Read is pressed, and the provider is made from them. The consent is checked once more after the key is read, the last thing before sending: a Read whose consent went off since the press, by the switch or by a move to other terms, ends as `.noConsent`, also when it was turned on again in between (owner, 2026-12-31, PR #138 round 1). The lines left out and the names switch are looked at again there too: a change of either since the request was built, in any direction, sends nothing (owner, 2027-01-01, PR #146 round 1). A text already on its way cannot be called back. A late answer about an old key or an old model changes nothing shown.
      - **`Nothing is sent now`** is said only of what stops a Read: a key or a mapping file that can't be read, lines not read, and since LT3d-2 a line left out that has gone and a list of lines left out that can't be read. A key the host refused and a model it does not offer do not stop the next Read, so for them the line says that the last text wasn't read (owner, 2026-12-31, PR #138 round 1).
      - **Stored lines count as read** also when the vault cannot be read, since an import keeps them; only a store that has no line and never read a budget note counts as unread.
      - [ ] **The owner's live check**, in EN and RU: the list in its PR. Two things only it can show: looking at the key raises no dialog, with a locked keychain too, and neither does deleting an item another program made.
    - [ ] **LT3d-2 — What goes with a text** (risky, `deep`; ~805 raw × 1.01 ≈ 813; the actual is in `docs/method/slices/P2-LT3d-2.md`): the names switch, the lines left out, `What it needs`, Demo's invented state.
      - A name that contains a left-out line's name or key as whole words, folded, does not go; an inflected form still does, a stated residual (owner, 2026-12-30). When the mapping file does not read, no name goes and the sentence names that file.
      - **Which names.** Those of the mapping file's rules and of the stored entries, most used first and a rule never used last, at most 200, that the reading's own lookup puts on a line or a Life ops category. A name also stays when it is the same but for case, accents or spaces as one that stays. They are chosen from the mapping and the hours the app holds: at least the last 365 days, and all of last year (owner, 2027-01-01, PR #142 round 1); an older entry on a line left out is not seen. While those hours are not read, or not in full, none goes and the tab says so. With the switch off the request is the one LT3c measured, byte for byte.
      - **What the model may do with them:** it returns one of the names sent, or none, and code checks it. The name is tried after the owner's own word in the mapping, the history and the line names, and before the model's candidates. The entry stores that name; the owner can keep the word they said, and then the line stays. A line picked by hand stores the owner's words, since the chosen name on another line would move its later entries.
      - **A list that does not read is never "none"**: nothing is sent, and only the sheet's `Done` makes it again. A line left out that has gone stays on the list until it is settled, also when it returns while the sheet is open.
      - `Take It Off the List` needs no further guard, since a line leaves the store only on a clean read or an approved removal; a test says both.
      - **One paid run** with the names on, Sonnet 5.6 at `low`, by the owner, after the slice on weekdays (WD, below) is merged and before LT4b's window offers the switch; the estimate is printed first (owner, 2026-12-30; moved after WD, owner 2027-01-01). **Done** (owner, 2027-01-01, on `51ad4b3`): 23 of 23 scored cases passed, 44 of 44 rows; 43,017 tokens in, 4,943 out, $0.14; median 1.9 s, slowest 8.2 s. LT4b-2 waits for no other run.
    - The map from an `AIFailure` to its row, and `⌘W goes back to your text`, come with LT4b's window (owner, 2026-12-30).
    - **Settings → Assistant** lists the providers and keeps a model id per feature: Log by text now; checkpoints L2 and the routine assistant in phase 4. Each provider has its own key and its own consent text; consent for cloud AI is off by default. The consent says what the provider does with the text (how long it keeps it, whether it trains on it), from its current pages, linked. The endpoint rule applies (§ Rules this phase adds). What is sent per question 7.
    - **Before Settings saves a key**, LT3c's risk of saved by update is closed (§ LT3c, the key): the plan says how, and what the owner sees when a rebuilt app reads the key.
    - "Leave out of the model" per line; the owner's text is always sent whole, and Settings says so.
    - Question 40: the owner's activity names, under their own switch.
    - Demo never builds a provider.
    - **The design** is `design/screens/settings-assistant.md` (§ What the tab needs from LT3d, § The owner's answers; owner, 2026-12-24): changed provider terms turn the consent off; a model the provider counts among its Covered Models is offered only when `Kept there` says so for it; no Test button for the key; U-12 (Rules and Backup move out of Data, the path from the status bar to a row; its entry is in `docs/specs/phase-1-see.md`) comes before LT3d.
- [ ] **LT4 — Log by text window** (was plain; ~360 × 1.49 ≈ 536). **First usable slice.** Its design round is done (`design/screens/log-by-text.md`). Split into two PRs (owner, 2026-12-26; plan `Claude outputs/next/p2-lt4a-plan.md` revision 2, decisions `lt4a-decisions.md`).
  - [x] **LT4a — What the window needs from Core** (risky: the assistant's reading; ~297 raw × 1.10 ≈ 327). `design/screens/log-by-text.md` § What the window needs from Core. The reading's checks stay pure: stored entries come in through its context. Nothing stored changes. Decided (owner, 2026-12-26):
    - A bed right after an activity with clock times tells the gap between them, as rows between activities do. A gap is measured from the row just above, for every row: after a bed, from the later of the bed and the end of the activity before it, so one hole is told once; the chain, the row-above overlap and what is stored keep their rules (owner, 2026-12-27, PR #131 round 1).
    - `valuesDisagree` carries the field and both values. Code's clock is offered as the half a part of the day settles (the row's own, or since WD the text's day's) for the row's first clock; an end after a start takes only the part its own words say; else as its half nearest the model's, the later on a tie. The owner's pick is one of the two, or a time he types; it may take the model's half of the day: it is his answer, not the model's.
    - Every activity and Sleep row with clock times is compared with the stored entries of the days given, by Add time's rule (`AddTimeOverlap`, one rule in one place); a row waiting for its line too, never the same entry until it has one. The context has no default for them. The check names the days its rows touch, and those whose stored time was not given or did not read in full.
    - A wake's or bed's word outside code's table, or one that reads as the other kind, is settled by the owner's answer, bedtime or waking, and the row is checked again; the word must still be in the text. An empty word answered is accepted. Without an answer the row stays blocked (this adds to PR #117's rule).
    - A kept reading is opened again from its stored reply, with what was sent then and the lines, mapping and entries of now, and no call. A reply that no longer decodes says so, and the text stays.
    - New ids after ⌘Z (`renewIDs`): a new command, new rows and entries, no capture; every correction stays on its row.
  - [ ] **LT4b — The Log by text window** (risky, `deep`, the owner merges: it reads, keeps and deletes captures and stores the list; owner, 2026-12-26).
    - A text field (system dictation works in it) and `Read`.
    - The list with inline edits, which go through LT1's `recheck`.
    - `Confirm` (⌘↩), undo (⌘Z).
    - An activity with no line gets its line in the window, and history keeps it (owner, 2026-12-24).
    - A capture read and not confirmed is offered again with the time it has left, and Discard deletes it.
    - After ⌘Z the window still has the text while the app runs, since the confirmed capture is gone (owner, 2026-12-24).
    - Confirm waits while a day is still being read, never for a day that cannot be read: that day is named in the day band, and the rows are stored as they stand (owner, 2026-12-26).
    - A capture is open at most once at a time, in all windows of the app together: two readings of one capture would store it twice (owner, 2026-12-26).
    - The phone app's mapping's `also` words (LT2c-5) are not read in the first version: the model may choose from the owner's names already (question 40). Looked at again after a month of evenings (owner, 2026-12-26).
    - **Five PRs, in this order** (owner, 2027-01-01; LT4b-2 and LT4b-3 divided anew the same day, when the window came out at ~1,676 lines; LT4b-2b added on 2027-01-02, PR #148 round 1):
      - [x] **LT4b-1 — The model, its words, quitting** (the sizes are in `docs/method/slices/P2-LT4b-1.md`). No text on screen yet. The names that go and the reading's own lookup come from one read of the mapping file, made when the window opens.
      - [x] **LT4b-2 — The rows:** the time his answer to ⌘Q takes no longer counts against the store's two seconds; the rows with their answers, their keys and words, the strip over them and `1 sentence gave no row`. Nothing new on screen yet. The owner's paid run with the names on came first and is done (LT3d, above).
      - [ ] **LT4b-2b — Names can be edited** (slice `P2-LT4b-2b`; risky: it changes what is stored; owner, 2027-01-02). A row's name is a field like its line and its time, and Core has the correction. A typed name is looked up as Add time does it: the mapping, the history, the lines' names; the line it finds takes the place of the one the reading had, unless he picked the line himself. A name that is not in the text is asked about as the name: the assistant's is an answer, another can be typed. Add time's typed rows: ⌘⌫ held deletes one row (a commit of its own).
      - [ ] **LT4b-3 — The window:** the field and its states, the kept texts, the day and its band, the status after ⌘↩, Settings and back; rows typed beside a text wait for a second ⌘↩; the words lit in the text, and choosing a row by them; a read text longer than its three lines shows that there is more (owner, 2027-01-01); the days whose stored time did not read in full are named (`TextReadingCheck.unchecked`; owner, 2026-12-26). It turns the window on. Above ~1,500 lines after the size factor, the lit words get a PR of their own.
      - [ ] **LT4b-4 — Beside `Every day`:** the names of his rows first, the fold, and the table's part in the two presses of ⌘↩ (`design/screens/log-by-text.md`). After U-19b.
    - A Read of an edited text that brings no rows leaves the earlier ones, here and in the store, where the read text stays until new rows come; an edit not read, or whose Read brought none, waits in memory, and quitting keeps the state he left, never both (owner, 2027-01-01).
    - Quitting waits for texts to be kept and discarded ones to be deleted. A text that can't be kept within two seconds or is too long to be, and rows typed in Add time and not stored, hold the quit once, in a new window when none is open; over Demo a dialog asks instead, and nothing of Live's is shown (owner, 2027-01-01). A held quit has deleted no text and replaced no read one (PR #146 round 1).
    - A row that code made has no activity name, and a told one always has: U-19a's list tells the derived Sleep by it (owner, 2027-01-01).
- [x] **WD — Weekdays in a text, and a part of the day that is no day** (risky: the assistant's reading; ~54 raw × 1.49 ≈ 80, the factor at `788fb78`; decided on 2026-12-27 in LT3c, plan `Claude outputs/next/wd-plan.md` revision 2, decisions `wd-decisions.md`, 2027-01-01). Core only; nothing calls a model.
  - **A weekday is read by code**, RU and EN, in its nominative and accusative and short forms («в четверг», `on Friday`, `Thu`), alone or beside a preposition or a part of the day: the latest such day not after today, in the workspace's zone. A weekday with any other word (`last`, «прошлый», `this`, `next`, a number, a date) stays unread and blocks, as any day code cannot read; so do a range or a habit («со вторника», «по четвергам», `Fridays`).
  - **A part of the day given as the day** («утром», `at night`, with no other word) is no day: no `dayUnread`, and D comes from the first clock time. `tonight` names today and is not one: it stays unread and blocks, as any day code cannot read.
  - **The text's part settles the first clock time's half** when that clock's row is an activity whose own part does not read, and the day span stands before its first clock in the text: the row's start, else its end, and no other clock of the row (PR #143 round 1). A day with a part («вчера утром», `on Friday in the morning`) settles it the same way. It also sets the half offered when code and the model disagree. Every other clock follows the chain; a wake's and a bed's clock take no part (owner, 2027-01-01). The item is chosen deleted or not, so deleting it gives the part to no other row. The owner's day choice replaces the day, never the part.
  - **The night of a named day** (owner, PR #143 round 1): the night of a day before today runs into the next morning, so when the first clock's part is the night (the text's or the row's own) and the clock is before 06:00, midnight too, it is on the next calendar day. D stays the named day, the rows after it follow the chain, and the moved row carries the fact `nightAfterDay` with the named day, so one ⌘[ puts right a whole day told from its small hours. Beside today the clock stays in today's small hours («сегодня ночью», said in the morning). It holds for a day the text names and for one the owner chose.
  - **Within the model's span** (owner, PR #143 round 1): a word that changes a day counts when it stands in the day span the model gave; the words beside the span in the text are not read. Every row shows its day before ⌘↩.
  - **A text on two days:** a weekday is "a day the text names", so the evening is on that day and the morning after the wake on the next.
  - The eval set gains `ru-11` (a weekday) and `en-10` (a part given as the day), invented; running it is the owner's.
- [x] **WD-2 — The night's edges** (risky: the assistant's reading; ~45 raw × 1.49 ≈ 67, the factor at `732af17`; PR #143 round 2's findings, plan `Claude outputs/next/wd2-plan.md` revision 2, decisions `wd2-decisions.md`, 2027-01-01). Where the text stands in time comes from what the text says, and a row that is corrected or deleted changes itself alone.
  - **The night holds** when the first item that says a clock, deleted or not, is an activity whose part (its own or the text's) is the night, on a named day before today. The hour is judged on the start the owner typed, else on the clock the part settled, or offers while he has not picked; before 06:00 the row stands on the next day and says `nightAfterDay`.
  - **A corrected time** of that row is placed by the same rule: a typed start before 06:00 on the next day, with the fact; a later one on the named day, without it.
  - **The rows after it stay where the text puts them,** whatever the owner does to that row: corrected, deleted, or with no span of its own (minutes, empty, refused). They go on from its spoken span's end, else its spoken start, and the limit of 04:00 the next morning counts from its spoken day (owner, PR #147 round 1). A row with no span keeps the fact; when the row does not say the move (deleted, typed off the morning, or waiting for a pick), the first activity after it on the morning says it, once. The fact stands only while the row stands on the morning: not while its own clock waits for a pick, nor when the owner pins it to another day. A deleted row's typed time goes with it. A row said before the night's row stays on the named day. In an hour the zone skips the night's row blocks (`clockNotOnDay`), and the rows after it stay on the morning (PR #147 round 1). Outside the night the chain is as before.
  - **While its start waits for a pick,** the night is judged on the half the part offers; the row says nothing until it is picked, and the other half ends the night.
- [ ] **TD — Time's Day, read only** (`design/screens/time.md` § Day; plan `Claude outputs/next/td-plan.md` revision 3, decisions `td-decisions.md`, 2027-01-01). Before TM1: it reads what is stored, the phone's records and the typed ones, and changes nothing. Three PRs, by size.
  - [x] **TD-1 — The day's Core and its reading** (risky: the mapping file, the exports' port, the import; ~605 raw × 1.61 ≈ 974, the factor at `c40c2ba`). `TimeDay` and `CoreLayout` in Core; `background` in the mapping; each export's time; the boundaries read on their own; a calendar feed per window. No screen.
  - [ ] **TD-2 — The page** (plain): `Day | Week`, the toolbar, the keys and the stepper by days, the hours, Plan, the column, the leaders and the rows, and the page's states. `Add Time` opens on the day shown; `main` is brought in before ⌘L's route changes (U-19a).
  - [ ] **TD-3 — The inspector** (plain): the bar and the lines, the chosen record and where it comes from, the foot, and the narrow widths. A typed record says `Typed on this Mac. To change it: ⌘L, then ⌘E.` once U-19a is merged.
  - **The records** are the day's entries with clock times, by their stored row, the phone's and the typed ones; estimates never. The night's Sleep (one from midnight, joined to the evening before, or one across a stored wake; PR #149 round 1) is one row pinned on top with its real start, marked unknown when the day before did not read; a piece that ends at or before waking is pinned under it; neither has a layer.
  - **Waking** is Health's wake, a typed or dictated one (U-19b-1) or a Sleep entry's end by LT2b's rule (a nap after the day began is a record; PR #149 round 1), never the day window's start; without one, the first record's start that is no piece from midnight. Every stored waking, the typed one too, joins the night it lies in. The boundaries are read on their own (`DayBoundariesRead`; U-19b reads it too): a day whose boundaries did not read has no stored wake, and its entries still read.
  - **The span** runs from waking to the last record's end. `Not tracked` is where no record of it lies. From the newest export's time, or from the earliest start of a record still running in it, what lies under no record is a plain gap in no part of the bar. Once a record lies after it, the page says `The phone is known until 18:00`, naming the earliest running record that is no background, else the export's time: a background running under a full day names no time of its own (PR #149 round 1).
  - **The background** is an activity with `background: true` in `atimelogger-mapping.yaml`, exactly `true` or `false`, and never on `ignore` (`docs/discovery/atimelogger-contract.md`). It is matched by name as U-10 joins names, whatever the source, lies under every other record, and its line takes the column's width where nothing lies on it.
  - **The order** is start, the longer first, typed before the phone, the stored id. Lanes follow it, at most three, a fourth in the last; so does what lies on top: of two at once, the later in it.
  - **The bar** has four parts, the Week's groups: `Lines` (nested and removed included) · `Life ops` · `Not mapped` · `Not tracked` (owner, 2027-01-01). Each minute goes to what lies on top, so the bar adds up to the span, less the plain gaps. The lines list counts each record in full on the ledger's counted side, most first; a background's line says how much of it lay under others.
  - **One fact beside a name:** `in the background`, or a floor reached, at the record in which the line's records of the day reach it. A floor not reached says nothing.
  - **The subtitle** counts as the Week's cell, the night's piece included, so on a day with a night it differs from the bar by the night (owner, 2027-01-01).
  - **The phone's state:** given (read whole, from `from` to the newest export's last day, also when something has run since the day before: only its gaps are plain); not given yet (after it, or after the day a record still running in the newest export began, without records of the phone's; PR #149 round 1); not the phone's (before `from`, or none set up); could not be read (any other reason the exports are unavailable, a read not stored, an export unread, the mapping unread, or the day has a record not imported); not known yet (before the first import after a launch). Only a step that stored a whole read sets the exports' times, in memory: the export each day came from, and the newest one's time and last day, the days with the phone's records, and the starts of the records still running in it.
  - **What shows:** a given day whose rows read whole has everything. Not given yet: its stored records alone, `On this Mac · N records`, and when the next export is due to bring the rest. Not the phone's, or could not be read: the records, the sums and the lines, with no `Not tracked` and no bar. Not known yet: the records. Rows not read whole add `Stored hours can't be read — totals may be short`, with no `Not tracked` and no bar.
  - **An ignored activity** is stored nowhere, so on a given day its time between two records is `Not tracked` (owner, 2027-01-01).
  - **A day before `from`** has the workbook's minutes under `Without a time`, the counted side only, and no bar; with no record with clock times it has no span.
  - **Plan on a past day** shows the events as the calendar has them now, from a calendar feed of the window's own, and no task: a task's planned time is not kept.
  - **The rows' places** (`CoreLayout`): the column is the room's height, never under 18 a row; rows keep their order, 18 apart, each as near its layer as that allows (the least sum of squares, by pooling adjacent violators); a layer is at least 1.5 high, 1 apart.
- [ ] **AP2 — An OpenAI-compatible provider** (owner, 2026-11-01; risky: the assistant, network, a secret; ~120 × 1.49 ≈ 179, sized at its planning). Right after LT4.
  - An adapter for the OpenAI-compatible chat API with a configurable base URL, in the AI adapter target, behind the same `AIProvider` port. It also covers local servers such as Ollama or LM Studio. The endpoint rule applies (§ Rules this phase adds).
  - Its own key in the Keychain and its own consent text in Settings → Assistant.
  - `eval-dictation` runs against it like any configured model.

**Timer, the first part, and day checkpoints**

- [ ] **TM1 — Sessions and the timer commands** (risky; ~280).
  - `TimerSession`; `StartTimer`, `PauseTimer`, `ResumeTimer` and `StopTimer` with undo.
  - Up to three running; `Keep running`; the check mark.
  - Bounds floored to the minute; `session` on `TimeEntry`.
  - Decided at its planning: the rule for an hour recorded both here and in another of MoonShine's own sources, aTimeLogger first (ADR-0016, amendment 2026-12-21). Until then both count.
  - Demo's timer entries (from X5, owner 2026-12-12): invented timer entries in Demo, so its Time view shows By the clock, In parallel and Intervals, and the two-sources cell of `design/demo-data.md` § Draft-5 (🤖 Mon 28 Sep), with Demo's workbook cell raised from 340 to 360 min so the pair opens (PR #97 round 1).
- [ ] **TM2 — Notification planner, `Notifier`, nudges, login item** (risky: permissions, a process at login; ~300). The planner in Core, as ADR-0017 § Notifications describes it; the Mac adapter on `UserNotifications`.
- [ ] **DC — Day checkpoints, L1** (risky: notifications, timed evaluation, stored counters; ~300 × 1.49 ≈ 447, two PRs: the rules in Core, then delivery and settings). It follows ADR-0022:
  - the kinds offered from DC: `deadlineDue`, `top3NotStarted` and `floorOpen`;
  - `routineBlockOpen` from P2-R2, `workShare` from TM3's work lines, `quotaTime` from Q;
  - times per question 3, kinds per question 4, the limit per question 5.
    It needs a design round.
- [ ] **TM3 — Menu bar popover, activity palette, the system-wide shortcut, the work lines** (plain; Carbon `RegisterEventHotKey` behind an adapter in the app target, `design/README.md` § Draft-5, A7; ~450).

**Routine**

- [ ] **P2-R1 — The routine reader** (risky: parses vault notes, then storage and a command; ~439, two PRs).
  - [ ] **P2-R1a — The template in Core and the note reader** (~262 × 1.49 ≈ 390).
    - The `moonshine: routine` note, found by the budget note's identity rule. A note rejected before extraction is searched in its head bytes. "No note" counts only on a read that saw every note.
    - The frontmatter, under §3's 64 KiB cap (question 25).
    - Variants, blocks and ladders, validated per item: unknown keys, cross-variant block keys, ladder stages against their block; zero valid variants → unavailable.
    - The live check's routine line; vault contract §6.4.
  - [ ] **P2-R1b — Metrics, versions, away days, unknown lines** (~177 × 1.49 ≈ 264).
    - Metrics, and the collision check.
    - `routineLineUnknown`.
    - `RoutineHistory` in Core: append when (hash, partial) differs from the latest or the latest has ended; end only after a clean read, from the next day; a canonical hash that is the same in every process.
    - `routine_version` (no deletes, by trigger), and `capacity_exception` of kind `away` (question 26).
    - `AddCapacityException` and `RemoveCapacityException` with undo, back to the previous ISO week (question 34).
- [ ] **P2-R2 — Adherence in Core** (plain; ~310 × 1.49 ≈ 462).
  - The day's template: version, variant order (away without an away variant, a version with a skipped variant: not judged), ladders applied.
  - LT2b's `DayBoundaries.resolve`, reused; the second-source mark, computed when read.
  - The bed from a Sleep entry, when no stored boundary gave one (Health's, dictated or, since U-19b-1, typed): its rule is decided at this slice's planning (from LT2b; owner, 2026-12-21).
  - Per block and day:
    - the states;
    - tolerances, with minutes claimed by one block only (question 32);
    - the counted class of the ledger, so native and workbook are never added;
    - running sessions;
    - the evidence rule (question 31);
    - paused lines from today on (question 33).
  - Week shares and metrics on judged days. Ladder suggestions on weeks under the current stage and the ladder's own variants. The "revise" fact.
  - DC's kind `routineBlockOpen`.
- [ ] **P2-RV — Routine views** (plain; ~400 × 1.49 ≈ 596; question 24). It needs a design round.
  - A **Routine** mode in X5's Time view (sidebar ⌘6), beside its Week mode, with a week table: blocks by days, states as facts, metrics against their targets, ladder suggestions.
  - Ghost blocks under the facts on Today's day rail.
  - The away toggle (⌘K and the day's menu).
  - The Demo routine (invented, in `fixtures/vault/` and `DemoVault`).

**Health**

- [ ] **H — The Health bridge** (risky: outside data and storage; ~492, two PRs).
  - [ ] **H1 — The reader, `BoundedText`, the live check** (~262 × 1.49 ≈ 390; re-sized at X1a's planning to ~212, as `BoundedFile`'s ~50 moved to X1a).
    - H1 adds `BoundedText` to X1a's `InputGuards` (owner, 2026-11-29), and reads its files through X1a's `BoundedFile` (X1a comes first since 2026-11-28).
    - The folder: `.notConfigured` without a bookmark, symlinks skipped, iCloud download status, near names and conflict copies counted, the newest 400 files.
    - The strict CSV, with the covered days on line 1 and one steps row per covered day (question 12).
    - Rows floored to the minute and split at midnight.
    - `moonshine-import health`, which prints counts only.
    - The setup doc for the shortcut: the fixed files and their rolling window, and that iCloud Drive keeps them end-to-end encrypted only with Advanced Data Protection, the owner's choice (owner, 2026-11-04).
  - [ ] **H2 — Sleep, storage and the import** (~230 × 1.49 ≈ 343).
    - The main sleep → wake and bed through LT2b's boundary-day function.
    - How a cell of `Every day` says that Health's time stands over a typed one (from U-19b-1; the typed one stays stored).
    - `Measurement` in ARCHITECTURE's shape.
    - Keys that survive duplicates.
    - Retention by day: a day is read only when every file covering it is readable (owner, 2026-11-01). A covered day with steps 0, no sleep rows and no workouts is `notRead(emptyDay)` and deletes nothing: a run on a locked phone looks exactly like that.
    - Workout labels stored and re-resolved when H's mapping of workout names changes; an unavailable mapping keeps everything.
    - The ledger's Health rule (question 11). It leaves `.unmapped` apart: X2's ledger never reconciles unmapped minutes, so an unmapped workout and unmapped workbook labels on one day both count (owner, 2026-11-29).
    - Settings → Sources → Health; its own 60-minute timer.

**Workbook**

- [x] **X1 — Workbook reader** (risky: parses outside data; ~305, two PRs; re-sized at their planning to X1a ~400 and X1b ~555. The group table above keeps the spec's raw estimates). New target `ExcelAdapter` on CoreXLSX (pre-approved, rule 7), with ZIPFoundation as a direct dependency for a bounded pre-read (question 14). X1a builds the shared file guard, `InputGuards`, which H1 reuses (owner's order of 2026-11-28).
  - [x] **X1a — Guards, the sheet list and the live check** (~139 × 1.49 ≈ 207; planned at ~400 × 1.37 ≈ 548, with the file guard moved from H1 and the pre-read's checks).
    - `InputGuards` with `BoundedFile` only: one read-only open that refuses a link at the file itself (`O_NOFOLLOW`; a link in a parent folder is followed), a cap on the bytes read, `fileMissing`, `fileUnreadable`, `fileTooLarge`.
    - The bounded pre-read of the bytes CoreXLSX then parses: entries, paths and real decompressed bytes counted, the CRC compared, every entry scanned for a DTD; only plain UTF-8 XML parts may reach CoreXLSX.
    - The sheet list: month sheets by a strict `YYYY-MM`, near-month names and other sheets counted apart; errors by stage, kinds only.
    - The live check moves here from X1b (owner, 2026-11-29): `moonshine-import workbook-sheets <file>` prints counts and error kinds only, to the owner's own terminal only, like `vault --paths`; the owner runs it once.
    - The formula-cell amendment of `docs/discovery/excel-contract.md` (2026-11-29), which X1b implements.
  - [x] **X1b — The grid and layouts** (~166 × 1.49 ≈ 247; re-sized at X1b's planning to ~555 × 1.45 ≈ 805: the formula's type and share id read by X1b's own pass, per-sheet results, and the workbook part's relationships read by that pass too, owner 2026-11-30). With it, `docs/discovery/excel-contract.md` gains "Reader limits" (question 21).
    - The formula-cell rule, with the `derivedCells` count, which joins X1a's live check. Array formulas follow their text (owner, 2026-11-30; the contract's amendment of that day).
    - CoreXLSX traps on an empty relationship path and on a repeated sheet `r:id` (`parseDocumentRelationships`, `parseWorksheetPathsAndNames`): X1b never calls either; it checks the sheets' `r:id` unique, and opens only parts the pre-read found parseable.
    - The worksheets and the workbook part's relationships are read by X1b's own streaming pass, CoreXLSX keeps the rest (owner, 2026-11-30): a relationship of a type CoreXLSX does not know is counted, never a failure.
    - A month sheet that cannot be read (its part, its cells, no layout, or a layout that disagrees with its month) is that sheet's problem; the other sheets are read. Two month sheets on one part fail the whole read.
    - The live check's grid line, counts only: layouts, sheets not read by kind, other relationships as known and unknown, and over rows whose label starts with a space (the contract's item rule, which the grid line keeps after X3; X3's `workbook` prints the counts by row kind) derived cells, resolved followers, fallbacks, and cells that are not whole numbers, have no cached value or hold another value (owner, 2026-11-30: rounding is decided after the live run).
- [x] **X3 — Workbook rows: the mapping file, row kinds and the port** (risky: parses outside data; ~200 × 1.49 ≈ 298 in this spec; planned at ~720 × 1.45 ≈ 1044, under the owner's ~1050 for X3 alone, 2026-12-02).
  - [x] The `TimeSource` port and its typed read (`WorkbookSnapshot`, moved from X2).
  - [x] The mapping file (bounded YAML; versions by first month; a label, optionally within a section and a group, to a line key, Life ops with an optional category, or `ignore`). It can start from the owner's summary sheets, which already pair each group with a budget line: the owner copies that pairing into the mapping file. No workbook data enters the repository (owner, 2026-11-28). Its format: `docs/discovery/excel-contract.md` § Mapping file.
  - [x] Row kinds by label; minute cells through X2's `TimeEntry` checks (`TimeEntry.validated`, with the cell's `SourceKey`). Two cells that give one key are the reader's problem. Decided at planning (owner, 2026-12-02):
    - sections are the headers the mapping lists, every other header is a group, with no all-caps rule;
    - the indicators marker is a list, and the first row matching one starts the indicators;
    - minutes above zero in a header row are a problem, so the month is not clean;
    - unmapped labels are counted as distinct (section, group, item) triples over the whole workbook, and a rule with a section matches only rows in that section.
    - PR #87 round 1 (owner, 2026-12-03): an indented row is always an item, the markers and the section list applying only to rows that are not indented; any cell but text and zero in a header row is a problem (`headerValue`), and in an unlabelled row too, while an unlabelled row of text or zeros is ignored and counted; a rule's section must be listed, and a rule's group label may not be a listed section; prefixes compare whole characters.
  - [x] Context and indicator rows are recognised and ignored (owner, 2026-11-04). Ignoring them does not make the month partial, and a recognised row that is not imported does not count as skipped under the retention rule. `docs/discovery/excel-contract.md` says so from this spec's PR.
  - [x] `unmapped` entries (question 15); `moonshine-import workbook <file> <mapping> <vault>`: the vault for the budget note's line ids (owner, 2026-12-02), with the lines' state printed and `unknownLine` not conclusive on an incomplete read.
  - A row mapped to a nested line (ADR-0019, `excelRowMovedToParent`) waits for the slice that brings nested lines (`within`): no line has a parent line yet.
- [x] **X4 — The workbook in the store and the import** (risky: changes what is stored; ~150 × 1.49 ≈ 224 in this spec; planned at ~776 × 1.45 ≈ 1125, two PRs under the owner's split rule of 2026-12-05: split only above ~1050, stop at ~1100 while building). Live check: two months as arguments (owner, 2026-11-30, PR #85 round 1), for the workbook acceptance (§ Acceptance).
  - [x] **X4a — The store, the trigger, the port and the live check** (~510 × 1.45 ≈ 740).
    - [x] Replacing `excel` entries by key, in LT2a's table, under the retention rule (`WorkbookStoreChange`): a changed value is removed and inserted under a new id; only a clean month removes; a month not read, without a mapping version or absent keeps everything. A month with a stored row that does not read is left alone and counted; a row with no day leaves nothing alone, and if its key collides the store refuses the change, shown as `notStored` (owner, 2026-12-05). LT2a's `UnreadableRow` is not widened.
    - [x] `ImportService` reads again when the workbook or the mapping file changed. The cache is keyed on both files' modification time, size and inode, and on the lines map (owner, 2026-12-05: a line added to the budget note reads again a month that had `unknownLine`; the inode tells a file replaced on save). It is kept in memory, so the first import after a launch reads the workbook; X4 does not migrate. The stamps are taken before the read, and the key is recorded only after the store took the read, so a read that fails mid-save is retried.
    - [x] The workbook step is its own method on `ImportService`, run after the task import commits (owner, 2026-12-05): while OmniFocus is not running, or the task import fails, the workbook is not imported either (superseded by U-17, architect for the owner, 2026-12-31: then it is read alone, on the stored lines; `docs/specs/phase-1-see.md` U-17, ADR-0011's amendment of that day); a trigger of its own (X5 or later) needs no type change. A workbook problem never fails the task import; its kind is kept in memory (`workbookStatus`: unavailable by kind, `notStored`, or stored with counts).
    - [x] `TimeSource` has `stamps()` (one stat each, nothing opened) and `read()` (the mapping file first, then the workbook), and `ImportService` takes it with no default. For the workbook, a refused open or stat is `permissionDenied`, and a dataless file (`SF_DATALESS`, kept only in the cloud) is `notDownloaded` and is not opened, since the open would download it (not seen live yet). The dataless check is one `lstat` before the open, so it is best-effort: a file evicted between the two is opened as it is, as the vault's files are (owner, 2026-12-05). The mapping file is opened without that check, and any problem with it, a refused open included, is `mappingInvalid` (missing: `mappingMissing`).
    - [x] Paths from the data folder (S4-4c): the mapping file is `excel-mapping.yaml`, a fixed name.
    - [x] The live check, `moonshine-import workbook-import <file> <YYYY-MM> <YYYY-MM>`: on a copy of the app's store made in a folder inside the data folder and removed at the end and on any error; two imports, the second on a fresh step so it reads the file again, with the `changes` rows counted; per typed month its outcome (clean, not clean with its problem count, not read, no mapping version, absent, left alone), each line's total by its budget-note key, Life ops' and the unmapped totals, read back from the copy, and the derived cells of its item rows; and the step's seconds. Line keys are printed in the owner's terminal only: a tty-only exception to § Rules this phase adds (kinds and counts only), like `vault --paths` (owner, 2026-12-05).
  - [x] **X4b — Settings → Data and the status bar** (~266 × 1.37 ≈ 364, the factor at X4b's branch point): the workbook, chosen in Settings → Data as a bookmark, like the vault; the workbook row (its name only, `Choose…` with `.xlsx` by extension, then an import as ⌘R), a security-scoped bookmark resolved per import, the status bar's short reason (never for `notChosen`) and the Settings row's next step, in EN and RU (`design/screens/settings.md` § Data, `design/copy.md` § Live source). A bookmark that no longer resolves reads as the file not found. Two sentences the plan did not word, confirmed by the owner (2026-12-07, PR #89 round 1): months left alone (`Some workbook months kept as they were`, X4a's `leftAlone`), and a file whose bookmark cannot be made (`Couldn't keep this file — choose it again`). `notStored`'s next step holds when the refusal repeats: `⌘R tries again; if it repeats, a stored entry may be damaged` (a damaged stored entry's key is refused on every ⌘R; no kind of its own, owner). The workbook is read only after a task import commits (X4a), so while OmniFocus is not running the row and the status bar keep the last step's words (superseded by U-17, architect for the owner, 2026-12-31: the workbook is then read alone, and the row and the bar say what that read found).
- [x] **X5 — Time view: the week of hours** (plain; ~400 × 1.49 ≈ 596; risky since the owner's decision of 2026-12-12, which put Demo's invented workbook in it: ~795 × 1.17 ≈ 930, one PR). Its design round's answers are in `design/screens/time.md` § Week, "Decided for X5".
  - The Time view's shell (sidebar ⌘6) with the Week mode of `design/screens/time.md` § Week, over every stored source through X2's hours ledger; P2-RV adds its Routine mode beside it (order of 2026-11-28).
  - Lines by days, the Week and Budget columns, Life ops by category, Not mapped.
  - By the clock and In parallel from the timer, dictation and Health entries. At X5 only workbook entries are stored (LT4, TM1 and H2 come later). By the clock, In parallel, Not tracked and Intervals need clock times or day boundaries, which the workbook does not have: all four are absent, not zero, while no entry has clock times (owner, 2026-11-29, PR #80 round 1); X5's design round may revisit how the absence looks, not whether the numbers exist. The two-sources mark shows once native minutes exist. Both are tested with invented entries. An estimate is never shown (the ledger's display figure).
  - The two-sources mark, without choices.
  - Demo's invented workbook (owner, 2026-12-12): a time source in `MoonShineFixtures` with `design/demo-data.md`'s Week 40 minutes, Monday to Thursday, and one unmapped label, wired in `DemoEnvironment.swift`. A workbook has no clock times, so Demo shows no clock totals and no two-sources cell until TM1.

**The day from aTimeLogger** (owner, 2026-12-20): from 2027-02-01, until the iPhone captures time (3b).

- [x] **AT — aTimeLogger's exports** (risky: parses outside data, stores; ~1570 raw × 0.82 ≈ 1287, two PRs). The contract: `docs/discovery/atimelogger-contract.md`; ADR-0016, amendment 2026-12-21.
  - [x] **AT-a — The reader, the rules and the live check** (~920 × 0.82 ≈ 754). Stores nothing.
    - [x] The source `atimelogger` and its key; the port `TimeLogSource`; the target `TimeLogAdapter`.
    - [x] The export's records, the mapping file (`from`, `time_zone`, `activities`), and records into entries by day: the split at midnight, both clock changes, `clockShifted`, which export gives a day, the night pieces.
    - [x] The live check, `moonshine-import timelog <folder> <YYYY-MM-DD>`, for the owner's own terminal only: counts, kinds and the typed day's minutes, on a copy of the app's store; no activity, line or file name.
  - [x] **AT-b — The store, the import and Settings** (~650 × 0.82 ≈ 533; re-sized at its branch point, 747 × 1.11 ≈ 829).
    - [x] The stored key, the change by day, the step after the workbook's; `from` moved later; only days with nothing stored are written while an export is not read.
    - [x] Settings → Data: the exports' folder, its reasons, and how many entries an import removed; the status bar.
    - [x] The inspectors of Time and the year review list aTimeLogger's activities, each side under its own total.
    - [x] `until` in `excel-mapping.yaml`: the workbook import's last day; stored `excel` rows after it go.
    - [x] The live check, `moonshine-import timelog <folder> <YYYY-MM-DD> [<YYYY-MM-DD>]`, imports twice into the copy and reads the days back, for the acceptance below.

**Timer, the rest**

- [ ] **TM4 — Today: the Tracked lane and Today so far** (plain; `DayBalance`, its "since" from the day's wake boundary; ~400). Time's Day has its own bar since TD; TM4 brings the lane and `Today so far` to Today.
  - The fold rule for the Tracked lane is TM4's to decide (owner, 2026-11-30, U-1): U-1 folds the Plan rail's past rows beyond the last 6, and `DayRail.folding` returns a whole rail, so the Tracked lane's fold is left open.
- [ ] **TM5 — Time view: Day's editing** (~500). `EditTimeEntry`, `SplitTimeEntry`, `DeleteTimeEntry` and the overlap choice; the commands are risky, the view is plain. The Day itself comes with TD, read only.
  - Restore by id (owner, 2026-11-29, LT2a planning): an undo of a removal brings back the same row, through one more `TimeChange` field and no migration. It came with U-19a (`docs/specs/phase-1-see.md` → U-19a), before TM5, with the change and the delete of a typed or dictated entry (`editEntries`, `deleteEntries`). A removed row's id stays `idTaken` for an insert: only a restore brings it back (owner, 2027-01-01, U-19 decisions Q3; it replaces "then `idTaken` on a removed row's id changes").
  - TM5 keeps editing in the Day view, `SplitTimeEntry`, the overlap choice and the commands for the other sources.
- [ ] **TM6 — Settings → Time, Life ops categories, and the budget-note keys** `portion_h_day`, `break_after_min`, `check_after_h` (vault contract §1; ~350; risky for the keys).

**Plans and forecast**

- [ ] **F1 — Plans in Core** (plain; ~260 × 1.49 ≈ 387). Steps, estimates, effort levels (normal from the budget, ADR-0006; the line's template minutes shown beside it, question 28), capacity.
- [ ] **F2 — Plans in the store, with commands; measurements for metric steps** (risky; ~240 × 1.49 ≈ 358).
- [ ] **F3 — Plan editor** (plain; ~450 × 1.49 ≈ 670). It needs a design round.
- [ ] **F4 — Forecast engine: calibration and Monte Carlo** (plain, Core; ~400 × 1.49 ≈ 596). ADR-0006 § The engine and § Confirmation.
- [ ] **F5 — Forecast snapshots, weekly** (risky: storage; ~150 × 1.49 ≈ 224).
- [ ] **P2-RC — Line charts: plan, template and fact** (plain; ~300 × 1.49 ≈ 447; cut candidate 1, cut on 2026-11-01). One axis per line and week (ADR-0023 § Views).

**Vault-backed, last**

- [ ] **P1 — Memos on Today** (risky: parses vault notes; ~400 × 1.49 ≈ 596, two PRs; ADR-0018; cut candidate 2, cut on 2026-11-01). Cut, so Practice lines brings the `moonshine` scanner itself.
- [ ] **PL — Practice lines** (risky; ~350 × 1.49 ≈ 522, two PRs; ADR-0019). These paths follow nested lines to their parent:
  - a workbook row or a Health workout mapped to a nested line is recorded on its parent, with `excelRowMovedToParent` for the workbook (ADR-0019);
  - the line lists of Log by text, the timer and the routine skip nested lines;
  - `floorOpen` skips nested lines and lines measured by entries.
- [ ] **Q — Quotas** (risky; ~300 × 1.49 ≈ 447, two PRs; ADR-0020). With it, DC's `quotaTime` is offered.

**Beside the order**

- [ ] **BK — a backup of the store, and a CSV export of time entries** (risky: copies stored data, writes and deletes files outside the data folder; ~880 × 0.82 ≈ 722; owner, 2026-12-21). Needed before 2027-02-01, when the workbook becomes an archive and the store the only full record of the owner's time.
  - [x] **Backup** (ADR-0002, amendment 2026-12-21; `design/screens/settings.md` § Data): a folder chosen in Settings; a copy every 6 hours while the app runs and on `Back Up Now`; the 30 newest days and each month's first copy kept, nothing deleted when time entries drop by more than half, against the newest copy or any copy that would go; copies named with their UTC offset and ordered by the instant; copies and exports readable by the owner's account only; a folder in a vault, a git checkout or the data folder, or one that cannot be checked, refused; a problem in the Settings row and the status bar. Live only.
  - [x] **Restore** is a manual step in `docs/setup/backup.md`, tested on a temporary store.
  - [x] **Export**: File → `Export Time Entries…`, a CSV of the entries of chosen days with 15 columns (`docs/setup/backup.md`); rows that cannot be read are counted in the message, never left out silently.
  - [ ] **The owner's live check** (counts only): a copy appears in an iCloud Drive folder, which is not refused; reopening the app makes no second one within 6 hours; the copy opens with `sqlite3 -readonly` and counts the same live entries as an export of all entries; the size of a copy, as an order of magnitude.
  - Follow-ups: CLAUDE.md rule 5 names the backup folder and exported files (the architect, before the cutover); iCloud's upload state in the row, if cheap.
- [ ] **BH — what was planned, kept** (risky: a parsed vault key and stored data; ~402 × 1.27 ≈ 511, the factor at `f5f4757`; owner, 2026-12-25, `design-lines-decisions.md` 1 and 2, `bh-decisions.md`). Wanted in `main` before 2027-01-01, when the new year's budgets are written.
  - [x] **`sleep_h_day`** in the budget note (vault contract v0.9): hours a night, above 0 and at most 24. An invalid value is its own `invalidValue`, and the lines are read all the same. Until there is one, sleep is "as slept"; an invalid value keeps the last recorded sleep, and on the first record it is none.
  - [x] **A record of the plan:** each line's state, `budget_h_week` and `floor_h_day`, and `sleep_h_day`, from the workspace's local day of the read. A new record only when a clean read finds a change (order included); one record a day, the last; a change undone on its day leaves none. A clean read: the note read, one marked note, no line skipped.
  - [x] The record holds the lines as the import stores them (owner, 2026-12-25): the note's lines in note order; under a held removal, the lines read with their new numbers and the held lines as stored, in the stored order. The approval's record leaves the held lines out, dated that day. So an edit that drops more than three lines writes none of them as gone until the owner approves; one that drops one to three lines is a clean read, and records them as gone, as the store removes them (S4-4e).
  - [x] Kept by line id. A changed key is a new line, and nesting is not recorded until PL adds it, with a migration of its own; records before PL hold none, since none was read.
  - [x] Outside `changes` (owner, 2026-12-25; ADR-0002, amendment 2026-12-25), held in every backup copy, not in the CSV. A restored copy loses the records made after it (`docs/setup/backup.md`).
  - [x] `PlanHistory.plan(on:in:)` answers "the plan on day D" and says when D is before the first record, through `PlanStore`. A day covered by a stored record that does not read back is unknown, and the answer names that record's day (owner, PR #128 round 1). L-3 reads it; no screen does now.
  - **A known limit** (owner, 2026-12-25; no code): a clock behind the newest record writes into that record's day, so if the Mac's clock was once far ahead, a record stands in the future and later changes go into it until that day.
  - Follow-ups: L-3, the first reader of the record, and L-1b, which shows sleep in the band (`Claude outputs/design-lines/` until their entries are written); with L-1b, CLAUDE.md rule 8 and `principles.md` rule 6 name `sleep_h_day` among the vault values that may say "hours" (owner, 2026-12-25).
  - [ ] **The owner's live check** (counts only): after the first import of the year, one record; a second import with no edit adds none; an edited budget adds one, dated today; the live check prints `sleep_h_day: present`. The first import: checked (owner, 2026-12-26); the other three wait.
- [x] **L-1 — The week's account above Lines** (owner, 2026-12-25: "the account comes first", before LT2c-4, since the budgets of the new year are set with it; ~485 × 1.11 ≈ 538; `lines-2.md` § 1 The week, which PR #127 brings into `design/`). A band above today's table, `Plan` over `Average` on one scale of 168 hours; the table is unchanged.
  - The plan: a line's week is `budget_h_week` wherever the note gives one, else seven floors; a paused line, a floor of 0 and a line with neither add nothing; `parentLink` is not nesting, and a held line counts (owner, 2026-12-25). Sleep is as slept in the same weeks, and nil without sleep in the average; L-1b shows the owner's own number, which BH records.
  - The average: the seven whole ISO weeks before the running one, from seven data days on (`PeriodHours.dataDays`'s rule); fewer is `So far`, at most seven days, up to the last day with hours (owner, 2026-12-27, PR #129 rounds 1 and 2), with no sleep in the plan; no hours at all leaves the plan. The hours are the ledger's, so one subject on one day is never added twice.
  - Its parts less in parallel always make the days' minutes: sleep, each line (paused last, then the lines no longer in the note as one piece), Life ops, Leaks, Not mapped, Not tracked. Not tracked is the day less the clock's union and the minutes without clock times; a clock past the days' minutes (the autumn hour) is in parallel (owner, 2026-12-25).
  - The chosen line's piece and graduation in `accent`, a click on a piece chooses its line, tooltips, two VoiceOver sentences, `Budget note` (⌘↵), and the note when hours can't be read.
  - Deferred to L-2 (PR #129): the two right-hand numbers standing over each other (`lines-2.md` § 1), and the band's numbers in semibold (`components.md`); the band draws them in one regular style.
- [ ] **HZ — Horizons** (owner, 2026-12-25 and 2026-12-29; `design/screens/horizons.md`, `hz1-decisions.md`): one page from this quarter to a lifetime, a ladder of phrases over a row for each line. Beside the order and outside the totals of § Timebox, as BK is; after BH and LT4a, before U-11. Two PRs:
  - [x] **HZ-1 — The key `essence` and Core** (risky: a parsed vault key and stored data; ~568 raw × 1.03 ≈ 585, the factor at `4693d17`; plan `Claude outputs/next/p2-hz1-plan.md` revision 2). `horizons.md` § What it needs from Core. No screen.
    - `essence` on a line and on a `quarter_focus`, `year_artifacts`, `horizon_corridor` or `lifetime` note (vault contract v0.10): 1–120 characters, at most 1 KiB, no C0 control, DEL, U+0085, U+2028 or U+2029, and one character that is neither white space nor default-ignorable (PR #135 round 1, owner). A bad value skips nothing: the line or note is read without it, with `essenceInvalid`, and a read of `lines:` stays clean. A corridor's target years and a quarter note's `focus` ids are kept.
    - Stored in the rows' `attrs`, with no numbered migration, as U-5 and R1 (owner, 2026-12-29). The store writes and reads back only what cannot drift (the bytes, the controls and the separators), and the reader alone counts the 120 characters: a system that counts them otherwise never locks the store, nor erases a stored phrase (PR #135 round 1). Notes kept from an import in another zone are read inside their periods, so their years and quarters stay.
    - `HorizonsPage`: the rungs (the quarter's and the year's notes by the review's rule; every current corridor and lifetime with no `line` that ends after the shown quarter begins; a corridor whose period lies inside one calendar year stands as that target year, PR #135 round 1, owner), the rows by tier with pairs of a year cell and a quarter cell, `stays(with:)`, and the stepper's quarters, which always hold the default quarter.
    - The default quarter: the running one; in its last 21 days the next one, when that has a note of its own or begins a new year that has a note (owner, 2026-12-29).
    - A second step for the same goal in one row stands under the first, with an empty year cell, and so does a second step for another row's goal; a step that serves none takes a free cell only beside a goal of its own row (the author's decision, 2026-12-29).
    - Demo: a lifetime note and three with one target year each, the corridor's phrase on its 2026–2030 corridor, `essence` on its year and quarter notes and the reasons of ten lines; Italian and `Long horizons` stay without one.
    - Waits: nested lines (`horizons.md` § The rows), until PL records nesting.
  - [x] **HZ-2 — The screen**, with ⌘0 and the sidebar (risky: a new folder and the opener's ⌘↵; one PR under the risky limit of ~1,300 of 2026-12-30; ~982 raw × 1.13 ≈ 1,110, the factor at `4cc66d9`; plan `Claude outputs/next/p2-hz2-plan.md` revision 2 with `hz2-decisions.md`). `horizons.md` whole; the owner looks at it in Demo before the merge.
    - The ladder and the rows by `HorizonsPage`; one left edge for the phrases and the reasons at every width, in both languages; the phrases' sizes by one ratio; the far rungs light in large type.
    - The size by § Whole in the window: a pair, the ladder pinned over scrolling rows, or the whole page scrolling. `ViewThatFits` over the candidates was measured too slow, so the text's heights, measured once for a width, choose; only the chosen candidate is built.
    - Following a thread by `stays(with:)`; a choice made on another page counts as nothing chosen. The arrows over a grid of items, over empty cells and up the ladder; ⇥ between the ladder and the rows; ↵ and a double click open, ⌘↵ opens the note in Obsidian.
    - A goal of another row: its line's emoji, else the line's name, and `•` for a goal without a line; never a blank cell (owner, 2026-12-30).
    - The shown quarter, the choice and an open Line detail last while the window is open and are reset between Demo and Live; ⌘0 on Horizons goes back to its default quarter with everything lit; with no rung the subtitle is the shown quarter (owner, 2026-12-30).
    - Waits: Settings → Data's line for a phrase that can't be taken, until Data lists problems by note (owner, 2026-12-30); the live check counts them.
  - [ ] **The owner's live check** (counts only): `moonshine-import vault` shows the phrases on lines and notes with invalid 0, and the notes that keep target years and focus ids.

**Outside the phase**

- [ ] **TR — Time reconcile** (ROADMAP row; risky: changes what is stored; ~300 × 1.49 ≈ 447).
  - The four choices, the stored decision per unit, the reconcile list and `Two sources · N` (`design/screens/time.md` § Two sources).
  - Nothing is lost while it waits: the native entries count and the pairs stay open (ADR-0016, amendment 2026-10-28).

## Cut list (first to cut first)

**A cut item is out of phase 2** (owner, 2026-11-01). It comes back only through phase 3's planning, or through the timebox review if there is room.

1. **P2-RC, line charts of plan, template and fact** (raw 300). The week adherence table (P2-RV) and the hours table (X5) already show the facts.
2. **P1, Memos on Today** (raw 400). Practice lines then brings the scanner.

Next if the timebox review needs more: 3. Q (300), then PL (350), to after the phase. 4. TM5's editing beyond `Change` and `Delete`.

## Pending design rounds (each before its slice)

- **Before LT4:** the Log by text window: the text field, the confirm list, every problem LT1 defines, the wake and bed rows; copy in EN and RU. Done 2026-12-24 (`design/screens/log-by-text.md`).
- **Before DC:** the checkpoint notification (one or two items, `Not today`, `Later`), the card, the in-app "turn it off?" row, Settings → Checkpoints; copy under the tone rule.
- **Before P2-RV:** the routine week table (states as facts: `6:52 · 22 min after 6:30`, `30 of 45 min`, no time, no data), ghost blocks on the day rail, ladder suggestions and the "revise" fact, the away toggle; copy in EN and RU; no "skipped" or "missed" in either.
- **Before X5:** the week table with workbook and Health entries: Not mapped, the unmapped list. Done 2026-12-12 (`design/screens/time.md` § Week, "Decided for X5").
- **Before F3:** the plan editor.
- **Before P2-RC** (cut from phase 2): the charts of plan, template and fact.
- The existing items of `design/README.md` § Pending design rounds, "Before phase 2" (`design/README.md:331-336`; its items 1 and 2 are My take's, cut from phase 2) and "Before the Practice lines and Quotas slices" (`:344-346`).

## Changes to other documents, made with this spec's PR (dated 2026-11-01)

- **ADR-0005:** a dated amendment: provider and model are configurable; the port is provider-neutral; a model per feature; a key and a consent text per provider; the CI network rule per AI adapter target (§ Decided, Q8).
- **`docs/ROADMAP.md`, phase 2's row:** the timebox and the order; Log by text first and the first native slice; DC in the phase; the routine, Health and P2-RV slices; F6 and N1 cut; the iPhone capture question (`docs/ROADMAP.md:31`) answered.
- **`docs/method/forecast.md`:** phase 2's row in § Stages and the arithmetic above in § Basis.
- **ADR-0016:** dated amendments:
  - the sources `dictation` (stated) and `health` (measured);
  - wake and bed as day boundaries, with Health first;
  - `session` from TM1.
- **ADR-0013:** a dated amendment. A capture is interpreted before the Ask phase as a `confirm` command, with consent for cloud AI from LT3.
- **ADR-0006:** a dated amendment: the Board's capacity seeded from the routine template (phase 3).
- **`docs/ARCHITECTURE.md`:**
  - the ports gain `HealthSource` (question 36);
  - the domain table gains `Routine`, `RoutineVersion`, `CapacityException`, `DayBoundary` and `Measurement`, in ARCHITECTURE's shape.
- **CLAUDE.md rule 8:** the routine's block durations join the numbers the owner sets himself (question 35).
- **`design/tone-glossary.md`:** "skipped / пропущено" among the banned words, with P2-RV.
- **New ADRs:** ADR-0022, ADR-0023 and ADR-0024 added as proposed, with their rows in `docs/adr/README.md`.
- **Vault contract:** `routine` and `principle` reserved in §5, §6.4 in P2-R1a, the principle format reserved for phase 4.
- **Review round 1** (owner, 2026-11-04): `docs/discovery/excel-contract.md` (context and indicator rows ignored, X3); ADR-0017 (checkpoints in the notification planner, ADR-0022); ADR-0005 and `docs/ARCHITECTURE.md` (the endpoint rule); the screens and design notes that still called Timer (Mac) the last slice or My take the first native slice.

## Acceptance

- **Demo:** fresh clone → `scripts/xcbuild.sh build` → run → Demo mode works without OmniFocus, a vault, a workbook, a Health folder or an API key. Demo shows invented hours, an invented dictation, an invented routine with its adherence, and invented plans.
  - [x] Invented hours: workbook hours only, since X5 (owner, 2026-12-12). Demo's timer entries, and with them its clock totals and two-sources cell, come with TM1.
- **Log by text:**
  - an invented dictation gives the times the code computes;
  - no value only the model read goes unmarked;
  - nothing reaches the model before consent;
  - the capture is stored before the request (LT3);
  - undo removes exactly the confirmed entries and the day boundaries dictated with them.
- **The routine:**
  - the owner's routine note reads with no problems;
  - four weeks of adherence in the week table match what he remembers of those days, checked by him on his screen;
  - a day without data reads as "no data", never as a lapse.
- **Health:**
  - a week of the owner's day files reads;
  - the owner runs the shortcut once with the phone locked, and the result changes nothing that is stored (H's live check; owner, 2026-11-01);
  - wake and bed match his phone's sleep view for those days;
  - a second import writes no `changes` row.
- **The workbook:**
  - for two months the owner picks, each line's monthly total equals his workbook's own sum for the mapped labels, less the derived cells of that month's item rows (owner, 2026-11-29, PR #81 round 1; `docs/discovery/excel-contract.md`, the amendment of 2026-11-29). Checked after X4 (owner, 2026-11-30, PR #85 round 1): X4's live check takes the two months as arguments the owner types, and prints for each its line totals by line key and the derived cells in its item rows, sums and counts besides the keys (the tty-only exception of X4a, § Rules this phase adds), so it names no month the owner did not type. X1b's grid line stays one count over all month sheets; when it is 0, the derived part of this check is void;
  - a second import changes nothing;
  - a month that fails keeps its entries.
- **aTimeLogger** (AT-b's live check, the owner's; owner, 2026-12-21, PR #112 round 1):
  - for one full day and one full week the owner picks, MoonShine's By the clock matches aTimeLogger's own total for the same range, within one minute per entry. Its total counts overlapping time once, so it is compared with By the clock, not with tracked minutes. What still differs equals the parts of night records outside the range;
  - a second import changes nothing;
  - an entry corrected in aTimeLogger is corrected after the next export and import;
  - an entry deleted in aTimeLogger is gone after the next export and import.
- **Plans and forecast:** ADR-0006 § Confirmation.
- **Timer (Mac):** of ADR-0016 § Confirmation, the Core tests, the nudge tests, the check-mark tests and the timer-slice acceptance. The rest is tested later: the reconcile tests with Time reconcile (TR, right after the phase), the assistant tests in the Ask phase (phase 4), the calendar tests with the slice that builds `calendar` entries (reserved, § Non-goals). Also the acceptance lists of `design/screens/timer-mac.md` and `time.md`; one working week tracked and compared by the owner with his workbook.
- **Day checkpoints:** ADR-0022 § Confirmation.
- **Speed:** the UI renders from the local store, any view in < 1 s.
- **Write and import checks:**
  - no write API to OmniFocus, the vault or EventKit (`scripts/check-vault-writes.mjs`);
  - the network API only in the AI adapter target, and nothing in Core names an AI vendor or a model id (LT3's two CI checks; AP2 passes them);
  - Core imports none of CoreXLSX, ZIPFoundation, XMLCoder, Security or UserNotifications (`scripts/check-core-imports.sh` gains them).
- **Tone:** the rules of CLAUDE.md rule 8 pass a copy review in English and Russian.

## Decided (owner, 2026-11-01)

The 36 questions below are accepted as proposed, with these exceptions:

- **Q8, the model.**
  - **Defaults.** The proposed models are the starting defaults. LT3 runs them on an eval of about 20 invented dictations (accuracy against cost) and records the result in its PR. If they don't do well, the default changes. **Measured (LT3c, owner 2026-12-27):** the default is `claude-sonnet-5-6` at `low`, chosen among four models by the eval (§ LT3c).
  - **The main requirement is that provider and model are configurable**, because other users will want other models (ADR-0005, amendment 2026-11-01). The cut and the eval command may change at LT3's planning; the configurability may not.
    - The `AIProvider` port in Core is provider-neutral: a request with a JSON-schema output, and a typed reply. Nothing in Core names a vendor.
    - Settings → Assistant lists the providers and keeps a model id per **feature** (Log by text now; checkpoints L2 and the routine assistant in phase 4). Each provider has its own key in the Keychain, and its own consent text. The endpoint's label and URL rule decided here were changed in review round 1 (owner, 2026-11-04): § Rules this phase adds, the endpoint rule.
    - LT3 ships one adapter, the Claude API. A small slice right after LT4, **AP2**, adds an OpenAI-compatible adapter with a configurable base URL. That also covers local servers such as Ollama or LM Studio.
    - Not "a weaker model never gives wrong data": swapped minutes between two activities pass the span check (critic, 2026-11-01). Every value is a checked span, shown beside its span highlighted in the owner's text; spans out of order against their activities are flagged (`spansOutOfOrder`); nothing is stored without the owner's confirmation. A weaker model costs more corrections, whatever the provider. LT1's checks do not prove that a value belongs to its activity: swapped minutes between two activities pass the span check, and the confirmation is the guard.
    - The eval set and a CLI command (`moonshine-import eval-dictation --provider … --model …`, counts only; since LT3c, `--details` also prints a failed case's rows of the invented set) run against any configured model, so a user can check his choice.
    - CI's network rule allows the network API in the AI adapter target only, not in one file.
- **Q30, the evidence base:** ADR-0024 takes the owner's revised format.
  - Evidence with design, status, level and outcome replaces the single grade; claim and conditions stay in frontmatter; citations are structured and verified only by the owner's date.
  - The rule catalogue (ADR-0024 § The data-rule catalogue) is built in phase 4. Its "after H", "after X2" mean the earliest a rule can be built, not when it is built; nothing from the catalogue lands inside a phase-2 slice.
  - The session kind is a new open question (37, below), decided at TM1's planning; dictation does not capture it in phase 2.
- **The critic's owner items (2026-11-01):**
  - Health on a locked phone: a day is read only when every file covering it is readable; a covered day with steps 0, no sleep rows and no workouts is `notRead(emptyDay)` and deletes nothing; H's live checks include one run with the phone locked, which changes nothing stored.
  - `manual` and `calendar`: out of phase 2, kept as reserved source values, with the calendar-based nudges (Non-goals). Reversed for `manual` in the add-time window only (owner, 2026-12-21).
  - ADR-0024's data rules: phase 4.
  - The session kind: decided at TM1's planning; dictation does not capture it in phase 2, so LT1a's schema stays as planned.
  - HealthKit: open item 38.
  - AP2 and the timebox: the timebox stays ~2027-01-27; the timebox review decides (after X5 since 2026-11-28).
- **Q22, starting before the gate** (owner, 2026-11-29): X2 started before the ~2026-12-04 gate, while phase 1's last PR was in review; phase-2 slices run beside the week of use (§ Gate, question 22).
- **Q1, Q2, Q13: confirmed.** The order "time capture first" stands; reordered by the owner on 2026-11-28, the workbook import first (§ Slices). The timebox runs until ~2027-01-27, with cuts P2-RC and P1. No iPhone capture before 3b.

## Open questions

37. **A session kind on time entries** (retrieval, reading, struggle; owner, 2026-11-01). Two of the owner's principles need it (ADR-0024 § The data-rule catalogue: `retrieval_share`, `hard_block_reading_share`). Should the timer and the dictation capture it? It could be a field on `TimeEntry`, a tag, or left out. Decided at TM1's planning, and left out of X2. Dictation does not capture it in phase 2, so LT1a's extraction schema stays as planned (owner, 2026-11-01).
38. **HealthKit in 3b** (owner, 2026-11-01). In 3b the iPhone app reads HealthKit, and its records sync to the Mac. That makes Health the first source imported on a device other than the Mac, against ADR-0010's "the Mac is the only importer". An open item for 3b's planning, with an ADR-0010 amendment then; the Health bridge stays until it is decided.
39. **`output_config.format` for the Haiku model** (review round 1, 2026-11-04). The default model ids match Anthropic's current model list; whether the cheaper one takes the JSON-schema output field is checked when the assistant's provider slices are planned (LT3, AP2). If it does not, its default changes. **Answered at LT3's planning (2026-12-24): yes**, `output_config.format` needs no beta header and `claude-haiku-5-5` is supported (Anthropic's structured outputs page); on the 5.5-class models an enum's case is not guaranteed and optional properties can be skipped, which LT3a's schema allows for.
40. **The owner's activity names for the model** (owner, 2026-12-22; LT1's planning). Q7 sends the line and category keys and names only. Should Log by text also send the activity names the owner uses (the aTimeLogger mapping's, the typed ones), so the model's candidates match his words? Decided at LT3's planning, with the file that holds the spoken names (LT1, § Slices). **Decided (owner, 2026-12-24): yes**, under their own switch, named in the consent; only names that have a line or a category, at most 200, most used first; the model may return one of them, which code checks, and the entry stores that name, shown beside the owner's word, which he can keep instead (LT3d). No file of spoken names. Narrowed (owner, 2026-12-26, PR #127 round 1): none on a line left out; a name known under several lines goes only when none of them is left out, and when in doubt it does not go.

## The questions of revision 2, with their proposals

All decided on 2026-11-01 as proposed, except as § Decided says.

1. **The order** — proposed: the owner's order above, plus P2-RV right after P2-R2 and P2-RC after F5, with TR after the phase. Confirm.
2. **The timebox** — proposed: until ~2027-01-27 with cuts P2-RC and P1; TR after the phase.
3. **Checkpoint times** — proposed: fixed 13:00 and 16:00; on a late day a checkpoint moves to the day's start + 3 h (ADR-0022, question 1).
4. **Checkpoint kinds** — proposed: all six (with `routineBlockOpen`), each with its own switch; `workShare` only once the owner sets its share (ADR-0022, question 2).
5. **What L2 may send to the model** — proposed: the delivered checkpoint's facts and the line names, under consent (ADR-0022, question 3). ADR-0024 adds the principle corpus.
6. **Checkpoint daily limit** — proposed: 3, settable 0–3; from 3b one limit across devices (ADR-0022, question 4).
7. **What Log by text sends to the model** — proposed: the dictated text, and the keys and names of the lines (not nested) and of the Life ops categories; nothing else. Amended at LT3's planning (owner, 2026-12-24): a line the owner leaves out of the model is not sent, its key nor its name; with the names switch on, the owner's activity names that have a line or a category, at most 200 (question 40), and none on a line left out (owner, 2026-12-26). No date.
8. **Which model** (changed: § Decided) — proposed: the Claude API, with the key in the Mac's Keychain; `claude-opus-5-5` at low effort, with `claude-haiku-5-5` as the owner's cheaper choice.
9. **Wake and bed on days without Health data** — proposed:
   - a dictated wake or bed is a day boundary;
   - a Sleep entry with clock times is the last source;
   - one Core function (LT2b) sets every boundary's day, so a bed before 06:00 belongs to the evening before.
10. **Health and dictation disagree on a boundary** — proposed:
    - Health (measured) is used;
    - a dictated one more than 15 min away is marked, and the mark is computed when read, never stored;
    - neither is deleted.
11. **How Health minutes count** — proposed (the H critic's recommendation):
    - a Health entry counts only outside the union of the owner's own clock intervals that day, whatever their unit;
    - against his own minutes-only capture of the same unit, the larger counts, never the sum;
    - against the workbook, ADR-0016's two-sources rule applies, with Health on the native side.
12. **The Health CSV** — proposed format (open until the owner tests his shortcut):
    - a fixed set of files that each run overwrites with a rolling window, so nothing accumulates in iCloud Drive (owner, 2026-11-04; was: one file per run, named after the last day it covers);
    - line 1 declares the format, its version and the covered days (up to 7; a 3-day window for late watch data);
    - exactly one steps row per covered day, so a locked-phone run deletes nothing;
    - sleep segments belong to the day of waking, by the window [D−1 18:00, D 18:00);
    - ISO 8601 times with offsets.
13. **A minimal iPhone capture before 3b** — proposed by the owner: no. Confirm.
14. **ZIPFoundation as a direct dependency** — proposed: yes (CoreXLSX already depends on it; it is not in `Adapters/Package.resolved` until X1). X1's plan states a version range compatible with CoreXLSX's. Settled at X1a's planning (owner, 2026-11-29): `.upToNextMinor(from: "0.9.21")`, inside CoreXLSX 0.14.2's `0.9.11 ..< 0.10.0`, for X1a's bounded pre-read.
15. **Unmapped workbook labels and workout names** — proposed: kept as `unmapped` entries with their minutes, shown as Not mapped.
16. **The Life ops reconcile unit** — proposed: (day, category); uncategorised workbook minutes form their own unit.
17. **`session` and `step` on `TimeEntry`** — proposed: added with TM1 and F2, by an ADR-0016 amendment.
18. **Derived time from action groups** — proposed: a group's estimate counts only when no descendant has one.
19. **Values only the model reads** — proposed: a fixed word table in code; any other model-read value is shown as such. Amended at LT1's planning (owner, 2026-12-22): a day the table cannot read blocks, so an old pasted note never lands on yesterday.
20. **Code and model disagree on a value** — proposed: blocking; the owner picks.
21. **The workbook contract** — proposed: amend it in X1b (reader limits; layout checked against the sheet's month). Its row kinds were amended with this spec's PR (owner, 2026-11-04; X3). Settled by X1b: `docs/discovery/excel-contract.md` § Reader limits.
22. **Starting before the spec and the gate** — proposed: no; this spec merges first, and the gate holds. X2 started on 2026-11-29, before the ~2026-12-04 gate (owner): phase 1's last PR (P-GX, #78) was in review, and the second checkout was free. Phase 2 slices run beside the week of use.
23. **A dictation after midnight about the evening, without "yesterday"** — proposed: today's date, blocked by `endsAfterNow`. Amended at LT1's planning (owner, 2026-12-22): the text's day is the latest day on which its first clock time is not after now, so at 00:30 a text that starts `с 22:00` is about the evening before; a day the text names wins, and the owner can change it (§ Slices, LT1). An open first clock time (an hour 1–12 with no marker or part of the day) takes the latest instant not after now among both halves, or, when the text gives the day, the later half on that day that is not after now; the row says the half was assumed (owner, PR #117 round 1).
24. **P2-RV** — proposed: the routine views right after P2-R2, so the routine is visible early; P2-RC (charts) as cut candidate 1.
25. **The routine note's frontmatter cap** — proposed: §3's 64 KiB. §6's 8 KiB is for kinds whose bodies are private; a routine's content is its frontmatter.
26. **"Away" days** — proposed:
    - a capacity exception of kind `away` that the owner sets (`AddCapacityException`, ADR-0013);
    - one record with F2's capacity exceptions;
    - not read from calendar events.
27. **The routine's move into MoonShine** — proposed: after phase 2, after P2-RV and a design round for the editor (ADR-0023 § The move to MoonShine).
28. **Template and budget** — proposed:
    - the budget stays the default `normal` level (ADR-0006);
    - the template's weekly minutes are shown beside it as a fact and seed the Board's capacity;
    - never reconciled automatically.
29. **X6, the workbook's indicator rows** — proposed: out of phase 2. Steps come from Health; historical wake and bed from the workbook are not imported.
30. **The evidence base** (ADR-0024; changed: § Decided) — proposed:
    - the grade scale is a list the owner keeps in Settings;
    - a citation counts as verified only with the owner's date;
    - data rules come from a fixed catalogue in code;
    - principles are read from the first phase-4 slice that uses them.
31. **Tracking evidence for "not tracked"** — proposed:
    - only what the owner records himself counts: timer, manual, dictation, a confirmed calendar entry, the workbook;
    - never a Health workout or an estimate.
32. **"Shifted" for flexible and protected blocks** — proposed:
    - shifted is the share reached only with minutes outside the window or span, with N the distance;
    - a line's clock minutes are claimed by one block only: anchors, then protected, then flexible.
33. **A paused line in the past** — proposed: it is not judged from today on; its past days keep their states until pause history exists.
34. **How far back an away mark may go** — proposed:
    - today and up to 400 days ahead;
    - plus the running and the previous ISO week, to fix a forgotten mark without re-grading older weeks.
35. **Rule 8 and the template's hours** — proposed: rule 8 names the routine's block durations among the numbers the owner sets himself, so `template 4 h / week` may be shown.
36. **A new port, `HealthSource`** — proposed: its own port in `docs/ARCHITECTURE.md`, which HealthKit implements in 3b, added with the spec's PR.
