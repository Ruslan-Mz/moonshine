---
slice: P2-LT4b-2
kind: product
class: risky
estimate: 545
factor: 1.49
at: 5757e4f75bea33c19d978835e8b6a7272fe00402
---

# P2-LT4b-2 — Log by text: the rows

The second of LT4b's PRs, four then and five since round 1 (`docs/specs/phase-2-plan.md`, LT4b), after § 5 of plan `Claude outputs/next/p2-lt4b-plan.md` and the owner's fix for the start, `Claude outputs/next/lt4b2-first.md`. The window as planned came out at 1,125 raw, ≈ 1,676 factored, over the stop at about 1,500. The owner divided it anew on 2027-01-01: this PR is the fix and the rows, LT4b-3 is the field, the day, the kept texts and the lit words, and turns the window on. Nothing new can be seen in the app yet.

- **Quitting:** the store's two seconds start again after the owner has answered the dialog, so a slow answer no longer costs a save.
- **The page** (`LogTextPage`): what Core checked, as rows with a mark, a question and its answers; and the way from row to row. It holds no rule of the reading.
- **The rows** (`LogTextReadView`, `LogTextRowView`): the strip over them, the fields, the answers, the facts, the footer and the keys.
- **The model:** what stands typed in a Line field, and ⌘↩ refused while it names no line.
- **Core:** `TextReading.sentencesWithoutRow`, for `1 sentence gave no row`.

**Size.** The factor at `5757e4f`, as `node scripts/method/slices.mjs` printed it, is 1.49: the median of P2-LT4b-1 1.83, WD 1.61, U-17 0.94, P2-LT3d-2 1.03 and P2-HZ2 1.49. 545 raw, ≈ 812 factored. The first head is 1,153 net, 2.12 of the raw estimate, so past 1.4. It has more than 1,100 lines, but it is not one of the three that measure the new limit: those were P2-LT3d-1, P2-HZ2 and P2-LT4b-1, and this is the fourth. Why it ran over:

- the two views are 666 lines: every field is there at rest as well, so nothing moves when the keyboard comes, and the keyboard's way (Tab, the arrows, ↩, the completion list) is written out per part of a row;
- the page is 228 lines, a file the plan did not name: it keeps the order of rows and the keyboard's way testable without a window;
- the words of a row's columns, the footer and the answers are 150 lines net.

**Class: risky**: the assistant, stored captures, quitting. Reviewed `deep`; the owner merges.

**Decided while building**, for the review to look at:

- The activity's name is not a field here: Core has no rule for renaming a row. `Keep your words` is there. The owner decided in round 1 that names can be edited, in P2-LT4b-2b.
- Facts without a place of their own are said under the row only while it is chosen; `changed by you` is said always.
- ↑ ↓ keep to the same field, as in Add time, in a row that asks too; ⌥⌘↓ and ⌥⌘↑ go to its answers, and round the end.
- Tab has an order of its own, answers, line, time, and since round 1 `Keep your words`: the system's passes over fields that show nothing.
- Words for the day that can't be read as one (`dayUnread`) are said in the footer until LT4b-3 brings the day's band. The days whose stored time did not read in full (`TextReadingCheck.unchecked`), so that their rows were compared with nothing, are said nowhere yet: LT4b-3 says them, and its entry in the spec now names it.
- The buttons show no key, as in Add time today; the artboards draw `Esc` and `⌘↩` on them.
- The artboards are older than the written design in two places, and the code follows the text: a proposed name or line has the dotted underline, and the Russian words are `пробуждение`, not `подъём`.

## Heads

| Head              | Net  | Added | Removed |
| ----------------- | ---- | ----- | ------- |
| first             | 1153 | 1188  | 35      |
| round-1           | 1272 | 1314  | 42      |
| round-1 decisions | 1301 | 1343  | 42      |

Without what `main` brought: #147 (WD-2) and #145 (U-19a) were merged in before the review. #145 had one conflict, in the String Catalog, where both sides added keys: `main`'s file was kept and this PR's 21 keys added again.

Not counted: the tests (three new files, changes in two others), the documents, and the String Catalog: 21 new keys in EN and RU, +480 −0. A scratchpad script placed the keys; every older entry is unchanged.

## Red and green

- **The quit fix, test first.** Its first version passed without the fix, because the store in memory is too quick. With a store that holds the save it failed with 1 issue, and passes with the fix.
- **Core, tests first,** against a stub: 4 of 7 failed with 8 issues, on assertions; the other 3 expect no sentence and passed from the start.
- **The page, tests first,** against a stub: 11 of 11 failed with 15 issues, on assertions. The test of Tab's order was written with its code later; it was shown failing in round 1, with the order broken.
- **The view's tests were written together with the view,** which breaks the rule of tests first. They are driven by key events in a window offscreen, and they found six defects before the review: after ⌥⌘E and back, nothing had the keyboard; no field took the keyboard as the rows appeared; the arrows' own modifier made them no plain keys; Tab lost the keyboard; ⇧⌘⌫ never matched its shortcut; and once it did, plain ⌘⌫ matched it too and discarded the whole text, so it is a key press now. Then eight rules were broken by hand, in two builds, since two of them could not be told apart in the first. All eight were caught, by 8 of the 9 tests; the test of ⌘↩ with an answer left was shown failing in round 1, in where the keyboard goes; that nothing is stored is Core's rule too, which gives no command while a row asks. The files were restored byte for byte.
- **CI's first run was red** on two of the view's tests, and the code was not the cause: the tests waited a fixed 120 ms after each key, and a field takes the keyboard after about 140 ms even on the owner's Mac. They now wait until the rows have the keyboard and the main thread is idle, at most 10 seconds.
- **Green:** Core 1,281 and the fixtures package's 20, the app 774 of 774. With `main` merged in: Core 1,329 and the 20, the app 794 of 794, the adapters 747, which this PR does not change.

**Pictures before the review** (owner, 2027-01-01): the rows, the night and the Russian rows at 1440 and 1100, light and dark, beside the artboards, drawn by a temporary test that is not in the PR. The architect accepted them with two fixes (`Claude outputs/next/pr148-look.md`), both in the first head: the dotted underline stands under the line's name and not its emoji, and the fields are 22 high, so the row with the keyboard has air. For that the fields draw their own edge; the system's bordered field is as high as the row.

**What stays open:** the keys on Dvorak and with the Russian layout, VoiceOver on the marks, and ⌘Z after Discard are seen only in the live check, once LT4b-3 turns the window on.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 14     | 8   | 3     |

Round 1 (headless, `deep`, at `cec28e2`; the reviewers read the code and ran probes, and did not build the app). No High, so no round 2. The 19 author findings, all taken:

- **Medium, the keyboard:** with no row marked, or after the last answer, nothing had the keyboard; now the list has it. ⌘⌫ held deleted a row and then cleared the next row's field; its repeats do nothing.
- **Medium, the Line field:** a line spelled in passing stayed picked after the field was cleared; a name unknown when it was typed and known later went back to the old line without a word; `Undo the earlier list` gave the rows new ids and left what stood typed, and the keyboard, on the old ones. A typed line now counts while it stands in the field and is a pick when the field is left, and it moves with its row.
- **Medium, what is shown:** a bedtime read with an assumption had no dotted underline; the number of a list's line, an initial and a short form ended a sentence.
- **Medium, tests:** an answer goes to the next `●` past a `○`; where the keyboard is after a refused ⌘↩; the completion list's keys and Esc; a sentence that opens with a digit.
- **Low:** two dividers of the same day had one id; the Sleep row's answer to a key, a row deleted in the middle and `told` are tested; four statements in the documents are corrected.

The three owner findings, all Medium, decided on 2027-01-02 (`Claude outputs/next/pr148-round1.md`), each by its option 1:

- **The keyboard's way to `Keep your words`:** a Tab stop after the time; ↩ or Space presses it, and the keyboard goes on as after an answer. In this PR, with its line in § Keys. A click now moves the keyboard on too.
- **A name that is not in the text** is asked about as the name, and **names can be edited:** both in P2-LT4b-2b, a PR of its own before LT4b-3. Here only the spec and the design say so. Add time's held ⌘⌫ goes there too.

Red first for the Tab stop: 3 tests with 11 issues, on assertions, against a stub. One of the 11 was wrong itself and was corrected with the code in: it expected the mark to go, while the line is still the assistant's proposal. The older test of Tab's order has the new stop. Green: the app 808 of 808; Core and the adapters are unchanged since round 1. The first red run did not build: an old scratch script of the session, named `nt.py`, was imported by Python's own library and added lines to `LogTextWordsTests.swift` each time another script ran. The lines were removed before the commit.

**Red and green.** The tests of the new behaviour failed against the code as reviewed, on assertions: Core 1 test with 4 issues, the app 9 tests with 16. The tests of what worked already were shown failing with ten rules broken by hand: Tab's order, the next `●`, the keyboard after a refused ⌘↩, the key on Sleep, the list's ↓ and its Esc, the row after a deleted one, ⌥⌘↓, ⌘↩ with a line that names none, and the digit. Nine were caught at once. ⌥⌘↓ was not, since the next marked row was also the next row; its test now starts from a row with others between, and caught it. The files were restored byte for byte. Not shown failing: the two lines on `told`. Green: Core 1,331 and the fixtures package's 20, the app 805 of 805, the adapters 747.

**Seen, not changed here:** Add time's typed rows have the same held ⌘⌫ (`AddTimeView.swift`, `keyPress`).

## Method log

| Column          | Value                                                                               |
| --------------- | ----------------------------------------------------------------------------------- |
| Date            | 2027-01-01                                                                          |
| Agent           | Claude Code (Opus 5.6)                                                              |
| Prompts         | 2 (the fix and the size; the new split, start LT4b-2)                               |
| Δ lines         | first head: production +1188 −35 (net 1153); String Catalog +480 −0                 |
| Accepted as-is  | n/a                                                                                 |
| Review findings | round 1: 0 High, 14 Medium, 8 Low, 3 of them the owner's                            |
| Owner time      | n/a                                                                                 |
| Wall time       | n/a                                                                                 |
| Tokens / cost   | n/a                                                                                 |
| Notes           | 2027-01-01. No live model call. The plan and its critic are LT4b-1's (`P2-LT4b-1`). |
