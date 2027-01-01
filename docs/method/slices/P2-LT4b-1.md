---
slice: P2-LT4b-1
kind: product
class: risky
estimate: 820
factor: 1.03
at: 5881f03486ed84ebb250e0e1bd07031e0fb463be
---

# P2-LT4b-1 — Log by text: the model, its words, quitting

The first of LT4b's four PRs (`docs/specs/phase-2-plan.md`, LT4b). It follows § 4 of plan `Claude outputs/next/p2-lt4b-plan.md` revision 2, with the critic's eight author findings and the owner's decisions (`Claude outputs/next/lt4b-decisions.md`, `Claude outputs/next/lt4b-quit.md`). No text can be typed on screen yet: that is LT4b-2.

- **The model** (`LogTextModel`): one per source. It reads, keeps, edits, discards, confirms and undoes a text, by Core's rules.
- **One mapping per press:** the file is read again when the window opens, into the one copy the names that go, the reading's own lookup and Add time's lines are all taken from.
- **The words** (`LogTextWords`): every failure, problem and fact in EN and RU, in exhaustive switches, and the row in Settings each failure leads to.
- **Quitting** (`AppDelegate`): waits for texts to be kept and discarded ones to be deleted. It is held once for a text that can't be kept, and for rows typed in Add time and not stored. A sheet no longer stops ⌘Q without a word.
- **Core:** one rule, `TextReading.confirms`, which names the capture the store holds now.
- **Documents:** the six accepted passages on a window that opens in the text, the split in four, and the decisions' words.

**Size.** The factor at `5881f03`, as `node scripts/method/slices.mjs` printed it, is 1.03: the median of U-17 0.94, P2-LT3d-2 1.03, P2-HZ2 1.49, P2-LT3d-1 1.49 and U-16 0.87. 820 raw, ≈ 845 factored. The first head is 1,331 net, 1.62 of the raw estimate and under the stop at about 1,500 (owner, 2026-12-30). It has more than 1,100 lines, so it is one of the PRs that measure the new limit, and the head its first review ran on was stopped by the account's usage limit after about 10 minutes (§ Heads). Why it ran over:

- the model is 809 lines against 390 estimated: where each text can be (open, waiting, discarded, being deleted) and what a write under way does to it took most of the difference;
- the words are 384 against 270: a fact names a value, and finding that value is code;
- typed rows that hold ⌘Q (`lt4b-quit.md`) came after the estimate, about 40 lines.

**Class: risky**: the assistant, stored captures, commands, concurrency. Reviewed `deep`; the owner merges.

**Decided while building**, for the review to look at:

- A text's seven days count from the capture the store holds; an edit in memory outlives them.
- Rows of an earlier day in a closed window hold no quit: the next opening would drop them.
- With no main window open, a held quit had nowhere to say why (changed after round 1: a window opens).
- Where the value a problem names can't be found, the row says the general sentence for a row that can't be stored.

## Heads

| Head              | Net  | Added | Removed |
| ----------------- | ---- | ----- | ------- |
| first             | 1331 | 1359  | 28      |
| round-1           | 1384 | 1412  | 28      |
| round-1 decisions | 1499 | 1533  | 34      |

Without what `main` brought. The `deep` review first ran on `9160a78` (1,322 net) and was stopped by the account's usage limit (exit 6, nothing posted). Before the next run `main` with #143 (`732af17`) was merged in: one conflict, in `docs/specs/phase-2-plan.md`, where both sides wrote after the same line (both kept). #143's new fact `nightAfterDay` had no case in this PR's exhaustive switch, so its words from the accepted table are a commit of their own after the merge. Its test showed a defect this PR already had: macOS gives a Russian weekday a capital in every context, so a day inside a sentence read `Вс, 31 янв.`. Both sentences that name a day now write it lowercase, as `WeekFormat.weekdayInText` does. 9 lines together.

The five decisions came to 115 lines net, most of them keeping the read text beside its edit during a call, and the dialog. The whole is 1.83 of the raw estimate, 1 line under the stop at about 1,500; the owner had said to finish it past that too.

Not counted: the tests (three new files, changes in six others), the documents, and the String Catalog: 59 new keys in EN and RU, +944 −0 (63 and +1,008 after round 1). Scratchpad scripts placed the keys and the documents' passages, each at a text that occurs once; the catalog round-trips, and every older entry is unchanged.

## Red and green

- **Core, tests first:** of two new tests one failed with 3 issues, on assertions. The other, on names of rows that code made, passed from the start: it holds what Core does already.
- **The app, tests first,** against stubs that compile, all on assertions:
  - the model: 33 of 33 tests failed, 100 issues;
  - typed rows and quitting: 2 of 3 failed; that Demo quits at once passed from the start;
  - the words: 10 of 10 failed, 104 issues.
- **Nine rules broken by hand in one build**, since a test that expects nothing to be sent can pass against a stub. All nine were caught, by 11 tests:
  - a text discarded behind the key's dialog is not sent;
  - one discarded while the mapping is read is not stored (caught together with the rule above, not by itself);
  - the window's opening reads the mapping again;
  - a store that throws says nothing about the key or the model;
  - confirming names the capture in the store;
  - an unusable answer leaves Read on;
  - an edit behind the rows is not stored at quitting;
  - the same loss holds the quit only once;
  - rows a closed window would drop hold none.

  The files were restored byte for byte.

- **Two defects found before the review:** an edited text could be listed twice after seven days (its test failed first, 2 issues); a clock time the zone skips was not recognised, which a words test showed.
- **Green:** Core 1,244 and the fixtures package's 20; the adapters 739; the app 731 of 731. With `main` merged in: Core 1,274 and the 20, the adapters 739, the app 732 of 732.

**The paid run with the names on**, by the owner, 2027-01-01, on `51ad4b3` (WD, with #144 in it): `claude-sonnet-5-6` at `low`, one run. 23 of 23 scored cases passed, with 44 of 44 rows; 43,017 tokens in and 4,943 out, $0.14; median 1.9 s, slowest 8.2 s. LT4b-2 waits for no other run.

**What stays open:** ⌘Q with the sheet open, logging out, and the window coming forward are seen only in the live check.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 19     | 8   | 5     |

Round 1 (headless, `deep`, at `1b81e82`; the reviewers read a copy of the head and could not build the app). No High, so no round 2. Most of the findings can be reached only once LT4b-2 adds the window. The 22 author findings:

- **Medium, code:** a late answer to a deleted text deleted the other discarded ones; a held quit had already deleted the discarded texts and replaced a read one; Read again did not read a corrected mapping file; the seven days took an edit that was only in memory; ⌘↩ during the mapping's read was refused without a word; a wrong start was named after a bedtime or a waking; two facts ended in nothing on a row with no time; a text that held the quit did not show Time; a row deleted after a held quit left the footer's old count.
- **Medium, tests:** a read text just under and just over its seven days; the two undos that fail; the order of two mapping reads; a text deleted while it is being stored.
- **Medium, documents:** which slice builds the two presses of ⌘↩: LT4b-2 for typed rows, LT4b-4 for the table.
- **Low:** all eight taken: the purge, quitting, the Settings row, the earlier day's rows and the Read in Demo in the documents, with no button in Demo; `LogText.Stored` is redacted; every fact's mark is tested; so are the texts beyond the twenty listed and one that does not read.

The five owner findings (`pr146-round1.md`, option 1 in all):

- the read text stays in the store until its edit has rows; a Read of the edit that brings none takes the edit out again;
- ⌘Q over Demo asks in a dialog, and nothing of Live's comes up;
- nothing is sent when what goes was changed behind the key's dialog;
- a held quit opens a main window when none is open;
- a text over the limit holds the first ⌘Q too.

Only Live holds a quit now: Demo's store is in memory and ends with the app.

**Red and green.** Against the unfixed code, with the rules that only lacked a test broken by hand, 16 tests failed with 30 issues; the one on a waking passed for the wrong reason, was made sharper, and then failed alone with its rule broken. With the old behaviours put back in place of the five decisions, and Time not shown, 11 tests failed with 38 issues. Not isolated by a test: the second of two checks that keep an edit stored at quitting from being taken out. Green: Core 1,274 and the 20, the app 752 of 752; the adapters were not changed.

**Live check, added:** the dialog over Demo, and the window that opens when none was.

## Method log

| Column          | Value                                                                                                                                          |
| --------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2027-01-01                                                                                                                                     |
| Agent           | Claude Code (Opus 5.6)                                                                                                                         |
| Prompts         | 1 (the plan approved, start LT4b-1)                                                                                                            |
| Δ lines         | first head: production +1359 −28 (net 1331); round-1 head: +1412 −28 (net 1384); decisions head: +1533 −34 (net 1499); String Catalog +1008 −0 |
| Accepted as-is  | n/a                                                                                                                                            |
| Review findings | round 1 deep: 0 High, 19 Medium, 8 Low (5 owner); all 27 fixed                                                                                 |
| Owner time      | n/a                                                                                                                                            |
| Wall time       | n/a                                                                                                                                            |
| Tokens / cost   | plan-critic 299,403 tokens; the session n/a                                                                                                    |
| Notes           | 2027-01-01. No live model call and no real Keychain call in the slice; the paid run above is the owner's, on `main`'s code before it.          |
