---
title: Design principles
status: draft-2
date: 2026-10-01
---

# Design principles (draft-2)

## Direction: "calm density"

- One line per task. A day of ~25 tasks fits on a 1440×900 window without scrolling.
- Calm through typography and spacing, not through hiding data: section headers 14 pt semibold, rows 13.5 pt, metadata 11–12 pt in secondary or tertiary.
- Few containers. Lists are separated by hairlines. Cards appear only in the right rail and for quiet lines. On Today not even there: a box means time, so only the day's blocks have one (`today-wide.md`).
- **Pencil and ink.** A planned time is grey and thin, an agreed one has the colour of text: 12 medium in a list, an outline of 1.5 on a timeline. What he has given his word for is told by weight, never by a colour or a sign (`screens/coach.md`).
- **What asks for something stands on the window's ground, what is only read on `rail`.** It holds for the weekly review's columns and for the one question that may stand on top of Today's day.
- No drop shadows on content. Shadows appear only on overlays (⌘K, sheets).
- Emoji identify lines; that is product data, not decoration. Every other glyph is an SF Symbol, with one exception: MoonShine's own mark in the menu bar (`screens/app-icon.md`). Neither the mark nor the icon is used as a sign inside the window.
- One page has the least on it: Horizons. No box, no hairline, no icon and no number of the app's; type, air and two left edges carry it. It is the measure for how quiet a page can be, not a style for the others.
- **What is hidden is quiet.** A hidden name or number is a regular word or three dots in grey, never a black bar: the eye goes to what is there (`screens/private-mode.md`). When everything is hidden, everything is covered alike.

## Platform

- macOS 26, SwiftUI. Use `NavigationSplitView`, a toolbar with title and subtitle, `.inspector` for right rails and a bottom status bar that takes its own height, under the detail in a `VStack`, so no row ends under it (owner, 2026-11-11; it replaces `.safeAreaInset(edge: .bottom)`).
- SF Pro and SF Mono only. No custom fonts.
- Light and dark from semantic colours. Custom tokens: `tokens.md`.
- Keyboard first: ⌘0 is the view from above (Horizons), the other number keys switch views as the View menu lists them (⌘7 the review), ⌘K opens the palette, ⌘R refreshes, ↵ opens the selection, ⌘↵ opens it in OmniFocus or Obsidian.
  - **A shortcut is chosen by its letter or sign, never by where its key is** (owner, 2026-12-24; LT2c-5): no key codes, and no "next to each other on the keyboard" reasoning. The owner types English on a Dvorak layout and Russian too.
  - **It works with the Russian layout on.** A fact of macOS, in every app (the owner checked, 2026-12-24, on plain Dvorak): with English on, macOS takes a ⌘ shortcut from the key where Dvorak has the letter; with Russian on, from the key where QWERTY has it. So one shortcut lives on two keys. MoonShine declares the character and does not remap it.
  - **No plain-letter shortcut in a window with text**: a letter or sign always comes with ⌘. `ShortcutDeclarationTests` checks the declarations; which key macOS then uses is the owner's live check.

## Window layout (as drawn)

| Region        | Size                                                                                                                            | Notes                                                                                                                                                                                                                                                                                                                                                                                   |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Window        | 1440 × 900 (mock size)                                                                                                          | Must also work at 1100 × 700: the rail stays shown and hides with ⌃⌘I (owner, 2026-10-27), columns truncate                                                                                                                                                                                                                                                                             |
| Sidebar       | 236                                                                                                                             | Views (Horizons ⌘0 first, then the others by their keys; `Review` ⌘7 last, after Time, from U-13), then the line list (emoji + name + state tag). A view that has nothing to show yet stands in `tertiary` and says on its page what will stand there (`screens/first-setup.md`). Until all of them have an answer, the first steps stand at the foot, where the list of lines will be. |
| Toolbar       | 56                                                                                                                              | Title 19 bold + subtitle 12 secondary; search field (⌘K) and refresh on the right · from private mode on, the eye with a slash (⇧⌘H) before refresh, on every view (`screens/private-mode.md`)                                                                                                                                                                                          |
| Status bar    | 28                                                                                                                              | "Demo data" badge, "Updated N min ago", shortcut hints · `Private` first of all, before "Demo data", while private mode is on                                                                                                                                                                                                                                                           |
| Right rail    | 300–340 (Today); from 1270 pt right of the sidebar the day 320–440 and the focus 336–420 · 380 (Month note) · 360 (Line detail) | `.inspector`, can be hidden · On Today the first block of the day's column belongs to the checkpoints and the coach (`screens/checkpoints.md`).                                                                                                                                                                                                                                         |
| Weekly review | three columns, 270–480 each; from 1440 pt right of the sidebar the rest is margin                                               | the week that was on `rail`, what is open and what comes next on the window's ground: what is only read stands on grey, what asks for something on white                                                                                                                                                                                                                                |

## Tone rules as UI constraints (hard)

1. **No red anywhere** for intentions, lines, drift or overload. The system red appears only in the window's close button.
2. **Amber is the only urgent colour.** It appears only on a task with a real external due date (`effectiveDueDate`), as a badge with a clock symbol and text. Never as a colour without text.
3. Never use "overdue", "failed", "behind", "late" or "missed". See `copy.md`.
4. Quiet lines are a fact plus a next step: "quiet for 29 days" + a suggested action.
5. Maintenance lines are never flagged as quiet. Paused lines are greyed and labelled "paused on purpose".
6. "Hours" / "h" appears only next to real time data or numbers the owner set himself — the vault values `budget_h_week`, `floor_h_day` and `portion_h_day`, the length of events in a line's calendar (the day portion of ADR-0016; owner, 2026-10-08), and the block durations of the routine template (ADR-0023; owner, 2026-11-01) (CLAUDE.md rule 8, ADR-0006): a weekly budget (`h/week`), a daily floor on any line (`floor 3 h/day`; on a line that is not a foundation line, a daily minimum next to its weekly budget), real time entries (phase 2+), or an estimate explicitly labelled as one (`≈ 1 h 30 min est.`; task estimates under an hour are `≈ 45 min est.`).
7. Rhythm (repeated sessions) and progress (one-off tasks) are always two separate numbers or series, never summed into a score.
8. Up and down are not coloured. Week-over-week comparisons are plain numbers with "avg".
9. Budget against fact is a fact. A drawing may set one against the other on Lines, where that is the question: left and right alike, no colour, no per cent, no word. Nowhere does an hour fill something up (`lines-2.md`).
10. MoonShine asks, and proposes, in the mode `Coach` alone, which is off until he turns it on. A question is one to six words, an offer has a number in it, and neither comes twice (`screens/coach.md` § The voice).

## Charts

- Thin marks: 5 pt bars in sparklines, 2 pt lines, rounded data ends.
- One y-axis per chart. Two measures → two charts (e.g. drift date vs practice hours).
- A legend whenever there are two or more series. Text stays in text colours, never in series colours. Not where every series has a row of its own with its name in it (`line-activities.md`).
- A current, unfinished period is drawn at reduced opacity with a dashed outline and labelled "so far" or "partial". Where several rows share one axis, its column stands on `track` once, in place of a dashed outline on every mark.
- A number the owner set himself, a budget or a soft goal, is a short mark at the start of its row, like a mark on a ruler, never a line across the marks. What he decided is a tick or a thin line; what happened is filled (`lines-2.md`).
- **On a timeline of the day too: planned is an outline, happened is filled.** A session takes the place of the task it belongs to; there is no second lane beside the plan on Today (`screens/overlay.md`, `Today-Running`).
- **One ruler may be read twice.** The plan of a week and of a day are one line with two scales, 168 hours above and 24 below, as long as there is no average to stand in the second place (`screens/first-setup.md`).
- Uncertainty is a band (p10–p90) with a p50 tick. Never a single date without its range.
- **When things are too small for their names, the names leave them.** The marks stay to scale and the names stand beside them, evenly spaced, each led to its mark by a thin line, as on a geologist's log of a core (`screens/time.md` § Day). No clusters, no zoom.

## The owner's model of a life, in the UI (draft-2)

The app mirrors how the owner already plans (Obsidian strategy notes). Every screen respects this structure:

| Tier                   | Meaning                                                                                                   | UI treatment                                                                                                                       |
| ---------------------- | --------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| **Foundation**         | The spine: never negotiable, cut last (core practice, body). Has a **floor** (e.g. 3 h/day), not a budget | Always first; compact; floor shown next to it. Never "quiet" — a foundation line below its floor shows the fact, no warning colour |
| **Active this season** | 3–5 lines the current quarter is about                                                                    | Main area; quiet-line rules apply                                                                                                  |
| **Maintenance**        | Kept alive, not pushed                                                                                    | Neutral, never flagged                                                                                                             |
| **Paused on purpose**  | "Not in focus" — permission not to move                                                                   | Greyed, listed separately; the list itself is a feature, not a shame list                                                          |
| **Life ops**           | Household, inbox, system                                                                                  | Collapsed bucket, never a line                                                                                                     |

Domain blocks (Profession, Creative, Languages, …) become a secondary label, not the primary grouping.

Daily ritual the UI supports: **3 priorities + 5 anchors** (the owner's daily review). Anchors are tasks tagged `anchor` in OmniFocus; priorities are flagged tasks.

## Words of tools

The name of a tool is said when it is on this Mac or its files are in the chosen folder. Otherwise the plain word stands: folder, note, task. The pairs are in `screens/first-setup.md` § Words without tools and in one place in the code. YAML, frontmatter and Markdown are said nowhere in the window.

## Languages

English (base) and Russian in phase 1; see `i18n.md`. No string literals in views; plurals and dates through the String Catalog and `FormatStyle`; tone rules apply in every language; every acceptance check is also done in Russian.
