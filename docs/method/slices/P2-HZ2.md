---
slice: P2-HZ2
kind: product
class: risky
estimate: 982
factor: 1.13
at: 4cc66d9e5ae1ce55931b06794f8f859fbb75a85d
---

# P2-HZ2 — Horizons: the screen

The second of Horizons' two PRs (`docs/specs/phase-2-plan.md`, HZ): the page of `design/screens/horizons.md` on HZ-1's `HorizonsPage`, by plan `Claude outputs/next/p2-hz2-plan.md` revision 2 with `Claude outputs/next/hz2-decisions.md` (2026-12-30): one PR under the risky limit of ~1,300 of that day (`Claude outputs/next/size-limits.md`), its six decisions and the critic's nine author findings.

- **The page:** the ladder and the rows, one left edge for the phrases and the reasons (`HorizonsWidths`), the phrases' sizes by one ratio (`HorizonsSize`), the states, VoiceOver's words; the sidebar's first row, ⌘0, the View menu, `‹ ›` and ⌘← ⌘→ (`HorizonsStepper`); Line detail from Horizons goes back to it, its title and button saying so.
- **The thread and the keys:** `stays(with:)` lights a thread, the rest at 30 %; a choice made on another page counts as nothing chosen; the arrows over a grid of items (`HorizonsMoves`), ⇥ between the ladder and the rows, ↵ and a double click open, ⌘↵ opens the note in Obsidian; the chosen item is kept in sight.
- **Core:** `HorizonsPage.goals` is public, for VoiceOver's `Steps` and `For`; nothing else.
- **Documents:** the spec's HZ-2 entry; `horizons.md` § The rows (a cell without an emoji), § States (the Settings line waits), § SwiftUI; `copy.md` § Horizons (the same, and `через 1 год`). The String Catalog gains 22 keys, 352 lines.

**Size.** The factor at `4cc66d9`, as `node scripts/method/slices.mjs` prints it, is 1.13: the median of P2-HZ1 1.01, U-13 0.82, U-12 1.13, P2-LT3c 1.52 and P2-L1 1.82. The plan was ~982 raw × 1.13 ≈ 1,110, under the risky limit of ~1,300.

**Class: risky**: a new folder, `Apps/Mac/Sources/Horizons/`, and the opener's `Links/LinkOpener.swift`, neither a plain path. Reviewed `deep` after the architect's answer on the pictures; the owner merges after his look in Demo.

## Heads

| Head  | Net  | Added | Removed |
| ----- | ---- | ----- | ------- |
| first | 1349 | 1363  | 14      |

The head that goes to review against `main`: 1,349 net, 1.37 × the raw estimate of 982 (1.22 × the factored 1,110), under the stop at ~1,500. If the architect's look at the pictures changes the page before the review, this row is the head that goes to review.

- `Horizons/HorizonsView.swift` 607, `HorizonsScreen.swift` 327, `HorizonsLayout.swift` 282, `HorizonsMoves.swift` 71; `Lines/LineDetailView.swift` +24 −5, `Links/LinkOpener.swift` +22 −4, `ViewCommands.swift` +17 −3, `RootView.swift` +10; Core `Derived/Horizons.swift` +3 −2.
- **Why past the estimate** (1.37, near the 1.4 that must say why): the view file came out at 607 against 420, with the cells' gestures, menus and VoiceOver written out per kind; and the size choice's fallback, which the measurement called for, is ~130 lines against the plan's 70, since it measures text instead of laying out candidates (below).
- Not counted: tests (seven new files, one of them test support), the String Catalog (352 lines) and the documents.

## Method log

| Column          | Value                                                                                                                                                                                                                       |
| --------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-30                                                                                                                                                                                                                  |
| Agent           | Claude Code (Opus 5.5); one plan-critic run on revision 1 (241,043 tokens, as the subagent reported)                                                                                                                        |
| Prompts         | 2: "plan HZ-2, the screen … Plan first, plan-critic once, then show me the plan and stop"; "HZ-2 is approved with hz2-decisions.md … Write revision 2 and start from the newest main. Before the review, draw the pictures" |
| Δ lines         | +1,363 −14 production (1,349 net); tests, the String Catalog and documents beside them                                                                                                                                      |
| Accepted as-is  | n/a                                                                                                                                                                                                                         |
| Review findings | n/a (the review starts after the architect's answer on the pictures)                                                                                                                                                        |
| Owner time      | n/a                                                                                                                                                                                                                         |
| Wall time       | n/a                                                                                                                                                                                                                         |
| Tokens / cost   | n/a                                                                                                                                                                                                                         |
| Notes           | Tests first in the app's pure parts; red and green below. The size choice measured, then the fallback built; the pictures found two layout defects before the review                                                        |

**Red.** Stubs with the API and no rule, then the tests: 29 tests failed with 154 issues, all on assertions, of 563 app tests. A first red run had crashed the test host on index traps (`lines[0]` on an empty stub page), which is no assertion: three tests were made to require their count first, and the run was repeated. Three new tests passed on the stubs: the source scan (an absence), the scan's own sample test, and reachability, which is empty on an empty stub page.

**Green.** 567 app tests in 49 suites, none failed, before the fallback; at the head, 570 committed tests and the temporary picture test, 571 in 50 suites, none failed; Core 1,179 and the fixtures' 20; the layout's tests on the design's tables, the screen's in English and Russian on Demo and on invented pages, the moves on a small page holding every kind of cell (a goal of another row shown by its line's name and by `•`, `in focus`, a loose step, a goal without a line, a paused line), on Demo and on a stress page of 30 lines, 35 goals and nine rungs.

**The size choice, measured** (`HorizonsFitTests`, Debug, on the stress page, in an offscreen window). `ViewThatFits` over the candidates, median and maximum of a layout pass: a vertical drag 6.73 and 34.32 ms, a horizontal drag 42.27 and 99.03 ms, a change of the choice 39.63 and 44.09 ms, against the plan's 8 and 16 ms. So the fallback: the text's heights, measured with the system font once for a width and a page (`HorizonsHeights`, cached), choose the candidate by § Whole in the window's rule (`HorizonsSize.choose`, tested on invented heights), and only that one is built, in a scroll view at least as high as the window, so a height measured a little short scrolls rather than cuts. Not the plan's `Layout` over the candidates: that keeps every candidate in the view tree, read by VoiceOver and drawn. A hosted test holds the measured heights to the laid-out page within a tenth. Red first: 4 tests with 22 issues of 569 (after one compile error in the view, fixed). With it, at the head: vertical 0.50 and 5.78 ms, a change of the choice 3.28 and 4.50 ms, a horizontal drag 12.46 and 20.11 ms, still above 8 and 16 (13.26 to 15.89 and 21.43 to 23.40 in the two runs before): each new width measures the text and lays out the page again. The architect decides whether that holds.

**The pictures** (`hz2-decisions.md`): a temporary test, not committed, drew Demo's page and the stress page at the design's page sizes for 1440 × 900 and 1100 × 700, light and dark, English and Russian, and Demo with a chosen goal, to `Claude outputs/hz2-look/`. The first set showed two defects that no test had: the grid's columns drifted right, about 10 pt each, off the phrases' edge and from under their heads, because the spacer row between tiers spanned every column with a flexible width; and a goal's title in the grid stopped at one line instead of three. Both fixed (the spacer row unsized across, the cells' texts at their full height up to their limit), and a hosted test now holds the grid to exactly its columns' width; it was written after the fix, so its red was not shown.

**CI's first run** failed in `swift`, at the build: CI's compiler (Swift 6.3, the oldest supported) could not type-check one expression of `HorizonsSize.phrases` in reasonable time; the local, newer one had. Its rounding is now written in typed steps, and so are the widths' rest and two sums in the tests, the same kind of arithmetic; the sizes are unchanged (the layout tests). The other four jobs had passed.

**Method.** The String Catalog's 22 keys were inserted by a script in the session scratchpad, each before the first key that sorts after it, nothing else moved, as CLAUDE.md § Commands allows where Edit cannot place them; every other repository file was changed with Edit or Write, or by Prettier. Demo's page was read once from a temporary probe test in the fixtures' tests, deleted before any commit, so that the app tests' expectations came from data. `node --test scripts/check-calendar-isolation.test.mjs` fails in the session's sandbox, where `swiftc` cannot write its module cache (`Operation not permitted`); CI runs it.
