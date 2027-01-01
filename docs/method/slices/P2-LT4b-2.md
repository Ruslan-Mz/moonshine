---
slice: P2-LT4b-2
kind: product
class: risky
estimate: 545
factor: 1.49
at: 5757e4f75bea33c19d978835e8b6a7272fe00402
---

# P2-LT4b-2 — Log by text: the rows

The second of LT4b's four PRs (`docs/specs/phase-2-plan.md`, LT4b), after § 5 of plan `Claude outputs/next/p2-lt4b-plan.md` and the owner's fix for the start, `Claude outputs/next/lt4b2-first.md`. The window as planned came out at 1,125 raw, ≈ 1,676 factored, over the stop at about 1,500. The owner divided it anew on 2027-01-01: this PR is the fix and the rows, LT4b-3 is the field, the day, the kept texts and the lit words, and turns the window on. Nothing new can be seen in the app yet.

- **Quitting:** the store's two seconds start again after the owner has answered the dialog, so a slow answer no longer costs a save.
- **The page** (`LogTextPage`): what Core checked, as rows with a mark, a question and its answers; and the way from row to row. It holds no rule of the reading.
- **The rows** (`LogTextReadView`, `LogTextRowView`): the strip over them, the fields, the answers, the facts, the footer and the keys.
- **The model:** what stands typed in a Line field, and ⌘↩ refused while it names no line.
- **Core:** `TextReading.sentencesWithoutRow`, for `1 sentence gave no row`.

**Size.** The factor at `5757e4f`, as `node scripts/method/slices.mjs` printed it, is 1.49: the median of P2-LT4b-1 1.83, WD 1.61, U-17 0.94, P2-LT3d-2 1.03 and P2-HZ2 1.49. 545 raw, ≈ 812 factored. The first head is 1,153 net, 2.12 of the raw estimate, so past 1.4. It has more than 1,100 lines, so it is the third of the PRs that measure the new limit. Why it ran over:

- the two views are 666 lines: every field is there at rest as well, so nothing moves when the keyboard comes, and the keyboard's way (Tab, the arrows, ↩, the completion list) is written out per part of a row;
- the page is 228 lines, a file the plan did not name: it keeps the order of rows and the keyboard's way testable without a window;
- the words of a row's columns, the footer and the answers are 150 lines net.

**Class: risky**: the assistant, stored captures, quitting. Reviewed `deep`; the owner merges.

**Decided while building**, for the review to look at:

- The activity's name is not a field: Core has no rule for renaming a row. `Keep your words` is there.
- Facts without a place of their own are said under the row only while it is chosen; `changed by you` is said always.
- ↑ ↓ keep to the same field, as in Add time, in a row that asks too; ⌥⌘↓ and ⌥⌘↑ go to its answers, and round the end.
- Tab has an order of its own, answers, line, time: the system's passes over fields that show nothing.
- A day that could not be read all through is said in the footer until LT4b-3 brings the day's band.
- The buttons show no key, as in Add time today; the artboards draw `Esc` and `⌘↩` on them.
- The artboards are older than the written design in two places, and the code follows the text: a proposed name or line has the dotted underline, and the Russian words are `пробуждение`, not `подъём`.

## Heads

| Head  | Net  | Added | Removed |
| ----- | ---- | ----- | ------- |
| first | 1153 | 1188  | 35      |

Without what `main` brought: #147 (WD-2) and #145 (U-19a) were merged in before the review. #145 had one conflict, in the String Catalog, where both sides added keys: `main`'s file was kept and this PR's 21 keys added again.

Not counted: the tests (three new files, changes in two others), the documents, and the String Catalog: 21 new keys in EN and RU, +480 −0. A scratchpad script placed the keys; every older entry is unchanged.

## Red and green

- **The quit fix, test first.** Its first version passed without the fix, because the store in memory is too quick. With a store that holds the save it failed with 1 issue, and passes with the fix.
- **Core, tests first,** against a stub: 4 of 7 failed with 8 issues, on assertions; the other 3 expect no sentence and passed from the start.
- **The page, tests first,** against a stub: 11 of 11 failed with 15 issues, on assertions. The test of Tab's order was written with its code later and was not shown failing.
- **The view's tests were written together with the view,** which breaks the rule of tests first. They are driven by key events in a window offscreen, and they found six defects before the review: after ⌥⌘E and back, nothing had the keyboard; no field took the keyboard as the rows appeared; the arrows' own modifier made them no plain keys; Tab lost the keyboard; ⇧⌘⌫ never matched its shortcut; and once it did, plain ⌘⌫ matched it too and discarded the whole text, so it is a key press now. Then eight rules were broken by hand, in two builds, since two of them could not be told apart in the first. All eight were caught, by 8 of the 9 tests; that ⌘↩ with an answer left stores nothing was not shown failing here. The files were restored byte for byte.
- **CI's first run was red** on two of the view's tests, and the code was not the cause: the tests waited a fixed 120 ms after each key, and a field takes the keyboard after about 140 ms even on the owner's Mac. They now wait until the rows have the keyboard and the main thread is idle, at most 10 seconds.
- **Green:** Core 1,281 and the fixtures package's 20, the app 774 of 774. With `main` merged in: Core 1,329 and the 20, the app 794 of 794, the adapters 747, which this PR does not change.

**Pictures before the review** (owner, 2027-01-01): the rows, the night and the Russian rows at 1440 and 1100, light and dark, beside the artboards, drawn by a temporary test that is not in the PR. The architect accepted them with two fixes (`Claude outputs/next/pr148-look.md`), both in the first head: the dotted underline stands under the line's name and not its emoji, and the fields are 22 high, so the row with the keyboard has air. For that the fields draw their own edge; the system's bordered field is as high as the row.

**What stays open:** the keys on Dvorak and with the Russian layout, VoiceOver on the marks, and ⌘Z after Discard are seen only in the live check, once LT4b-3 turns the window on.

## Method log

| Column          | Value                                                                               |
| --------------- | ----------------------------------------------------------------------------------- |
| Date            | 2027-01-01                                                                          |
| Agent           | Claude Code (Opus 5.6)                                                              |
| Prompts         | 2 (the fix and the size; the new split, start LT4b-2)                               |
| Δ lines         | first head: production +1188 −35 (net 1153); String Catalog +480 −0                 |
| Accepted as-is  | n/a                                                                                 |
| Review findings | n/a                                                                                 |
| Owner time      | n/a                                                                                 |
| Wall time       | n/a                                                                                 |
| Tokens / cost   | n/a                                                                                 |
| Notes           | 2027-01-01. No live model call. The plan and its critic are LT4b-1's (`P2-LT4b-1`). |
